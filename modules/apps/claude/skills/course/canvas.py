"""Canvas（TXST）API の読み取り専用クライアント。course スキルが使う。

元は todo-board の todo_board/canvas.py の一部。todo-board を廃止した（2026-11-03）ので、
course が使っていた http_get_json とトークン取得だけをここに移した。標準ライブラリのみ。

使い方:
    python3 -c "
    import sys, os; sys.path.insert(0, os.path.expanduser('~/.claude/skills/course'))
    import canvas
    print(canvas.http_get_json('/courses?enrollment_state=active&per_page=50'))
    "
"""
import json
import os
import shutil
import subprocess
import urllib.error
import urllib.request

CANVAS_BASE = "https://canvas.txstate.edu/api/v1"
# Not overridable by env or arguments: a configurable entry name plus base URL would
# let any vault item be sent to any host (see the audit note in bin/canvas-api.sh).
KEYCHAIN_SERVICE = "canvas-txst-token"
RBW_ENTRY = "canvas-open-api"


class CanvasError(Exception):
    pass


def _run_out(args, timeout):
    """子プロセスの stdout（失敗なら ""）。stdin は閉じて、対話プロンプトを出させない。"""
    try:
        r = subprocess.run(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, text=True, timeout=timeout)
        return r.stdout.strip() if r.returncode == 0 else ""
    except Exception:
        return ""


def _run_rc(args, timeout):
    try:
        return subprocess.run(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL, timeout=timeout).returncode
    except Exception:
        return 1


def _keychain_token():
    return _run_out(["/usr/bin/security", "find-generic-password", "-s", KEYCHAIN_SERVICE, "-w"], 10)


def _rbw_token():
    """Return (token, problem); problem is "locked" or "lookup failed" when token is empty."""
    rb = shutil.which("rbw")
    if not rb or _run_rc([rb, "unlocked"], 10) != 0:
        return "", "locked"
    tok = _run_out([rb, "get", RBW_ENTRY], 15)
    return (tok, "") if tok else ("", "lookup failed")


def _token_with_source():
    tok = _keychain_token()
    if tok:
        return tok, "keychain"
    tok, problem = _rbw_token()
    if tok:
        return tok, "rbw"
    raise CanvasError(f"no Canvas token (Keychain missing, rbw {problem})")


def get_token():
    """Keychain first, rbw (only when unlocked) otherwise. Never print or log the token.

    An expired Keychain token is not detected here: only the HTTP call can see the 401,
    so that fallback lives in http_get_json.
    """
    return _token_with_source()[0]


def _get(path, tok):
    req = urllib.request.Request(CANVAS_BASE + path, headers={"Authorization": f"Bearer {tok}",
                                                                "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read().decode("utf-8"))


def http_get_json(path):
    """Canvas API の GET。path は /courses/... のように API ルートからの相対。

    A 401 on the Keychain token is retried exactly once with the rbw token.
    """
    tok, source = _token_with_source()
    try:
        try:
            return _get(path, tok)
        except urllib.error.HTTPError as e:
            if e.code != 401 or source != "keychain":
                raise
        tok, problem = _rbw_token()
        if not tok:
            raise CanvasError(f"Keychain token rejected by Canvas (HTTP 401) and rbw {problem}")
        return _get(path, tok)
    except CanvasError:
        raise
    except urllib.error.HTTPError as e:
        raise CanvasError(f"Canvas HTTP {e.code}")
    except Exception as e:
        raise CanvasError(f"Canvas fetch failed: {type(e).__name__}"[:80])

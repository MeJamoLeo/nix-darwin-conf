"""今の成績を Canvas から出す（読み取りのみ）。

使い方:
    python3 ~/.claude/skills/course/grades.py            # 受講中の全コースの成績
    python3 ~/.claude/skills/course/grades.py CS4355     # そのコースの課題ごとの点と、未提出の締切

current = 採点済みの課題だけで計算した成績（Canvas の Grades ページの表示と同じ）。
final   = 未提出・未採点を 0点として数えた成績。
grace day の残りは Canvas に載っていない（先生の手元管理）。
"""
import os
import sys
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import canvas  # noqa: E402

CT = ZoneInfo("America/Chicago")


def local(ts):
    if not ts:
        return ""
    return datetime.fromisoformat(ts.replace("Z", "+00:00")).astimezone(CT).strftime("%m/%d %a %H:%M")


def active_courses():
    cs = canvas.http_get_json("/courses?enrollment_state=active&include[]=total_scores&per_page=50")
    return [c for c in cs if c.get("name")]


def summary():
    print(f"{'course':<44} {'current':>14} {'final':>14}")
    for c in active_courses():
        e = next((x for x in c.get("enrollments", []) if x.get("type") == "student"), None)
        if not e:
            continue
        cur = e.get("computed_current_score")
        fin = e.get("computed_final_score")
        cg = e.get("computed_current_grade") or ""
        fg = e.get("computed_final_grade") or ""
        cur_s = f"{cur:.2f}% {cg}" if cur is not None else "-"
        fin_s = f"{fin:.2f}% {fg}" if fin is not None else "-"
        print(f"{c['name'][:44]:<44} {cur_s:>14} {fin_s:>14}")


def course_by_key(key):
    k = key.lower().replace(" ", "").replace(".", "")
    for c in active_courses():
        hay = (c["name"] + (c.get("course_code") or "")).lower().replace(" ", "").replace(".", "")
        if k in hay or k == str(c["id"]):
            return c
    sys.exit(f"no active course matches {key!r}")


def days_late(sub_at, due_at):
    """シラバスの数え方：日の途中でも1日（26時間遅れ = 2日）。"""
    if not (sub_at and due_at):
        return 0
    sec = (datetime.fromisoformat(sub_at.replace("Z", "+00:00"))
           - datetime.fromisoformat(due_at.replace("Z", "+00:00"))).total_seconds()
    return 0 if sec <= 0 else int(-(-sec // 86400))


def group_ratio(items, drop):
    """採点済みの (score, points) から drop 個を捨てて率を出す。Canvas と同じく、
    捨てたあとの合計率が一番高くなる組を選ぶ。返り値 (率, 捨てた課題名のリスト)。"""
    from itertools import combinations
    graded = [(a, s["score"], a["points_possible"]) for a, s in items
              if s.get("score") is not None and a.get("points_possible")
              and not a.get("omit_from_final_grade")]
    if not graded:
        return None, []
    best = (sum(g[1] for g in graded) / sum(g[2] for g in graded), [])
    if drop and len(graded) > drop:
        for out in combinations(range(len(graded)), drop):
            keep = [g for i, g in enumerate(graded) if i not in out]
            r = sum(g[1] for g in keep) / sum(g[2] for g in keep)
            if r > best[0]:
                best = (r, [graded[i][0]["name"] for i in out])
    return best


def detail(key):
    c = course_by_key(key)
    print(c["name"])
    groups = canvas.http_get_json(f"/courses/{c['id']}/assignment_groups?per_page=50")
    asg = canvas.http_get_json(
        f"/courses/{c['id']}/assignments?include[]=submission&per_page=100&order_by=due_at")
    by_group = {}
    for a in asg:
        by_group.setdefault(a.get("assignment_group_id"), []).append((a, a.get("submission") or {}))

    # 1. 配点ごとの内訳（Canvas の重みと drop_lowest で計算し直す）
    print(f"\n{'group':<28} {'weight':>6} {'score':>7}  dropped")
    tot_w = tot = 0.0
    for g in groups:
        w = g.get("group_weight") or 0
        if not w:
            continue
        r, dropped = group_ratio(by_group.get(g["id"], []), (g.get("rules") or {}).get("drop_lowest", 0))
        if r is None:
            print(f"{g['name'][:28]:<28} {w:>5g}% {'-':>7}")
            continue
        tot_w += w
        tot += w * r
        print(f"{g['name'][:28]:<28} {w:>5g}% {100 * r:>6.1f}%  {', '.join(d[:30] for d in dropped)}")
    if tot_w:
        print(f"{'= current (graded only)':<28} {tot_w:>5g}% {100 * tot / tot_w:>6.2f}%")

    # 2. 遅れて出した物（Canvas 上の提出時刻があるものだけ。Gradescope 経由の課題は時刻が来ない）
    late = []
    for a, s in ((a, s) for items in by_group.values() for a, s in items):
        d = days_late(s.get("submitted_at"), a.get("due_at"))
        if d:
            late.append((a, s, d))
    if late:
        print("\n遅れて出した物（grace day を1日使うと、遅れが1日減る）")
        for a, s, d in late:
            print(f"  {a['name'][:40]:<40} {d}日遅れ  減点 {s.get('points_deducted') or 0:g}"
                  f"  → grace 使用なら {min(d - 1, 3) * 15}% 減")

    # 3. 未提出でまだ出せる物
    now = datetime.now(timezone.utc)
    todo = [a for a, s in ((a, s) for items in by_group.values() for a, s in items)
            if s.get("workflow_state") == "unsubmitted" and a.get("lock_at")
            and datetime.fromisoformat(a["lock_at"].replace("Z", "+00:00")) > now]
    if todo:
        print("\n未提出で、まだ出せる物（締切 / 受付終了）")
        for a in todo:
            print(f"  {a['name'][:40]:<40} due {local(a.get('due_at'))} / lock {local(a['lock_at'])}")
    print("\n※ grace day の残りは Canvas に無い。Gradescope で出す課題は、Canvas に提出時刻が来ない。")


if __name__ == "__main__":
    try:
        detail(sys.argv[1]) if len(sys.argv) > 1 else summary()
    except canvas.CanvasError as e:
        sys.exit(str(e))

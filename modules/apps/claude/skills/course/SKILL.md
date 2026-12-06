---
name: course
description: 授業の課題に着手できる状態まで環境を整える。文脈とシラバスを確認し、Canvas の一次資料が Store に揃っているかを突き合わせ、足りない物を保存し、やることを作業単位に割る。答えが存在する課題はサンプル解答を1枚作って置いておき（毎回 AI に訊かなくて済む状態にする。ただし科目の AI ポリシーが解答生成を禁じていれば、代わりに概念シートを作る）、答えが無い課題は「どう作るか」の手順を TODO に落とす。提出はしない。Triggers on "/course", "課題", "宿題", "assignment", "zylab", "exercise", "レポート", "着手", or a course code such as CS4355 / CS4371 / CS2315 / CS3360.
---

# course — 授業の作業環境を整える

**やること**：着手の準備。資料を揃え、作業単位に割り、始められる状態にして渡す。
**やらないこと**：提出（Gradescope / Canvas / zyBook への投稿は本人の手番）。
解き方を教えること（→ `tutor` / `tutor-cp`）。課題を本人の代わりに解き切ること。

---

## 0. 前提：Canvas トークン

Canvas を叩く前に、トークンが取れるか確認する。経路は Keychain（`canvas-txst-token`）が
主で、Keychain に無い・読めないとき、または Keychain のトークンが Canvas に 401 で
拒否されたとき（期限切れ）に rbw（`canvas-open-api`）へフォールバックする。401 の再試行は
rbw で1回だけ。rbw がロック中なら「Keychain token rejected … and rbw locked」で止まる。**rbw がロックされていたら `rbw unlock` は
本人の手番**（パスフレーズ入力は人間に残す2種のうちの1つ）。unlock を頼むときは
`rbw unlock` の1行だけ出す。解錠は 8 時間保つので、1セッションに1回で足りる。

**トークンの値を stdout に出さない。** 下の経路は内部で取得して使うので、値が
コンテキストにも transcript にも載らない（`deny-secret-reads` hook が守っている領域）。

## 1. コンテキストを確認する

| 欲しい物 | 正本 | 取り方 |
|---|---|---|
| 締切 | **Google カレンダー** | `mcp__claude_ai_Google_Calendar__list_events` / `search_events` |
| 課題・作業単位・状態 | **Linear**（workspace `treo_sample`・team `LIF`） | `orca linear issue <LIF-n> --json` / `orca linear list-issues`。セッションが Linear issue に紐付いていればそれが起点 |
| 過去の経緯・設計判断 | **vault**（`/Users/treo/Forge/claude-obsidian`） | entry-map → `vault/wiki/index.md` → 個別ページ |

必要な分だけ読む。**全部を毎回読まない。** vault は worktree の中にいても本体を読む。

## 2. シラバスを確認する

配点・提出先・遅延規定の一次情報。`~/Store/20_Courses/<COURSE>/` 直下の
`*[Ss]yllabus*.pdf` を見る。**Store に無ければ Canvas の `/files` にある**ことが多いので
§3 で拾って §4 で保存する（2026-10-25 時点、CS4371 のシラバスが Canvas にだけあった）。

## 3. Canvas の一次資料が揃っているか見る

科目の実在と active かどうかは **Canvas が正本**（Store のディレクトリは資料が来てから
作られるので、Store に無い＝履修していない、ではない）。

```sh
python3 -c "
import sys, os; sys.path.insert(0, os.path.expanduser('~/.claude/skills/course'))
import canvas
for c in canvas.http_get_json('/courses?enrollment_state=active&per_page=50'):
    print(c['id'], c.get('course_code') or c.get('name'))
"
```

同じ `canvas.http_get_json` で、コース ID を当ててから：

- `/courses/<id>/assignments?per_page=100` — 課題（`name` / `due_at` / `description` /
  `submission_types` / `points_possible`）
- `/courses/<id>/files?per_page=100` — 配布ファイル（`display_name` / `url` / `updated_at`）
- `/courses/<id>/modules?per_page=100` — 使っていないコースでは空で返る

**突き合わせ**：`/files` の `display_name` と `~/Store/20_Courses/<COURSE>/` 配下の
ファイル名を比べ、**Store に無い物だけ**を落とす対象にする。既にある物は落とし直さない
（再取得は二重化の入口）。

## 4. 足りない一次資料を Store に保存する

- 置き場は `~/Store/20_Courses/<COURSE>/`。2段目から下は `~/Store/README.md` の
  「サブフォルダの作り方」に従う（1段に1つの問い・深さ4段まで・**中身が来てから作る**）。
- **ファイル名は Canvas の `display_name` のまま**にする。改名すると次回の突き合わせで
  同じ物をもう一度落とすことになる。
- `files` の `url` は署名済みなので、追加の認証なしに取得できる。
- 落としたら何をどこに置いたかを1行で報告する（長い一覧にしない）。

## 5. 必要なことを作業単位に割る

課題1件＝1タスクにしない。**「次に手を動かせる単位」**まで割る。割った結果の置き場は
**Linear 一本**にする。課題の issue を親にして、作業単位を子 issue で切る：

```sh
orca linear save-issue --team LIF --parent-id <LIF-n> --title "<項目>" \
  --due-date YYYY-MM-DD --estimate <🍅> --label <agent-ok|human-only> --json
```

- 先に `orca linear issue <LIF-n>` で既存の子を確認し、**同じ物を二度作らない**。
- 担当は子単位で決める（親には付けない）。最後の子は「提出する」＝`external`（人の手番）。
- 依存は `orca linear relation add` に加えて **issue body にも `blocked-by:` を書く**
  （CLI が relation を返さないため）。
- 規約の正史は vault の `task-execution-redesign-linear-orca`。
- todo-board（`todo`）には書かない。2026-10-27 に人の面は Linear へ移った。

★ 別ファイルに作業リストを作らない——リストが2つあると必ず乖離する。

割ったら §6 で課題の性質に応じて枝分かれする。

## 6. 答えがあるか無いかで分ける

### 6-0. 先に科目の AI ポリシーを見る（2026-11-09 追加）

シラバスの AI 規定を確認してから 6a に進む。**解答の生成を禁じている科目では 6a をやらず、
6a' の概念シートにする。** この判断を毎回本人と議論し直さない。
「この科目は解答生成が禁止なので概念シートにします」と1行だけ言って進める。

| 科目 | 規定 | 扱い |
|---|---|---|
| CS4355 | 禁止（シラバス "Artificial Intelligence Expectation Statement"：assignments・zyLabs・zyBook Exercises・exams の解答生成と、AI の答案の提出を禁止。許可されているのは概念の復習・構文の参照・**提出後かつ締切後**の別解の検討） | 6a'。答案の本文・コードは書かない |
| その他 | 未確認 | 初回にシラバスで確認して、この表に足す |

経緯：2026-11-09、CS4355 Ex6/Ex7 の締切当日。「答えを作れ」と頼まれ、シラバスを読んだ後に断った。
同じ議論が何往復も続いた。本人は「毎回この話をするのはだるい」と言っている。
**提出するかどうかは本人の判断で、口を出さない。Claude が書かないのは答案だけ。**
理由を説明し直したり、リスクの説教をしたりしない。

禁止科目でも自由に使ってよい物：
- **先生が公式に配った解答**（例：CS4355 の Practice Exam Key、Exercise 3 Solutions）
- **提出しない外部の練習問題**の解答例（他の教科書の solved exercises・AtCoder の解説など）
- 本人が書いた答案のレビュー（steps・reasoning・計算量の根拠が抜けていないか）
- **提出後かつ締切（late 締切を含む）後**は、その課題も 6a の参考解答を作ってよい。本人の答案と並べて、
  どこが違うかを議論する（シラバスが許可している「提出後の別解の検討」）。
  本人の目的は能力を上げることで、答えを土台にした議論はそのための手段として効率がいい（2026-11-09 本人談）。
  提出前の課題で答えが要るときは、同じ型の**提出しない問題**（Practice Exam と公式 Key、他の教科書の演習）で代用する。

### 6a'. 概念シート（解答生成が禁止の科目）

課題ディレクトリ直下の **`concepts.md`** に、**問題ごとに「解くのに要る知識」を1枚にまとめて先に渡す**。
本人が見ながら自分で書き、Claude を呼ばずに進められる状態にする。

- 中身：使う定義・定理、その手が正しい理由、計算量の数え方（1回のコスト × 回数）、
  採点で減点されやすい点（科目の `grading-rubric-patterns.md` があれば引く）。
- 書かない物：その問題の答え・構成・証明の本文。「この問題ではこうする」まで踏み込まず、
  概念の側で止める。
- 詰まり→質問→回答の1問ずつの往復を既定にしない。本人の実測で「効率が悪い」（2026-11-09）。
  まとめて先に渡すのが既定。

### 6a. 答えが存在する課題（教科書の演習・zyLab・解答例が出る物）

**サンプル解答を1枚作って置いておく。** 目的は「毎回 AI に訊かなくていい状態にする」こと。

- 置き場は課題ディレクトリ直下の **`ai-reference.md`**（Store 規則4＝段を足さず名前で区別）。
- 冒頭に必ずこの3行を書く：
  - `AI 生成の参考解答。提出物ではない。`
  - 生成日と、何を見て作ったか（教科書の章・配布ファイル名）
  - 検証したかどうか（zyLab なら `zyg++` に通したか。通していないなら「未検証」と明記）
- **本人の答案と同じ名前にしない・上書きしない。** 答案は本人のファイルに書く。
- 解き筋だけでなく「なぜその手が出るか」を1〜2行添える。後から読むのは本人で、
  そのとき欲しいのは答えではなく**再現できる手順**だから。

### 6b. 答えが無い課題（レポート・設計・プレゼン・自作物）

**成果物の作り方を手順に落とす。** 答えが無いので、代わりに「どう進めれば完成するか」を
作業単位に割って、§5 の形で Linear の子 issue にする。1項目＝30〜90分で終わる粒度にする。

典型の割り方（課題に合わせて組み替える）：資料を読む → 主張/方針を1文で決める →
骨組み（見出しだけ）→ 各節を埋める → 自己レビュー（rubric と突き合わせ）→ 清書。

rubric がシラバスか Canvas の課題説明にあるなら、**割った項目に rubric の配点を紐づける**。
配点の無い所に時間を使わないため。

## 7. 渡して終わる

**短く**これだけ出す。長い計画書にしない（一括レビュー型は使われなくなる）。

1. 締切（日付と、残り時間の体感）
2. 揃えた物 / 落とした物（パス 1〜3件）
3. 使う道具のコマンド1行
4. 最初の一手

## 道具（nix が配っている）

- **zyLab（CS4355）** — `zyg++` が zyLab 相当の g++ + 警告フル。手元の検証はこれ。
  `ZYG_SAN=1 zyg++` は ASan/UBSan 版（探索用）。clangd 用の `compile_commands.json` は
  switch 時に**既存の** zylab ディレクトリにだけ撒かれるので、新しく切ったら `nhds`。
- **手書きを PDF 1本に束ねる** — `<課題>/scans/` に画像を置いて `ex-pdf <exNN>`。
- **紙に出す** — `python3 /Users/treo/Forge/claude-obsidian/bin/campus-print.py`。
- **Claude が作る物は Markdown。docx / xlsx / pptx は作らない**（本人指定）。
  Word が要る物は本人が Word / Teams 側で作る。こちらは貼り付け用の Markdown まで。

## 作業場

既定は **`~/Store/20_Courses/<COURSE>/` で直接**。worktree を作らない。
独立した git repo のコード課題を並列で試すときだけ Orca worktree を使う
（`CS3360/assignment3`・`CS4371/project2/src` は Orca 登録済み）。
vault を書き換えるなら vault 本体 checkout（worktree だと `wiki-lock` が別物になる）。

★ **Store は正本が1箇所しかない。worktree 化＝複製＝乖離。**

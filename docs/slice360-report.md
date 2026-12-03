# スライス3.60 報告書：NPCの会話を出来事ごとに更新する（後期分）

BUILD_ID：`slice360-npc-dialogue-20261203`
validate：0 error / 0 warning
テスト：`godot/tests/drive_slice360.gd`（0 failures）

## 1. 棚卸し（前期の段階分けが後期に残っていた箇所）

### 原因
- `Story.stage()`（godot/scripts/core/story.gd）は前から順に判定する：`exam.passed`→s5、`exam_announced`→s4、`cave_done`→s3、`lesson_done`→s2、それ以外 s1。
- 前期の試験に合格すると `ch01.exam.passed` が立つ。後期（`ch01.second_term`）はその後に始まるため、**後期は最後まで s5（試験合格の話）に固定**されていた。
- s5 の台詞には前期の話題が直接入っていた（例：`npc.toma.s5.1`「合格おめでとう！」、`npc.rikka.s5.3`「森の奥で、大きな足跡を見た先生が…」、`npc.mob_b.s5.2`「森の札、また増えてたね」、`npc.elena.s5.1`「合格おめでとう。森へ出るときは…」）。森の異変の台詞は s3〜s5 にまたがっていた。

### NPC別（後期に切り替わらなかった箇所）

| 区分 | 対象 | 前期の状態 | 後期の状態（修正前） |
|---|---|---|---|
| 生徒（npc/students.json） | 8人 | `_talk_student` → `personal_key(id, stage)` | 全員 s5 の台詞で固定 |
| 校舎の住人（npc/campus.json） | 57人 | 同上 | 全員 s5 で固定 |
| 教員（npc/teachers.json） | 20人 | 同上 | 全員 s5 で固定 |
| エレナ・校長（FIXED） | 2人 | `_talk_fixed` → `npc.<id>.<stage>.1` 固定 | s5.1 の「合格おめでとう」で固定 |
| ミラ先生 | 1人 | `term2.mira`（後期の最初の1行） | 大会後も「大会に向けて…」が出続ける（A以外で古い） |

- 各NPCの s1〜s5 台詞は全員分あり（各段階140行）。後期で使われるのは s5 だけだった。
- 場面・ボイス（NPC同士の会話：`ambient/ch01.json`）も `stage()` で選ばれ、後期は s5 の場面（例：`amb.neri_roy_toma.s5`、`amb.elena_rikka.s5`、`amb.pass_forest.s5` など計8件）が出続けていた。

### 場所別
- 地図の配置（`Story.plan` の student places）は `stage()` で決まる。後期は s5 の配置のまま。これは話しかけ・台詞には関係しないため今回は変更していない（後述「今回やらないこと」）。
- 校舎の住人（施設の固定位置）は段階によらず同じ場所にいる。台詞だけが切り替わらなかった。

## 2. 後期の節目（A〜D）

`Story.term2_phase(flags)`（story.gd）で判定する。後期（`second_term`）が立つ前は「なし」。

| 節目 | 条件 | 内容 |
|---|---|---|
| A | `second_term` かつ `tournament_done` 未了 | 帰還後〜大会当日 |
| B | `tournament_done` かつ `bond_done` 未了 | 大会後〜絆イベント（飛空艇の事件） |
| C | `bond_done` かつ告知前 | 絆イベント後〜学年末試験の告知 |
| D | `year_end_notice_done`（新規）または `year_end_exam_active` または `year1_done` | 告知後〜試験当日 |

- 告知の区切りについて：学年末試験の告知は `bond_exam_notice.json`（絆イベント直後の講堂の場面）で、専用のフラグが無かった。このため `ch01.year_end_notice_done` を新設し、告知場面の末尾で立てるようにした（`data/flags.json` に登録）。
- 古いセーブ（告知フラグなし）でも、試験が始まっていれば `year_end_exam_active` で D になる。

## 3. 台詞の割り当て（今回の実装）

- 台詞：`~/workspace/mahou-story-design/npc-dialogue-drafts-term2.md` の叩き台を `data/text/ja.json` に `term2pool.student.<節目>.<n>` / `term2pool.teacher.<節目>.<n>` として登録（計23行：生徒 A5・B4・C3・D3、教員 各2）。鉤括弧（「」）は外して登録。
- 割り当て（`main.gd`）：
  - 生徒・校舎の住人・教員（`_talk_student`）：後期は `_npc_line_key` が節目のプールから引く。教員（`npc/teachers.json` の20人）は教員プール、それ以外は生徒プール。
  - エレナ・校長（`_talk_fixed`）：教員プール。
  - ミラ先生：節目 A は従来の `term2.mira`、B〜D は教員プール。
- 前期（後期が始まる前）の挙動は変えていない（`_npc_line_key` は従来の `personal_key(id, stage)` を返す）。
- 全NPC（生徒8・校舎57・教員20＝85人）が、どの節目でもプールの行を受け取ることをテストで確認。
- 「全NPCに最低でも節目ごとの汎用台詞が当たる」ことは、プールが節目ごとに1行以上あり、NPCごとに循環で割り当てるため満たす。
- 循環の番号は NPC どうしで共有する（`ambient.talk_counts` の基準）。同じ行が連続して同じNPCに出ることは少ない。

## 4. 古い話題の除去（項目4）

- 後期の NPC 台詞からは s1〜s5 の前期台詞を一切使わない（プールのみ）。「合格」「森の異変」などの前期の話題は後期の話しかけで出ない。
- 後期の NPC 同士の会話（場面・ボイス）は一時的に出さない（`Story.talk_stage()` が後期は空の段階を返す）。前期の s5 の場面はすべて前期の話題のため。
  - 判断の理由：後期用の場面は今回用意していない。前期の場面を残すと古い話題が出るため、切り替えで出なくした。後期の場面を作ることは後続の仕事として残す。
- 「resolved.」の差し替え（`DataDB.text` の森が静かになった後の版）はプールの行には無いが、プールは前期キーを使わないので影響なし。

## 5. テスト

- `godot/tests/drive_slice360.gd`（`--script`、xvfb-run、フォアグラウンド）。
  - 4節目それぞれで：代表の生徒（toma・anna・neri）、代表の教員（t01・t09）、エレナ、ミラ先生に話しかけ、ウィンドウの台詞がその節目のプールに含まれることを確認 → 全 PASS。
  - 全85人の NPC が各節目でプールの行を受け取ること → 全 PASS。
  - 前期（後期前）は従来の段階台詞（例：`npc.toma.s5.1`）を返すこと → PASS。
  - 各節目で、どのエリアにも前期の会話場面が出ないこと → 全 PASS。
  - 最終結果：`SLICE360 DONE failures=0`。
- `python3 tools/validate.py`：0 error / 0 warning。
- 実行コマンド（1回・フォアグラウンド）：`timeout 200 xvfb-run -a ~/workspace/tools/bin/godot --path godot --script "res://tests/drive_slice360.gd"`

## 6. 今回やらないこと・残り

- 学年末試験そのもの・告知の説明会の演出は変更していない（既存の場面どおり）。
- 後期の NPC 同士の会話（場面・ボイス）は新規に書いていない（今回は出さない形）。
- 後期の地図配置（student places が s5 のまま）は変えていない。
- push・export・公開はしていない（指示どおり）。
- 実機（ブラウザ・Web 版）での目視確認はしていない。drive テストはヘッドレス寄りの台詞確認のみ。

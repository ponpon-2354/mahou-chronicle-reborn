# slice444 完了報告：大会決勝の敗北文と学年末試験の導線（D1・D2）

計画の正本：docs/review-fix-plan.md の slice444。審査の根拠：docs/blind-review-ch01.md の D1・D2。
実施：Copilot セッションが3回無言終了したため、本体（黒魔道士27号）が引き取って実施した。

## D1 大会決勝（6回戦）の敗北処理

- `godot/data/events/tournament_round6.json` の敗北分岐だけを変更（1〜5回戦は不変）：
  - 共通敗退文 `tournament.eliminated`（「決勝戦を観客席から見届けましょう」）の say を削除。
  - キャプションを決勝専用キー `tournament.final_caption_r6`（「魔法闘技大会――決勝戦・決着」）に差し替え。
  - 決勝の場面文を専用キー `tournament.final_scene_r6loss`（「歓声が闘技場を揺らす。激しい魔法の応酬の末に、ルークが決勝を制した。」）に差し替え。旧 `tournament.final_scene`（ルークが「決勝の相手」を倒す文）は1〜5回戦の敗退時（観戦する決勝）でのみ使う形になった。
  - `tournament.final_winner`（「優勝はルークです！」）はそのまま（決勝で負けた場合も正しい）。
- テスト更新：`godot/tests/drive_slice347.gd` の final-loss 検査を新仕様に更新（r6loss 文と優勝文が出て、eliminated と旧 final_scene が出ないこと）。

## D2 学年末試験の導線

選んだ方法：(a) 告知の文面を実態に合わせる（説明会イベントの新設はしない）。

- `godot/data/text/ja.json`：
  - `bond.notice_date`：「学年末試験は、闘技場で行います。準備が整ったら、闘技場にいる私のところへ来なさい。」（旧：説明会は三日後に講堂で）
  - `bond.notice_wait`：「試験までは、いつもどおり学院で過ごして、しっかり準備をしておくように。」
- `godot/scripts/core/campus.gd` の目的表示：{"text": "闘技場でミラ先生に話しかけて、学年末試験に臨もう", "area": "arena"}（旧：「学年末試験に臨もう」、area なし）。
- 実態の確認：bond_done 後、闘技場でミラに話しかけると exam_year1 が始まる（main.gd `_talk_mira`）ことと文面を一致させた。

## 検証

| 検証 | 結果 |
|---|---|
| `python3 tools/validate.py` | PASS（0 error / 0 warning） |
| test_core（--script） | PASS（末尾まで到達、FAIL 表示なし） |
| drive_slice347 --route=final-loss | 0 failure（新検査を含む） |
| drive_slice347 --route=round3-loss | 0 failure |
| drive_slice347 --route=win | 0 failure |

## 残件・未確認

- 公開はしていない（受け入れ・公開は本体の通常手順で、他のスライスとまとめて行う）。
- 実機での文面確認は未実施。

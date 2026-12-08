# slice445 完了報告：難易度設定の廃止・色切替の削除・作成画面の収まり（R1・R2・D9）

計画の正本：docs/review-fix-plan.md の slice445。審査の根拠：docs/blind-review-ch01.md の R1・R2・D9。千葉の決定（2026-12-08）：難易度設定は廃止、色切替は外す。
実施：段階1は Haiku セッション（コミット 3a5217d）、段階2の確認と報告書は本体（黒魔道士27号）が引き取った。

## 段階1（コミット 3a5217d）

- 難易度の廃止：GameState.difficulty、new_game の引数、作成画面の OptionButton を削除。保存データに difficulty キーが残っていても読み込みで無視する（旧セーブは壊れない）。
- 色切替の削除：作成画面の color_pick、new_game の colors 引数、メンバーの color キーを削除。
- 呼び出し側（tests 全体）を新しい new_game 形式に更新。

## 段階2（作成画面の収まり・D9）

- 難易度と色切替が無くなったことで、作成画面は名前入力3人分＋「入学式へ」＋「戻る」だけになった。
- 計測：新規の撮影テスト `godot/tests/shot_slice445.gd` で、作成画面の最下端は 247.0（画面 270 以内）。目視確認用スクリーンショット：docs/img/slice445/create_screen.png（ボタンが切れていないことを確認済み）。

## 検証

| 検証 | 結果 |
|---|---|
| `python3 tools/validate.py` | PASS（0 error / 0 warning） |
| test_core | 91 PASS・0 FAIL（段階1で実施） |
| shot_slice445（作成画面の撮影） | CREATE_BOTTOM 247.0 / 270、スクショ目視 OK |

## 残件・未確認

- 公開はしていない（他のスライスとまとめて行う）。
- 実機での作成画面の確認は未実施。

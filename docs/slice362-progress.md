# スライス3.62 進捗メモ

## 済んだこと
- 失敗経路の確認：バフ・デバフに確率で外れる仕組みは無い。効果ゼロ＝`_apply_mods` で同じ能力・同じ向きの変化が既に上限（強い方）に達している場合のみ。
- commit 98177d6：`battle_core.gd` の `_apply_mods` で対象ごとに変化の有無を判定し、変化しなかった対象の id を event の `unchanged_ids` に入れた（`changed` は従来どおり全体の判定）。
- commit e1f5f4d：`main.gd` の `_show_mod` で、`unchanged_ids` の対象には ▲▼ の代わりに「無効」（灰色・0.6秒で消える、名前は NoEffectPop）を出す。変化した対象の ▲▼（ModPop）は従来どおり。

## 残り
1. drive テスト `godot/tests/drive_slice362.gd`（--script、xvfb-run、フォアグラウンド）：効果ゼロ（同じ debuff/buff の2回目）で無効が出ること、成功時に出ないこと
2. BUILD_ID を `slice362-nopopup-20261203` に更新（scripts/main.gd の const BUILD_ID）
3. validate（0 error）
4. 報告書 docs/slice362-report.md
5. commit

## 完了（上の「残り」はすべて済み）
drive テストの FAIL はノードの自動改名による数え漏れ（テスト側）。詳細は docs/slice362-report.md。

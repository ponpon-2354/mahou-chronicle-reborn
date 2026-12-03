# スライス3.62 報告：バフ・デバフが効かなかった時の「無効」ポップアップ

BUILD_ID：`slice362-nopopup-20261203`（push・export・公開はしていない）

## 実装
- 失敗経路：バフ・デバフに確率で外れる仕組みは無いので「ミス」は出さない。効果ゼロは、同じ能力・同じ向きの変化がすでに上限（強い方）に達している場合だけ。
- `godot/scripts/core/battle_core.gd` `_apply_mods`：変化しなかった対象の id を event の `unchanged_ids` に入れる（98177d6）。
- `godot/scripts/main.gd` `_show_mod`：`unchanged_ids` の対象には ▲▼ の代わりに灰色の「無効」を0.6秒出す（e1f5f4d）。色・アイコンの仕様（3.55）は変えていない。

## 途中の drive テスト 4件 FAIL の原因
テスト側の数え方の誤りで、ゲーム側の表示は正しかった。
- テストはポップアップをノード名（`ModPop` / `NoEffectPop`）の完全一致で数えていた。
- Godot は、同じ名前の兄弟ノードがまだ残っていると、後から追加した方を `@Label@64` のように改名する。テストは待たずに続けて唱えるため、2個目以降が数から漏れた。
- 実ノードを出力して、▲ と「無効」が `@Label@N` という名前で正しい位置に出ていることを確認した。

直し方（テストのみ）：画面に出る文字（▲▼／無効）で数えるようにした。常設の `ActiveMarker`（▼）は除外。複数対象のケースには「無効が上限の対象の上に出ている」確認を追加した。

## テスト結果
| テスト | 結果 |
|---|---|
| `drive_slice362`（xvfb-run） | 全 PASS、failures=0 |
| `test_core`（headless） | exit 0、FAIL なし |
| `drive_slice329`（xvfb-run） | 36 PASS、1 FAIL（下記、今回より前から） |
| `python3 tools/validate.py` | 0 error、0 warning |

ほかの drive テストは今回実行していない。

## 残っている既存の FAIL
`drive_slice329` の `spell.armor_break: 1 x aura+shape ["aura", "shape", "aura", "shape"]`（演出が期待の2倍数えられる）。3.62 より前の `db97cf4` でも同じ出力で FAIL する。原因は調べていない。

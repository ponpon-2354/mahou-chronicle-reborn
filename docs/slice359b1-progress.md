# スライス3.59b1 進捗メモ：森の踏破マップ

## 設計
- 踏破順：forest_heart（不時着）→ forest_deep → forest → 新 forest_stream（沢）→ 新 forest_pass（峠道、終点＝ボス前）
- 既存3エリアの形は変えない。墜落中（bond_crashed かつ未完了）だけ forest の南端 (24,35) が out_east でなく forest_stream へつながる。
- 新エリアは各約900マス（今の森は約900）。合計で約3倍。
- 全滅（ランダム戦）：ゲームオーバーにせず、全回復して forest_heart (15,9) で目覚める。

## 状況
- [x] マップ  - [x] 全滅処理  - [x] テスト  - [x] 完了メモ（slice359b1-done.md）

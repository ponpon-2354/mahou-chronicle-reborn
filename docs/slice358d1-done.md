# スライス3.58d1 完了（大会の敵の戦い方と道具使用）

## 実装
- `battle_core.gd`：敵の `ai`（attack_only / debuff / smart）で行動を切り替え。`items`（{heal, count}）は HP が半分以下で呪文より先に使い、回数が減る。
- ベン・クロエ複製（`member_copy`）：smart のまま、ai／items は大会の敵データから引き継ぐ。
- `tournament.json`：リッカ=attack_only、トマ=debuff、ベン・クロエ・ロイ・ガレス・ルーク=smart。ロイとルークに回復薬（25回復×2回）。
- 表示：ja.json `battle.enemy_item`「○○は回復薬を使った！」。敵スキーマに ai／items を追加。
- 敵の数値・呪文の本は変更なし。BUILD_ID は未変更。
- ルークの画像2枚の `.import` を追加（未取り込みで、6回戦の戦闘画面が SCRIPT ERROR になっていた）。

## 確認
- tests/test_slice358d1.gd：失敗0
- drive_slice347：win / final-loss は取り込み後に失敗0・SCRIPT ERROR なし。round3-loss は失敗0（取り込み前に実行、エラーなし）
- tools/validate.py：エラー0

## 3.58d2 で判断が必要
- **トマの本（fire_1, aqua）に下げる呪文がない**。debuff の仕組みは入ったが、今は実際には何も下げず攻撃呪文を使う。本を変えない指示のため未対応（候補：spell.slow / spell.mirage）。
- ロイ・ルークの本に回復呪文はなく、回復は道具のみ。クロエの回復呪文の有無は本人の習得状況次第。
- 回復薬の量・回数・使う HP の目安（50%）は仮の値。

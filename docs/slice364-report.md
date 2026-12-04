# スライス3.64 報告書：大会の対戦相手の入場演出

BUILD_ID：`slice364-arena-entrance-20261203`

## 実装（セッション側 commit 5cb7798／705fcaf）
- 各回戦イベント（tournament_round1〜6.json）の先頭に、主人公の集合（gather、[13,8]・右向き）と新op `arena_entrance` を追加。
- `field_map.arena_entrance(who)`：東の入場門の大扉が開き、相手が暗がりに影として現れてから光の中へ出て、赤じゅうたんの上を歩いて主人公の前（16,8）まで来て対峙する。終わると扉が閉まる。
- event_runner／main／validate.py に op を追加。あわせて NPC_WALKS に student_luke が無かった既存の不具合を修正。

## 仕上げ（ポンポコ本体が実施）
- 検証：validate PASS／drive_slice347 の3ルート（win・round3-loss・final-loss）すべて 0 failure。
- 入場の撮影用に tests/shot_slice364 を追加し、スクショで確認：entrance_3＝東門が開いてリッカが門前に立つ場面、entrance_6＝歩いてきて主人公と対峙し、ミラの「これより第1回戦を始める」の台詞が出る場面（docs/slice364-shots/）。

## 申し送り
- 見え方（歩く速さ・扉の開閉の感じ）は千葉の実機確認待ち。敗退後の決勝観戦は従来どおり変更なし。

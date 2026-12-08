# slice448 完了報告：毒の仕組みと毒ヘビの追加（D8）

計画の正本：docs/review-fix-plan.md の slice448。審査の根拠：docs/blind-review-ch01.md の D8。千葉の決定（2026-12-08）。
実施：Claude Haiku セッションが3回無言終了したため、本体（黒魔道士27号）が引き取って実施した（絵の配置だけはセッション側で完了していた）。

## 千葉の指定どおりに入れたもの
- 毒ヘビ：学院の森の全エリア（forest／forest_deep／forest_heart／forest_stream と踏破側 trek_*）の出現候補に追加。
- 毒の付与：毒ヘビの通常攻撃が当たった時、15%の確率で対象が毒になる（メッセージ「○○は 毒を受けた！」）。
- 弱点・耐性：アイス◎（1.5倍）・ファイア○（1.25倍）・アクア△（0.75倍）。
- 絵：千葉作の取り込み済みデータから作った enemy_poison_snake.png（128×128）を他の敵と同じ場所に配置し、表示の対応付けも追加。取り込み（.import）済み。

## 毒の仕組み（本体が決めた細部）
- 毒になった仲間は、自分の手番が終わるたびに最大HPの1/16（切り捨て、最低1）のダメージを受ける。毒でHPが0になれば戦闘不能になる。
- 戦闘が終わっても毒は残る（フィールドで歩いてもダメージは受けない）。眠る・全回復系の処理では既存の仕様どおり消える。
- 解毒草：効果を「HP8回復」から「毒を治す」に変更した（これが本来の役割で、審査で「無意味」とされた点の解消）。フィールドでは従来どおり毒の仲間がいれば使える。戦闘中も道具メニューに出て、毒の仲間を治せる。
- 表示：味方のステータス窓に毒のアイコン（紫の雫の絵、既存の状態アイコンの並びに追加）を出す。
- 毒ヘビの強さ：HP28・攻撃9・防御3・魔法防御3・素早さ7・経験値10。森の既存の敵（森狼HP24／茨鳥HP20／根の精HP26／キノコ小鬼HP34）の範囲内に置いた。

## 変更ファイル
- godot/scripts/core/battle_core.gd（毒の付与・手番終わりの毒ダメージ・解毒の処理）
- godot/scripts/main.gd（毒ヘビの絵の対応付け、毒アイコンの表示、戦闘メッセージ3種、戦闘の道具メニューに解毒草）
- godot/scripts/ui/status_icon.gd（毒アイコンの絵）
- godot/data/enemies/ch01.json（毒ヘビ追加）、godot/data/_schema/enemy.schema.json（poison_chance を許可）
- godot/data/maps/encounters.json（森の出現表）、godot/data/items/basics.json（解毒草の効果）
- godot/assets/battle_sfc/enemies/enemy_poison_snake.png（＋.import）
- 新規テスト godot/tests/drive_slice448.gd（--script 方式）

## 検証

| 検証 | 結果 |
|---|---|
| `python3 tools/validate.py` | PASS |
| drive_slice448 | 11件 全て PASS |
| test_core | 91 PASS・FAIL なし |

## 残件・未確認
- 公開はしていない（他のスライスとまとめて行う）。実機での確認（毒アイコンの見た目、毒ヘビの絵の大きさ）は未実施。
- テストは計画書の指定（drive 形式の .tscn）ではなく test_treant と同じ --script 方式で作った。検証内容は計画どおり。

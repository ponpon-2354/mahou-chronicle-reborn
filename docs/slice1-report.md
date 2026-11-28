# 縦切り版ステップ1 実装報告

実施日: 2026-11-28

## 実装内容

- データ正本を `godot/data/` に集約し、`tools/validate.py` と `tools/count.py` の参照先を更新。
- DataDB、GameState、SaveManager、SceneRouter、AudioManager、EventBus の6 Autoloadを追加。
- タイトル、3人のキャラ作成、入学式、学院、教室、寮、森、ボス、教師試験、進級の画面遷移を実装。Main.tscnにはModeLayer、UILayer、SystemLayerを配置。
- JSONイベントをEventRunnerで再生し、会話送り・フラグ・分岐・選択肢・戦闘・場面移動を処理。
- セーブ3枠、オートセーブ、セーブ文字列の書き出し・読み込み、状態・持ち物メニューを追加。
- BattleCoreを使った攻撃、魔法、回復、防御、攻撃バフ、逃走、経験値・レベルアップを実装。
- 敵8種、魔法4種、アイテム4種、NPC会話3件を登録。仮素材を生成スクリプトで用意。
- Webの現行設定（canvas_resize_policy=2、head_includeのメタタグ・resize処理、PWA無効）を維持。

## 簡略化・次段階へ送る項目

- 学院と森にTileMapLayerの仮タイルとプレイヤー/NPCスプライトを表示。キーボード矢印とタッチ十字キーでマップ上のプレイヤーを移動できる。
- 施設や森の奥への移動は画面上のアクションボタンで行い、TileMapの衝突・入口接触判定は未実装。
- 戦闘はBattleCoreの最小演出なしのコマンド画面。敵AIは通常攻撃のみ。
- 魔法MPコスト、状態異常、毒解除、敵ごとの魔法AI、詳細な地図・会話演出は未実装。解毒草はHPを8回復する代替効果。
- 掲示板・研究室・ショップは準備中表示。クエストは基盤の森狼討伐データ1件。
- 画面ごとの表示制御はMain.gdにまとめてあり、モード固有スクリプトへのさらなる分割は今後の整理項目。

## 検証結果

- `python3 tools/validate.py`: PASS — 0 errors, 0 warnings。
- `python3 tools/count.py`: PASS — enemies 8, spells 4, quests 1, items 4。
- `godot --headless --path godot --script tests/test_core.gd`: PASS — 5項目。
- `godot --headless --path godot -- --route-test`: PASS — 入学式→授業→森の主→オートセーブ→試験→進級を5項目で確認。
- `godot --headless --path godot --quit-after 300`: PASS — メインシーン300フレーム、スクリプトエラーなし。
- Web release export: PASS — `/tmp/slice1-web/index.html` と `.wasm` 等を生成。出力は一時領域（約40 MB）。

コミットは作成していない。

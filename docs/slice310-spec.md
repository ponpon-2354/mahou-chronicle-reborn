# スライス3.10 指示書：戦闘まわりの素材本組み込み（敵・背景・背面・レイアウト）

作業場所は開発リポジトリ /home/hatch/workspace/mahou-chronicle-reborn。BUILD_ID は `slice310-battle-20261129` にする。この指示書は開始時に docs/slice310-spec.md としてリポジトリへコピーすること。

## 目的
承認済みの戦闘素材（SFCドット絵版）をゲームへ組み込み、戦闘画面のレイアウトを千葉の確定仕様にする。戦闘ロジック・数値・セーブ形式は変えない。

## 入力素材
1. 敵8体：~/workspace/mahou-battle-art/out_sfc/enemies/（透過PNG、ネイティブサイズ）
   - enemy_forest_wolf（森狼・中型）, enemy_moss_slime（苔スライム・小型）, enemy_thorn_bird（茨鳥・中型）, enemy_root_sprite（根の精・中型）, enemy_mushroomling（キノコ小鬼・中型）, enemy_rock_beetle（岩甲虫・大型寄り）, enemy_forest_lord（森の主・ボス）, enemy_exam_construct（試験ゴーレム・ボス）
   - 組み込み注意（アーティスト申告、~/workspace/mahou-battle-art/out_sfc/report.md を必ず読むこと）：
     - 敵は**原寸（1倍）で表示**する。現行の固定枠へ拡縮するとドットが崩れる。表示枠はテクスチャ実寸、配置は足元基準 y = 164 − 高さ（背景座標系）
     - 茨鳥は足元より8px上に浮かせ、影はゲーム側で描く。他の敵にも接地影があると合成画像に近くなる
2. 戦闘背景7枚：~/workspace/mahou-battle-art/out_sfc/backgrounds/（480×270全面表示）
   - bg_forest（森）, bg_cave（訓練洞窟）, bg_academy（学院内）, bg_arena（闘技場・模擬戦）, bg_courtyard（校庭）, bg_tower（塔）, bg_underground（地下）
   - 割り当て：森＝forest、訓練洞窟＝cave、学院内エリアでの戦闘（試験・教師戦等）＝academy、模擬戦＝arena、その他の屋外＝courtyard を基本とし、現行エリアと敵出現場所から妥当に対応づけること。対応表を報告書に書く
3. 味方背面スプライト3人：~/workspace/mahou-art-trial/out_battle_backs/ の hero_battle_back.png / companion_m_battle_back.png / companion_f_battle_back.png（64×64）。**3人とも右手の片手持ちで全画素同一**（千葉の最終決定。両手持ちは廃止）
   - 見た目の目標モック：同フォルダの battle_mock_x3.png

## レイアウト（千葉の確定仕様）
- 味方のステータス表示は**画面上部に横3つ並べる**（半透明）。右側縦並びは不採用
- 敵グループは**画面の中央揃え**、横間隔は現行よりやや狭め、表示位置は現行より少し奥（上寄り）
- 味方キャラ（背面）は**画面下部のコマンドウィンドウの少し上**に表示
- コマンド／メッセージウィンドウは**半透明**にして背景が透ける
- 数値の目安（~/workspace/mahou-art-trial/src/layout_mock.py のモック実装を参照可）：敵は中心間隔約80pxでグループ中央揃え、味方背面の足元はコマンド窓上端のすぐ上。ただし敵の足元は背景の地面に合うことを優先し、スクリーンショットで目視調整する

## 不変条件
- 戦闘の進行・コマンド・ダメージ計算・敵データ（HP等の数値）・経験値・セーブ形式は変更しない
- フィールド側のスプライト・移動・イベントは変更しない

## 検証
- 全テスト（~/workspace/run-suite.sh）が従来どおり通ること
- 戦闘スクリーンショットを撮って目視確認：最低限 森（通常敵）／洞窟／模擬戦（闘技場背景）の3種。敵が原寸で崩れていない、地面に立っている（浮き・沈みなし）、背面3人が窓に被っていない、ステータスが上部横並びになっている

## 成果物
- 素材の取り込みと戦闘画面の組み替え一式
- docs/slice310-report.md（背景の対応表、敵配置の方式、テスト結果、目視確認結果、残った課題）

## 禁止事項
- Web export、公開、git commit / push はしない（検証と公開はポンポコが行う）

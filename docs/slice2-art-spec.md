# スライス2：AI生成アート適用 指示書

## 目的
仮素材の絵を、AI生成スプライト／タイルに差し替える。ゲームロジック・データ・セーブ形式は変更しない。

## 既に配置済みの素材（使うこと）
- `godot/assets/sprites/ai/` 配下：
  - 敵: enemy_moss_slime.png / enemy_forest_wolf.png / enemy_thorn_bird.png / enemy_root_sprite.png / enemy_mushroomling.png / enemy_rock_beetle.png / enemy_forest_lord.png（150px高、他は100px高、透過PNG）
  - 人物: npc_headmaster.png / npc_elena.png / npc_student_m.png / npc_student_f.png / hero_alice.png / hero_ben.png / hero_chloe.png（100px高。hero_aliceのみ歩行シート正面コマ 28×44）
  - 歩行: alice_walk.png（102×176、3列×4行、セル34×44。行順=下/左/右/上、列=左足/立/右足）
  - ben_walk_down.png / chloe_walk_down.png（下向き3コマ、各100px高）
  - alice_hat_alt.png（未使用でよい）
- `godot/assets/tiles_forest_ai.png`（192×128、32pxタイル 6列×4行、行優先インデックス0〜23）
  - 0=草, 1=花草, 2=小石草, 3=背高草, 4=土, 5=土(草縁), 6=松, 7=丸木, 8=茂み, 9=切株, 10=岩, 11=丸太, 12=水角, 13=水上縁, 14=水左縁, 15=看板, 16=キノコ, 17=シダ, 18=草土境, 19=道縁, 20=土角, 21=花畑, 22=石畳, 23=苔岩
- `godot/assets/tiles_academy_ai.png`（同形式）
  - 0=木床, 1=石床, 2=赤絨毯, 3=壁, 4=窓壁, 5=扉, 6=教卓, 7=生徒机, 8=本棚, 9=ベッド, 10=丸机, 11=椅子, 12=黒板, 13=暖炉, 14=燭台, 15=柱時計, 16=階段, 17=観葉, 18=敷物, 19=絵画壁, 20=樽, 21=宝箱, 22=魔法陣, 23=地球儀と本

## Part 1：戦闘画面にスプライト表示（必須）
- `godot/scripts/main.gd` の `_start_battle` と `_start_battle_from_existing` の両方で、敵名/HPラベルの上に敵スプライトを表示する。
  - 敵ID→画像の対応：enemy.moss_slime→enemy_moss_slime.png、enemy.forest_wolf→enemy_forest_wolf.png、enemy.thorn_bird→enemy_thorn_bird.png、enemy.root_sprite→enemy_root_sprite.png、enemy.mushroomling→enemy_mushroomling.png、enemy.rock_beetle→enemy_rock_beetle.png、enemy.forest_lord→enemy_forest_lord.png、enemy.teacher_elena→npc_elena.png
  - TextureRect、expand_mode=KEEP_SIZE系ではなく custom_minimum_size で高さ目安（通常敵120px、森の主170px）、stretch_mode=KEEP_ASPECT_CENTERED。root_box（VBox）内に CenterContainer 経由で追加。
  - 複数敵の場合は HBoxContainer に横並び。
- あわせて味方3人の正面絵（hero_alice/hero_ben/hero_chloe）を敵の下・コマンドボタンの上に HBox で小さく（高さ64px目安）表示する。
- `_start_battle_from_existing` には現状、敵名も出ていない。敵スプライト＋敵名/HPラベルを `_start_battle` と同じ形で出すこと（battle_core.enemies から取得）。
- route_test の分岐には手を入れない（テストは従来通り通ること）。

## Part 2：フィールドマップ刷新（必須）
`godot/scripts/modes/field_map.gd` を書き換える。
- TileSet のタイルサイズを 32×32 に変更。アトラスは森=tiles_forest_ai.png、学院=tiles_academy_ai.png、texture_region_size=32×32、全24タイルを create_tile。
- マップは 15列×8行（480×256）。プレイヤー位置はセル中心 (col*32+16, row*32+16)、開始は (7,4)。move_dir は1セル移動、範囲クランプは col 0..14 / row 0..7。
- 森の塗り：全面 0(草)。座標シードの決定的乱数で約12%を [1,2,3,21] の装飾に。中央付近（col 6..8, row 3..5）は 4(土) の空き地。外周1セルは 6(松)/7(丸木) を交互に（角は6）。空き地の縁に 15(看板) を1つ、9(切株)・10(岩)・17(シダ) を数個。
- 学院の塗り：全面 0(木床)。上1行は 3(壁)、ただし col 3 と col 11 は 4(窓壁)。下行中央 col 7 は 5(扉)。中央ブロック（col 5..9, row 3..5）は 2(赤絨毯)。家具（row 1）：col 1..2=8(本棚)、col 6=12(黒板)、col 9..10=7(生徒机)、col 13=15(柱時計)。col 12, row 6 = 17(観葉)。
- プレイヤー：alice_walk.png を使う Sprite2D。region_enabled、セル34×44。行：下=0/左=1/右=2/上=3。move_dir のたびに該当行に切り替え、列は 0→1→2→1… と進める。静止時は列1。scale=0.6、position はセル中心＋(0,2)。texture_filter はプロジェクト既定（nearest）に従う。
- NPC（学院のみ）：npc_elena を (3,2)、npc_student_m を (11,5)、npc_student_f を (4,5) のセル中心に Sprite2D で配置（scale=0.5、透過PNGそのまま）。森ではNPCなし。
- 既存の D-pad ボタン連携（Main 側 _setup_field_map）と Input(ui_*) の両方が従来通り動くこと。

## Part 3：ビルドID
- タイトル表示の BUILD_ID を "slice2-art-20261128" に更新する（定義場所は main.gd 内のはず）。

## 検証（必須・全部通すこと）
1. `python3 tools/validate.py` 成功
2. ヘッドレスでコアテスト（godot/tests/test_core.gd）全PASS
3. ルートテスト（-- --route-test）PASS（入学式→授業→森ボス→試験→進級）
4. Web エクスポート（プリセット Web）で `~/workspace/publish-mahou/` に出力し、index.pck のバイト数を報告
5. 報告書を docs/slice2-art-report.md に書く（変更ファイル、検証結果、簡略化した点）

## 禁止事項
- ゲームロジック（BattleCore、GameState、SaveManager、イベントDSL、データJSON）の変更禁止。表示層のみ。
- セーブ形式の変更禁止。PWA/Service Worker を有効化しない。
- git commit はしない（ポンポコが行う）。

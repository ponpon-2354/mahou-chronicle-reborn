# スライス3.77d 報告書：踏破マップの新規化（使い回し解消）

実施：ポンポコ本体（作業セッションが無言終了を繰り返し、自動再起動の上限に達したため引き取り）
BUILD_ID: slice377d-newforest-20261204

## 内容
千葉の指示「学院の森の使い回しがあるのはアウト。使い回しなしで必要分は新規作成して」への対応。
墜落後の踏破ルートの前半3区画を、前期の森（forest／forest_deep／forest_heart）の流用から、踏破専用の新規3エリアに置き換えた。

- **trek_heart「学院の森 不時着地点」**（36×28、歩けるマス272）：広い着陸広場（残骸描画＝3.77b のために広めに確保）、北の小高い場所、西の窪地、南への一本道。
- **trek_deep「学院の森 深部」**（44×32、同382）：東西に分かれて合流する道、泉、キノコの窪地（行き止まり）。
- **trek_forest「学院の森 踏破路」**（48×36、同452）：中央の広場、倒木イベントはここへ移設（南への一本道の途中、座標は従来と同じ相対配置）。
- 踏破全体の歩けるマスは 2,681 → **2,832**（沢・峠道は従来どおり）。前期の森3エリアは試験・狼イベント用として形も中身も不変。

## 配線の付け替え
- 着陸先：bond_flight の goto_area／gather を trek_heart (18,10) に。6号の配置（scripted.json）も trek_heart (21,10) に。
- 全滅時の目覚め先（_wake_at_crash_site）も trek_heart (18,10) に。
- 倒木トリガー（triggers/ch01.json）と trek_obstacles の倒木表示を trek_forest に。
- forest 南端の墜落時付け替え（field_map の override）と、案内マップ側の付け替え（field_command）を撤去。前期の森は常時「東庭へ出る」通常形に戻った。
- forest_stream の北の接続先を forest から trek_forest に変更。
- 新エリアの登録：field_map の MAPS／forest_layout の TREK_AREAS／exterior_areas の描画対象／campus のエリア名と全体地図／audio_manager のダンジョンBGM／main の戦闘背景／validate の LEGACY_TARGETS。
- エンカウント：敵の顔ぶれと強さ帯は対応する旧エリアのものを踏襲（heart←最奥、deep←奥、forest←入口）。

## 検証
- validate PASS。
- **drive_slice348：0 failure**（呼び出し→出発→墜落→新3エリア踏破→倒木→川→群れ→ボス→救出→医務室→試験告知の全行程。新エリアの到達性は drive 内の BFS で全区画確認）。
- スクショ（docs/slice377d-shots/trek_trek_heart.png ほか）：3エリアとも目視確認。前期の森とは別の地形になっている。
- drive_audit：1 failure（cls_01 の生徒配置が1件「cut off」）。**変更前の HEAD でも同一の failure が出ることを確認済み＝既存問題**（3.77d とは無関係。発生は 3.59b2 以降のどこか）。
- --route-test：現在のツリーでも変更前 HEAD でも 600〜900 秒で終わらずタイムアウト（exit=124）。**既存問題**（3.59b1 時点では PASS していた。どのスライスで壊れたかは未特定）。3.77d の変更範囲（踏破系）は route-test の対象外（第1章前期の通し確認）で、駆動は drive_slice348 が担っている。

## 申し送り
- drive_audit の cls_01 (12,7)「cut off」と --route-test のハングは別件として切り分けが必要（どちらも 3.77d 以前から）。
- 次は 3.77b（残骸の描画、指示書 docs/slice377b-spec.md）と 3.77a（墜落ムービー、指示書 docs/slice377a-spec.md）。

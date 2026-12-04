# スライス3.77d 指示書：絆イベントの踏破マップを新規作成する

## 千葉の指示（2026-12-04）
「学院の森の使い回しがあるのはアウト。使い回しなしで必要分は新規作成してやって」

## 現状
墜落後の踏破ルートは forest_heart（不時着）→ forest_deep → forest（倒木イベント）→ forest_stream（川）→ forest_pass（群れ・ボス）。
このうち forest_heart / forest_deep / forest は前期の試験・狼イベントで使う森の使い回し。
forest_stream と forest_pass は 3.59 で新規作成した踏破専用エリアなので、そのまま使う。

## やること
1. 踏破専用の新規エリアを3つ作る（エリアIDは trek_heart / trek_deep / trek_forest とする。表示名は「学院の森 不時着地点」「学院の森 深部」「学院の森 踏破路」など内容に合うもの）。
   - trek_heart：不時着地点。現在の forest_heart の役割（着陸地点・仲間の配置・6号の配置・全滅時の目覚め先）を引き継ぐ。形は forest_heart と全く別に新規設計する。
   - trek_deep：中間の森。forest_deep の役割（エンカウントの強さ帯）を引き継ぐ。
   - trek_forest：倒木イベントの森。forest の役割を引き継ぎ、一本道に倒木イベント（フラグ ch01.bond_log、イベント data/events/bond_log.json）を移す。倒木の位置・発動マスは新マップの形に合わせて決める（trek_obstacles.gd の LOG は forest 用と trek_forest 用を分けるか、エリアで分岐する）。
   - 3エリア合計の歩けるマス数は、現在の踏破ルートの使い回し分（forest＋forest_deep＋forest_heart の歩行可能マス）と同程度を維持する（小さくしない）。既存エリアの形・データには一切手を入れない。
2. 接続を付け替える：不時着（bond_flight.json の goto_area と gather の座標）→ trek_heart → trek_deep → trek_forest → forest_stream → forest_pass。逆向きも歩けること。
   - bond_flight の着陸先エリアと座標、仲間・6号の配置（data/npc/scripted.json の bond_crash 条件）、全滅時の目覚め先（forest_heart (15,9) を指している箇所）を trek_heart の着陸地点に付け替える。
   - 現在 forest の南端にある「墜落中だけ東庭でなく沢へつながる」付け替え（field_map.gd setup）は、新ルートでは不要になるので外す（forest は通常の森に戻る）。
   - 墜落中の出口封鎖（森から東庭へ出られない等、帰還の羽の使用不可）は新ルートでも維持する。
3. 新エリアの登録一式：エンカウント（出現モンスターは既存の顔ぶれ＝森狼・苔スライム・茨鳥・根の精・キノコ小鬼・岩甲虫。強さ帯は対応する旧エリアに合わせる。trek_heart＝forest_heart 相当、trek_deep＝forest_deep 相当、trek_forest＝forest 相当）、BGM（森の曲）、戦闘背景（森）、エリア表示名、全体地図への登録（3.59b1 で forest_stream/forest_pass を登録したのと同じ流儀）。
4. テストの追随：drive_slice348（絆イベント全体）が新ルートで通るよう、エリアIDや座標を参照している箇所を直す。drive_audit と --route-test も通す。
5. BUILD_ID を slice377d-newforest-20261204 に上げる。

## やらないこと
- 既存の forest / forest_deep / forest_heart の形やデータの変更（前期の試験・狼イベントは従来どおり）。
- forest_stream / forest_pass の形の変更。
- 台詞・イベント本文の変更（bond_log.json 等の本文はそのまま。座標参照だけ付け替える）。
- 墜落ムービーと残骸の絵（3.77a / 3.77b で別途やる。ただし trek_heart の着陸地点の座標は、後で残骸を描く前提で広めの空地にしておく）。

## 進め方（必須）
- 段階ごとに git commit する（エリア追加→接続付け替え→テスト追随、のように分ける）。
- テストは必ずフォアグラウンドで実行し、終わるまで待つこと。バックグラウンド起動＋通知待ちは禁止。テストは1回に1コマンド、5分以内に終わるものだけ。
- 大きなファイルは範囲指定で読み、テスト出力は tail / grep で絞る（メモリ節約）。
- 最後に docs/slice377d-done.md（完了マーカー）を作り、docs/slice377d-report.md に報告書（新エリアの規模の実測値、付け替えた箇所の一覧、テスト結果）を書く。
- 新エリア3つのスクリーンショットを docs/slice377d-shots/ に撮る（撮影は xvfb-run で --headless を付けない）。

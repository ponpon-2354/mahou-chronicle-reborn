# 3.86 キャラ刷新の試作組み込み（下級生・男 → 汎用男子生徒）

千葉の指示（2026-12-05）で、AI生成＋選別・反転で組み立てた新しい下級生（男）の絵を、試しに実際のゲームへ入れた。

## 入れたもの
- `godot/assets/sprites/sfc/npc_student_m_walk_sfc.png` を新しい歩行シート（96×168、セル32×42）に差し替え。正面は専用に生成した真っ正面の3コマ、横は斜め向き（千葉が了承）、後ろ姿あり。杖は右手に統一（逆手コマは反転で修正）。色は彩度を落としてゲームの色調に寄せた版。
- `godot/assets/sprites/sfc/npc_student_m_sfc.png`（立ち絵）も新しい正面絵（32×42）に差し替え。大会のトマ・ロイの戦闘絵もこれを使うため、そちらも新しい顔になる。
- `field_map.gd` の NPC_CELL に `"student_m": Vector2i(32,42)` を追加（学院長と同じ仕組み）。当たり判定・移動は従来どおり1マス単位で変更なし。
- BUILD_ID: `slice386-trial-junior-20261205`

## 対象
- art が student_m の汎用男子生徒NPC全員（学年を問わず見た目が変わる。試作のため）。
- 主人公3人・女子生徒・教師などは従来のまま。

## 検証
- validate PASS。
- 撮影テスト `godot/tests/shot_trial386.gd`（新規）：cls_01 と out_front で student_m のスプライトが32×42の region で配置されることを確認（0 failure）。教室のスクショ（docs/slice386-shots/cls_01.png）で、机の後ろに新しい生徒（黄色い帽子・水色ローブ・背面）が描かれているのを目視確認。y-sort（机に隠れる）も従来どおり。
- drive_slice347（大会 win ルート）0 failure。立ち絵差し替えの影響なし。
- 注意：PNG差し替え後は `godot --headless --path godot --import` が必要（キャッシュが古い絵を掴む）。

## 公開
- テストURLのみ（本URLには出していない）。千葉の実機確認待ち。

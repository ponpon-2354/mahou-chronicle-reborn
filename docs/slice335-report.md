# スライス3.35 報告書：実機フィードバック修正2件

BUILD_ID: `slice335-fixes-20261202`　validate: 0 error / 0 warning

## §1 転移魔法陣が見えない
- **原因（確定）**：魔法陣は `z_index = -1` だったが、
  - 屋外：地面は `ExteriorGround`（z 0、y-sort は -BACK_Y）の1枚絵で、z -1 の魔法陣は常にその下に隠れていた。
  - 屋内：床タイルは z 0 のため、y-sort で魔法陣より手前（南の行）に来る床タイルに覆われていた。
- **修正**（field_map.gd）：
  - 屋外は魔法陣を z 0（y-sort で地面より手前、キャラより奥）、屋内は床・絨毯タイル（`_part_tile`）を z -2 に下げて魔法陣を z -1 に置いた。
  - 絵を 32×20 → 40×24 に拡大。床の不透明度 0.35 → 0.8、外リングを太く、輪郭と内リングも濃く。明滅は 0.9〜1.3 に抑え、暗い瞬間も輪郭が残る。当たり判定・配置マスは変更なし。
- **撮影確認（受け入れ条件）**：6か所すべてで魔法陣が見えることを目視確認済み。`docs/slice335-shots/device_{out_front,out_west,out_east,out_yard,out_dorm,m1_lobby}.png`（撮影は `tests/shot_slice335.tscn`）。屋外4か所＋寮エリア、屋内の本館大ロビー（絨毯の横）のいずれも、パーティーの手前〜隣に魔法陣が描かれている。

## §2 寝た後の朝の文
- **修正**：`sleep.json` で `ch01.lesson_done` により出し分け。
  - 授業1前：`sleep.morning`「――朝になった。{day}日目。今日は共通授業の日だ。教室へ行こう。」（日数は実際の日付。3日目以降も正しい）
  - 授業1後：`sleep.morning_after`「――朝になった。{day}日目。／今日の目的：{goal}」
- event_runner の say に `{day}`（現在の日数）と `{goal}`（`Campus.objective` の文言＝目的表示と同じ仕組み）の置換を追加。
- テスト：`tests/drive_slice335.tscn`（授業1前の2日目・3日目、授業1後、試験後）全 PASS。

## テスト結果
- drive_slice335：全 PASS／drive_slice334：77 PASS・0 failure（BUILD_ID 検査は `slice33` 始まりに緩和）。
- drive_chapter1：旧テストが `{day}` 未置換の文を探していたため、実表示文の検査に更新。ベッド検査は PASS、他の FAIL なし。ただし全体は1回5分の制限を超え（290秒で打ち切り、66 PASS 時点）、最後まで走らせていない。事前の1回目の全走行（終了まで完走）ではベッド検査の1件のみが FAIL で、それが今回の修正対象。
- 他スイートは未実行。

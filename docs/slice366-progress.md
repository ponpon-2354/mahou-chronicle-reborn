# スライス3.66 進捗メモ
- Godot: /home/hatch/workspace/tools/bin/godot
- [ ] 変更前の基準値（sim_golem / sim_slice347）
- [x] BattleCore 段階制（test_slice366 16項目 PASS、validate 0 error）
- [ ] 呪文データ・スキーマ（済：mods＝段階数）・説明文・表示（未）
- [ ] テスト更新・新規 drive/test
- [ ] 変更後シミュレーション・報告書・BUILD_ID・validate

## 分割1本目からの引き継ぎ
- 段階は `actor.stages = {stat: -3..+3}`。`mod_up` / `mod_down` は廃止。読むのは `BattleCore.stage_of` / `stat_of`。
- 未対応で旧キーを読んでいる箇所：
  - scripts/main.gd `_status_icons_of`（**今はアイコンが出ない**。段階数の表示に直すこと）
  - tests: sim_golem（`_adds` は mods を実数値として比較）, sim_slice347, drive_chapter1, drive_slice349, drive_slice355
  - tests: test_core, test_slice354, test_slice356, drive_slice327, drive_slice346, drive_slice362 は旧数値・旧方式の前提（今回は未実行）
- 変更前の基準値（sim）は未取得。取る場合は fc2b9df で実行する。
- 要確認（報告書に書く）：
  - シールドは従来どおり防御と魔法防御の両方に +2（指示書の表記は「防御」のみ）
  - 指示書の対象一覧に無いパワーアップ（self）・エール（ally）は攻撃 +2 にした


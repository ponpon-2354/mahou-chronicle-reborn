# review5 code progress（第5回審査対応2：不具合と操作まわり）

- [done] 状況確認。作業開始時の HEAD は 129a3b5。作業ツリーは clean。
- [note] tools/gen_dorm.py を実行すると annex.json / dorm.json が大きく変わる。原因は生成元が現行JSONより古いこと：
  - out_port：JSON は 200x30（181a6a1 で手編集により拡張）、生成元は 84x30 のまま。港の着船位置も JSON は x=51..53、生成元は 19..21。
  - annex.json：JSON に arena への出入口（44..46,0）があるが生成元に無い（7d2487d で手編集により追加）。
  → 生成元をそのまま実行すると、現行の手編集が消える。JSON は直接再生成しない。先に生成元を JSON の現行状態に追いつかせる。
- [note] Xvfb は :98 で起動が必要（godot は DISPLAY=:98 HOME=/tmp/godot-home）。メモリ空きが少ない（available 約1GB）ため、Godot テストは1本ずつ。

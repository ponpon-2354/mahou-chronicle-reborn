# review5 code progress（第5回審査対応2：不具合と操作まわり）

- [done] 状況確認。作業開始時の HEAD は 129a3b5。作業ツリーは clean。
- [note] tools/gen_dorm.py を実行すると annex.json / dorm.json が大きく変わる。原因は生成元が現行JSONより古いこと：
  - out_port：JSON は 200x30（181a6a1 で手編集により拡張）、生成元は 84x30 のまま。港の着船位置も JSON は x=51..53、生成元は 19..21。
  - annex.json：JSON に arena への出入口（44..46,0）があるが生成元に無い（7d2487d で手編集により追加）。
  → 生成元をそのまま実行すると、現行の手編集が消える。JSON は直接再生成しない。先に生成元を JSON の現行状態に追いつかせる。
- [note] Xvfb は :98 で起動が必要（godot は DISPLAY=:98 HOME=/tmp/godot-home）。メモリ空きが少ない（available 約1GB）ため、Godot テストは1本ずつ。
- [done] 本体引き取り（外部セッション上限）。開始時 clean、validate 0 error（10エラー状態は巻き戻し済みだった）。
- [done] #1 港：エプロンは見た目全幅（exterior_areas _port）なのに x79-83,y13-18 が見えない壁だった。歩ける形に開放。#2 ルーク s1 (11,7)->(12,7)。
- [done] #3 _fade_to に field_map Nil 受け止め（開始時・両await後）、route_test の goto も。#4 exam_brief.json 削除＋validate/321/323d 整理。#19 見学の最後に操作案内2行。#20 名前8文字制限（既存セーブ不変）。

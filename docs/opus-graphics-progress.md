# Opus グラフィック作業 進捗

- 2026-12-08 着手：参照画像（bg_academy / goal-courtyard / 既存トレント・黒牙）確認済み。トレントは tools/gen_elder_treant.py を書き直す方針。
- 作業2 トレント：tools/gen_elder_treant.py をパーツマップ＋自前陰影方式で書き直し、enemy_elder_treant.png を再生成（128×124、透明背景）。拡大版 docs/opus-graphics-shots/treant.png。import は後で実行。
- 作業1 遠景：確認用 godot/tests/shot_vista_tmp.gd を作成（xvfb-run で撮影OK、旧絵は /tmp/og/vista_before.png）。_draw() 書き直し着手。
- 作業1 遠景：_draw() 書き直し完了。撮影 docs/opus-graphics-shots/vista.png（旧 vista_before.png）。確認用スクリプト削除。
- 完了：docs/opus-graphics-report.md 作成。validate PASS。

# slice404 冒頭ムービー組み込み 完了報告

## 実装
- 新規開始（「入学式へ」ボタン）で `_run_prologue()`（main.gd）が走る。流れ：黒背景＋白文字「僕は魔法学院に入学した」（3秒）→ 到着ムービー → 港（out_port）の出迎えイベント `opening_arrival` → 黒へ暗転 → hall_main (15,9) で従来の `opening`。
- ムービー再生は `godot/scripts/ui/intro_movie.gd`（Web専用）。JavaScriptBridge で `<video>` をキャンバス上に全画面（object-fit: contain、黒背景）で重ねる。キャプション表示と同時に別要素で環境音だけ先行再生し、映像は必ず0秒から開始、映像の再生開始で先行音を約0.4秒でフェードアウト。映像要素は開始タップ内で muted play→pause して再生許可を取っておく（iOS対策）。
- フェイルセーフ：映像開始後20秒、または開始できないまま8秒で必ず次へ。JavaScriptBridge が無い環境（ヘッドレス・デスクトップ）はムービーを丸ごとスキップ。スキップ操作は無し。
- テスト（route_test）経由・セーブ再開では従来どおりプロローグなし。
- 台詞は ja.json に `prologue.caption` と `opening_arrival.*`、イベント `data/events/opening_arrival.json`、ステージ `data/stages/arrival.json`（エレナ＋新入生4人、主人公は (52,12)）。validate.py の EVENT_START に opening_arrival を追加。
- BUILD_ID = `slice404-opening-movie-20261206`。

## ムービーファイルの扱い（重要）
- 正本を `godot/web_assets/airship_arrival.mp4` に保持。`export_presets.cfg` の exclude_filter に `web_assets/**` を足したので pck には入らない（pck 内に無いことを確認済み）。
- Godot の書き出しは mp4 を index.html 横へ**自動コピーしない**。`tools/export_web.sh [出力先]` が書き出し＋コピーを行う（既定 godot/build/web）。公開時は index.html と同じ場所に airship_arrival.mp4 を必ず置くこと。

## 検証結果
- `python3 tools/validate.py`：PASS（0 error）
- test_core：85 PASS / 0 FAIL
- route test：13 PASS / 0 FAIL
- 新規 `tests/drive_slice404.tscn`（ヘッドレス）：6項目 PASS。キャプション→港の出迎え5台詞が順に流れ→hall_main で opening の先頭台詞、まで確認。
- Web 書き出し：成功。build/web/airship_arrival.mp4（4.1MB）が index.html と同じフォルダにあることを確認。

## 未確認（正直な報告）
- **ブラウザでの実機確認とスクリーンショットは取れていない**。この環境の Chromium は起動ポリシー（Hatch WebGL domain policy）で起動できず、playwright も無い。docs/slice404-shots/ は空。①環境音の先行再生 ②全画面再生と音の継続 ③iPhone Safari での unmute 再生は、公開後に実機で見る必要がある。動画の再生に失敗しても20秒以内に出迎えへ進む作りなので詰みはしない。
- ヘッドレステスト実行時に既存由来と思われる ERR_CANT_OPEN と「Lambda capture was freed」のログが出る（テストは PASS。原因の切り分けは未実施）。

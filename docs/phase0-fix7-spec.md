# Phase 0 検証ビルド 修正指示 fix7（Codex向け）

背景：千葉の iPhone 実機で「画面の全面表示はOK、十字キーがダメ」と報告。タイトル等のボタン（タップ）は効いているが、十字キーは Button の button_down/button_up による長押し方式で、iOS Safari では長押しが正しく継続しない。十字キーをボタン部品ではなく「画面タッチの直接検出」に作り替える。

## 修正（godot/scripts/main.gd）
1. フィールドの十字キー Button（make_dpad_button で生成している4つ）を廃止する。
2. 十字キーの当たり判定領域を定数として定義する（従来と同じ配置・一辺44に拡大）：
   - up: Rect2(48,96,44,44)、left: Rect2(4,140,44,44)、right: Rect2(92,140,44,44)、down: Rect2(48,184,44,44)
3. `_input(event)` で以下を処理する（フィールド画面かつ overlay が空のときのみ）：
   - `InputEventScreenTouch`：pressed のとき、その座標（`get_canvas_transform().affine_inverse() * event.position` で変換）を含む十字キー領域があれば、そのタッチの index と方向を対応表（Dictionary）に記録する。released のとき、その index の記録を消す。
   - `InputEventScreenDrag`：その index の座標が別の領域に入ったら方向を更新し、領域外に出たらその index の記録を消す。
   - `InputEventMouseButton`（左ボタン）：pressed/released を index = -1 のタッチと同様に扱う（PC確認用）。`InputEventMouseMotion` で左ボタン押下中（`event.button_mask & MOUSE_BUTTON_MASK_LEFT`）はドラッグと同様に扱う。
   - 十字キー領域内のイベントは `get_viewport().set_input_as_handled()` する。領域外のイベントには何もしない（他のボタンを妨げない）。
4. `_process` の移動判定は、対応表に残っている方向の合算で決める（従来の dpad_directions フラグは対応表から都度再計算するか、対応表を直接参照する形に置き換える）。キーボード移動は従来どおり併用可。
5. 十字キーの見た目は `_draw()` の draw_field() で描く：各領域に半透明の暗い角丸でない矩形（Color(0.05,0.06,0.09,0.55)）＋枠線代わりの明るい矩形ラインではなく単色矩形でよい。その上に矢印文字（↑←→↓）を draw_string で白色18pxで描く。押されている方向の矩形は明るい色（Color(0.35,0.45,0.65,0.75)）にする。
6. 画面遷移時（clear_ui 等）に対応表を空にする。

## 完了条件
- headless 起動120フレームでスクリプトエラーなし。
- Webエクスポート成功（出力先フォルダは空にしてから出力）。
- docs/phase0-build-report.md に fix7 を追記。
- commit はポンポコが行う。

# Phase 0 検証ビルド 修正指示 fix6（Codex向け）

背景：fix5（canvas_resize_policy=2）をクラウドブラウザで実測した結果：
- 初回読み込みではゲーム表示が 480×270 のまま。再読み込み／新規タブでは約1775×998まで広がった。つまりリサイズ処理は「リサイズイベントが来たとき」だけ働き、初回ロード時に発火していない。
- fix5で追加した VIEWPORT 診断ラベル（Control）はタイトル画面に表示されなかった（clear_ui で消えている疑い）。

## 修正
1. **初回ロード時のリサイズ発火**：export_presets.cfg の `html/head_include` 内スクリプトに、以下の処理を追加する（既存のCSS・既存ハンドラは維持）：
   - ページ読み込み後、タイマーで複数回（例：300ms / 1000ms / 2500ms）`window.dispatchEvent(new Event('resize'))` を実行し、エンジン側のリサイズ処理を初回表示でも発火させる。
2. **診断表示の作り直し**：fix5で追加した VIEWPORT 診断用 Control ラベルと _process でのテキスト更新を削除し、代わりに `_draw()` でタイトル画面のときだけ `draw_string` で左下に `"VIEWPORT %dx%d" % [int(get_viewport_rect().size.x), int(get_viewport_rect().size.y)]` を描く。位置は (8, get_viewport_rect().size.y - 6)、フォントサイズ10、白色。

## 完了条件
- headless 起動120フレームでスクリプトエラーなし。
- Webエクスポート成功（出力先フォルダは空にしてから出力すること。前回の残骸が混ざらないように）。
- docs/phase0-build-report.md に fix6 を追記。
- commit はポンポコが行う。

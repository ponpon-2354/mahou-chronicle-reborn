# Phase 0 検証ビルド 修正指示 fix5（Codex向け）

背景：クラウドブラウザ（PC版Chromium）で実測したところ、現行ビルド（canvas_resize_policy=1）はウィンドウ 1919×998 に対してゲーム表示が 480×270 のまま左上に張り付いており、エンジンのリサイズが働いていない。Godot の JS 既定値は canvasResizePolicy=2 であり、値の意味の取り違えが疑われる。あわせて iOS のホーム画面全画面に必要なメタタグが不足している。

## 修正
1. export_presets.cfg：`html/canvas_resize_policy` を **2** に変更する。
2. export_presets.cfg：`progressive_web_app/enabled=false` に戻す（Service Worker の旧版キャッシュ固着を今後発生させないため）。`html/export_icon=true` にする。
3. export_presets.cfg：`html/head_include` を更新する。
   - 既存のCSS（html,body全面・#canvas 100vw/100vh/100dvh）とリサイズJSは維持する。
   - メタタグを追加：`<meta name="apple-mobile-web-app-capable" content="yes">`、`<meta name="mobile-web-app-capable" content="yes">`、`<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">`
   - アイコンリンクを追加：`<link rel="apple-touch-icon" href="index.png">`
4. main.gd：タイトル画面に診断ラベルを追加する。表示内容は `"VIEWPORT %dx%d" % [int(get_viewport_rect().size.x), int(get_viewport_rect().size.y)]` とし、位置は左下 (8,254)、サイズ (300,14)、フォントサイズ10。_process で毎フレーム更新すること（値が変わる場合に追従するため、ラベル参照を保持して text を更新する）。

## 完了条件
- headless 起動120フレームでスクリプトエラーなし。
- Webエクスポート成功。生成された index.html に上記メタタグが含まれ、GODOT_CONFIG の canvasResizePolicy が 2 になっていることを確認する。
- docs/phase0-build-report.md に fix5 を追記。
- commit はポンポコが行う。

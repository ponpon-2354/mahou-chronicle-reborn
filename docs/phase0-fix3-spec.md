# Phase 0 検証ビルド 修正指示 fix3（Codex向け）

背景：千葉の実機スクリーンショットで、ゲーム画面（canvas）がブラウザ画面いっぱいに広がらず、960×540相当の大きさで中央に小さく表示され、周囲が黒くなっていることが判明。フルスクリーンボタンを押しても変わらない。

原因の見立て：project.godot の `window/size/window_width_override=960` / `window_height_override=540` が Web でも初期キャンバスサイズとして効いてしまい、canvas_resize_policy=1 のリサイズが実機ブラウザで追従していない。

## 修正
1. project.godot から window_width_override / window_height_override を削除する（viewport 480×270 は維持）。
2. export_presets.cfg の `html/head_include` に以下を追加し、CSS側でもキャンバスを画面いっぱいに広げる（二重保険）：
   - `html,body{margin:0;padding:0;width:100%;height:100%;background:#000;overflow:hidden}`
   - `#canvas{display:block;width:100vw;height:100dvh}`（dvh非対応環境向けに `height:100vh` を先に書き、dvhで上書きする順序にする）
   - 可能なら小さなスクリプトで resize / orientationchange 時に canvas の style.height を `window.innerHeight + 'px'` に合わせる処理も入れる。
3. `request_fullscreen()` でフルスクリーン要求に加えてトーストも表示する：「iPhoneでは効きません。共有→ホーム画面に追加で全画面になります」。ボタン自体は残す。

## 完了条件
- headless 起動120フレームでスクリプトエラーなし。
- Webエクスポート成功し、生成された index.html の head に上記CSSが含まれていることを確認する。
- docs/phase0-build-report.md に fix3 を追記（原因の見立て含む）。
- commit はポンポコが行う。

# Phase 0 検証ビルド 修正指示 fix2（Codex向け）

背景：千葉の実機（iPhone Safari）フィードバック第2報。「フルスクリーンはできない／戦闘は機能してる／キャラは動かせない」。

## 1. タップ移動の不具合修正（最優先）
原因の見立て：`_unhandled_input` で `event.position / get_viewport_rect().size * Vector2(480,270)` という手計算の座標変換をしており、aspect=expand で実際の表示領域が 480×270 から広がると座標がずれて移動先が正しく取れない。

修正：
- 座標変換は手計算をやめ、`get_canvas_transform().affine_inverse() * event.position` でワールド座標に変換する（タッチ・マウス共通）。
- `make_label` で作る全ラベルに `mouse_filter = MOUSE_FILTER_IGNORE` を設定し、ラベルがタップを奪わないようにする。
- ドラッグ対応：`InputEventScreenDrag` / ボタンを押しながらの `InputEventMouseMotion` でも移動先を更新し、「押している間そちらへ歩き続ける」操作も可能にする。
- `p.y < 220` のゲートは廃止し、移動先はフィールド範囲へ clamp する。ボタン上のタップは GUI 側で処理され _unhandled_input に来ない前提でよい。

## 2. フルスクリーン（iPhone対策）
事実：iPhone Safari は動画以外の要素へのフルスクリーンAPIを許可しておらず、ブラウザのタブ内では強制できない。代替は PWA（ホーム画面追加）での全画面起動。これは設計書§2.3の段階Bを前倒しで実施するもの。

修正：
- export_presets.cfg で `progressive_web_app/enabled=true` にし、PWA名は「魔法学校クロニクル Phase 0」、表示モードは landscape・standalone 相当（GodotのPWA設定項目に従う）。アイコンは仮の生成PNG（512×512）を用意しプロジェクトアイコンとして設定する。
- タイトル画面の案内文に「iPhoneでは『共有→ホーム画面に追加』で全画面になります」を追加。フルスクリーンボタンは残す（iPad・PC用）。
- Service Worker のキャッシュで旧版が残る問題への注意を報告書に明記する。

## 完了条件
- headless import・起動（120フレーム）でスクリプトエラーなし。
- Webエクスポート成功（PWAファイル一式が build/web に含まれること）。
- docs/phase0-build-report.md に fix2 を追記。
- commit はポンポコが行う（Codex環境では .git が読み取り専用のため試みなくてよい）。

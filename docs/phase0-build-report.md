# Phase 0 検証ビルド報告書

- 作成: 2026-11-28 / 実装: Codex、統合・修正: ポンポコ
- 環境: Godot 4.7.2 stable（固定）、Web出力（シングルスレッド・Compatibility）

## 実装範囲（指示書どおり）
- タイトル（はじめから／つづきから／セーブ書き出し・読み込み／耐久テスト）、FPS常時表示
- 名前入力（LineEdit、未入力時はデフォルト名）
- フィールド：TileMapLayer 3層のつもりの高低差マップ、NPC 20体、タップ移動＋キー移動、BGM
- 戦闘：味方3人 vs 敵2体、攻撃・魔法・アイテム・防御・逃げる、素早さ順の手番、簡易エフェクト
- メニュー（ステータス・セーブ・タイトルへ）、セーブ/ロード（user:// にJSON、手動1枠＋オート1枠）
- 書き出し/読み込み：Base64文字列のコピー・貼り付けで復元
- 耐久テスト：フィールド⇔戦闘の自動遷移、回数・経過・FPS表示（200回目標）

## 検証結果（このマシンで確認済み）
- headless import：エラーなし（スクリプトの parse error は修正済み）
- headless 起動（120フレーム）：スクリプトエラーなし
- Webエクスポート：成功。`godot/build/web/index.html` 生成
- 転送量（gzip時）：wasm 10.1MB＋pck 1.1MB＋js 0.07MB＝**約11.3MB**（判定基準15MB以下を満たす）

## 統合時の修正（ポンポコ）
- フォントを Noto Sans CJK（TTC約16MBで転送量が約26.5MBに超過）から、指示書本来の指定である **DotGothic16（2.1MB、ドット絵フォント）** に差し替え。OFLライセンス同梱。これにより転送量が基準内に収まった。
- Codexのサンドボックス都合で壊れていた editor 用フォルダと import キャッシュを除去し、再importで正常化。
- Codex実行環境の /tmp（512MB）枯渇で報告書作成とcommitが未完だったため、統合側で実施（/tmp 枯渇の原因はテンプレート展開の一時ファイル）。

## 既知の簡略化（本編で作り直す前提の仮実装）
- フィールドの高低差は TileMapLayer を用意しつつ描画は簡易図形併用。段差の通行制御は未実装。
- 戦闘は検証用の最小ロジック（BattleCore分離は縦切り版で実施）。
- 効果音は生成トーン、BGMは生成ループ1曲。素材はすべて placeholder。

## 次の段階
- 実機検証（設計書§2.2の12項目）は、HTTPSホスティング先と千葉の実機（iPhone/iPad）が決まり次第実施し、結果を docs/phase0-report.md にまとめて Claude に合否判定を仰ぐ。

## fix1 修正・検証（2026-11-28）
- Web export の `html/canvas_resize_policy` を Canvas（1）に変更。
- タイトルに動作テスト版の説明・遊び方・フルスクリーンボタンを追加。フィールドにもフルスクリーンボタンを置き、操作案内を画面下部に常時表示。フィールド入場時は移動・メニュー・戦闘ボタンの案内をトースト表示。
- フィールドと戦闘の操作ボタンを高さ36px以上に変更。戦闘中の行動結果は戦闘画面内ログに最新3行を表示。
- 縦向き案内に、横向きへの変更とホーム画面への追加案内を追加。
- Godot 4.7.2 stable で headless import を実行し、GDScript の parse/runtime エラーなし。headless 起動（120フレーム）もエラーなし。エディタ import 時には実行環境のデバッグサーバーがソケット listen に失敗する警告が出るが、import 処理は完了。
- Web release export 成功。`godot/build/web/` の出力を更新（index.html、JS、PCK、WASM など）。ビルド出力はリポジトリの ignore 対象。

## fix2 修正・検証（2026-11-28）
- タップ・マウス入力の座標を `get_canvas_transform().affine_inverse() * event.position` でキャンバス座標へ変換。画面のアスペクト比で表示領域が広がっても移動先がずれないようにした。タッチドラッグと左ボタン押下中のマウス移動も移動先を更新し、移動先はフィールド内に clamp。
- `make_label` が生成するラベルを `MOUSE_FILTER_IGNORE` に設定。
- タイトルに iPhone で「共有→ホーム画面に追加」すると全画面起動できる旨を表示。フルスクリーンボタンは維持。
- 仮の512×512アイコン `godot/assets/pwa-icon.png` を生成し、プロジェクトアイコンおよび PWA アイコンに設定。Web export preset の PWA を有効化し、表示モードは standalone、画面向きは landscape に設定。`build/**` は export 対象から除外。
- Godot 4.7.2 stable で headless 起動を120フレーム実行し、GDScript の parse/runtime エラーなし。Web release export 成功。`build/web/` に index.html、manifest、service worker、offline page、144/180/512px アイコン、JS、PCK、WASM を確認。manifest のアプリ名は「魔法学校クロニクル Phase 0」、orientation は landscape、display は standalone。
- 検証環境では Godot のデバッグサーバーがソケットを listen できない警告と、書き込み禁止の `~/.config/godot/editor_settings-4.7.tres` への保存エラーが出る。120フレーム起動のログにはエラーなし。Web export は終了コード 0 で成果物を生成し、スクリプトエラーはなし。
- PWA の Service Worker が旧版ファイルをキャッシュして更新が反映されない場合がある。更新確認時は Safari のサイトデータ／キャッシュを消去して再読み込みする。ホーム画面追加済みの場合はアイコンからの起動を閉じ、必要に応じてホーム画面の登録を削除してから再追加する。

## fix3 修正・検証（2026-11-28）
- 原因の見立て：`project.godot` の `window/size/window_width_override=960` / `window_height_override=540` がWebでも初期キャンバスサイズに影響し、`html/canvas_resize_policy=1` だけでは実機ブラウザの画面サイズ追従が不足している可能性がある。
- `project.godot` からウィンドウサイズ上書きを削除。基準viewportは480×270のまま維持。
- Web export の `html/head_include` に `html,body` の余白除去・100%サイズ・黒背景・overflow抑止と、`#canvas` の `100vw` 幅・`100vh` の後に `100dvh` を指定するCSSを追加。`resize` / `orientationchange` / `load` 時に `window.innerHeight` をキャンバス高さへ反映する処理も追加。
- タイトル／フィールドのフルスクリーンボタンは維持し、要求時に「iPhoneでは効きません。共有→ホーム画面に追加で全画面になります」のトーストを表示。
- Godot 4.7.2 stable でheadless起動を120フレーム実行し、終了コード0。実行ログにGDScriptのparse/runtimeエラーなし。Web release exportも終了コード0で成功。
- 生成された `godot/build/web/index.html` を確認し、head内に指定CSSおよびリサイズ処理が含まれることを確認。headless import/export時にデバッグサーバーのlisten失敗と、書き込み禁止のユーザー設定・ログ保存エラーは出るが、いずれも今回の実行・exportを妨げず、ビルドは正常終了。

## fix4 修正・検証（2026-11-28）
- フィールドでのタップ・ドラッグ移動処理と `move_target` / `moving` を削除。キーボードの矢印・WASD移動は維持。
- 指定座標に上下左右の40×40十字キーを追加。フォーカスを無効化し、各ボタンの `button_down` / `button_up` で個別の押下状態を保持、押されている方向へ連続移動する。方向を合成しているため同時押しで斜め移動できる。
- 戦闘ボタンを (388,188) に移動。フィールド案内文、入場時トースト、タイトルの遊び方を十字キー操作に更新。トーストは下部操作部と重ならないよう上部に表示。
- 指定の Godot 4.7.2 stable で headless 起動を120フレーム実行し、終了コード0。GDScriptのparse/runtimeエラーなし。ユーザーログ保存失敗のエラーは出るが起動を妨げない。
- Web release export 成功（終了コード0）。`godot/build/web/index.html`、JS、PCK、WASM、manifest等を生成。export時に実行環境のデバッグサーバーlisten失敗とユーザー設定保存失敗のエラー表示があるが、exportは正常終了。

## fix5 修正・検証（2026-11-28、統合側で追記）
- クラウドブラウザ（PC版Chromium、ウィンドウ1919×998）で実測し、policy=1 ではゲーム表示が480×270のまま広がらないことを確認。GodotのJS既定値に合わせ `html/canvas_resize_policy` を 2 に変更。
- PWAを無効化（Service Workerの旧版キャッシュ固着の再発防止）。export_icon=true に変更し、apple-touch-iconが生成されるようにした。
- head_include に apple-mobile-web-app-capable / mobile-web-app-capable / status-bar-style のメタタグと apple-touch-icon リンクを追加（iOSのホーム画面全画面起動に必要）。
- タイトル画面に診断ラベル「VIEWPORT WxH」（実ビューポートサイズ）を追加し、_processで毎フレーム更新。
- headless起動120フレームでスクリプトエラーなし。Webエクスポート成功（出力フォルダを空にしてから再出力し、SW/manifest等の残骸がないことを確認）。index.html の canvasResizePolicy=2 とメタタグ含有を確認。
- Codexの実行は最終検証ステップで異常終了（exit 101）したが、変更とエクスポート自体は完了していたため、統合側で残作業（クリーン再出力・本追記・commit）を実施した。

## fix6 修正・検証（2026-11-28）
- Web export の `html/head_include` に `load` 後300ms・1000ms・2500msで `window.dispatchEvent(new Event('resize'))` を実行する処理を追加。既存のCSS、`resize` / `orientationchange` / `load` のキャンバス高さ調整、`canvas_resize_policy=2` は維持。
- fix5 の VIEWPORT 診断 Label と `_process` の毎フレーム更新を削除。タイトル画面の `_draw()` でのみ、実ビューポートサイズを白色10pxの `VIEWPORT WxH` として左下（x=8、y=viewport height−6）に描画。
- Godot 4.7.2 stable で `--headless --quit-after 120` を実行し、終了コード0。GDScript の parse/runtime エラーなし。Fontconfig cache と `user://logs` の書き込み不可に関する環境エラー表示はあった。
- Web release export 前に `godot/build/web/` 内を空にしてから出力し、終了コード0で成功。生成された `index.html` に遅延 resize dispatch と `canvasResizePolicy: 2` を確認。生成物は index.html、JS、PCK、WASM、アイコン類。Service Worker は生成されておらず、前回出力の残骸なし。
- export 時に実行環境の Godot デバッグサーバー listen 失敗と `~/.config/godot/editor_settings-4.7.tres` 保存失敗が表示されたが、export は正常終了し成果物を生成。

## fix7 修正・検証（2026-11-28）
- フィールドの十字キー Button 4個を廃止し、指定座標の44×44領域を `_input` で直接判定する方式に変更。画面タッチ/ドラッグと左マウス押下/移動を入力indexごとに保持し、領域間のドラッグ移動・領域外への移動・releaseで方向を更新または解除する。
- 十字キーの入力方向を既存のキーボード/WASD移動と合成。各領域内の入力はhandledにし、領域外のイベントは他のボタンに渡す。画面遷移時は保持中の入力を消去。
- `_draw()` のフィールド描画に半透明の矩形と白色18pxの矢印を追加し、押下中の方向を明るく表示。
- Godot 4.7.2 stable で `--headless --path godot --quit-after 120` を実行、終了コード0。GDScriptのparse/runtimeエラーなし。Fontconfig cache と `user://logs` 書き込み不可の環境エラー表示あり。
- `godot/build/web/` の内容を全削除してから Web release export を実施、終了コード0で成功。index.html、JS、PCK、WASM、アイコン類を新規生成。Service Worker等の前回出力残骸なし。
- export時にFontconfig cache、Godotデバッグサーバーlisten、ユーザー設定保存に関する環境エラー表示があったが、exportは正常終了し成果物を生成。
- （統合側の追加修正）_process の末尾に毎フレームの queue_redraw() を追加。従来は shake 中しか再描画されず、フィールド移動やNPCの動き、十字キーの押下表示が画面に反映されない構造だった。これも「動かせない」印象の一因だった可能性がある。

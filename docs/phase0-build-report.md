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

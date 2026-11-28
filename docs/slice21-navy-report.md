# スライス2.1：学生ネイビーデザイン適用 作業報告

## 実装内容

- アリスの歩行スプライト切り出し幅を初期表示・移動時ともに 34px から 43px に変更しました（高さは44pxのまま）。
- 学院マップのNPCを指定素材と配置に更新しました。森マップ、タイル、移動、衝突、ゲームロジック、データJSON、セーブ形式は変更していません。
- BUILD_ID を `slice21-navy-20261128` に更新しました。
- フォント設定（`fonts/theme.tres`、`project.godot` の theme/custom、`main.gd` の `ThemeDB.fallback_font`）は維持しています。

## 検証結果

| 項目 | 結果 |
| --- | --- |
| `python3 tools/validate.py` | PASS（エラー0、警告0） |
| ヘッドレス `godot/tests/test_core.gd` | PASS（全5項目） |
| ヘッドレス `-- --route-test` | PASS（全5項目） |
| Web プリセット export | PASS（`index.pck` 1,753,608 bytes） |

Web export の指定先 `~/workspace/publish-mahou/` は書き込み不可だったため、指示書に従い `/tmp/mahou-publish/` に出力しました。生成物は `/tmp/mahou-publish/index.html` と同ディレクトリ内の各 Web 配布ファイルです。`/tmp/mahou-publish/index.pck` は 1,753,608 bytes です。

Godot は初回実行時に画像インポートが未生成だったため、エディタの headless import を行ってからテストと export を実行しました。`user://` の保存先は `/tmp` のユーザーデータ領域を指定して検証しました。

コミットは作成していません。

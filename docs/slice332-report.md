# スライス3.32 報告書（実機フィードバック修正5件＋セーブ便）

BUILD_ID: `slice332-fixes-20261202`。commit のみ（push・export・公開はしていない）。validate は 0 error。

## 実施内容

### §1 シールド系の前提の入れ替え
- `godot/scripts/core/electives.gd`：spell.shield＝前提なし、spell.protect（マルチ・シールド）＝前提 spell.shield。結界防護の並びはシールド→マルチ・シールド。フラグ名・呪文IDは不変、行の形式も維持（validate 通過）。旧セーブでマルチを覚えている場合は影響なし（前提は習得時のみ）。
- 既存テストの期待を入れ替え：`drive_chapter1`（cls_04 の順）、`drive_slice323b`（ROOMS と前提テスト）、`drive_slice323d`（目的画面の表示）。
- 新規テスト：drive_slice332 で「シールド未習得ではマルチが出ない／習得後は出る」を確認。

### §2 隊列の間隔
- `field_map.gd`：追従を「履歴の1マス後ろ」から「履歴を FOLLOW_GAP=1.5 マス（24px）たどった位置」に変更（`_trail_pos`、履歴の線形補間）。履歴は1歩1マスのまま、先頭から24件で打ち切り。出現時は主人公の後ろ方向に履歴を作って停止時も24px間隔を保つ。
- gather（整列）の開始位置は履歴でなくスプライトの実位置から求めるように変更。gather 後の履歴は従来どおり目標位置列。入学式・授業などの配置は変更なし（drive_classroom / drive_slice316 / drive_slice325 等 PASS）。
- 当たり判定・論理セル・マップデータは不変。3人／2人（drive_slice332）で停止時・歩行後・曲がり角後の間隔を確認。

### §3 腕振りシート
- 素材 `~/workspace/mahou-art-trial/out/dq7arm/` あり。保留なし。`tools/install_chara_sprites.py` の参照元を dq7arm に切り替えて実行（13人分の歩行シートが差し替わり、正面絵・戦闘背面絵は元と同一内容のためバイト差分なし）。切り出し・オフセット・足元基準は3.31のまま。
- 比較画像：`docs/slice332-shots/hero_walk_old_vs_new.png`（左＝旧、右＝新。歩行コマで腕と杖の位置が上下している）。左向きは反転ではなく描き分け済みのシートをそのまま使用（flip_h は使っていない）。

### §4 就寝処理の統一＋就寝音楽
- main.gd：`dorm` の対話は常に `sleep` イベント（選択→暗転→翌日→オートセーブ）へ。`_show_dorm_choice()`（無断の save_manual_1 保存を含む）を削除。医務室のベッドは現行のまま。
- 音楽：**fluidsynth・TimGM6mb.sf2・mido がこのVMに無く（`which fluidsynth` なし）、既存パイプラインは使えなかった**ため、`tools/gen_sleep_lullaby.py`（numpy で オルゴール風の和音＋旋律を合成→ffmpegでogg、約10秒・ループなし・3/4拍子の原曲）で新規作成し `godot/assets/bgm/bgm_sleep.ogg` に追加。指示書の代替案（フェードアウト＋チャイム）ではなく合成した子守歌曲を採用。SFC風レンダリングと音色は異なるので、実機で聴いて差し替え要否を判断してほしい。
- AudioManager に "sleep" トラック（非ループ）と `wake_to()`（子守歌をフェードして朝のエリア曲へ戻す）を追加。暗転は6.5秒保持（曲が鳴る間）。

### §5 セーブ便
- 位置保存：core GameState に area / cell / facing / saved_at を追加。autosave の `SaveManager.stamp()` が手動・オート・書き出し文字列の直前に field_map の area_id・cell・向きを記録（遷移要求中は位置を更新しない）。
- 互換：save_version は 1 のまま、新項目は任意（無ければ area="" ）。旧セーブは従来どおり location 経由（school/forest/cave の出現位置）で再開。記録日時は「なし」表示。
- 再開：`main.resume_slot()`。位置があれば直接そのエリア・マス・向きで復帰、無効なセルは setup() が spawn に落とす。
- スロット要約：「スロットN　名前　Lv／現在地／プレイ h:mm　記録 日時」、空は「データがありません」。つづきから画面と、フィールドコマンドのセーブ画面の両方。
- オートセーブ：`main.AUTOSAVE_SECONDS=300`（テストでは短縮）。フィールド操作可能（戦闘・イベント・会話・コマンド・遷移・歩行中は不可）の時に save_auto へ保存し、右上に「記録した」を一瞬表示。タイトルでは動かない。

## 変えたファイル
godot/scripts/{core/electives,core/game_state,autoload/save_manager,autoload/audio_manager,modes/field_map,ui/field_command,main}.gd、godot/assets/bgm/bgm_sleep.ogg(+.import)、godot/assets/sprites/sfc/*_walk_sfc.png（13枚）、tools/{install_chara_sprites,gen_sleep_lullaby}.py、godot/tests/{drive_slice332.gd/.tscn（新規）,drive_chapter1,drive_slice323b,drive_slice323d}.gd、docs。

## テスト結果（1テスト1コマンド・フォアグラウンド・xvfb-run、test_* は --headless --script）
- 新規 drive_slice332：全PASS（27項目：シールド前提／隊列間隔／位置保存と再開／旧セーブ／要約／書き出し／無効セル／オートセーブ／ベッド）
- PASS：drive_chapter1（※）, drive_slice323b/323c/323d, drive_field, drive_gate, drive_classroom, drive_battle, drive_audit, drive_bgm, drive_focus, drive_idle, drive_sleepbug, drive_slice310/316/318/320/321/325/326/327/329, drive_systems, test_core, test_walk, test_story, route-test, shot_slice312/313/314/315/316/317/318_all/321/322/323a/324/331, shot_art/field/forest/interior/38（出力なし・異常終了なし）
- 既知の失敗のみ：drive_slice37 の2件、shot_slice311 の1件（dining_overhear）、shot_slice39（hall の Dictionary エラーで完走せず）
- shot_title は tscn が存在せずロード失敗（変更前HEADでも同じ）。sim_* は tscn なしで未実行。
- ※ drive_chapter1 は変更前HEADでも290秒の上限に当たる（exit 124、途中までは全PASS：変更後70 PASS・FAIL 0、HEADも同数）。1回5分以内の制約により完走は未確認。
- 「FAIL: 1」と数えたもの（drive_sleepbug・drive_idle・drive_slice310・320・shot_slice324・shot_slice331）は出力行 `FAILURES: 0` を数えただけで失敗ではない。

## 申し送り
- 実機で確認してほしい点：①隊列の間隔の見た目（特に曲がり角・ドア直前・階段）②腕振りの自然さ ③子守歌の音色と長さ（暗転6.5秒）④オートセーブ「記録した」の位置・タイミング、5分ごとに処理落ちしないか。
- 就寝曲は合成なので、SFC風レンダリング環境（fluidsynth+sf2）が整ったら差し替え可。
- 旧セーブで「どこでセーブしても出現位置が寮／玄関に戻る」挙動は旧セーブのみ。新しく保存し直せば正確な位置になる。
- 隊列間隔は履歴の補間なので、gather 直後の最初の1歩だけ followers が目標位置から少し滑る（従来も1マス滑っていた）。

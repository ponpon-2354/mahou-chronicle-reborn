# スライス BGM実装報告（slice-bgm-20261129）

指示書：`docs/slice-bgm-spec.md`

## 1. 実装内容

### 素材
- `~/workspace/mahou-bgm/out_sfc/` の OGG 5曲を `godot/assets/bgm/` へコピーし、Godot でインポート（`bgm_title` / `bgm_academy` / `bgm_dungeon` / `bgm_battle` / `bgm_boss`）。
- 各 `.ogg.import` の `loop` を `true` に設定（インポート時点でループ再生の扱い）。加えてコード側でも `stream.loop = true` を設定。
- 音量は指示どおり追加調整なし。プレイヤーの `volume_db = -20` は従来値をそのまま残した。

### 切り替え（`godot/scripts/autoload/audio_manager.gd`）
- `TRACKS` に5曲を登録。`play_track(name)` は同じ曲なら何もしない（再スタートしない）、違う曲なら切り替えて再生。
- `current_track` を保持。ヘッドレス（プレイヤーなし）でも選ばれた曲を確認できる。
- `static area_track(area)`：`forest` / `cave` は dungeon、それ以外（学院敷地内すべて・arena 含む）は academy。
- `static battle_track(enemy_traits)`：敵のいずれかが `boss` / `teacher` / `trial` の trait を持てば boss、それ以外は battle。判定は既存の敵データ（`godot/data/enemies/ch01.json`）の traits をそのまま使用。
  - 該当：森の主（boss）、試験用ゴーレム（boss）、教師エレナ・ミラ先生（teacher, trial）。模擬戦も教師戦なので boss 扱い。
- `play_bgm()` を削除し、`stop_bgm()` は `current_track` も空にする形に。`sfx()` は変更なし。

### 呼び出し（`godot/scripts/main.gd`）
- タイトル：`show_title()` で `"title"`（従来の `_ready` の `play_bgm()` は削除）。
- エリア：`_setup_field_map()` と `_fade_to()` で `area_track(area)` へ。
  - `_setup_field_map` は新規開始・学院/森/洞窟への入口・戦闘後の復帰・章末の再開で使われる。
  - `_fade_to` は通常のエリア遷移で使われる。
- 戦闘開始：`_start_battle()` で敵の traits から `battle_track()` を選んで切り替え。
- 戦闘終了：勝利・敗北（模擬戦含む）・逃走はいずれも `_restore_battle_field()` → `_setup_field_map()` を通るため、現在のエリアの曲へ戻る。ゲームオーバーは `show_title()` 経由でタイトル曲。
- `BUILD_ID` を `slice-bgm-20261129` に更新。

### その他
- `godot/assets/placeholder_bgm.wav` と `.import` を削除（`git rm`）。参照は audio_manager.gd のみだったため。
- `docs/placeholder-assets.md` の該当行を更新。
- セーブ形式・ゲーム進行・戦闘ロジックには変更なし。

## 2. テスト追加

- `godot/tests/test_core.gd` に BGM の判定テストを追加（7項目）：
  - エリア→曲（forest/cave→dungeon、hall/arena→academy）
  - 戦闘曲（boss/teacher/trial→boss、通常→battle、空→battle）
  - 実データ ch01.json の敵（森の主・試験ゴーレム・2教師→boss、森狼→battle）
  - 同じ曲は再スタートしない／別曲へ切り替わる／stop で空になる
  - 5曲が OGG ストリームとして読め、`loop` が true
- `godot/tests/drive_bgm.gd` / `drive_bgm.tscn` を新規追加：本物のメインシーンで実際に切り替えを確認（後述）。

## 3. 確認結果

### 既存スイート（`~/workspace/run-suite.sh`）

| テスト | 変更前（HEAD） | 変更後 |
| :--- | ---: | ---: |
| データ検証 | OK | OK |
| test_core | 8 | 14（BGM判定6項目追加） |
| test_walk | 35 | 35 |
| drive_chapter1 | 24 | 24 |
| drive_gate | 6 | 6 |
| drive_classroom | 11 | 7（※下記） |
| drive_field | 9 | 9 |
| drive_battle | 5 | 5 |
| drive_audit | 24 | 24 |
| drive_focus | 4 | 4 |
| drive_systems | 57 | 57 |
| route | 10 | 10 |

FAIL 行は、スイート全体を通して変更前後とも 0 件。

**drive_classroom について（既知の揺らぎ）**：変更後のスイートでは PASS 7 だったが、単独再実行では 7/4（FAIL 4）が2回続いた。変更前の HEAD を別 worktree で同条件に実行したところ、1回目 7/4（FAIL 4）、2回目 11/0 と、どちらの結果も出た。したがって揺らぎは変更前から存在し、BGM 変更とは無関係と判断。指示書どおり対象外とする。`ERR_CANT_OPEN` のログ行も変更前から出ている。

### 新規 drive_bgm（Xvfb、本物のメインシーン）

```
PASS: title screen plays the title track
PASS: school grounds play the academy track
PASS: forest plays the dungeon track
PASS: ordinary battle plays the battle track
PASS: after a battle the area track comes back
PASS: forest lord battle plays the boss track
PASS: boss fight ends back on the dungeon track
PASS: a real player exists and is playing
```

### 5曲の読み込み・ループ
- 5曲とも Godot のインポートで `AudioStreamOggVorbis` として読み込まれ、`loop` が true（test_core で確認）。

## 4. 未確認・申し送り

- **実際の音が出ているかは耳では未確認**。確認したのは「プレイヤーが存在し再生中」「選ばれた曲が意図どおり」まで。
- **Web / iPhone Safari での再生は未確認**。Web 書き出しと実機確認は別途。
- `godot/tools_gen/generate_assets.py` は今も `placeholder_bgm.wav` を生成する処理を持つ。スクリプトを再実行すると wav が戻るため、必要ならその処理を削除すること（今回は範囲外として未変更）。
- `drive_bgm` は `~/workspace/run-suite.sh` の対象外のため、スイートには含めていない。含める場合はドライバ一覧に `drive_bgm` を追加する（スクリプトは ~/workspace 側にあり、リポジトリ外）。
- 音量 `volume_db = -20` は従来値のまま。指示どおり追加調整はしていない。聴感で大きすぎる/小さすぎる場合は audio_manager.gd の1行を変更すること。

# スライス3.11 報告：第1章ストーリー・演出 再構成

- 指示書：`docs/slice311-spec.md`
- 設計の正本：`~/workspace/mahou-story-design/`（design.md / lines.md / ambient.md / events-draft）
- BUILD_ID：`slice311-story-20261129`（`godot/scripts/main.gd:10`、確認済み）
- 本報告の時点で commit / push / export はしていない（司令塔が行う）。

---

## 1. 実装した場面

イベントJSONは `godot/data/events/` にある。say 行数は設計の目標値とほぼ一致する。

| 場面 | ファイル | say行数 | 備考 |
|---|---|---:|---|
| 入学式 | opening.json | 34 | 列の入場、式辞、森の異変。`fade` と `bgm` を使用 |
| 校内見学ツアー | tour.json | 31 | 寮の出現位置 `[5,6]`。終了で `m1_meet_dorm` へ（R5） |
| ベン邂逅A（寮の廊下・必須） | m1_meet_dorm.json | 10 | `tour` 終了から自動で開始 |
| ベン邂逅B（食堂・任意） | m1_meet_dining.json | 8 | 場所トリガー（R1） |
| クロエの姿（図書室・任意） | m2_library.json | 4 | 場所トリガー（R1） |
| 就寝・朝 | sleep.json | 2 | 「まだ起きている」は台詞なしで終わる（下記 §4） |
| ベン邂逅C（朝の前庭・必須） | m1_meet_yard.json | 10 | 場所トリガー（R1） |
| 共通授業 | lesson.json | 36 | ベン加入 |
| 実習説明・班分け | practical_brief.json | 31 | クロエ同行開始 |
| 洞窟入口 | cave_enter.json | 5 | 場所トリガー（R1） |
| 洞窟：水場 | cave_calm.json | 11 | 場所トリガー（R1） |
| 洞窟：胞子の間 | cave_panic.json | 11 | 場所トリガー（R1）。逃げられない戦闘1回（`enemy.mushroomling`） |
| 洞窟最奥 | cave_done.json | 8 | |
| 帰還・クロエ加入確定 | cave_return.json | 22 | 「仲間に加わった！」を帰還後に表示（依頼者決定1） |
| 試験告知 | exam_brief.json | 16 | |
| 試験 | exam.json | 11 | 途中に戦闘1回 |
| 試験の報告 | report.json | 20 | |

生徒NPC・NPC同士の会話は次のとおり。

- `godot/data/npc/students.json`：名前つき常連6人＋その他（8人）の段階別配置（s1〜s5）。旧 `npc.student` 1行方式は廃止。
- `godot/data/ambient/ch01.json`：掛け合い（scene）21本、聞き耳（voice）19本。
- `godot/scripts/core/story.gd`：段階判定（`stage`）、配置計算（`plan`）、聞き耳選択（`voice_for`）。
- `godot/scripts/ui/ambient_talk.gd`：NPC同士の会話の表示。
- アルベルト・エレナの自由行動台詞も5段階化。

---

## 2. 必須要件 R1〜R8 の対応

| 番号 | 対応 | 場所 |
|---|---|---|
| R1 場所トリガー | `godot/data/triggers/ch01.json` の6件。移動完了後（`moved` シグナル）と、エリア移動完了後に `_check_triggers()` で判定。発生中は移動停止（`_field_blocked`）。遷移マスには置かない | `main.gd` `_check_triggers` |
| R2 `--route-test` の wait 即時化 | `runner.instant = route_test` | `main.gd:113` |
| R3 生徒NPCの段階配置・会話 | `story.gd` と `ambient_talk.gd`。`field_map.gd` の `npc_provider`（`ambient.plan`）から配置を受ける | `main.gd` `_setup_field_map`（`npc_provider = ambient.plan`） |
| R4 テキスト・フラグ登録 | `text/ja.json` と `data/flags.json` に登録。`validate.py` は 0 error / 0 warning | |
| R5 イベントのつなぎ | `_on_event_finished`：opening→tour、tour→m1_meet_dorm | `main.gd:141付近` |
| R6 開始位置 | 入学式 `_setup_field_map("hall", Vector2i(15,9))`、ツアーの寮出現 `[5,6]` | `main.gd:357`、`tour.json` |
| R7 wait 中の画面 | イベント中は操作ボタンを隠したまま。`_restore_controls` は `runner.active` / `sleeping` / 会話窓が開いている間は表示しない | `main.gd` `_restore_controls` |
| R8 テスト更新 | ルートテストの訪問先に寮を追加（`route_visited` の期待値）。`drive_chapter1` で場所イベントの台詞送り・途中戦闘・新NPC位置の経路を確認 | `godot/tests/` |

## 3. 任意要件の採用

- **O1 `fade` op**：採用。入学式の締め（暗転）と、ツアー終了の明転に使用。`main.gd` `_on_fade_requested`。
- **O2 `bgm` op**：採用。入学式の無音・曲切り替えに使用。イベント終了時は既存のエリア曲復帰経路（`_on_field_transition` の `play_track(area_track)`）で戻る。
- **O3〜O12**：未実装（指示書どおり見送り）。

## 4. 不具合修正（指示書の追加作業）

- **症状**：ベッドの選択肢「まだ起きている」（分岐が空）を選ぶと会話なしでイベントが終わり、タッチ操作ボタン（field_controls）が非表示のまま戻らない。
- **確認**：HEAD の `_on_event_finished` には操作ボタンを戻す処理がなかった。作業ツリーでは末尾に `_restore_controls()` が入っていた。
- **今回の変更**：`_restore_controls` に「会話窓（`dialogue_box`）が開いている間は表示しない」条件を追加（`godot/scripts/main.gd`）。
- **回帰テスト**：`godot/tests/drive_sleepbug.gd` に「選択後に操作ボタンが見えている」チェック（全 field_controls の visible）を追加。PASS。

## 5. 検証結果

最終実行は、本報告のための変更（§4）を入れた作業ツリーで行った。

| 項目 | 結果 |
|---|---|
| `python3 tools/validate.py` | 0 error / 0 warning、PASS |
| `script:test_core` | PASS=14、FAIL=0 |
| `script:test_walk` | PASS=35、FAIL=0 |
| `script:test_story`（新規、NPC段階・掛け合い・トリガー） | PASS=7、FAIL=0 |
| `drive_chapter1` | PASS=34、FAIL=0 |
| `drive_gate` | PASS=6、FAIL=0 |
| `drive_classroom` | PASS=11、FAIL=0（既知の揺れ。今回は一発で通過） |
| `drive_field` | PASS=9、FAIL=0 |
| `drive_battle` | PASS=5、FAIL=0 |
| `drive_audit` | PASS=24、FAIL=0 |
| `drive_focus` | PASS=4、FAIL=0 |
| `drive_systems` | PASS=57、FAIL=0 |
| `drive_bgm` | PASS=8、FAIL=0 |
| `drive_slice310` | PASS=12、FAILURES: 0 |
| `drive_idle` | PASS=5、FAILURES: 0 |
| `drive_sleepbug`（回帰テスト追加後） | PASS=5、FAILURES: 0 |
| `--route-test` | PASS=10、FAIL=0 |

注記：`drive_sleepbug` の実行ログに `ERROR: Condition "status < 0" is true. Returning: ERR_CANT_OPEN` が出る。テストは全PASS。原因は調べていない（既存の出力か、今回の変更によるものかは未確認）。

**テストの実行環境について**：最終実行は、他の実行と衝突しないよう表示番号 `:97` と別の HOME（`/tmp/godot-home-ctl`）で行った。`~/workspace/run-suite.sh` 一括実行の途中経過は別プロセス（後述 §7）と競合したため、結果は各テストを個別に実行して集計した。

**スクリーンショット**（`godot/tests/shot_slice311.gd`、保存先 `~/workspace/mahou-suite-ctl/shots/`）：

| 画像 | 目視結果 |
|---|---|
| opening_lineup.png | 大ホールの赤絨毯の両側に生徒が列を作って立っている。窓に式辞の台詞。 |
| opening_speech.png | 壇上に学院長、列の生徒が増えている。アルベルトの台詞窓。 |
| lesson.png | 教室。ミラ先生が教壇、生徒が着席。台詞窓に「前の席で、針のように細い火」。 |
| cave_spring.png | 洞窟の水場。青い水面と通路。クロエ（緑髪）が水際にいる。台詞「クロエが小石を落とした」。 |
| dining_overhear.png | 食堂。NPC同士の聞き耳の吹き出し（トマのパン）が表示されている。通常の会話窓も出ている。 |

注記：5枚とも撮影時点で台詞が途中まで表示された状態（タイプライター表示の途中）。文字の全体は見えていない。テキスト照合（PASS行）は全文で行っている。

## 6. 残った課題

1. **O3〜O12 は未実装**（指示書どおり）。特に O6（役者の移動・退場）と O8（会話窓による下側の人物の隠れ）は、入学式とツアーの見栄えに影響する。
2. **Godotでの実機確認は未実施**。会話窓の1ページに収まるか、`wait` の長さの体感は設計どおり見積もりの段階。
3. **台詞の読み上げ・効果音**：O4（sfx）未実装のため、鐘・拍手などの音は入っていない。
4. **「まだ起きている」の分岐**：空の分岐のまま（設計どおり）。台詞を足すかは設計側の判断。
5. **ERR_CANT_OPEN**（§5注記）の原因は未確認。

## 7. 作業環境で気づいたこと（司令塔へ）

- 別の `claude -p` プロセス（pid 7635、作業ディレクトリ `claude-codex-test` 側）が、同じリポジトリ・同じ指示で `~/workspace/run-suite.sh` を繰り返し起動していた。同じ表示番号 `:98` と同じ HOME を共有するため、テストが互いに干渉する。このプロセスは止めていない（別セッションのため）。同時に動かすと結果が信用できなくなるので、どちらかに統一してほしい。
- 指示書の `~/workspace/run-suite.sh` 全体実行は、今回の環境では完走まで時間がかかりすぎた（途中で別プロセスと競合）。個別実行で代替し、上の表の結果を得た。
- `tools/validate.py`、テストの実行結果、スクリーンショットは再現可能。コマンドは `~/workspace/mahou-suite-ctl/one.sh <テスト名>`（表示 `:97`）。

## 8. 変更ファイル（作業ツリー、未commit）

- 変更：`godot/scripts/main.gd`（`_restore_controls` の会話窓条件）、`godot/tests/drive_sleepbug.gd`（操作ボタン可視チェック）
- 本報告で新規：`docs/slice311-report.md`
- それ以前の作業ツリーの変更（イベント全書き換え、triggers、npc、ambient、story.gd、ambient_talk.gd、テスト等）は前セッションの成果。本セッションでは内容の点検と検証のみ。

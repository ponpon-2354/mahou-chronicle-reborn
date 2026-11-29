# スライス3.8 報告書：新キャラ絵の本組み込み

- `BUILD_ID` は `slice38-charart-20261129`（`godot/scripts/main.gd`）。
- 公開・Web export・push はしていない。

## 1. 差し替え対応表

入力は `~/workspace/mahou-art-trial/out/game_sheets/`（対応表は同フォルダの `mapping.md`）。差し替えは全ファイルでバイト一致を確認済み（`cmp`）。

| 現行ファイル（godot/assets/sprites/sfc/） | 新シート | サイズ（現行→新） |
|---|---|---|
| hero_walk_sfc.png | hero_walk.png | 48×96 → 48×96 |
| companion_m_walk_sfc.png | companion_m_walk.png | 48×96 → 48×96 |
| companion_f_walk_sfc.png | companion_f_walk.png | 48×96 → 48×96 |
| hero_front_sfc.png | hero_front.png | 16×24 → 16×24 |
| companion_m_front_sfc.png | companion_m_front.png | 16×24 → 16×24 |
| companion_f_front_sfc.png | companion_f_front.png | 16×24 → 16×24 |
| npc_headmaster_sfc.png（アルベルト） | npc_headmaster.png | 18×30 → **20×28** |
| npc_elena_sfc.png（エレナ） | npc_elena.png | 16×26 → 16×24 |
| npc_teacher_mira_sfc.png（ミラ） | npc_teacher_mira.png | 16×24 → 16×24 |
| npc_student_m_sfc.png（生徒M） | npc_student_m.png | 16×24 → 16×24 |
| npc_student_f_sfc.png（生徒F） | npc_student_f.png | 16×24 → 16×24 |
| （新規）npc_student_m2_sfc.png | npc_student_m2.png | — |
| （新規）npc_student_f2_sfc.png | npc_student_f2.png | — |
| （新規）npc_shopkeeper_sfc.png | npc_shopkeeper.png | — |

新規ファイルには `.import` も生成してコミットに含めた（既存スプライトと同じく追跡対象）。

**未使用の新絵**：`npc_teacher_m.png`、`npc_teacher_f.png`。素材フォルダには存在するが、ゲーム側へは入れていない（後述）。

## 2. コード変更

- `godot/scripts/modes/field_map.gd`
  - `NPCS` に `student_m2` / `student_f2` / `shopkeeper` を登録。
  - 配置エントリに任意の3つ目の要素（絵のキー）を追加できるようにした。絵だけ差し替え、種類（`kind`）・会話・イベント・当たり判定は変えない。
  - `_actor_sprite` の NPC 縦位置を「足元が常に同じ線（セル基準 +12px）」になる式に変更：`offset.y = 12 - 画像の高さ`。標準の16×24 NPCでは従来と同じ位置。アルベルト（20×28）とエレナ（16×24）もこの式で足元が揃う。
- `godot/scripts/main.gd`：`BUILD_ID` を `slice38-charart-20261129` に変更。
- 追加テスト：`godot/tests/shot_slice38.gd` / `.tscn`（足元の検査とスクリーンショット保存）。

## 3. 割り当て

| 配置 | 変更前 | 変更後 | 理由 |
|---|---|---|---|
| 中庭 Day1 の freshman（26,15）| student_m | student_m2 | 汎用の生徒 |
| 中庭 Day1 の freshman（30,12）| student_f | student_f2 | 汎用の生徒 |
| 廊下 Day1 の freshman（11,6）| student_f | student_f2 | 汎用の生徒 |
| 廊下 Day1 の freshman（19,7）| student_m | student_m2 | 汎用の生徒 |
| 店（shop）の店主位置（9,1）| student_m | shopkeeper | 店主の位置に当たる |

同じ生徒（freshman）でも位置ごとに別の絵になる。中庭・廊下の残りの freshman は従来の生徒絵のまま。

**見送り**：
- `npc_teacher_m` / `npc_teacher_f`：汎用の教師の配置が現行マップに無い（教師はミラのみ）。無理に入れず未使用のまま。
- 教師の汎用枠を新設するかは、今後のマップ設計で判断する。

## 4. 戦闘スプライト

`*_battle_sfc.png`（hero / companion_m / companion_f）は**差し替えていない**（指示どおり。両手杖ポーズが素材に無いため）。

## 5. 注意点・未確認事項

- **右向きは左向きの反転で作られている**（素材側の仕様）。杖の持ち手と陰影は左右が入れ替わる。正面・左向きと比べて違和感が出ないかは、実機またはプレイ動画で確認が必要。
- **名前と髪型の対応は未確定**：`mapping.md` の前提（アリス＝黒髪、ベン＝金髪、クロエ＝茶髪）は、シートの並び順と指示の名前順が同じという仮定。コードには対応が書かれていない。ゲーム上の見た目と、キャラ設定の髪色が合うかを確認すること。
- 背面の行は、承認済みの絵がフードのみのため3人とも同一（素材の仕様）。
- アルベルトは18×30→20×28になったため、足元の線は揃えたが、実機での見た目（大きさの印象）は未確認。

## 6. テスト結果

`~/workspace/run-suite.sh` を2回実行。

- 1回目：`drive_classroom` で4件 FAIL（`classroom: reached door row (22,7)` ほか）。同テストを単独で再実行すると全件 PASS。タイミング依存の揺れと判断。
- 2回目（全体再実行）：**全件 PASS、FAIL 0**。

| テスト | PASS 件数 |
|---|---|
| data validate | PASS（全データ有効） |
| test_core | 8 |
| test_walk | 35 |
| drive_chapter1 | 24 |
| drive_gate | 6 |
| drive_classroom | 11 |
| drive_field | 9 |
| drive_battle | 5 |
| drive_audit | 24 |
| drive_focus | 4 |
| drive_systems | 57 |
| route | 10 |

## 7. 目視確認

`shot_slice38.tscn` でフィールドを撮影（480×270、一時保存先 `/tmp/shots38/`）。

- 足元の検査（`FEET`）：全NPC（hall / courtyard / shop / floor2 / classroom、計 17 件）で `feet_from_cell=12.0`。
- 廊下（hall）：アルベルト・エレナ・生徒（新絵）が表示。主人公3人が新しい絵で並んでいる。
- 中庭（courtyard）：新しい生徒絵（M2・F2）が従来絵と並んで表示。足元の線はそろっている。
- 店（shop）：店主（新絵）が表示。
- 2階（floor2）：アルベルトの足元の位置を確認。
- 歩行：歩行途中（hall-walk）の撮影は取得。ただし歩行コマの細部（杖・陰影の左右）は、480×270 の拡大図では判定しきれない。細部は実機での確認が必要。

**総合**：検証範囲では問題は見つからなかった。ただし、歩きの細部と「名前と髪型の対応」は人の目での確認が残っている（上記5）。

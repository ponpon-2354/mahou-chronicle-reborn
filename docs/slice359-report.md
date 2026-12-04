# スライス3.59 全体報告：絆イベント「荷物受け取り業務での墜落と森からの帰還」

BUILD_ID：`slice359-airship-event-20261203`（push・export・公開はしていない）

## 内容
| 区切り | 内容 | 詳細 |
|---|---|---|
| 3.59a | 旧・校庭の会話を置き換え。会議室の呼び出し → 寮で就寝 → 港で6号と出発 → 機関トラブル → 森に不時着 | slice359a-done.md |
| 3.59b1 | 森の踏破（沢・峠道の2エリアを追加、歩けるマス2680、前期の森の約2.8倍）、全滅時は不時着地点で再挑戦 | slice359b1-done.md |
| 3.59b2 | 協力イベント3つ（倒木、氷の橋、魔物の群れ） | slice359b2-progress.md、slice359b-done.md |
| 3.59c | ボス「森の古老トレント」 | slice359c-done.md |
| 3.59d | 峠の見晴らし → 力尽きて倒れる → エレナ・ミラ・教師の救出 → 医務室 → 学年末試験の告知（`ch01.bond_done`） | slice359d-progress.md |

## イベント後の状態（2年生になるまで）
- 飛空艇港の小型艇は3艇 → 2艇。
- 船着場の守衛室の6号は「修理中」の反応。

## ボス
- 絵：`godot/assets/battle_sfc/enemies/enemy_elder_treant.png`（戦闘画面は `slice359c-shots/boss_battle.png`）
- HP300、攻撃26〜30、全体攻撃17〜20（3回に1回）、偶数ラウンドは2回行動、防御5 / 魔防4、速さ5、弱点 炎1.25、EXP60
- sim（`sim_slice359c`、3.59c2 時点。今回は再実行していない）

| 条件 | plan | blunt |
|---|---|---|
| Lv10・全快（基準） | 97.4% | 88.6% |
| Lv11・全快 | 99.6% | 98.8% |
| Lv9・全快 | 63.1% | 47.7% |
| Lv10・HPとMPが7割 | 49.7% | 64.9% |
| 主人公Lv9・仲間Lv8・全快 | 54.7% | 29.3% |

## 画面
- 不時着地点：`slice359d-shots/crash_site.png`
- 峠の見晴らし：`slice359d-shots/pass_alice.png`
- 救出：`slice359d-shots/rescue_elena.png`
- 医務室：`slice359d-shots/wake_search.png`

## 今回（仕上げ）のテスト結果
| テスト | 結果 |
|---|---|
| `python3 tools/validate.py` | PASS（0 error, 0 warning） |
| `drive_slice348` | 失敗 0、SCRIPT ERROR 0 |
| `drive_slice347 -- --route=win` | 失敗 0、SCRIPT ERROR 0 |
| `drive_slice349` | **失敗 2（既存）** |

- `drive_slice348` に 3.59d の確認を追加した（それまではボス戦の後に `bond_done` を手で立てていた）：峠〜医務室の台詞、試験告知、フラグと目的、港の小型艇（1年生は2艇、2年生は3艇）、守衛室の6号。
- `drive_slice349` の失敗は「three at level 10: a close exam (50-70%)」「hero at level 8: at least 30%」の2件。テスト内の `_sim_command` に `mod_up` / `mod_down` が無く SCRIPT ERROR が大量に出る。3.59a で、変更前の HEAD でも同じと確認済み。今回は直していない。
- 全テスト一括、route-test、drive_audit は今回回していない。

## 申し送り
- **2年生の実装時**：修理された6号を業務に復帰させ、小型艇を3艇に戻す。今のコードは `year<2` の条件なので、`year` が2になると小型艇は3艇に戻り、6号の修理中の反応も消える。6号の復帰後の台詞や業務は別途作る。
- **医務室の締めでミラ先生が画面に見えない**（`wake_search.png`）。配置 (8,7)（`data/stages/bond_infirmary.json`）がベッドの絵と重なって隠れていると思われる（原因は未確認）。直していない。
- **到着時のレベルは未確認**。主人公Lv9・仲間Lv8で着くとボスの勝率は29〜55%。
- 群れ戦（4体）の強さは未測定。
- `drive_audit` と `--route-test` の `student_luke` などの SCRIPT ERROR は 3.59c2 時点で残っている。
- BUILD_ID は指示書どおりの値にした。直前の `slice372-madou-kikai-20261204` より日付が前に見えるが、3.72 の内容も含む。
- 未確認：踏破中のセーブ→ロード、実機（スマホ）での見た目と BGM。
- `trek_obstacles.gd.uid` と `drive_slice372.gd.uid` は今回の範囲外として未コミット。

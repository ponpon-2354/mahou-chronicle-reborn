# スライス3.63a 完了：闘技場のフィールド絵の描き替え

## やったこと
- `tools/gen_arena.py` を全面的に書き直し、`godot/assets/arena/arena_field.png` を再生成した。
  - 中央：一段高い八角形の石畳の舞台（校章、開始線、南の段）
  - 周囲：段々の観客席を、絵の中の観客でぎっしり埋めた（通路の階段、四隅は外壁のアーチ）
  - 北：学院長席／審判席（天蓋、紋章、学院長の空席の大椅子、描き込みの審判4人）
  - 東西：大きな入場門（両開きの大扉、双塔、紋章、赤じゅうたん）
- `field_map.gd`：観客席に立っていた生徒キャラ11人を削除。ミラ先生（14,5）はそのまま。
  大会中と学年末試験中で共通。
- 歩ける範囲（中心 14.5,8・半径 5.6 マス）と開始位置（14,11）は変更なし。歩けるマスはすべて舞台の上面に収まる。
- `drive_slice347` / `drive_slice349` の「NPC が11体以上」の判定を「生徒（npc.mob）がいない」に変更した（ミラ先生の確認は残してある）。

## スクショ
| 場面 | 前 | 後 |
|---|---|---|
| フィールド | `docs/slice363-shots/before/field.png` | `docs/slice363-shots/after/field.png` |
| 北寄り | `docs/slice363-shots/before/field_north.png` | `docs/slice363-shots/after/field_north.png` |
| 戦闘（背景は未変更） | `docs/slice363-shots/before/battle.png` | `docs/slice363-shots/after/battle.png` |

撮影：`xvfb-run -a godot --path godot res://tests/shot_slice357.tscn -- --shots=<絶対パス>`

## 確認結果
- `drive_slice347 --route=win`：PASS 35 件、0 failure（ログの ERR_CANT_OPEN は音声デバイスがないため）
- `python3 tools/validate.py`：0 error、0 warning

## 申し送り（後続の作業）
- 戦闘背景 `bg_arena` の描き替え。色と意匠は `gen_arena.py` の STONE / BLUE / GOLD / RED と観客の描き方に合わせる。
- **`drive_slice349` と `drive_slice347` の round3-loss / final-loss は未実行。** 判定を書き換えたので、後続で必ず流すこと。
- `docs/slice363-report.md` と BUILD_ID の更新は未実施。
- 北端のマス（行3）に立つと、キャラの頭が審判席の前面に重なる（舞台の手前に立っている見え方）。
- 対戦相手はフィールド上には登場しない（今回も変更なし）。門から入ってくる演出を入れるなら別作業。

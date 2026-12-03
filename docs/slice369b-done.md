# スライス3.69b 完了マーカー（狼のフィールド登場演出）

- 実装：forest_return.json の戦闘開始前に actor_enter で黒牙の大狼をフィールドに出し、[24,23]→[24,27] へ近づく動きを付けてから戦闘開始。絵は戦闘と同じ enemy_black_fang.png を field_map.gd の "black_fang" 種別で半分サイズ表示（足元アンカー、ゴーレムの流儀）。
- 経緯：作業セッションが無言死を繰り返し自動再起動が上限（2回）に達したため、ポンポコ本体が引き取って確認・完了処理を行った。実装自体はセッション側の成果が commit 9e1986b に含まれており、公開済みの slice358-tournament5-20261204 にも入っている。
- 検証：drive_slice341 0 failure（狼の出現と近づく動きを event_actors の位置で確認する検査を含む）。validate PASS。

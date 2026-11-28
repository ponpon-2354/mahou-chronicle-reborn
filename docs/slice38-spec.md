# スライス3.8 指示書：新キャラ絵の本組み込み

## 目的
承認済みの新キャラ絵（mahou-art-trial）をゲーム本体のスプライトと差し替え、公開ビルドの見た目を新画風に統一する。

## 入力素材
`~/workspace/mahou-art-trial/out/game_sheets/` に、ゲーム形式へ組み替え済みのシートが用意される（`mapping.md` に現行シートの行列の並びと対応表があるので必ず先に読むこと）。
- hero_walk.png / companion_m_walk.png / companion_f_walk.png（各48×96、16×24セル×3列×4行）
- hero_front.png / companion_m_front.png / companion_f_front.png（各16×24）
- NPC単体：npc_headmaster.png（アルベルト、大柄の原寸）、npc_elena.png、npc_teacher_mira.png、npc_teacher_m.png、npc_teacher_f.png、npc_student_m.png、npc_student_m2.png、npc_student_f.png、npc_student_f2.png、npc_shopkeeper.png

## 作業
1. `godot/assets/sprites/sfc/` の現行ファイルを新シートで差し替える（ファイル名・形式は現行に合わせ、コード変更を最小にする）。差し替え前の現行ファイルは git で追えるのでコピーは不要。
2. NPC：現行の5種（headmaster / elena / teacher_mira / student_m / student_f）は対応する新絵に差し替え。アルベルトは現行（18×30）より大きい可能性があるため、足元アンカー（地面に立つ位置）がずれないよう offset を確認・調整する。
3. 新規NPCバリエーション（student_m2 / student_f2 / teacher_m / teacher_f / shopkeeper）は、ゲーム内の既存の配置で「汎用の生徒・教師・店主」に当たるものがあれば割り当てる。割り当て先が無いものは無理に使わず、報告書に残す。
4. 戦闘用スプライト（*_battle_sfc.png）は今回の素材に両手杖ポーズが無いため**差し替えない**（現行のまま）。

## 不変条件
- 当たり判定・移動・イベント・セーブ形式は変更しない（見た目だけの差し替え）。
- 歩行アニメーションのフレーム順・向きの行は現行シートの並びと一致させること（mapping.md の確認結果に従う）。

## 検証
- 全テスト（~/workspace/run-suite.sh）が従来どおり通ること。
- スクリーンショットで目視：フィールドで主人公3人が新しい絵で歩く、NPC（アルベルト・エレナ・ミラ・生徒）が新しい絵で表示される、足元が浮いたり沈んだりしていない。

## 成果物
- 差し替えたアセットと必要なコード変更
- `docs/slice38-report.md`（差し替え対応表、割り当てた／見送ったバリエーション、テスト結果、目視確認の結果）

## 禁止事項
- Web export、公開、git commit / push はしない。
- BUILD_ID は `slice38-charart-20261129` にする。

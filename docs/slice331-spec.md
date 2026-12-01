# スライス3.31 指示書：DQ7風キャラ絵のゲーム組み込み

千葉が承認した新キャラ絵（PS1版ドラクエ7風、24×36px）を、ゲーム内の現行絵（16×24px）と差し替える。**絵そのものは完成・承認済みで、新しく描く作業はない。** この便は「組み込み」だけを行う。

## 素材（正本）

最初に両方の報告書を読んで、シートの構成（行＝向き、列＝歩行コマ、コマ順）を確認すること。

- `~/workspace/mahou-art-trial/out/dq7trial/report.md` と歩行シート4枚
  - `hero_walk.png`（主人公）、`companion_m_walk.png`（ベン）、`companion_f_walk.png`（クロエ）、`npc_elena_walk.png`（エレナ）
  - いずれも 72×144（セル24×36）
- `~/workspace/mahou-art-trial/out/dq7cast/report.md` と歩行シート9枚
  - `npc_headmaster_walk.png`（90×168、セル30×42）、`npc_teacher_mira_walk.png`、`npc_teacher_m_walk.png`、`npc_teacher_f_walk.png`、`npc_student_m_walk.png`、`npc_student_m2_walk.png`、`npc_student_f_walk.png`、`npc_student_f2_walk.png`、`npc_shopkeeper_walk.png`
  - headmaster 以外は 72×144

## 差し替え対象（godot/assets/sprites/sfc/）

- 歩行シート：主人公3人分（`*_walk_sfc.png`）と NPC 全種（`npc_*_walk_sfc.png`）。ファイル名・読み込み側の対応は現行の命名に合わせる。
- 正面絵（`*_front_sfc.png` 等、使われているもの）：同フォルダの `*_front.png`（24×36、headmaster は30×42）に差し替える。
- 戦闘の背面絵（`hero_battle_back.png`、`companion_m_battle_back.png`、`companion_f_battle_back.png`）：新シートの背面行から作る。配置は承認済みレイアウト（味方の足元 y=216、コマンド窓の少し上）を維持する。3人の背面は承認済みシートの絵をそのまま使う（新たに描き直さない）。
- `*_battle_sfc.png` など他のキャラ絵ファイルも、使用箇所を確認して新画風に合わせて差し替える（旧画風のキャラ絵が画面に残らないこと）。

## 組み込みのルール

- **当たり判定・論理セル・移動・マップデータは一切変えない。** 変えるのは絵の切り出し（セルサイズ）と表示オフセットだけ。
- スプライトは**足元基準**で表示し、y_sort は足元で効かせる。現行はセル16×24・offset (0,-12)。新セルは24×36（headmaster 30×42）なので、切り出し Rect と offset をそれに合わせて再計算する。
- 横は左右4pxずつ隣のマスにはみ出す（headmaster は7px）。縦は上のマスへ重なる。扉・細い通路・教室の席・入学式の整列で、見た目が破綻していないかをスクリーンショットで確認する。破綻する場合は表示オフセットの範囲で調整し、マップや配置データは変えない。
- 足踏み（静止中の歩行アニメ）と歩行アニメは新シートでも動くこと。コマ順は各 report.md の記載に従う。
- **左向きを右向きの反転で作らない。** シートは左右別に描き分け済み（杖が右手に残る）。そのまま使う。
- 杖のルール（全員右手の片手持ち）、フード背面は髪をフード内に収める、は承認済みシートで満たされている。そのまま使うこと。

## 確認

- 既存テスト一式（既知の失敗は drive_slice37 の2件、shot_slice311 の1件、shot_slice39 の1件のみ）。
- 次の場面のスクリーンショットを撮って目視確認し、報告書に添える：タイトル後のフィールド（前庭）、入学式の整列、教室（授業）、寮の廊下（細い通路）、戦闘画面（背面・ステータス窓・敵との重なり）。
- validate.py が 0 error。

## 完了条件

- 報告書 `docs/slice331-report.md`（差し替えたファイルの一覧、場面ごとの確認結果、残った問題）。
- BUILD_ID を `slice331-dq7cast-20261202` に更新。
- 開発リポジトリへ commit する（push・export・公開はしない）。

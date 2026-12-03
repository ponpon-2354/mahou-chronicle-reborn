# スライス3.66 進捗メモ
- Godot: /home/hatch/workspace/tools/bin/godot
- [x] 変更前の基準値（sim_golem、旧方式と比較済み）
- [x] BattleCore 段階制（test_slice366 16項目 PASS、validate 0 error）
- [x] 呪文データ・スキーマ（mods＝段階数、対象10種を点検済み）・説明文（段階表記）
- [x] 表示（アイコン＝段階数。無効表示は drive_slice362、アイコンは drive_slice355 で失敗0。validate 0 error）
- [x] テスト更新（drive_slice355/362。test_core・test_slice356 の追随は 3.66e へ）
- [x] 変更後シミュレーション・報告書・BUILD_ID・validate（ポンポコ引き継ぎ）

## 分割1本目からの引き継ぎ
- 段階は `actor.stages = {stat: -3..+3}`。`mod_up` / `mod_down` は廃止。読むのは `BattleCore.stage_of` / `stat_of`。
- 未対応で旧キーを読んでいる箇所：
  - scripts/main.gd `_status_icons_of`（**今はアイコンが出ない**。段階数の表示に直すこと）
  - tests: sim_golem（`_adds` は mods を実数値として比較）, sim_slice347, drive_chapter1, drive_slice349, drive_slice355
  - tests: test_core, test_slice354, test_slice356, drive_slice327, drive_slice346, drive_slice362 は旧数値・旧方式の前提（今回は未実行）
- 変更前の基準値（sim）は未取得。取る場合は fc2b9df で実行する。
- 要確認（報告書に書く）：
  - シールドは従来どおり防御と魔法防御の両方に +2（指示書の表記は「防御」のみ）
  - 指示書の対象一覧に無いパワーアップ（self）・エール（ally）は攻撃 +2 にした

## 分割2本目（データ・説明文）
- 対象10種の段階数は指示書どおりでデータ修正なし。validate 0 error。
- シールドの説明文は実際の効果に合わせ「防御と魔法防御を2段階上げる」。
- パワーアップ・エールの説明文は対象一覧外のため未変更（段階表記ではない）。
- tests/test_slice356.gd:46 は旧説明文との完全一致を見ているので FAIL する見込み（テスト更新で直す。今回は未実行）。

## 分割3本目（表示）
- `_status_icons_of` は `Battle.stage_of` を読み、数字は段階数（段階0はアイコンなし）。「無効」の処理は変更不要だった。
- drive_slice355 / drive_slice362 は段階制に更新済み（上の「未対応」一覧のうち main.gd とこの2本は対応済み）。

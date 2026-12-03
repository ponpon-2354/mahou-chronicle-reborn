# スライス3.58 進捗メモ

## 済んだこと
- 調査：敵データ godot/data/enemies/tournament.json、イベント godot/data/events/tournament_round*.json、台詞 data/text/ja.json、
  能力複製 scripts/main.gd `_member_enemy`、テスト tests/drive_slice347.gd・sim_slice347.gd
- 前提値：主人公Lv9（HP52 MP64 攻20 防6 魔防8 魔力18 +中級装備）。仲間はLv6以上（帰還時の底上げは主人公のみ）

## 残り
1. sim を Lv9＋中級装備に更新し、調整前を計測
2. 敵の数値調整（調整後を計測）
3. 試合前の宣言と対戦相手の言葉
4. drive_slice347 3ルート、validate、BUILD_ID、報告書

## 3.58d1（2026-12-03）
- 敵の戦い方（ai）と道具使用を実装済み。詳細と3.58d2への引き継ぎは docs/slice358d1-done.md

## 完了（2026-12-04）
- d2 数値調整完了：最終勝率は R1 67.6% / R2 56.6% / R3 41.2% / R4 41.6% / R5 30.0% / R6 24.0%、sim 0 failure。
- validate PASS、drive_slice347 3ルート 0 failure。報告書 docs/slice358-report.md。

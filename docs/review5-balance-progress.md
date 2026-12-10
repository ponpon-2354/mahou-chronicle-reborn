# review5 balance progress
- [done] #15 ダウン: battle_core.gd _deal_damage で敵の固定威力呪文に魔力段階倍率を掛ける。test_core にテスト追加、93 PASS。
- [todo] #14 ゴーレム再測定（Lv6〜9、plan/blunt）、案内1行
- [todo] validate.py、報告書
- [done] ゴーレム再測定（現行条件: 仲間は sync_companions、素早さ成長、弱点アクア、物理敵に有効な弱体化/守りのみ。28選択×10=280戦/行、薬草5、装備なし）
  Lv6 plan93.9 blunt5.7 / Lv7 plan99.3 blunt33.2 / Lv8 plan100.0 blunt58.2 / Lv9 plan99.6 blunt93.6（swing全て0）
  審査員試算との差: 旧sim_golemの固定仲間呪文（クロエにミラージュ/アクア無し）、planが無効なダウンを唱え、アーマーブレイク(target=all)の要否判定が味方基準で連打、素早さ成長なし。
- [todo] 案内1行、validate/関係テスト、報告書
- [done] 案内1行 5b78dc6、validate 0/0、test_core 93 PASS、報告書作成

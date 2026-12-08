# 第1章ブラインド審査 進捗
- [x] 1 デバッグ審査（validate / テスト群）
- [x] 2 ストーリー審査
- [x] 3 システム審査
- [x] 4 総合
- [x] 報告書 docs/blind-review-ch01.md

## メモ（発見事項）
- 仕様書 docs/original-spec.md 読了
### デバッグ結果（実行済み）
- validate 0 error。PASS: test_core91/treant19/356/366/spell_se, drive_gate/classroom/field/battle/focus/bgm/idle/sleepbug/route-test
- FAIL: test_walk(コンパイルエラー AudioManager, 124), test_story3, test_slice354(3+SCRIPT ERROR), test_slice358d1(3), drive_audit2(out_port到達不能, cls_01 (12,7)孤立), drive_systems1(mock win exp), drive_slice310(4)
- drive_chapter1: プロローグ追加(route_testでない)で冒頭 SCRIPT ERROR→停止。コピーで直すと次は呪文分類UI非追随で停止。さらに「Ben6/Chloe7 spells」陳腐化。学期末試験construct(HP240)でゲームオーバー(Lv7, テスト戦略MP枯渇)
- probe: godot/tests/probe_review_ch1.* （削除済み）
### システム審査（確認済み・主要）
- 難易度(easy/normal/hard)はどこも参照しない（grep）。「色を切替」も参照なし
- 防御: core=MP0だが main.gd _battle_action は MP<2 で無反応。仕様9-5(MP消費/魔防依存)とも不一致
- フィールド道具: 薬草1個で全員回復(戦闘不能者も蘇生)、魔法の水で全員MP回復(field_command.gd:262-282)。戦闘中は単体
- 毒は発生しない→解毒草は無意味。蘇生手段なし。野生敵は通常攻撃のみ
- 学年末試験敗北=ゲームオーバーでない(仕様15-2違反)。rejoin/raise_hero で無償レベル上げ(仕様7-3違反)
- 仲間不在(自由期間+後期ほぼ全部)→固定3人違反。模擬戦エレナはHP100で試験水準でない
- 金: 依頼153+大会500+初期10 のみ。杖400/衣350
- 対象選択に「もどる」なし。ダンジョン階層移動のオートセーブなし。バフは戦闘終了まで持続、成功率なし
- sim(素朴戦略): 森主Lv8=0% Lv10=64%, 学年末Mira Lv10=8% Lv12=96%, ルーク単独Lv8=0%

## 完了
- 報告書 docs/blind-review-ch01.md 作成済み。コミットはしていない。

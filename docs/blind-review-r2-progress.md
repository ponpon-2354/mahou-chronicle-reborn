# blind review r2 progress
- [開始] 2026-12-09 審査開始。docs/ は読まない。
## 実施状況
## 指摘ドラフト
- [済] validate.py 0件 / 単体テスト10本 / 場面テスト約18本（ログ /tmp/r2_*.log）
- [済] ストーリー: 全イベント通読（opening〜year1_end）
- [途中] システム: battle_core / economy / gear / electives / quest / shop 読了
## 指摘ドラフト
D1 drive_chapter1: 学期末試験で操作ボットが勝てず、以降検証不能+SCRIPT ERROR(gd:609)。test_walk/test_slice366(4FAIL)/drive_systems(1)/drive_slice310(3)/drive_audit(out_port,cls_01 cut off)も失敗
S1 opening.omen01-04,chatter04が未使用。学院長の中断・「北東の窓」「さっきの声」「あの声」が意味不明 (重大)
S2 bond_river 台詞順が逆 / S3 主人公一人称 僕↔オレ、クロエのタメ口、ミラ常体 / S4 仲間イベントが習得済み呪文を「おぼえた」(要プローブ)
S5 目的画面に仲間イベント条件がなく、仲間呪文x/6,x/7が実態10と不一致
Y1 寝ても毒が治らない(heal_party) / Y2 敵goldが支払われない・前期の金の使い道なし / Y3「呪文は八つまで」と実際10
Y4 セーブ文字列の読み込みがスロット1を無確認上書き
- [済] probe: (致命) タイトル→セーブ書き出し/読み込み→「読み込み」の2タップでスロット1が空データに上書き / 睡眠後も毒が残り、つよさに毒表示なし / 仲間は1授業でアイス習得済(イベントで再習得) / ボスは強化弱体前提で妥当、大会は攻撃+回復だけで勝てる
- [完了] 報告書 docs/blind-review-ch01-r2.md を作成（最終16/100）。プローブ削除済み。
## 追加確認（学年末試験と闘技場）
- [静的調査済] arena は transitions={}（field_map.gd:96）。goto_area arena は sleep.json/tournament_select.json（大会）と exam_year1.json の敗北分岐（試験開始後）だけ。転移装置の行き先にも無い。_talk_mira は area=="arena" でのみ exam_year1（main.gd:542）。drive_slice349 は _field("arena") で直接移動。→到達不能の見込み
- [次] プローブで実機確認 → drive_slice349 実行 → 報告書追記 → extra-done.md
- [済] probe: 告知後 arena への経路 0/139エリア、就寝しても移動せず、arena の出口0。プローブ削除済み

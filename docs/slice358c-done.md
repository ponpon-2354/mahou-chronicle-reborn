# スライス3.58c 完了マーカー：大会の対戦相手の差し替え（ロイ・ルーク）

セッションが再起動上限に達したため、残りをポンポコ本体が引き取って完了させた。

## 実施内容
- 5回戦：セラ → ロイ（commit 8d69502、セッション側）。試合前の一言も接続済み。
- 決勝：ガレス → 新規の同級生ルーク。
  - ルークの絵（npc_student_luke_sfc.png / npc_student_luke_walk_sfc.png、tools/gen_luke.py）はセッション側の成果をそのまま採用。
  - students.json に npc.luke を追加（art: student_luke、s1〜s5の配置つき）。
  - ルークの台詞を ja.json に追加（npc.luke.s1〜s5 各2行、npc2.luke.A〜D 各2行。ポンポコの叩き台）。
  - tournament.json に enemy.tm_luke を追加（数値はガレス版のコピーの仮置き。ファイラ（spell.fire_2）だけは生徒に使わせないためファイアに差し替えた。traits に boss が残っている点も含め、数値と中身の本調整は 3.58d）。
  - tournament_round6.json：対戦相手を tm_luke に差し替え、試合前のルークの一言（tournament.r6_foe）を接続。
  - 優勝者まわりの文面をルークに修正（tournament.r5_win、final_scene、final_winner）。
  - main.gd の TOURNAMENT_ART に tm_luke を追加。
  - drive_slice347：期待する相手リストと「試合前の言葉」の確認範囲（6回戦まで）を追随。

## 確認
- validate：0 error。
- drive_slice347（xvfb-run）：失敗0（全ルート）。

## 3.58d への申し送り
- sim_slice347 の相手リストはまだ tm_gareth のまま。Lv9＋中級装備への更新と一緒に直すこと。
- tm_luke の traits の boss、数値、呪文、戦い方は 3.58d で本調整する。

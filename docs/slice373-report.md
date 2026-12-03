# スライス3.73：大会の勝敗後の仲間との会話（2026-12-04、千葉の指示）

- 各回戦の敗北時と優勝時に、ベンとクロエが駆けつける会話イベントを追加（together＋gatherでリング中央に3人集合）。
  - 1〜2回戦敗退（after_early）／3回戦敗退＝ベン戦（after_ben）／4回戦敗退＝クロエ戦（after_chloe）／5回戦敗退（after_roy）／決勝敗退（after_final）／優勝（after_champion）。各4行（royのみ3行）。
  - 台詞はポンポコの叩き台（tournament.after_* を ja.json に登録）。敗北時は決勝観戦の流れの前に挿入、優勝時は賞品の後に挿入。
- validate の EVENT_START に tournament_round1〜6（arena）を追加。
- 検証：validate PASS、drive_slice347 の win／round3-loss／final-loss の3ルート 0 failure。
- BUILD_ID slice373-tm-talks2-20261204（主人公の名前は {m0} 置換で設定名に連動。2026-12-04 千葉の指摘）。

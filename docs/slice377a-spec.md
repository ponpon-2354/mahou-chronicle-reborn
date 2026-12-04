# スライス3.77a 指示書：墜落ムービーを作る

## 目的（千葉の指示 2026-12-04）
「墜落のイベントの際のムービーをもうちょいちゃんとつくって。たとえば煙が出て墜落するところを描いて」

## 現状
- 墜落イベントは `godot/data/events/bond_flight.json`：出発→fx "airship_small_flight"（通常飛行）→6号の異常台詞 bond.six_trouble→暗転→地の文 bond.crash→着陸先 trek_heart へ移動、という流れ。煙も落下も映像が無く、暗転＋文章だけ。
- 飛行場面の実装は `godot/scripts/modes/flight_scene.gd`。小型艇の絵は `godot/scripts/core/airship_art.gd`。
- 帰省飛行（term_end 等）も同じ fx "airship_small_flight" を使う。そちらは通常飛行のまま壊さないこと。

## やること
1. flight_scene に墜落シーケンス（新しい fx 種別 "airship_small_crash"）を作る：
   - 通常飛行の状態から始める
   - 機関部から煙が出始める（最初は小さく、だんだん濃く・大きく）
   - 機体が傾き、振動し始める
   - 高度が落ちていく（地面が近づいてくる／機体が画面下へ沈んでいく）
   - 着地の衝撃：土煙が上がり、画面が少し揺れる
   - その後に暗転して墜落現場（trek_heart）へつなぐ
2. bond_flight.json の流れを組み替える：通常飛行 fx → 6号の異常台詞 → 墜落 fx →（必要なら地の文 bond.crash は短く残してよい）→ trek_heart へ。
3. 尺は長すぎないこと（目安5〜8秒）。スキップ可否は既存の fx の流儀に合わせる。

## 検証
- validate PASS。
- drive_slice348 が 0 failure（イベントの流れ・フラグ・着陸先が変わらないこと）。
- ムービー中のスクショ数枚（煙の出始め／傾き／落下／土煙）を docs/slice377a-shots/ に置き、報告書で前後を説明する。
- BUILD_ID は slice377a-crash-20261204 に上げる。

## 成果物
- 実装＋報告書 docs/slice377a-report.md＋マーカー docs/slice377a-done.md＋スクショ。

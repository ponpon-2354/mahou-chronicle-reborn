# スライス3.77a 報告：墜落ムービー

BUILD_ID：`slice377a-crash-20261204`（公開はしていない）

## 流れの前後
- 前：通常飛行 → 6号の異常台詞 → 暗転 → 地の文 bond.crash → trek_heart
- 後：通常飛行 → 6号の異常台詞 → **墜落fx `airship_small_crash`** → 暗転 → 地の文 bond.crash（残した） → trek_heart

## 墜落fx（約6.8秒＋暗転0.8秒）
表示中の飛行場面をそのまま引き継いで変化させる。秒数は fx 開始から。

| 秒 | 内容 | スクショ（docs/slice377a-shots/） |
|---|---|---|
| 前 | 通常飛行 | crash_1_flight.png、six_trouble.png |
| 0.5〜 | 機関から薄い煙。だんだん濃く大きくなる | crash_2_smoke_start.png、crash_3_smoke_thick.png |
| 2.0〜 | 機首が下がり、振動。機関に火、プロペラが鈍る | crash_4_tilt.png |
| 3.2〜 | 落下。手前に木々の梢がせり上がる | crash_5_fall.png |
| 5.4〜 | 衝撃音、画面の揺れ、土煙と木の葉。地面の流れが止まる | crash_6_impact.png、crash_7_dust.png |
| 6.8 | イベント側の暗転へ | crash_site.png（着陸先） |

スキップは既存の fx と同じく無し。効果音は既存の "airship" と "hit" を流用。

## 変更ファイル
- `godot/scripts/modes/flight_scene.gd`：墜落シーケンス
- `godot/scripts/modes/field_map.gd`：fx 種別の追加
- `godot/data/events/bond_flight.json`：fx を1行追加
- `godot/scripts/main.gd`：BUILD_ID
- `godot/tests/drive_slice348.gd`：墜落ムービーが異常台詞の後に最後まで流れることの確認と、途中のスクショ

## 検証
- `python3 tools/validate.py`：0 error / 0 warning
- drive_slice348（xvfb、--headless なし）：0 failure
- drive_slice344（同じ飛行場面を使う大型艇の出発）：0 failure
- テスト環境に音声デバイスが無いため、音は耳で確認していない（ALSA のエラーが出てダミー出力になる）。
- 実機（iPhone／Web書き出し）では未確認。

## 指示書との食い違い
指示書は「帰省飛行も airship_small_flight を使う」としているが、`godot/data` と `godot/scripts` を検索した範囲では、この fx を使うイベントは bond_flight.json だけ。departure.json は大型艇の `airship_flight`。どちらの通常飛行の fx も呼び方と尺（4秒）は変えていない。

# スライス3.48 報告書：大会後の3人の絆と学年末試験への接続

BUILD_ID: `slice348-bond-20261202`

## 実装

- 大会終了後は前庭 `out_front` に戻り、目的を「校庭で3人の絆を深めよう」に変更。校庭 `out_yard` に入るとイベントが自動で始まる。
- 3人だけの会話は15行。入学式、洞窟実習、ゴーレム試験、森での狼の事件を振り返り、互いへの信頼と学年末試験への決意を話す。
- 大会結果は優勝、ベン戦で敗退、その他の敗退に分岐。ベン戦の判定にはラウンド2・3の完了フラグを使う。
- 会話後に `ch01.bond_done` を設定してオートセーブし、講堂へ移動。ミラ先生が三日後の学年末試験説明会を告知する。試験開始や既存の前期実習フラグ `ch01.exam_announced` の変更は行わない。目的は「学年末試験に臨もう」になる。

## 検証

| コマンド | 結果 |
|---|---|
| `python3 tools/validate.py` | 0 error・0 warning |
| `xvfb-run -a /tmp/godot-4.7/Godot_v4.7-stable_linux.x86_64 --path godot res://tests/drive_slice348.tscn` | exit 0・0 failure（優勝／ベン戦敗退／早期敗退） |
| `xvfb-run -a /tmp/godot-4.7/Godot_v4.7-stable_linux.x86_64 --path godot res://tests/drive_slice347.tscn -- --route=win` | exit 0・0 failure |
| `xvfb-run -a /tmp/godot-4.7/Godot_v4.7-stable_linux.x86_64 --path godot res://tests/drive_slice347.tscn -- --route=round3-loss` | exit 0・0 failure |
| `xvfb-run -a /tmp/godot-4.7/Godot_v4.7-stable_linux.x86_64 --path godot res://tests/drive_slice347.tscn -- --route=final-loss` | exit 0・0 failure |

画面テストでは音声デバイスがないためGodotがダミー音声へ切り替えた。テスト本体はすべて正常終了した。

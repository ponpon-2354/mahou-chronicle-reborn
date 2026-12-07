# slice425 墜落場面を映像に差し替え（2026-12-07）

千葉の指示「故障のやつは映像に差し替えて」。絆イベント出発場面（bond_flight）の墜落演出を、別チャットで制作したワンカット映像（airship_crash_v3_onetake_10s、10秒・約2.9MB、本編の小型艇デザイン準拠）に差し替えた。
- イベントに movie 命令を新設（event_runner の movie_requested → main が IntroMovie.play_sidecar で全画面再生、BGMを止めて映像の音を流す）。Web以外・再生できない環境では従来の墜落アニメーション（airship_small_crash）に自動で戻るので場面は止まらない。
- 流れは従来どおり：六号の出発の台詞→離陸→六号の異常の台詞→【映像：飛行→煙と異音→傾き→森へ落下】→暗転→地の文→不時着地点。
- 映像は godot/web_assets/airship_crash.mp4 として同梱し、書き出し時に index.html と同じ場所へコピー（export_web.sh に追加）。
検証: validate PASS / test_core 85 PASS / drive_slice348 63 PASS・0 FAIL（テスト環境では従来演出へのフォールバックで完走）。
実機確認は千葉のiPhoneで（映像の出方・音はクラウドブラウザと実機で違うため未確認）。

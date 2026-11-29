# スライス BGM実装指示書（slice-bgm-20261129）

## 目的
制作済みのBGM 5曲（SFC風音源版）をゲームへ組み込み、場面ごとに切り替わるようにする。現行の placeholder_bgm.wav（仮1曲）の置き換え。

## 素材
`~/workspace/mahou-bgm/out_sfc/` の OGG 5曲を `godot/assets/bgm/` へコピーして使う：
- bgm_title.ogg（タイトル画面）
- bgm_academy.ogg（学院内）
- bgm_dungeon.ogg（ダンジョン）
- bgm_battle.ogg（通常戦闘）
- bgm_boss.ogg（ボス戦）

全曲ループ前提で制作・検証済み（RMS統一済み）。音量の追加調整は不要。

## 割り当て
- タイトル画面：bgm_title
- 学院エリア（hall, classroom, dining, dorm, shop, floor2, tower, basement, courtyard, arena など学院敷地内すべて）：bgm_academy
- ダンジョンエリア（森 forest、訓練洞窟 cave）：bgm_dungeon
- 通常戦闘：bgm_battle
- ボス戦闘：bgm_boss。対象はボス扱いの敵との戦闘（森の主、試験ゴーレム、教師戦＝試験・模擬戦を含む教師との戦闘）。判定は既存の敵データの traits（boss / teacher / trial 等、現行データの実態に合わせる）で行うこと。

## 切り替え仕様
- エリア遷移時に、そのエリアのBGMへ切り替える。同じ曲が続く場合は再スタートしない。
- 戦闘開始時に戦闘曲へ切り替え、戦闘終了後は現在のエリアのBGMへ戻す。
- 既存の AudioManager（godot/scripts/autoload/audio_manager.gd）と main.gd の play_bgm() の仕組みを拡張して実装する。セーブ形式・ゲーム進行・戦闘ロジックには手を入れない。
- BUILD_ID は `slice-bgm-20261129` に更新する。

## 完了条件
- 既存テストスイート（~/workspace/run-suite.sh）が従来どおり通ること（drive_classroom のタイミング揺らぎは既知の対象外）。
- 5曲とも Godot にインポートされ、ループ再生されること。
- 実装内容と確認結果を docs/slice-bgm-report.md にまとめ、git commit すること（push はしない）。

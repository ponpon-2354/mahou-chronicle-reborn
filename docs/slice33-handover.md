# スライス3.3 引き継ぎブリーフ（Codex上限停止 → Copilot が完遂する）

## 状況
- 実装担当だった Codex が使用量上限で 2026-11-28 20:44 頃に作業途中で停止した。リポジトリは「部分的に実装済み・検証未実施」の状態で、WIP として commit 済み（d487e02）。プロジェクトのパースは通る状態に復旧済み。
- あなたの仕事：`docs/slice33-spec.md` を正本として、現状をセクション（A〜F）ごとに監査し、未完部分を完成させ、F の検証をすべて実行して `docs/slice33-report.md` に報告すること。git commit はしない。

## 既に作業が入っていると思われるファイル（要監査）
godot/scripts/core/battle_core.gd（act API の編集中だった）、godot/scripts/main.gd（戦闘ターン方式への置換が途中。物語配線は旧フローのまま残っている箇所あり）、godot/scripts/modes/field_map.gd、godot/scripts/autoload/game_state.gd、godot/scripts/core/event_runner.gd、godot/data 配下（enemies / spells / events / text）、新スプライトの .import 群。

## 監査の観点（仕様との差分が出やすい所）
- A-1：battle_stage の参照保持（find_child の null 問題が本当に解消しているか、実際に戦闘ドライブで確認）
- A-2：カメラ参照保持と即時 free（遷移を繰り返しても追従が死なないか）
- A-6：「▶ 」プレフィックスが全ボタンから消えているか（grep で確認）
- B：遷移座標が壁の線上に移っているか（MAPS の transitions と歩行テストの期待値が一致しているか）
- C：ミラ先生・加入フロー・{m1}/{m2} 置換・テキストが仕様どおりか（main.gd の対話配線に旧「エレナが授業/試験」分岐が残っていないか）
- D：行動順方式（1人ずつ即時実行）、コマンド5種、防御の結界（MP消費・mdef依存）、教師の2回行動ルール
- E：新スプライト参照への切替と旧ファイル削除（未参照を grep で確認してから）

## 検証（F、すべて必須）
1. `python3 tools/validate.py` → PASS
2. コアテスト（godot/tests/test_core.gd）→ PASS
3. ルートテスト（main の --route-test）→ PASS
4. 歩行テスト（godot/tests/test_walk.gd）→ 新遷移座標で PASS
5. 戦闘ドライブテスト（godot/tests/drive_battle.tscn が無ければ仕様Fどおり新規作成）：Main シーンを起動し UI 経由で戦闘を完走させ、出力に SCRIPT ERROR が無いこと
6. Web export → /tmp/mahou-publish33/、BUILD_ID = slice33-story-20261128 を確認

## 環境メモ
- Godot：`~/workspace/tools/bin/godot`（4.7.2）。実行・import 時は `HOME=/tmp/godot-home` を付けないこと（export templates は実ホーム側）。※スクリプト実行系のテストは従来どおりで可。迷ったら既存テストの実行方法（docs/slice32-report.md 等の過去報告）を参照。
- 作業はこのリポジトリ内と /tmp のみ。公開フォルダへは書かない。
- 詰まった箇所は、無理に進めず「未完として理由とともに」報告に明記する（完成と偽らない）。

# 基盤づくり実施報告

実施日: 2026-11-28

## 実施内容

### Part A: データ基盤

- enemy / spell / quest / item / flags の JSON Schema を `data/_schema/` に追加。
- 最小サンプルとして森狼、ファイア、森狼討伐クエスト、薬草、およびクエストで使用する2フラグを追加。
- `tools/validate.py` をPython標準ライブラリのみで実装。JSONの構造・必須項目・型・下限値・ID重複・クエスト参照・フラグ登録を検査する。
- `tools/count.py` を追加。`draft: true` のレコードを除外してカテゴリ件数を表示する。

### Part B: コアロジック骨組み

- `godot/scripts/core/battle_core.gd`: RefCountedの戦闘ロジック。シード付き乱数生成器、素早さ順の手番、攻撃・回復、耐性、撃破、通常勝利・敵HP割合勝利を実装。
- `godot/scripts/core/game_state.gd`: 保存対象の進行状態を辞書へ変換・復元し、形式を検証する。
- `godot/scripts/core/save_manager.gd`: 手動3枠とオート枠、JSON保存・読込、圧縮Base64文字列の書出し・読込み、バージョン検査を実装。形式検証と状態復元に成功した後でのみimport先へ保存する。
- `godot/tests/test_core.gd`: 指定のヘッドレス実行に対応するSceneTree検証を追加。

## 検証結果

実行環境: Godot 4.7.2 stable、Python 3

- `python3 tools/validate.py`: PASS — 0 errors、0 warnings。
- `python3 tools/count.py`: PASS — enemies 1、spells 1、quests 1、items 1。
- `cd godot && godot --headless --script tests/test_core.gd`: PASS — BattleCoreの再現性、HP閾値勝利、GameStateの保存・復元、圧縮文字列import、破損import時の既存セーブ保全の5項目。

コミットは作成していない。

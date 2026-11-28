# 基盤づくり指示（Codex向け）— データ基盤とコアロジックの骨組み

根拠：docs/commander-design-v1.md §1、docs/phase0-claude-judgment.md「今すぐ着手してよい範囲」と「最初に固める設計3点」。
Phase 0 の仮実装（godot/scripts/main.gd 等）は作り直し前提なので拡張しない。新規ファイルとして作ること。

## Part A：データ基盤
1. `data/_schema/` に JSON Schema を置く：`enemy.schema.json`、`spell.schema.json`、`quest.schema.json`、`item.schema.json`、`flags.schema.json`。
   - 共通：各レコードは安定した文字列 `id` を持つ（形式は `enemy.forest_wolf` のようなドット区切り）。
   - enemy：id, name, hp, mp, attack, defense, speed, exp, gold, resistances（属性→倍率の辞書）, traits（配列）, draft（真偽値）
   - spell：id, name, mp_cost, power, element, target（single/all/ally 等）, description_key
   - quest：id, name, type（sub/bounty/main）, giver, requirements（フラグ等）, rewards（gold/exp/item id）, target_enemy（討伐系のみ、enemy id参照）, draft
   - item：id, name, kind, price, effect（辞書）, draft
   - flags：フラグ名（`ch01.forest.boss_cleared` 形式）の配列を登録するファイル形式にする。
2. サンプルデータ（読み込み→実行まで通すための最小実例）：
   - `data/enemies/ch01.json`：enemy.forest_wolf を1件
   - `data/spells/basics.json`：spell.fire_1 を1件
   - `data/quests/ch01.json`：quest.ch01.sub01（討伐：target_enemy=enemy.forest_wolf）を1件
   - `data/items/basics.json`：item.herb を1件
   - `data/flags.json`：サンプルで使うフラグ（例：ch01.forest.boss_cleared, quest.ch01.sub01.done）を登録
3. `tools/validate.py`（Python3、標準ライブラリのみ。jsonschema が無ければ簡易検証を自前実装）：
   - data/**/*.json を対応スキーマで検証（必須キー・型・数値範囲の下限チェックでよい）
   - ID の重複チェック、参照整合（quest.target_enemy、rewards の item id が実在するか）
   - フラグ登録チェック（データ内で使われたフラグが flags.json に登録されているか。未登録はエラー、未使用の登録フラグは警告）
   - 結果を人間可読で出力し、エラーがあれば終了コード1
4. `tools/count.py`：カテゴリ別の件数を数える。draft=true は数えない。「到達可能なものだけ数える」の完全実装は後回しでよいが、draft 除外は必須。

## Part B：コアロジック骨組み（GDScript、新規フォルダ godot/scripts/core/）
1. `battle_core.gd`（RefCounted、ノード非依存の純ロジック）：
   - コンバタントは辞書で表現（id, name, hp, max_hp, mp, attack, defense, speed, resistances, is_enemy 等）。
   - `setup(party: Array, enemies: Array, seed_value: int, win_condition: Dictionary)` で初期化。乱数は内部の RandomNumberGenerator にシード固定。
   - `submit_command(actor_id: String, command: Dictionary)` で1手番分のコマンドを受け、全員の行動を素早さ順に解決し、発生した出来事を「イベント列（辞書の配列）」として返す。イベント種別は最低限 damage / heal / defeat / victory / defeat_party / message を用意。
   - 勝利条件は通常の全滅に加え、`{"type":"enemy_hp_ratio", "ratio":0.2}` のような閾値条件（教師戦用）に対応する。
   - 同じシード・同じコマンド列では必ず同じイベント列になること（再現性）。
2. `game_state.gd`（RefCounted）：設計§1.4の保存対象を持つ（save_version, playtime, flags, inventory（id→個数）, party（レベル/EXP/HP/MP/習得魔法ID）, location, year, difficulty）。`to_dict()` / `from_dict(d)` を実装。マスターデータの値は持たない。
3. `save_manager.gd`（RefCounted）：user:// に手動3枠（save_manual_1〜3.json）＋オート1枠（save_auto.json）で保存・読込。書き出しは JSON を圧縮して Base64 化した文字列。読み込み（import）は、形式検証に失敗したら既存セーブに一切触れず false を返す。save_version が違う場合は移行関数テーブル（今は同一バージョンのみ対応でよい）を通す。
4. ヘッドレス検証 `godot/tests/test_core.gd`（SceneTree スクリプトとして `godot --headless --script tests/test_core.gd` で実行できる形）：
   - BattleCore：味方3・敵1で同じシード・同じコマンド列を2回実行し、イベント列が完全一致すること。閾値勝利条件が発動すること。
   - SaveManager/GameState：保存→読み込みで内容が一致すること。壊れた文字列の import が false を返し、既存セーブが壊れないこと。
   - 各チェックを PASS/FAIL で出力し、失敗があれば終了コードを非0にする（OS.exit_code を使う）。

## 完了条件
- `python3 tools/validate.py` が成功（終了コード0）。
- `python3 tools/count.py` が件数を表示（各カテゴリ1件）。
- ヘッドレス検証が全て PASS。
- docs/foundation-report.md に実施内容と検証結果を記録。
- commit はポンポコが行う。

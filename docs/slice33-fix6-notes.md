# スライス3.3 fix6 修正記録（2026-11-29）

## 症状（fix4/fix5のブラウザ実プレイで再現）
- 中庭の北門（森）と北扉（大ホール）が、仲間連れだと開かないことがある。到着直後に門へ向かうと再現しやすい。
- 教室でミラ先生付近に入ると全方向動けなく見えることがある。
- ブラウザでは移動の反応が鈍く、短いキー入力が取りこぼされる。

## 原因（本家Claudeのコードレビュー＋ポンポコの検証で確定）
1. **暗転中の踏み込みで論理位置だけが扉に残る**：`_on_field_transition` のフェードイン中（約0.3秒）、`setup()` が `pending_transition=false` に戻すため移動できてしまう。この間に扉マスへ踏み込むと `cell` だけが扉に移り、遷移要求は `field_transitioning` のため黙って捨てられる。以後、上は画面外として永久に拒否される（下を押せば復帰するタイプの詰み）。
2. **森の門ガードも同じ穴**：条件未達で門を触ると、位置を戻さずに `complete_transition()` していたため門マスに取り残された。
3. **短い押下の取りこぼし**：移動入力は `_process` のポーリングのみで、1フレーム内の押下や歩行中の押下が消えていた。教室 (12,5) は西しか空きがなく、その西への短い入力が消えると「全方向動けない」ように見えた。

## 修正
- `main.gd`：`_on_field_transition` の `setup()` 直後に `field_map.pending_transition=true` を再設定し、暗転中の移動をロック（解除は既存の `complete_transition()`）。
- `main.gd`：森の門ガードで弾くとき、`cell -= facing` と `history.pop_front()` で踏み込みを巻き戻してから `complete_transition()`。
- `field_map.gd`：入力キュー `queued_direction` を追加（`_input` で押下を記録、`_process` で空き方向に消費、`setup()`/`complete_transition()` でクリア）。Dパッドは `press_direction()` 経由でキューにも入れる。

## 検証
- 回帰テスト `godot/tests/drive_gate.gd` を新設（5件：暗転中に上を押し続けても扉が機能する／同一フレームのタップで1マス動く／ガードで弾かれても (23,1) に戻る／許可後は森へ入れる）。全PASS。
- 既存スイート：validate・core 8・route 6・drive_field 9・drive_battle 5・drive_audit 21・drive_classroom 10 すべてPASS。test_walk は実行ごとに失敗箇所が動くタイミング揺らぎを確認（今回の変更が触らない経路でも失敗が移動する。変更前からある 0.18秒固定刻みの脆さ）。
- 書き出し実物の通しプレイ（テストURL、キーボード操作）：入学式→授業→3人成立→教室退出→中庭北門→森でエンカウント→戦闘勝利→森へ帰還まで全行程成功。門は正しい列に並べば上1回で通過し、下→上の復帰操作は不要だった。
- BUILD_ID：slice33-fix6-20261129。本URL（ponpon-2354.github.io/mahou-chronicle）へ反映済み（配信pckのMD5一致を確認）。

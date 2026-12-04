# スライス3.71 報告書：墜落事件の後の台詞の直し

指示書：docs/slice371-spec.md（2026-12-04）

## 変更内容

### 1. npc2 節目C の台詞9件（godot/data/text/ja.json）
当事者の主人公に話しかける形に差し替えた（叩き台の文面を使用、句点の有無も叩き台どおり）。

| キー | 新しい台詞 |
|---|---|
| npc2.rikka.C.1 | 飛空艇の事故、大変だったね……。無事に戻ってきてくれて、ほんとによかった |
| npc2.gareth.C.1 | 顔色は悪くないな。だが無理はするなよ。……無事でなによりだ |
| npc2.neri.C.1 | おかえりなさい……！ 無事で、本当によかったです |
| npc2.roy.C.1 | 無事だったんだな。……別に、ずっと気にしてたわけじゃない |
| npc2.sera.C.1 | 大変だったわね。今は無理せず、静かに過ごしなさい |
| npc2.t16.C.1 | 顔を見せてくれてありがとう。話したくなったときでいいからね |
| npc2.elena.C.1 | もう歩けるのね。でも、まだ無理は禁物よ。何かあったら、すぐ医務室に来なさい |
| npc2.headmaster.C.1 | よくぞ無事に戻った。しばらくは静かに過ごすがよい |
| npc2.mira.C.1 | 無事で本当によかった……。詳しい話は元気になってからでいいからね |

声の特徴（口調・一人称・癖）は各キャラの既存台詞に合わせた。

### 2. amb2.elena_neri.C.1 の判断
「森から戻った三人、無事でよかったです……。」→「あの子たち、無事でよかったです……。」に変更。

理由：この台詞はNPC同士（エレナ→ネリ）の掛け合いで、主人公に直接話しかけていない。第三者視点そのものは自然だが、「森から戻った三人」は救出した本人（エレナ）の言い方としては他人行儀だった。「あの子たち」なら教え子を案じる距離感になり、ネリの台詞（同節目C.2「今は静かに休ませてあげましょう」）ともつながる。

### 3. スライス3.59 で増えた台詞の点検
- 3.59（commit 0f542f7〜3b7b9f8）で ja.json に追加されたのは bond.* の24行のみ。このうち主人公に向けた台詞（bond.wake_found・bond.rescue_elena・bond.wake_search 等）は「あなたたち」の二人称で、当事者を他人事扱いする問題は無し。bond.crash / bond.collapse / bond.six_repair は地の文（ナレーション）で、対話ではないため対象外。
- イベント・ステージ・トリガー（bond_river / bond_swarm / bond_departure / bond_infirmary 等）は text_key 参照のみで、本文を直書きしていない。
- godot/scripts・godot/data に「森から」「三人」を含む本文が他に無いことを grep で確認（ja.json のみ）。
- 直す箇所は無し。
- 注意：この点検は行の読みと grep による。日本語文字を正規表現で網羅的に検索する方法は試していない。

### 4. その他
- npc.lotte.s5.1「森から無事に戻る班を見ると、こっちまで息をつくわ。」は節目C以外（s5）の一般的な台詞で、特定の三人を指さないため今回は未変更。

## 検証

- `python3 -I tools/validate.py` → `Validation: 0 error(s), 0 warning(s).` / `PASS: all data files are valid.`
- `timeout 280 xvfb-run -a ~/workspace/tools/bin/godot --headless --path godot --script "res://tests/drive_slice360.gd"` → PASS 107件、`SLICE360 DONE failures=0`（終了コード0）
- ja.json を Python で読み込み → パース成功（2592キー）。
- npc2 節目C の「三人」残り：0件。

## BUILD_ID
godot/scripts/main.gd:18 を `slice359-airship-event-20261203` → `slice371-aftermath-lines-20261204` に更新。旧IDの参照は godot/・tools/ に残っていない。

## 経緯
前回セッションは編集前に強制終了していたため、今回は git 状態（未コミット変更なし）と docs（slice371 の進捗メモは無し）を確認してゼロから実施した。段階ごとの commit：
1. 6e09c00 台詞10件（npc2 9件 + amb2.elena_neri.C.1）
2. 本報告書と BUILD_ID の commit（下記）

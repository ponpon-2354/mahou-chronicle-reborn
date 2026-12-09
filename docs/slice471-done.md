# slice471 完了報告（第2回審査 10番）

- 10番: 選択授業の台詞を根本から作り直した。対象は ja.json の elesson.* 全320行・19レッスン（fire/aqua/ice/wind/thunder 各15、heal_circle 20、shield 17、multi_shield 16、barrier 17、multi_barrier 16、boost 16、multi_boost 15、haste 19、haze 17、slow 17、down 17、weaken 19、resist_down 19、mana_share 20、アンチドート追加後の全レッスン）。
- 作り直しの方針: 従来は「先生の一方的な説明＋主人公の相づち」の定型文の反復だったものを、全レッスン共通の骨格「先生の課題提示→主人公の問い→やってみる→失敗と先生の指摘→コツ→主人公の気づき→詠唱→結果の地の文→先生の締め」の会話劇に変えた。話者の割り当て（先生／主人公／地の文）はイベント側の既存のものをそのまま使い、テキストだけを差し替えた。
- 先生ごとに声を変えた: element＝イリス先生／barrier＝ダリア先生／alchemy＝フェリクス先生／craft＝ガンツ先生／healing＝ポーラ先生／illusion＝エミール先生／potion＝ハンナ先生／stars＝ノルン先生。導入文（elective.<分野>.intro/theory）は元から個別化されていたので不変。
- 保持した行: 詠唱行（例 elesson.fire.12「ファイア！」）と、名前置換テスト test_names.gd が参照する地の文（elesson.boost.15、shield.16、barrier.16、mana_share.18 は {m0} を含む原文のまま）、heal_circle.18、haste.17・18 は原文のまま残した。
- 検証: validate 0件 / test_names 0失敗。drive_slice323b の失敗は変更前（67603dd）でも同じ66件が出ることを比較実行で確認済みで、この作り直しが原因の失敗は無い（323b 自体の棚卸しは slice472）。

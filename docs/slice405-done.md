# slice405 エレナ一騎打ちムービー組み込み 完了報告

## 実装（ポンポコ本体が実施）
- 森の帰り道イベント（forest_return の rescue 戦闘）で、エレナ参戦後の3台詞（rescue.elena_gareth / elena_in / elena_cast）までは従来どおり。その直後、Web版では全画面ムービー `elena_duel.mp4`（9秒、生成クリップの実音声つき、elena_duel_v7_realaudio_9s が正本）に切り替わる。
- 切り替えは rescue_battle.gd の `_arrival()`、ヘルファイアのゲーム側の解決（_cast_hellfire）は従来どおり先に計算し、映像が見えた場合は演出（SpellFx・ダメージ表示）を省略して「灰になった」→戦闘終了へ進む。映像が始まらなかった場合はBGMを戻して従来の演出にフォールバックする。非Web環境では従来どおり。
- 再生は intro_movie.gd に追加した `play_sidecar(src, failsafe)`：タップ直後の呼び出しで音声つき再生を試み、拒否されたら無音再生、それも駄目なら false を返してフォールバック。フェイルセーフ14秒。
- ムービー中は戦闘BGMを止める（映像側の実音声と重ねない）。失敗時は元のトラックを再開。
- ファイルは godot/web_assets/elena_duel.mp4 に保持し、export_web.sh が index.html の横へコピーする（pck には入れない）。
- BUILD_ID = `slice405-elena-duel-20261207`。

## 検証結果
- validate PASS / test_core 85 PASS・0 FAIL / drive_slice341 0 FAIL（ヘッドレス＝非Webのため従来演出の経路で確認）。
- 書き出しに elena_duel.mp4（9.0秒・約4.2MB）が同梱されることを確認。

## 未確認
- Web実機での映像の出方（全画面・音声・9秒フル再生）はブラウザ確認係では到達できない場面（第1章の試験ゴーレム撃破後の帰り道）のため、千葉のiPhone実機での確認待ち。すでに forest_resolved が立ったセーブでは再演しない。

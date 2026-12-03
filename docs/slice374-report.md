# スライス3.74：闘技場専用BGM（2026-12-04、千葉の指示）

- 新曲 bgm_arena を作曲・実装。千葉の指定：ヨーロッパの祝典音楽に着想を得た劇的なシンフォニック、金管（トランペット／ホルン）とティンパニを前面に、華やかな「決戦の舞台」、競技場へ飛び出す高揚感、バロック技法、オペラのように出場者のドラマを彩る役割。
  - 作曲は既存5曲と同じ制作系（~/workspace/mahou-bgm/src/compose_arena.py、MidiScore→FluidSynth→SFC風処理）。変ロ長調・128 BPM・32小節・60.0秒のシームレスループ、926音符。
  - 構成：A ファンファーレ（フランス序曲風の付点リズム）／B 行進曲風のプロセッション／C ホルン主旋律の叙情部（下降ゼクエンツ）／A' 模倣（フガート）で金管がモチーフを受け渡す再現部→冒頭へループ。
  - 実測：RMS -15.98 dBFS（既存曲と統一）、ピーク -0.64、ループ境界差 0.017（既存曲と同水準）。
- 配線（audio_manager.gd）：TRACKS に "arena" を追加。area_track("arena") = "arena"（闘技場のフィールド曲）。大会の試合（win_condition type=tournament）は battle_track_for で "arena" を選択。学年末試験（enemy_hp_ratio）は従来どおりボス曲のまま。
- テスト：test_core の area_track 期待値を更新し、battle_track_for の新規チェックを追加（85 PASS／0 FAIL）。drive_slice347 winルート 0 failure。validate PASS。
- 注意：新しい .ogg は Godot の import が必要（bgm_arena.ogg.import を同梱）。音の聴感は千葉のiPhone実機確認待ち。
- BUILD_ID slice374-arena-bgm-20261204。

# スライス3.51 報告書：呪文が敵に当たったときの効果音

BUILD_ID: `slice351-spellse-20261203`

## 実装内容

- 攻撃呪文が敵に命中した瞬間に、属性に合った効果音を鳴らすようにした。共通の命中音（`sfx("hit")`）は攻撃呪文には使わない。通常攻撃の命中音は従来どおり。
- 効果音は5種。`tools/gen_spell_se.py`（固定シード・numpy合成、既存の tools/gen_* と同じ方式）で作り、`godot/assets/sfx/se_spell_<属性>.ogg` に配置した。
  - fire（ファイア・ヘルファイア）：燃え上がる火。ゆらぐ低い炎の音に爆ぜる音を重ねる。
  - aqua：水しぶき。短いノイズの飛沫に、上へ跳ねる水滴の音を散らす。
  - ice：氷が砕ける音。硬いノイズの破砕と、高い倍音の澄んだ響き。
  - wind：風が切り裂く音。帯域の違うノイズが低い方から高い方へ順に吹き上がる。
  - thunder：雷。鋭い炸裂に、パチパチ爆ぜる音と低い唸り。
- 呪文→効果音の対応は `SpellFx.SPELL_HIT_SE` の一覧に一元化した（`CASTS` と同じ並び）。`SpellFx.hit_se_of(spell, element)` で引く。呪文IDが無い攻撃（敵の属性攻撃）は、`cast_of` と同じく属性の代表呪文で引く。
- 音は `AudioManager.play_spell_hit(属性)` で鳴らす。着弾（`battle_impact`）のタイミングに合わせるので、既存の衝撃（揺れ）と同時に鳴る。
- ヘルファイア（救助戦の戦闘）の着弾も、火の音に変えた（`rescue_battle.gd`）。
- 回復・補助・弱体は変更なし。

## 変更ファイル

- `tools/gen_spell_se.py`（新規）
- `godot/assets/sfx/se_spell_{fire,aqua,ice,wind,thunder}.ogg` と `.import`（新規）
- `godot/scripts/autoload/audio_manager.gd`：`SPELL_HIT`、`play_spell_hit()`、記録用の `last_spell_hit` / `spell_hit_count`
- `godot/scripts/ui/spell_fx.gd`：`SPELL_HIT_SE`、`hit_se_of()`
- `godot/scripts/main.gd`：`_battle_hit_feel(hit_se)`、BUILD_ID
- `godot/scripts/ui/rescue_battle.gd`：ヘルファイアの着弾音
- `godot/tests/test_spell_se.gd`（新規）

## 検証

- `test_spell_se.gd`（`--script`）：0 failure。攻撃呪文7種の対応、回復・補助が共通音のままであること、属性フォールバック、5ファイルがOGGとして読めて長さがあること、AudioManagerの記録。
- `drive_battle.tscn`（`xvfb-run`）：5 PASS、失敗なし。
- 起動確認（`godot --headless --quit`）でスクリプトのエラーなし。

## 未確認・注意

- 効果音の**聴感**は確認していない（この環境では再生できない）。波形の生成と読み込みまでは確認した。実機で「火・水・氷・風・雷らしく聞こえるか」は人が耳で確認する必要がある。
- フィールドの授業の命中音（`field_map.gd` の `sfx("hit")`）は、今回の「戦闘」の範囲外として変更していない。
- push・export・公開はしていない。

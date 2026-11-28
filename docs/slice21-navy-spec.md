# スライス2.1：学生ネイビーデザイン適用 指示書

## 目的
学生系キャラを「濃い青ローブ＋フード」の制服デザインに差し替える。素材は配置済み。表示層のみ変更し、ゲームロジック・データ・セーブ形式は変更しない。

## 配置済み素材（godot/assets/sprites/ai/）
- hero_alice.png / hero_ben.png / hero_chloe.png：**新しいネイビー版に差し替え済み**（戦闘画面は既存コードのまま新絵になる。コード変更不要）
- alice_walk.png：**新しいネイビー版に差し替え済み。ただしセルサイズが変わった**：全体129×176、3列×4行、**セルは43×44**（旧34×44）。行順は 下/左/右/上、列は 左足/立/右足（従来と同じ）
- ben_walk.png：新規（84×176、セル28×44、同レイアウト）。今回は未使用でよい
- npc_student_hood_m.png / npc_student_hood_f.png：新規。フードをかぶった男子生徒・女子生徒
- npc_student_m2.png / npc_student_f2.png：新規。茶髪男子・ポニーテール女子
- npc_student_m.png / npc_student_f.png：旧素材（今回から使わない）
- npc_elena.png / npc_headmaster.png：変更なし

## 変更内容
### godot/scripts/modes/field_map.gd
1. プレイヤー（アリス）の region_rect のセル幅を 34 → **43** に変更する（高さ44は不変）。初期表示・move_dir の両方。
2. 学院マップのNPC配置を変更する（全員 scale=0.5、セル中心配置は従来方式）：
   - npc_elena → セル (3,2)（従来通り）
   - npc_student_hood_m → セル (11,2)
   - npc_student_hood_f → セル (5,5)
   - npc_student_m2 → セル (11,5)（旧 student_m の位置）
   - npc_student_f2 → セル (4,5)（旧 student_f の位置）
   - 旧 npc_student_m / npc_student_f の配置は削除する
3. 森マップのNPCなし、タイル・移動・衝突などの他仕様は従来通り。

### ビルドID
- main.gd の BUILD_ID を "slice21-navy-20261128" に更新する。
- **フォント修正（fonts/theme.tres、project.godot の theme/custom、main.gd _ready の ThemeDB.fallback_font 設定）は絶対に壊さないこと。**

## 検証（必須・全部通すこと）
1. `python3 tools/validate.py` 成功
2. ヘッドレスでコアテスト（godot/tests/test_core.gd）全PASS
3. ルートテスト（-- --route-test）PASS
4. Web エクスポート（プリセット Web）で ~/workspace/publish-mahou/ に出力し、index.pck のバイト数を報告（書き込み不可なら /tmp に出力してその旨を報告）
5. 報告書を docs/slice21-navy-report.md に書く

## 禁止事項
- ゲームロジック・データJSON・セーブ形式の変更禁止。PWA/Service Worker を有効化しない。git commit はしない。

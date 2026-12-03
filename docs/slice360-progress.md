# スライス3.60 進捗メモ

## 棚卸し（調査済み）
- 段階：scripts/core/story.gd `Story.stage()` は前から順に exam.passed→s5, exam_announced→s4, cave_done→s3, lesson_done→s2, それ以外 s1。
  後期は前期の試験合格（exam.passed）が既に立っているため、後期はずっと s5（試験合格の話）になる。森の異変は s3 の段階。
- 台詞の呼び出し：scripts/main.gd `_talk_student`（npc.* 全員：生徒・教員・校舎のNPC）→ ambient.personal_key(id, stage)。
  `_talk_fixed`（elena, headmaster）は npc.<id>.<stage>.1 の1行固定。
- 台詞データ：npc.<id>.s1〜s5 を各4行。npc/teachers.json 20人、campus.json 57人、students.json 8人は全員 s1〜s5 を持つ。
- 後期の台詞は個別に存在しない → 叩き台のプール（生徒・教員）で足りる。

## 残り
1. Story に後期の節目（A〜D）を返す関数を追加。stage() は地図の配置（places）にも使うので変えない。台詞用の段階だけを分ける
2. 叩き台を data/text/ja.json にプールとして登録（term2pool.student.A.N / term2pool.teacher.A.N）
3. ambient.personal_key / main._talk_student / _talk_fixed を後期は節目プールから引く（前期の段階の台詞は後期に出さない）
4. テスト：節目ごとに代表NPCの台詞キーを確認する headless テスト（画面不要）＋ drive 1本
5. validate、BUILD_ID、報告書 docs/slice360-report.md、commit

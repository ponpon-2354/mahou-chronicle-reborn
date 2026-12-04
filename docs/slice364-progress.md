# スライス3.64 進捗
## 設計（調査済み）
- data/events/tournament_round1〜6.json の先頭に gather（主人公[13,8]・右向き・talk fixed）＋新op arena_entrance（who）。
- field_map.arena_entrance(who)：東門に開いた扉を重ね、相手が出て(16,8)まで歩く。event_runner / main / validate.py に op を追加。
- 既存の不具合：field_map の NPC_WALKS に student_luke が無い → 追加。
## 済み
- [ ] 実装  [ ] テスト（drive_slice347 3ルート）  [ ] スクショ  [ ] 報告書・BUILD_ID

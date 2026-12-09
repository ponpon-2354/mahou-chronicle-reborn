extends RefCounted
# Quest progress lives in CoreGameState.quests: id -> {"state": ..., "count": kills}.
# No entry means not accepted yet. active -> complete -> reported; each quest pays once.

const ACTIVE := "active"
const COMPLETE := "complete"
const REPORTED := "reported"
const STATES := [ACTIVE, COMPLETE, REPORTED]

static func state_of(state: CoreGameState, id: String) -> String:
	return str(state.quests.get(id, {}).get("state", ""))

static func count_of(state: CoreGameState, id: String) -> int:
	return int(state.quests.get(id, {}).get("count", 0))

static func can_accept(state: CoreGameState, quest: Dictionary) -> bool:
	if state.quests.has(str(quest.id)): return false
	return quest.requirements.flags.all(func(f): return bool(state.flags.get(f, false)))

static func accept(state: CoreGameState, quest: Dictionary) -> bool:
	if not can_accept(state, quest): return false
	state.quests[str(quest.id)] = {"state": ACTIVE, "count": 0}
	return true

# Call once per won battle. Returns one progress message per quest that advanced.
static func record_victory(state: CoreGameState, enemies: Array, quests: Array) -> Array[String]:
	var messages: Array[String] = []
	for quest in quests:
		var id := str(quest.id)
		if state_of(state, id) != ACTIVE: continue
		var killed := enemies.filter(func(e): return str(e.get("kind", e.id)) == str(quest.target_enemy) and int(e.hp) <= 0).size()
		if killed == 0: continue
		var need := int(quest.target_count)
		var count := mini(need, count_of(state, id) + killed)
		state.quests[id] = {"state": COMPLETE if count >= need else ACTIVE, "count": count}
		messages.append("依頼「%s」 %d/%d%s" % [quest.name, count, need, " 達成！" if count >= need else ""])
	return messages

# Slice 4.50: a delivery quest completes the moment the party holds enough of the item.
# Slice 467: gather quests (review r2 #19) complete the same way, with monster drops.
# Called when the board is opened and when a quest is shown, so a stocked party sees it as done.
static func refresh(state: CoreGameState, quest: Dictionary) -> void:
	var id := str(quest.id)
	if state_of(state, id) != ACTIVE: return
	var kind := str(quest.get("type", ""))
	var item := ""
	var need := 0
	if kind == "delivery":
		item = str(quest.get("deliver_item", ""))
		need = int(quest.get("deliver_count", 1))
	elif kind == "gather":
		item = str(quest.get("gather_item", ""))
		need = int(quest.get("gather_count", 1))
	else:
		return
	if int(state.inventory.get(item, 0)) >= need:
		state.quests[id]["state"] = COMPLETE

# Slice 4.50: a survey quest completes when the party enters its target area.
# Returns one message per quest that completed, like record_victory.
static func record_area(state: CoreGameState, area_id: String, quests: Array) -> Array[String]:
	var messages: Array[String] = []
	for quest in quests:
		var id := str(quest.id)
		if state_of(state, id) != ACTIVE or str(quest.get("type", "")) != "survey": continue
		if str(quest.get("target_area", "")) != area_id: continue
		state.quests[id]["state"] = COMPLETE
		messages.append("依頼「%s」 達成！" % quest.name)
	return messages

# Pays gold and items. The caller grants rewards.exp (level-ups live in the GameState autoload).
# A delivery hands its items over here; a repeatable quest frees its slot instead of closing,
# so the board offers it again.
static func report(state: CoreGameState, quest: Dictionary) -> bool:
	var id := str(quest.id)
	if state_of(state, id) != COMPLETE: return false
	var kind := str(quest.get("type", ""))
	if kind == "delivery" or kind == "gather":
		var item := str(quest.get("deliver_item" if kind == "delivery" else "gather_item", ""))
		var need := int(quest.get("deliver_count" if kind == "delivery" else "gather_count", 1))
		if int(state.inventory.get(item, 0)) < need:
			# Review r4: a gather quest stays complete on the board even after its
			# findings were sold, and reporting then failed in silence. Send it back
			# to active so it can be gathered again; the board explains the failure.
			if kind == "gather": state.quests[id]["state"] = ACTIVE
			return false
		state.inventory[item] = int(state.inventory.get(item, 0)) - need
	if bool(quest.get("repeatable", false)):
		state.quests.erase(id)
	else:
		state.quests[id]["state"] = REPORTED
	state.gold += int(quest.rewards.gold)
	for item in quest.rewards.items:
		state.inventory[str(item.id)] = int(state.inventory.get(str(item.id), 0)) + int(item.count)
	return true

extends RefCounted
# Slice 3.46: staves, robes and accessories (data/items/equipment.json). A member wears one of each, in
# member["equipment"] = {slot: item id}. The student staff and robe are everyone's own and are not counted; every
# other piece is counted in state.gear = {id: how many the party owns, worn ones included}.

const SLOTS := ["staff", "robe", "accessory"]
# The labels of the equipment screen (kept from slice 3.29, when only the names existed).
const SLOT_NAMES := {"staff": "武器", "robe": "防具", "accessory": "アクセサリ"}
const DEFAULTS := {"staff": "equip.staff_student", "robe": "equip.robe_student", "accessory": ""}
# One of a kind for each of the three: more could never be worn.
const MAX_OWNED := 3

static var _table: Array = []

static func table() -> Array:
	if _table.is_empty(): _table = JSON.parse_string(FileAccess.get_file_as_string("res://data/items/equipment.json"))
	return _table

static func record(id: String) -> Dictionary:
	for row in table():
		if str(row.id) == id: return row
	return {}

static func name_of(id: String) -> String:
	return str(record(id).get("name", "なし"))

# The id a member wears in a slot ("" = nothing). Someone without an entry wears the student things.
static func worn(member: Dictionary, slot: String) -> String:
	return str(member.get("equipment", {}).get(slot, DEFAULTS[slot]))

# Gives a member all three slots, the student things where there was nothing (new game, old saves).
static func fit(member: Dictionary) -> void:
	var out := {}
	for slot in SLOTS:
		var id := worn(member, slot)
		out[slot] = id if id == "" or str(record(id).get("kind", "")) == slot else DEFAULTS[slot]
	member["equipment"] = out

# The sum of an effect over everything a member wears: "magic", "defense", "mdef", "regen", "double_chance".
static func bonus(member: Dictionary, key: String) -> float:
	var total := 0.0
	for slot in SLOTS: total += float(record(worn(member, slot)).get("effect", {}).get(key, 0))
	return total

# What a spell costs this member: two thirds, rounded up, with an accessory that says so.
static func mp_cost(member: Dictionary, base: int) -> int:
	for slot in SLOTS:
		if record(worn(member, slot)).get("effect", {}).get("mp_two_thirds", false): return (base * 2 + 2) / 3
	return base

# ---- owning and wearing (state: CoreGameState) ----

static func owned(state, id: String) -> int:
	return int(state.gear.get(id, 0))

# How many of a piece nobody wears. The student things never run out.
static func spare(state, id: String) -> int:
	if DEFAULTS.values().has(id): return MAX_OWNED
	return owned(state, id) - state.party.filter(func(m): return SLOTS.any(func(s): return worn(m, s) == id)).size()

# What can be put into a slot of a member now: what is worn there, and every piece of that kind with a spare one.
static func choices(state, index: int, slot: String) -> Array:
	var now := worn(state.party[index], slot)
	var out: Array = [""] if slot == "accessory" else []
	for row in table():
		if str(row.kind) == slot and (str(row.id) == now or spare(state, str(row.id)) > 0): out.append(str(row.id))
	return out

static func equip(state, index: int, slot: String, id: String) -> bool:
	if index < 0 or index >= state.party.size() or not choices(state, index, slot).has(id): return false
	fit(state.party[index])
	state.party[index].equipment[slot] = id
	return true

# ---- the shop ----

# Half years since entering: 1 = first year, first term; 2 = first year, second term; 3 = second year, first term.
static func term_of(state) -> int:
	return (state.year - 1) * 2 + (2 if state.flags.get("ch%02d.second_term" % state.year, false) else 1)

static func on_sale(state, row: Dictionary) -> bool:
	var from: Dictionary = row.get("unlock", {})
	if from.is_empty() or int(row.get("price", 0)) <= 0: return false
	return term_of(state) >= (int(from.year) - 1) * 2 + int(from.term)

static func stock(state) -> Array:
	return table().filter(func(row): return on_sale(state, row))

static func buy(state, id: String) -> bool:
	var row := record(id)
	if row.is_empty() or not on_sale(state, row) or owned(state, id) >= MAX_OWNED or int(row.price) > state.gold: return false
	state.gold -= int(row.price)
	state.gear[id] = owned(state, id) + 1
	return true

# What a piece does, in a few words for the shop and the equipment screen.
static func effect_text(id: String) -> String:
	var effect: Dictionary = record(id).get("effect", {})
	var parts: Array[String] = []
	if effect.has("magic"): parts.append("魔力+%d" % int(effect.magic))
	if effect.has("defense"): parts.append("防御・魔法防御+%d" % int(effect.defense))
	if effect.has("double_chance"): parts.append("%d%%で呪文2回" % roundi(float(effect.double_chance) * 100))
	if effect.get("mp_two_thirds", false): parts.append("消費MP2/3")
	if effect.has("regen"): parts.append("戦闘後HP・MP+%d" % int(effect.regen))
	return "・".join(parts)

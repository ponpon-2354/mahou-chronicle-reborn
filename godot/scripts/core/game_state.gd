extends RefCounted
class_name CoreGameState

const Electives = preload("res://scripts/core/electives.gd")
const Gear = preload("res://scripts/core/gear.gd")

# Magic power (slice 3.22): starts at START_MAGIC and gains 1 a level. Saves made before it have no "magic";
# for them it follows from the level.
const START_MAGIC := 10
static func magic_of(member: Dictionary) -> int:
	return int(member.get("magic", START_MAGIC + int(member.get("level", 1)) - 1))

var save_version: int = 1
var playtime: float = 0.0
var flags: Dictionary = {}
var inventory: Dictionary = {}
var gold: int = 0
var party: Array = []
# Slice 3.46: pieces of equipment the party owns {id: how many}; what is worn is in each member's "equipment".
var gear: Dictionary = {}
# Slice 3.46: true while a scripted scene brings the companions along although the hero goes alone. Never saved.
var scene_together := false
var location: String = ""
var year: int = 1
var day: int = 1
var quests: Dictionary = {}
# Slice 3.32: where the hero stood when the save was made (area id, feet cell, facing "down"/"left"/"right"/"up") and
# when ("YYYY-MM-DD HH:MM"). Saves from before have none: area "" resumes at the area's usual spawn, as before.
var area: String = ""
var cell: Array = [0, 0]
var facing: String = "down"
var saved_at: String = ""

# Who is with the hero now: on the field, in battle and in the command window (slice 3.26). The hero goes alone in the
# free period (from the end of free_start until the exam is announced) and again from the report of the exam to the
# end of the tournament (slice 3.46), except in the scenes that bring everyone together. It follows from the flags, so "joined" is not
# touched and a loaded save is right without a new field.
func is_present(index: int) -> bool:
	if index < 0 or index >= party.size() or not bool(party[index].get("joined", index == 0)): return false
	return index == 0 or scene_together or (flags.get("ch01.bond_crashed", false) and not flags.get("ch01.bond_done", false)) or not (Electives.free_period(flags) or Electives.solo_term(flags))

func to_dict() -> Dictionary:
	return {"save_version":save_version, "playtime":playtime, "flags":flags.duplicate(true), "inventory":inventory.duplicate(true), "gold":gold, "party":party.duplicate(true), "gear":gear.duplicate(true), "location":location, "year":year, "day":day, "quests":quests.duplicate(true), "area":area, "cell":cell.duplicate(), "facing":facing, "saved_at":saved_at}

func from_dict(d: Dictionary) -> bool:
	if not validate_dict(d): return false
	save_version = int(d.save_version)
	playtime = float(d.playtime)
	flags = d.flags.duplicate(true)
	inventory = d.inventory.duplicate(true)
	for item_id in inventory:
		inventory[item_id] = int(inventory[item_id])
	gold = int(d.get("gold", 0))
	party = d.party.duplicate(true)
	for member in party:
		for field in ["level", "exp", "hp", "mp"]:
			member[field] = int(member[field])
		Gear.fit(member) # saves from before slice 3.46: the student staff and robe
	gear = d.get("gear", {}).duplicate(true)
	for gear_id in gear: gear[gear_id] = int(gear[gear_id])
	# Slice 3.30: all three learn Heal in the healing lesson and the report no longer teaches it. A save already past
	# that lesson (or in the cave without it, from before there was one) gets it here.
	if ["ch01.lesson2_done", "ch01.cave_entered", "ch01.cave_done"].any(func(f): return flags.get(f, false)):
		for member in party:
			if not member.get("spells", []).has("spell.heal"): member["spells"] = member.get("spells", []) + ["spell.heal"]
	# Slice 3.41: Ben comes back at the assembly knowing Wind. A save already past that assembly gets it here.
	if flags.get("ch01.free_started", false) and flags.get("ch01.exam_announced", false) and party.size() > 1:
		var spells: Array = party[1].get("spells", [])
		if not spells.has("spell.wind_bird"): party[1]["spells"] = spells + ["spell.wind_bird"]
	location = str(d.location)
	year = int(d.year)
	# Slice 4.54 (R18): the headmaster already called them second-years in the closing
	# ceremony. A save that finished the first year before the counter advanced is
	# corrected here, the same way older saves pick up Heal and Wind above.
	if flags.get("ch01.year1_done", false) and year < 2: year = 2
	day = int(d.day)
	# Saves made before the quest board have no "quests": every quest starts unaccepted.
	quests = d.get("quests", {}).duplicate(true)
	for quest_id in quests:
		quests[quest_id]["count"] = int(quests[quest_id]["count"])
	area = str(d.get("area", ""))
	var c: Array = d.get("cell", [0, 0])
	cell = [int(c[0]), int(c[1])] if c.size() == 2 else [0, 0]
	facing = str(d.get("facing", "down"))
	saved_at = str(d.get("saved_at", ""))
	return true

static func validate_dict(d: Dictionary) -> bool:
	if int(d.get("save_version", -1)) != 1: return false
	if not (d.get("playtime") is float or d.get("playtime") is int) or float(d.playtime) < 0: return false
	if not (d.get("flags") is Dictionary and d.get("inventory") is Dictionary and d.get("party") is Array): return false
	if (d.get("party") as Array).is_empty(): return false # a record with nobody in it is not a save (review r2 #1)
	if not (d.get("location") is String and _is_integer_number(d.get("year"))): return false
	if not (_is_integer_number(d.get("day")) and int(d.day) >= 1): return false
	for key in d.inventory:
		if not (key is String and _is_integer_number(d.inventory[key]) and d.inventory[key] >= 0): return false
	for member in d.party:
		if not (member is Dictionary and _is_integer_number(member.get("level", -1)) and _is_integer_number(member.get("exp", -1)) and _is_integer_number(member.get("hp", -1)) and _is_integer_number(member.get("mp", -1)) and member.get("spells", []) is Array): return false
	# Review r4: ranges were never checked, so an imported record could carry a
	# negative level, more HP than the member has, or a year outside the school.
	if d.has("gold") and not (_is_integer_number(d.get("gold")) and int(d.gold) >= 0): return false
	if not (int(d.year) >= 1 and int(d.year) <= 6): return false
	for member in d.party:
		if int(member.level) < 1 or int(member.level) > 200: return false
		if int(member.exp) < 0 or int(member.hp) < 0 or int(member.mp) < 0: return false
		if _is_integer_number(member.get("max_hp")) and int(member.hp) > int(member.max_hp): return false
		if _is_integer_number(member.get("max_mp")) and int(member.mp) > int(member.max_mp): return false
	if not d.get("quests", {}) is Dictionary: return false
	if not d.get("gear", {}) is Dictionary: return false
	for key in d.get("gear", {}):
		if not (key is String and _is_integer_number(d.gear[key]) and d.gear[key] >= 0): return false
	for member in d.party:
		if member is Dictionary and not member.get("equipment", {}) is Dictionary: return false
	if not (d.get("area", "") is String and d.get("saved_at", "") is String and d.get("facing", "down") is String): return false
	var c = d.get("cell", [0, 0])
	if not (c is Array and c.size() == 2 and _is_integer_number(c[0]) and _is_integer_number(c[1])): return false
	for entry in d.get("quests", {}).values():
		if not (entry is Dictionary and entry.get("state") in ["active", "complete", "reported"] and _is_integer_number(entry.get("count")) and entry.count >= 0): return false
	return true

static func _is_integer_number(value: Variant) -> bool:
	return (value is int or value is float) and float(value) == floorf(float(value))

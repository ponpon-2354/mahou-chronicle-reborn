extends RefCounted
class_name BattleCore

const State = preload("res://scripts/core/game_state.gd")
const Gear = preload("res://scripts/core/gear.gd")

# Mages are weak with a staff (slice 3.29): what a party member's plain attack gets past the defense is scaled so that
# it does about 0.7 of Fire on a plain early enemy. Enemy blows and spells are not scaled (tests/sim_slice326.gd).
const PARTY_ATTACK_SCALE := 0.37

# Slice 3.66: every stat has one stage counter (`actor.stages`, -3..+3) that raising and lowering both move.
# The stat is the base value times the factor of its stage (a fixed table, not compounded).
const STAGE_LIMIT := 3
const STAGE_RATES := {-3: 0.4, -2: 0.6, -1: 0.8, 0: 1.0, 1: 1.2, 2: 1.4, 3: 1.6} # magic, attack, speed
# Guard stats (defense, mdef) do not scale the stat itself: their stage scales the DAMAGE taken
# (Chiba, 2026-12-04): +1 x0.8, +2 x0.6, +3 x0.4; lowered stages take more (x1.2 / x1.4 / x1.6).
const GUARD_DAMAGE_RATES := {-3: 1.6, -2: 1.4, -1: 1.2, 0: 1.0, 1: 0.8, 2: 0.6, 3: 0.4} # defense, mdef

# Slice 419 (Chiba, 2026-12-07): the spell menu first asks for a kind （攻撃/回復/強化/弱体化） and,
# inside a kind, spells of one lineage stand together （ファイア→ファイラ→…, ヒール→ハイヒール→マルチ・ヒール).
# The kind follows from the element; the display order is this table. A spell missing from the
# table keeps its learn order, after the listed ones.
const SPELL_ORDER := ["spell.fire_1", "spell.fire_2", "spell.hellfire", "spell.aqua", "spell.ice_needle", "spell.wind_bird", "spell.thunder", "spell.heal", "spell.heal_high", "spell.heal_circle", "spell.mana_share", "spell.antidote", "spell.boost", "spell.multi_boost", "spell.shield", "spell.protect", "spell.barrier", "spell.multi_barrier", "spell.foresight", "spell.power_up", "spell.cheer", "spell.soften", "spell.mirage", "spell.slow", "spell.power_down", "spell.armor_break"]

static func spell_category(record: Dictionary) -> String:
	var element := str(record.get("element", ""))
	if element in ["heal", "restore_mp", "cure_poison"]: return "recover"
	if element in ["buff", "buff_attack"]: return "buff"
	if element == "debuff": return "debuff"
	return "attack"

static func spell_order_index(spell_id: String) -> int:
	var i := SPELL_ORDER.find(spell_id)
	if i >= 0: return i
	return 1000

var party: Array = []
var enemies: Array = []
# Slice 3.41: people who fight beside the party for one battle. Not in `party`: they are never written back to the save.
var guests: Array = []
# {"no_escape": true} in the win condition: no running away, and no escape spell or item.
var no_escape := false
# Slice 3.46: 0 or more replaces the chance of a double cast of whoever has one at all (tests fix it).
var double_chance_override := -1.0
# Slice 457: tests can pin the debuff roll value (0.0 = always lands). -1 = roll for real.
var debuff_roll_override := -1.0
# Tests can pin the chance of a teacher's extra action without changing battle behavior.
var teacher_extra_action_chance_override := -1.0
var _finished := false
var rng := RandomNumberGenerator.new()
var win_condition: Dictionary = {}
var _combatants: Array = []
var turn_order: Array[String] = []
var turn_cursor := 0
var round_number := 0
# Slice 449 (R10): how long each stage has been on, per actor id and stat: {"turns": n, "round": r}.
# `round` is the round it was (re)applied in; the round it was applied in does not count (see _tick_stages).
var stage_ages: Dictionary = {}
var _victory_emitted := false
var _defeat_emitted := false
# Slice 4.37: rain from the treant's Forest Blessing (森の恵み). While it rains, fire spells
# deal half damage and water / ice / thunder spells cost 1 MP less, for the rest of the battle.
var rain := false

# Healing of a spell or item (slice 3.22): power..power_max rolled, plus magic_coef for every point of the
# caster's magic above magic_base. A record without those keys (items, older spells) heals exactly `power`.
static func heal_roll(record: Dictionary, magic: int, roller: RandomNumberGenerator) -> int:
	var low := int(record.get("power", 10))
	var high := maxi(low, int(record.get("power_max", low)))
	var base := roller.randi_range(low, high) if high > low else low
	return base + floori(maxf(0.0, float(magic) - float(record.get("magic_base", 0))) * float(record.get("magic_coef", 0.0)))

# Slice 3.47: a tournament opponent who is one of the party (Ben, Chloe) is a copy of that member at full strength.
# `hp_bonus` and `stat_bonus` ({stat: amount}, slice 3.58) are the one-on-one tuning of the record.
static func member_copy(record: Dictionary, source: Dictionary) -> Dictionary:
	var actor := source.duplicate(true)
	actor.erase("joined")
	actor["max_hp"] = int(actor.max_hp) + int(record.get("hp_bonus", 0))
	actor["hp"] = actor.max_hp
	actor["mp"] = actor.max_mp
	var bonus: Dictionary = record.get("stat_bonus", {})
	for stat in bonus:
		var base := State.magic_of(actor) if stat == "magic" else int(actor.get(stat, 0))
		actor[stat] = base + int(bonus[stat])
	actor["traits"] = record.get("traits", [])
	actor["smart"] = true
	# Slice 3.58d1: how it fights and what it carries come from the record, not from the party member.
	actor["ai"] = str(record.get("ai", "smart"))
	actor["items"] = record.get("items", []).duplicate(true)
	actor["spells"] = actor.get("spells", [])
	return actor

# The battle command of a spell record: everything the rules need travels with the command.
static func spell_command(record: Dictionary) -> Dictionary:
	var command := {"type": "spell", "target_id": "", "power": record.get("power", 12), "element": str(record.get("element", "fire")), "mp_cost": int(record.get("mp_cost", 0))}
	for key in ["target", "mods", "power_max", "magic_base", "magic_coef"]:
		if record.has(key): command[key] = record[key]
	command["spell_id"] = str(record.get("id", "")) # the screen picks the look of the cast by it
	return command

# Who a command is aimed at: "single" (one foe), "all" (every foe), "ally", "all_allies" or "self". A spell says so itself
# (`target`); attacks, items and bare commands follow from their type and element.
static func aim_of(command: Dictionary) -> String:
	var typ := str(command.get("type", "attack"))
	var element := str(command.get("element", ""))
	if typ in ["spell", "attack", "technique"] and command.has("target"): return str(command.target)
	if typ == "heal" or (typ in ["spell", "item"] and element in ["heal", "restore_mp", "cure_poison"]): return "ally"
	if element == "buff_attack": return "self"
	return "single"

static func stage_of(actor: Dictionary, stat: String) -> int:
	return int(actor.get("stages", {}).get(stat, 0))

static func stage_rate(stat: String, stage: int) -> float:
	if stat in ["defense", "mdef"]: return 1.0 # guard stages scale the damage taken, not the stat
	return STAGE_RATES[clampi(stage, -STAGE_LIMIT, STAGE_LIMIT)]

# Slice 449 (R10, Chiba 2026-12-08): a stage that has been on for N rounds ends at the end of round with
# this chance (N = 1 is the first round end after it was applied; N = 0 is the cast round, never rolled).
const STAGE_EXPIRE_CHANCE := {3: 0.1, 4: 0.3, 5: 0.75}
const STAGE_EXPIRE_CHANCE_LATE := 0.8 # 6 rounds and later

static func stage_expire_chance(turns: int) -> float:
	if turns < 3: return 0.0
	return float(STAGE_EXPIRE_CHANCE.get(turns, STAGE_EXPIRE_CHANCE_LATE))

# Slice 457 (R11, Chiba 2026-12-09): a debuff lands with this chance, by who it is aimed at.
# Party members 60%, bosses 60%, teachers 40%, ordinary monsters 80%. Buffs always land.
static func debuff_chance(target: Dictionary) -> float:
	if not bool(target.get("is_enemy", false)): return 0.6
	if str(target.get("id", "")).begins_with("enemy.teacher_"): return 0.4
	if bool(target.get("boss", false)): return 0.6
	return 0.8

static func guard_damage_rate(stage: int) -> float:
	return GUARD_DAMAGE_RATES[clampi(stage, -STAGE_LIMIT, STAGE_LIMIT)]

# A stat as it counts right now: the base value (with equipment) times the factor of its stage.
# "attack" is the multiplier on physical attack damage (not on spells, slice 3.26): the factor itself.
static func stat_of(actor: Dictionary, stat: String) -> float:
	var rate := stage_rate(stat, stage_of(actor, stat))
	if stat == "attack": return rate
	var base := float(actor.get("mdef", actor.get("defense", 0)) if stat == "mdef" else actor.get(stat, 0))
	if stat == "magic": base = float(State.magic_of(actor)) # saves without "magic": it follows from the level
	# equipment (slice 3.46): the staff adds to magic, the robe to defense and magic defense
	var value := roundf((base + Gear.bonus(actor, stat)) * rate * 1000.0) / 1000.0 # 20 * 1.15 is 23, not 22.999...
	return value if stat == "speed" else maxf(0.0, value)

func setup(p_party: Array, p_enemies: Array, seed_value: int, p_win_condition: Dictionary = {}) -> void:
	party = p_party.duplicate(true)
	enemies = p_enemies.duplicate(true)
	guests = []
	no_escape = bool(p_win_condition.get("no_escape", false))
	_number_twins()
	_combatants = party + enemies
	rng.seed = seed_value
	round_number = 0
	win_condition = p_win_condition.duplicate(true)
	_victory_emitted = false
	_defeat_emitted = false
	_finished = false
	rain = false
	stage_ages = {}
	for actor in _combatants:
		if not actor.has("max_hp"):
			actor["max_hp"] = actor.get("hp", 1)
		if not actor.has("mdef"):
			actor["mdef"] = actor.get("defense", 0)
		actor["guard_rate"] = 0.0
		actor["stages"] = {}
	start_round()

func add_guest(record: Dictionary) -> void:
	var guest := record.duplicate(true)
	guest.merge({"is_enemy": false, "max_hp": guest.get("hp", 1), "mdef": guest.get("defense", 0), "guard_rate": 0.0, "stages": {}})
	stage_ages.erase(str(guest.get("id", "")))
	guests.append(guest)
	_combatants.append(guest)

# The preemptive blow of the story fight (slice 3.41): every member of the party is left with exactly 1 HP,
# whatever they had. It cannot defeat anyone. One damage event for each.
func crush_party(attacker_id: String) -> Array:
	var events: Array = []
	for member in party:
		var amount := maxi(0, int(member.hp) - 1)
		member.hp = 1
		member.guard_rate = 0.0
		events.append({"type": "damage", "actor_id": attacker_id, "target_id": member.id, "amount": amount, "element": "physical"})
	return events

static func is_escape(command: Dictionary) -> bool:
	return str(command.get("type", "")) == "flee" or str(command.get("element", "")) == "escape"

# Slice 3.40: two enemies of one kind need ids of their own (turns, targets and blows go by the id). The first
# keeps the record id; the others get "id#2", ... "kind" is the record id of every one, and the names get A, B, ...
func _number_twins() -> void:
	var total := {}
	for enemy in enemies:
		var id := str(enemy.get("id", ""))
		total[id] = int(total.get(id, 0)) + 1
	var seen := {}
	for enemy in enemies:
		var id := str(enemy.get("id", ""))
		if int(total[id]) < 2: continue
		seen[id] = int(seen.get(id, 0)) + 1
		enemy["kind"] = id
		if int(seen[id]) > 1: enemy["id"] = "%s#%d" % [id, seen[id]]
		enemy["name"] = "%s %s" % [enemy.get("name", id), char(64 + int(seen[id]))]

# The record id of a combatant.
static func kind_of(actor: Dictionary) -> String:
	return str(actor.get("kind", actor.get("id", "")))

# Slice 4.32: returns the round's opening events (a boss calling a helper, Chiba's treant spec).
# Slice 4.32: every `summon_every`-th round, an enemy with `summons` calls one more of that kind,
# up to `summon_max` alive at once. The called one takes the caller's left first, then its right
# (the enemies array order is the screen order). The record to build it from rides on the caller
# as `summon_record` (the screen attaches it at battle start; the rules never read data files).
func _try_summon(summoner: Dictionary) -> Dictionary:
	var kind := str(summoner.get("summons", ""))
	if kind == "": return {}
	var every := int(summoner.get("summon_every", 3))
	if every <= 0 or round_number % every != 0: return {}
	var alive := 0
	for e in enemies:
		if str(e.get("summoned_by", "")) == str(summoner.id) and int(e.hp) > 0: alive += 1
	if alive >= int(summoner.get("summon_max", 2)): return {}
	var record: Dictionary = summoner.get("summon_record", {})
	if record.is_empty(): return {}
	var actor := record.duplicate(true)
	summoner["summon_count"] = int(summoner.get("summon_count", 0)) + 1
	actor["id"] = "%s@s%d" % [str(record.get("id", "enemy")), int(summoner.summon_count)]
	actor["kind"] = str(record.get("id", ""))
	actor["max_hp"] = int(actor.get("hp", 1))
	if not actor.has("mdef"): actor["mdef"] = int(actor.get("defense", 0))
	actor["guard_rate"] = 0.0
	actor["stages"] = {}
	stage_ages.erase(str(actor.id))
	actor["is_enemy"] = true
	actor["summoned_by"] = str(summoner.id)
	var sidx := enemies.find(summoner)
	var insert_at := sidx if alive == 0 else sidx + 2
	insert_at = clampi(insert_at, 0, enemies.size())
	enemies.insert(insert_at, actor)
	_combatants.append(actor)
	return {"type": "summon", "actor_id": str(summoner.id), "target_id": str(actor.id), "enemy_index": insert_at, "name": str(actor.get("name", ""))}

func start_round() -> Array:
	# Slice 449: the round that has just ended is where stages can run out (none before the first round).
	var opening: Array = _tick_stages()
	round_number += 1
	for enemy in enemies.duplicate(): # a copy: calling a helper grows the array itself
		if int(enemy.hp) > 0:
			var ev := _try_summon(enemy)
			if not ev.is_empty(): opening.append(ev)
	turn_order.clear()
	for actor in _combatants:
		if int(actor.hp) > 0:
			turn_order.append(str(actor.id))
	turn_order.sort_custom(func(a, b): return _speed(a) > _speed(b))
	if str(win_condition.get("type", "")) == "enemy_hp_ratio":
		for enemy in enemies:
			if int(enemy.hp) <= 0 or not enemy.get("traits", []).has("teacher"):
				continue
			if float(enemy.hp) / maxf(1.0, float(enemy.max_hp)) <= 0.5:
				var chance := 0.5 if teacher_extra_action_chance_override < 0.0 else teacher_extra_action_chance_override
				if rng.randf() < chance: turn_order.append(str(enemy.id))
	# An enemy with `even_round_actions` takes that many turns in rounds 2, 4, 6, ... (slice 3.39, the exam golem).
	if round_number % 2 == 0:
		for enemy in enemies:
			if int(enemy.hp) <= 0: continue
			for i in range(int(enemy.get("even_round_actions", 1)) - 1):
				turn_order.append(str(enemy.id))
	turn_order.sort_custom(func(a, b): return _speed(a) > _speed(b))
	turn_cursor = 0
	return opening

func next_actor_id() -> String:
	while turn_cursor < turn_order.size():
		var id = turn_order[turn_cursor]
		turn_cursor += 1
		var actor = _find(id)
		if not actor.is_empty() and int(actor.hp) > 0:
			return id
	return ""

func act(actor_id: String, command: Dictionary) -> Array:
	var actor = _find(actor_id)
	if actor.is_empty() or int(actor.hp) <= 0:
		return []
	if actor.get("is_enemy", false):
		command = enemy_command(actor)
	var events: Array = []
	_resolve_action(actor, command, events)
	# Slice 4.48 (Chiba): poison bites at the end of the poisoned member's own turn, and it can finish
	# them. It outlasts the battle. Slice 456 (Chiba): a fixed 5 per turn, not a share of max HP.
	if not bool(actor.get("is_enemy", false)) and bool(actor.get("poisoned", false)) and int(actor.hp) > 0:
		var tick := 5
		actor.hp = maxi(0, int(actor.hp) - tick)
		events.append({"type": "poison_damage", "actor_id": actor.id, "target_id": actor.id, "amount": tick, "element": "poison"})
		if int(actor.hp) == 0:
			events.append({"type": "defeat", "actor_id": actor.id, "target_id": actor.id})
	_check_victory(events)
	return events

func enemy_command(actor: Dictionary) -> Dictionary:
	var targets = _living(false)
	if targets.is_empty():
		return {"type": "attack"}
	var target_id = str(targets[rng.randi_range(0, targets.size() - 1)].id)
	# Slice 3.58d1: `ai` is how a tournament opponent fights ("attack_only", "debuff", "smart"); `items` comes on top.
	var ai := str(actor.get("ai", "smart" if bool(actor.get("smart", false)) else ""))
	if ai == "boss":
		return _boss_command(actor, target_id)
	if ai == "attack_only":
		return {"type": "attack", "target_id": target_id, "power": _roll(actor, "attack", "attack_max"), "element": "physical"}
	if ai != "":
		var item := _item_command(actor)
		if not item.is_empty(): return item
		var chosen := _smart_command(actor, ["debuff", "damage"] if ai == "debuff" else ["heal", "buff", "debuff", "damage"])
		if not chosen.is_empty(): return chosen
		return {"type": "attack", "target_id": target_id, "power": _roll(actor, "attack", "attack_max"), "element": "physical"}
	var spells: Array = actor.get("spells", [])
	var hp_ratio = float(actor.hp) / maxf(1.0, float(actor.get("max_hp", 1)))
	if spells.size() > 1 and hp_ratio <= 0.5 and int(actor.get("mp", 0)) >= 6:
		return {"type": "spell", "target_id": target_id, "power": 20, "element": "fire", "mp_cost": 6}
	if not spells.is_empty() and int(actor.get("mp", 0)) >= 3:
		return {"type": "spell", "target_id": target_id, "power": 12, "element": "fire", "mp_cost": 3}
	# `special_attack`: a named single blow stronger than the plain one, used at its chance (slice 4.58, the rock beetle's charge).
	var special: Dictionary = actor.get("special_attack", {})
	if not special.is_empty() and rng.randf() < float(special.get("chance", 0.0)):
		return {"type": "attack", "target_id": target_id, "power": _roll(special, "power", "power_max"), "element": "physical", "move": str(special.name)}
	# `group_attack`: every `every`-th action of this enemy hits the whole party instead (slice 3.39).
	var group: Dictionary = actor.get("group_attack", {})
	if not group.is_empty():
		actor["actions_taken"] = int(actor.get("actions_taken", 0)) + 1
		if int(actor.actions_taken) % int(group.every) == 0:
			return {"type": "attack", "target": "all", "power": _roll(group, "power", "power_max"), "element": "physical", "move": str(group.name), "poison_chance": float(group.get("poison_chance", 0.0))}
	return {"type": "attack", "target_id": target_id, "power": _roll(actor, "attack", "attack_max"), "element": "physical"}

# Slice 4.32: a boss (Chiba's treant spec). It heals itself with its heal spell at most
# `heal_limit` times a battle; with `heal_thresholds` the n-th heal waits until the HP ratio
# falls below the n-th threshold (the treant: below 50%, then below 20%, slice 4.37), without
# them the single `heal_below` applies to every heal. Its group attack keeps its own rhythm;
# the rest of the time it mixes its attack spell in at `attack_spell_chance` and otherwise strikes.
func _boss_command(actor: Dictionary, target_id: String) -> Dictionary:
	var book: Array = actor.get("book", [])
	var hp_ratio := float(actor.hp) / maxf(1.0, float(actor.get("max_hp", 1)))
	var heals_used := int(actor.get("heals_used", 0))
	if heals_used < int(actor.get("heal_limit", 0)):
		var thresholds: Array = actor.get("heal_thresholds", [])
		var threshold := float(actor.get("heal_below", 0.5))
		if not thresholds.is_empty():
			threshold = float(thresholds[mini(heals_used, thresholds.size() - 1)])
		# A heal that is one of the boss's own techniques (the treant's Earth Power, slice 4.38):
		# not a spell -- no MP, no spellbook, just the move and its numbers on the enemy record.
		var heal_move: Dictionary = actor.get("heal_move", {})
		if not heal_move.is_empty() and hp_ratio < threshold:
			actor["heals_used"] = heals_used + 1
			return {"type": "technique", "target": "self", "target_id": str(actor.id), "element": "heal", "power": int(heal_move.get("power", 50)), "power_max": int(heal_move.get("power_max", heal_move.get("power", 50))), "move": str(heal_move.get("name", ""))}
		for spell in book:
			if str(spell.get("id", "")) == str(actor.get("heal_spell", "")) and hp_ratio < threshold and int(actor.get("mp", 0)) >= int(spell.get("mp_cost", 0)):
				actor["heals_used"] = heals_used + 1
				var heal_cmd := spell_command(spell)
				heal_cmd["target_id"] = str(actor.id)
				return heal_cmd
	var group: Dictionary = actor.get("group_attack", {})
	if not group.is_empty():
		actor["actions_taken"] = int(actor.get("actions_taken", 0)) + 1
		if int(actor.actions_taken) % int(group.every) == 0:
			return {"type": "attack", "target": "all", "power": _roll(group, "power", "power_max"), "element": "physical", "move": str(group.name)}
	if rng.randf() < float(actor.get("attack_spell_chance", 0.0)):
		for spell in book:
			if smart_category(spell) == "damage" and int(actor.get("mp", 0)) >= int(spell.get("mp_cost", 0)):
				var spell_cmd := spell_command(spell)
				spell_cmd["target_id"] = target_id
				return spell_cmd
	return {"type": "attack", "target_id": target_id, "power": _roll(actor, "attack", "attack_max"), "element": "physical"}

# Slice 3.47: a smart enemy (a tournament opponent) casts from its own book (`book`: the spell records it knows) by
# what is useful now, in this order: a heal for an ally who is below 60%, a stat change the target does not have yet,
# a stat drop on the hero who does not have it yet, then any attack spell. Nothing usable: a blow.
const SMART_HEAL_BELOW := 0.6
const SMART_SELF_HEAL_BELOW := 0.3
const SMART_SELF_HEAL_LIMIT := 1
static func smart_category(spell: Dictionary) -> String:
	var element := str(spell.get("element", ""))
	if element == "heal": return "heal"
	if element in ["buff", "buff_attack"]: return "buff"
	if element == "debuff": return "debuff"
	return "damage"

# Slice 3.58d1: a healing item ({heal, count} in `items`) once HP is half or less; each use takes one from the count.
const ITEM_HEAL_BELOW := 0.5
func _item_command(actor: Dictionary) -> Dictionary:
	if float(actor.hp) / maxf(1.0, float(actor.get("max_hp", 1))) > ITEM_HEAL_BELOW: return {}
	for item in actor.get("items", []):
		if int(item.get("count", 0)) <= 0: continue
		item["count"] = int(item.count) - 1
		return {"type": "item", "target_id": str(actor.id), "power": int(item.heal), "element": "heal"}
	return {}

# Slice 452 (R7): a teacher's spells escalate as her HP falls. `spell_stages` on the record
# lists stages from the lowest HP share up ({under, spells}); the first stage whose `under`
# still covers the current HP share decides which of the book's spells are in reach.
func _active_book(actor: Dictionary) -> Array:
	var book: Array = actor.get("book", [])
	var stages: Array = actor.get("spell_stages", [])
	if stages.is_empty(): return book
	var ratio := float(actor.hp) / maxf(1.0, float(actor.get("max_hp", 1)))
	for stage in stages:
		if ratio <= float(stage.get("under", 1.0)):
			var allowed: Array = stage.get("spells", [])
			return book.filter(func(spell): return allowed.has(str(spell.get("id", ""))))
	return book

func _smart_command(actor: Dictionary, categories: Array) -> Dictionary:
	for category in categories:
		for spell in _active_book(actor):
			if smart_category(spell) != category or int(actor.get("mp", 0)) < int(spell.get("mp_cost", 0)): continue
			var target_id := _smart_target(actor, spell, category)
			if target_id.is_empty(): continue
			if category == "heal" and target_id == str(actor.id):
				actor["self_heals_used"] = int(actor.get("self_heals_used", 0)) + 1
			var command := spell_command(spell)
			command["target_id"] = target_id
			return command
	return {}

# The id of who the spell is for, or "" when it would do nothing now.
func _smart_target(actor: Dictionary, spell: Dictionary, category: String) -> String:
	var aim := aim_of(spell_command(spell))
	if category == "heal":
		var allies := _living(true)
		var one_on_one := bool(actor.get("is_enemy", false)) and allies.size() == 1
		var threshold := SMART_SELF_HEAL_BELOW if one_on_one else SMART_HEAL_BELOW
		if one_on_one and int(actor.get("self_heals_used", 0)) >= SMART_SELF_HEAL_LIMIT: return ""
		var hurt: Array = allies.filter(func(ally): return float(ally.hp) / maxf(1.0, float(ally.get("max_hp", 1))) < threshold)
		if hurt.is_empty(): return ""
		hurt.sort_custom(func(a, b): return float(a.hp) / maxf(1.0, float(a.get("max_hp", 1))) < float(b.hp) / maxf(1.0, float(b.get("max_hp", 1))))
		return str(hurt[0].id)
	if category == "buff":
		var mods := _mods_of(spell)
		if aim == "self":
			return str(actor.id) if _lacks(actor, mods) else ""
		for ally in _living(true):
			if _lacks(ally, mods): return str(ally.id)
		return ""
	if category == "debuff":
		for foe in _living(false):
			if _lacks(foe, _mods_of(spell)): return str(foe.id)
		return ""
	var foes := _living(false)
	if foes.is_empty(): return ""
	# Slice 3.52: the examiner picks anyone; the others go for the first one standing.
	var pick := rng.randi_range(0, foes.size() - 1) if actor.get("traits", []).has("teacher") else 0
	return str(foes[pick].id)

# The stage steps of a stat spell ({stat: steps}): written in the record (single ±2, whole side ±1).
static func _mods_of(spell: Dictionary) -> Dictionary:
	return spell.get("mods", {})

# True when one of the stats the spell changes is not yet shifted the spell's way on the target.
func _lacks(target: Dictionary, mods: Dictionary) -> bool:
	for stat in mods:
		if stage_of(target, stat) * signi(int(mods[stat])) <= 0: return true
	return false

# A number from record[low]..record[high], rolled once per action; without `high` it is simply record[low].
func _roll(record: Dictionary, low: String, high: String) -> int:
	var value := int(record.get(low, 1))
	return rng.randi_range(value, int(record[high])) if record.has(high) else value

# What a spell really costs this actor right now: the accessory discount, then the rain
# discount for water / ice / thunder (slice 4.37). The spell menu shows this same number.
func effective_spell_cost(actor: Dictionary, base_cost: int, element: String) -> int:
	var cost := Gear.mp_cost(actor, base_cost)
	if rain and element in ["water", "ice", "thunder"]:
		cost = maxi(0, cost - 1)
	return cost

func _resolve_action(actor: Dictionary, command: Dictionary, events: Array) -> void:
	var typ = str(command.get("type", "attack"))
	if typ == "defend":
		# Chiba (2026-12-04): defend is always usable, no MP cost, and simply cuts damage to 0.8x until the actor's next turn.
		actor["guard_rate"] = 0.2
		events.append({"type": "defend", "actor_id": actor.id})
		return
	actor["guard_rate"] = 0.0
	if no_escape and is_escape(command):
		events.append({"type": "flee_failed", "actor_id": actor.id})
		return
	if typ == "flee":
		var allies = _living(false)
		var foes = _living(true)
		var average_speed := 0.0
		for ally in allies:
			average_speed += stat_of(ally, "speed")
		average_speed /= maxf(1.0, float(allies.size()))
		var enemy_speed := 0.0
		for foe in foes:
			enemy_speed = maxf(enemy_speed, stat_of(foe, "speed"))
		var chance = clampf(0.5 + (average_speed - enemy_speed) * 0.04, 0.1, 0.9)
		events.append({"type": "flee" if rng.randf() < chance else "flee_failed", "actor_id": actor.id})
		return

	var element = str(command.get("element", ""))
	var aim := aim_of(command)
	var shares_mp: bool = typ == "spell" and element == "restore_mp" # mana share: never on the caster
	var targets := _targets_of(actor, command, aim, shares_mp)
	if targets.is_empty():
		if shares_mp: events.append({"type": "no_target", "actor_id": actor.id})
		return

	if typ == "spell":
		var cost := effective_spell_cost(actor, int(command.get("mp_cost", 0)), element)
		if int(actor.get("mp", 0)) < cost:
			events.append({"type": "unavailable", "actor_id": actor.id})
			return
		actor.mp -= cost
	_apply_action(actor, targets, command, aim, events)
	if typ == "spell" and _casts_twice(actor):
		# No second cost. The targets are picked again, by the same rule: whoever fell to the first cast is replaced.
		if aim in ["single", "all"] and _living(not actor.get("is_enemy", false)).is_empty(): return
		var again := _targets_of(actor, command, aim, shares_mp)
		if again.is_empty(): return
		events.append({"type": "double", "actor_id": actor.id})
		_apply_action(actor, again, command, aim, events)

# Only the party casts twice (slice 3.46). No die is thrown for someone who cannot.
func _casts_twice(actor: Dictionary) -> bool:
	var chance := 0.0 if actor.get("is_enemy", false) else Gear.bonus(actor, "double_chance")
	if chance <= 0.0: return false
	if double_chance_override >= 0.0: chance = double_chance_override
	return rng.randf() < chance

# Who an action reaches now (empty: nobody it could be used on).
func _targets_of(actor: Dictionary, command: Dictionary, aim: String, shares_mp: bool) -> Array:
	var is_friendly := aim in ["ally", "all_allies", "self"]
	if aim == "self": return [actor]
	if aim == "all_allies": return _living(actor.get("is_enemy", false))
	if aim == "all": return _living(not actor.get("is_enemy", false))
	var candidates = _living(actor.get("is_enemy", false) == is_friendly)
	if shares_mp:
		candidates = candidates.filter(func(other): return str(other.id) != str(actor.id))
	var target = _find(str(command.get("target_id", "")))
	if target.is_empty() or int(target.get("hp", 0)) <= 0 or (shares_mp and str(target.id) == str(actor.id)):
		if candidates.is_empty():
			if shares_mp: return []
			candidates = _living(actor.get("is_enemy", false))
		if candidates.is_empty(): return []
		target = candidates[0]
	return [target]

func _apply_action(actor: Dictionary, targets: Array, command: Dictionary, aim: String, events: Array) -> void:
	var typ = str(command.get("type", "attack"))
	var element = str(command.get("element", ""))
	if element in ["buff", "debuff", "buff_attack"]:
		_apply_mods(actor, targets, command, aim, events)
		return
	if element == "cure_poison":
		for target in targets:
			if bool(target.get("poisoned", false)):
				target["poisoned"] = false
				events.append({"type": "cure_poison", "actor_id": actor.id, "target_id": target.id, "action": typ, "item_id": str(command.get("item_id", ""))})
		return
	for target in targets:
		if element == "restore_mp":
			var mp_amount = maxi(0, mini(int(command.get("power", 10)), int(target.get("max_mp", target.get("mp", 0))) - int(target.get("mp", 0))))
			target.mp += mp_amount
			events.append({"type": "restore_mp", "actor_id": actor.id, "target_id": target.id, "amount": mp_amount, "action": typ, "spell_id": str(command.get("spell_id", ""))})
		elif aim in ["ally", "all_allies", "self"]:
			# every target gets its own roll
			var rolled := heal_roll(command, int(stat_of(actor, "magic")), rng)
			var amount = maxi(0, mini(rolled, int(target.max_hp) - int(target.hp)))
			target.hp += amount
			events.append({"type": "heal", "actor_id": actor.id, "target_id": target.id, "amount": amount, "action": typ, "spell_id": str(command.get("spell_id", "")), "move": str(command.get("move", ""))})
		else:
			_deal_damage(actor, target, command, events)

# The end of a battle that was not lost (slice 3.46): whoever wears a regenerating accessory and still stands gets
# HP and MP back. Once a battle.
func finish() -> void:
	if _finished: return
	_finished = true
	for member in party:
		var amount := int(Gear.bonus(member, "regen"))
		if amount <= 0 or int(member.hp) <= 0: continue
		member.hp = mini(int(member.max_hp), int(member.hp) + amount)
		member.mp = mini(int(member.get("max_mp", member.get("mp", 0))), int(member.get("mp", 0)) + amount)

func _deal_damage(actor: Dictionary, target: Dictionary, command: Dictionary, events: Array) -> void:
	var typ = str(command.get("type", "attack"))
	var element = str(command.get("element", "physical"))
	var power := float(command.get("power", actor.get("attack", 1)))
	# A spell with a magic coefficient grows with the caster's magic, by the same rule as healing.
	if typ == "spell" and command.has("magic_coef"):
		power = float(heal_roll(command, int(stat_of(actor, "magic")), rng))
	elif typ == "spell" and actor.get("is_enemy", false):
		# An enemy's fixed-power spell follows its magic stage (Power Down, review 5 #15); no stage means x1.0.
		power *= stage_rate("magic", stage_of(actor, "magic"))
	var guard_stat := "mdef" if element != "physical" else "defense"
	var defense = int(stat_of(target, guard_stat))
	# A spell is its power (with the magic bonus) minus magic defense: the attack multiplier is for blows (slice 3.26).
	var multiplier := 1.0 if typ == "spell" else stat_of(actor, "attack")
	var raw = roundi(power * multiplier) - defense
	var resistance = float(target.get("resistances", {}).get(element, 1.0))
	var scale := PARTY_ATTACK_SCALE if typ == "attack" and element == "physical" and not actor.get("is_enemy", false) else 1.0
	# Guard stages scale what gets through: barrier +2 means the damage itself is x0.6 (2026-12-04).
	# An element the target is immune to (rate 0, slice 3.77) never lands at all; anything else keeps the 1-point floor.
	var amount: int = 0
	if resistance > 0.0:
		amount = max(1, roundi(max(0, raw) * scale * resistance * guard_damage_rate(stage_of(target, guard_stat)) * (1.0 - float(target.get("guard_rate", 0.0)))))
	# Rain (the Forest Blessing) halves every fire spell's damage in this battle (slice 4.37).
	if rain and typ == "spell" and element == "fire" and amount > 0:
		amount = maxi(1, amount / 2)
	target.hp = max(0, int(target.hp) - amount)
	events.append({"type": "damage", "actor_id": actor.id, "target_id": target.id, "amount": amount, "element": element, "action": typ, "move": str(command.get("move", "")),
		"spell_id": str(command.get("spell_id", "")), "rate": resistance})
	if target.hp == 0:
		events.append({"type": "defeat", "actor_id": actor.id, "target_id": target.id})
	# Slice 4.48 (Chiba): the poison snake's bite -- a plain blow from an enemy with
	# `poison_chance` poisons a standing party member who is not poisoned yet (15% for the snake).
	if int(target.hp) > 0 and typ == "attack" and element == "physical" and bool(actor.get("is_enemy", false)) and not bool(target.get("is_enemy", false)):
		# A move can carry its own poison chance (the mushroomling's spore cloud, slice 4.58);
		# a plain blow falls back to the actor's own `poison_chance` (the snake).
		var chance := float(command.get("poison_chance", actor.get("poison_chance", 0.0)))
		if chance > 0.0 and not bool(target.get("poisoned", false)) and rng.randf() < chance:
			target["poisoned"] = true
			events.append({"type": "poisoned", "actor_id": actor.id, "target_id": target.id})
	# The Forest Blessing wakes the moment its owner's HP falls below 70% (slice 4.37).
	if not rain and bool(target.get("forest_blessing", false)) and int(target.hp) > 0 and float(target.hp) < 0.7 * float(target.get("max_hp", 1)):
		rain = true
		events.append({"type": "forest_blessing", "actor_id": str(target.id), "target_id": str(target.id)})

# Stat changes last until the battle ends. Each stat moves by the steps of the record and stops at ±STAGE_LIMIT.
# One event for the whole cast; `changed` is false when no counter moved.
func _apply_mods(actor: Dictionary, targets: Array, command: Dictionary, aim: String, events: Array) -> void:
	var element := str(command.get("element", ""))
	var mods := _mods_of(command)
	var changed := false
	# Slice 3.62: the targets that got nothing (already at the limit) are named, so the screen can say 無効 on them.
	var unchanged_ids: Array = []
	# Slice 457: the targets a debuff failed to bite on (rolled per target, before the limit check).
	var resisted_ids: Array = []
	for target in targets:
		var roll := debuff_roll_override if debuff_roll_override >= 0.0 else rng.randf()
		if element == "debuff" and roll >= debuff_chance(target):
			resisted_ids.append(str(target.id))
			continue
		var target_changed := false
		var stages: Dictionary = target.get("stages", {})
		for stat in mods:
			var current := int(stages.get(stat, 0))
			var next := clampi(current + int(mods[stat]), -STAGE_LIMIT, STAGE_LIMIT)
			if next != current: target_changed = true
			stages[stat] = next
			_note_stage(target, str(stat), current, next)
		target["stages"] = stages
		if target_changed: changed = true
		else: unchanged_ids.append(str(target.id))
	events.append({"type": "debuff" if element == "debuff" else "buff", "actor_id": actor.id, "target_id": targets[0].id,
		"target_ids": targets.map(func(t): return str(t.id)), "stats": mods.keys(), "aim": aim, "changed": changed,
		"unchanged_ids": unchanged_ids, "resisted_ids": resisted_ids, "spell_id": str(command.get("spell_id", ""))})

# Slice 449 (R10): a stage that changes (newly raised or lowered, or moved by a second cast) starts counting again
# from 0 turns; a stage that goes back to 0 is no longer tracked. Stages that stay at the limit keep their count.
func _note_stage(target: Dictionary, stat: String, _before: int, after: int) -> void:
	# Chiba: any fresh cast on the stat restarts the count, even one the limit keeps from moving it.
	var id := str(target.get("id", ""))
	var ages: Dictionary = stage_ages.get(id, {})
	if after == 0: ages.erase(stat)
	else: ages[stat] = {"turns": 0, "round": round_number}
	if ages.is_empty(): stage_ages.erase(id)
	else: stage_ages[id] = ages

# Slice 449 (R10): run at the end of each round, before the next round number is counted (start_round calls it).
# A stage applied in this round is not rolled (cast round = 0 turns); the next round end is turn 1. Turns 1 and 2
# never end a stage. From turn 3 on, the stage ends by the chance in STAGE_EXPIRE_CHANCE and goes back to 0.
func _tick_stages() -> Array:
	var events: Array = []
	if round_number <= 0: return events
	var ids := stage_ages.keys()
	ids.sort()
	for id in ids:
		var actor := _find(str(id))
		var ages: Dictionary = stage_ages[id]
		var stats := ages.keys()
		stats.sort()
		for stat in stats:
			var entry: Dictionary = ages[stat]
			if int(entry.round) == round_number: continue
			if actor.is_empty() or int(actor.hp) <= 0: continue
			entry.turns = int(entry.turns) + 1
			var chance := stage_expire_chance(int(entry.turns))
			if chance <= 0.0: continue
			if rng.randf() < chance:
				actor.stages[stat] = 0
				ages.erase(stat)
				events.append({"type": "stage_expire", "actor_id": str(id), "target_id": str(id), "stat": str(stat)})
		if ages.is_empty(): stage_ages.erase(id)
	return events

func _find(actor_id: String) -> Dictionary:
	for actor in _combatants:
		if str(actor.get("id", "")) == actor_id:
			return actor
	return {}

func _speed(actor_id: String) -> int:
	return int(stat_of(_find(actor_id), "speed"))

func _living(enemies_side: bool) -> Array:
	var result: Array = []
	for actor in _combatants:
		if bool(actor.get("is_enemy", false)) == enemies_side and int(actor.get("hp", 0)) > 0:
			result.append(actor)
	return result

func _check_victory(events: Array) -> bool:
	var won = false
	if str(win_condition.get("type", "all_enemies_defeated")) == "enemy_hp_ratio":
		var threshold = float(win_condition.get("ratio", 0.2))
		for enemy in enemies:
			if float(enemy.get("hp", 0)) / maxf(1.0, float(enemy.get("max_hp", 1))) <= threshold:
				won = true
	else:
		won = _living(true).is_empty()
	if won and not _victory_emitted:
		events.append({"type": "victory"})
		_victory_emitted = true
		return true
	if _living(false).is_empty() and not _defeat_emitted:
		events.append({"type": "defeat_party"})
		_defeat_emitted = true
		return true
	return false

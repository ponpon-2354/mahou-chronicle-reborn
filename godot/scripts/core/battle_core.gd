extends RefCounted
class_name BattleCore

const State = preload("res://scripts/core/game_state.gd")

var party: Array = []
var enemies: Array = []
var rng := RandomNumberGenerator.new()
var win_condition: Dictionary = {}
var _combatants: Array = []
var turn_order: Array[String] = []
var turn_cursor := 0
var _victory_emitted := false
var _defeat_emitted := false

# Healing of a spell or item (slice 3.22): power..power_max rolled, plus magic_coef for every point of the
# caster's magic above magic_base. A record without those keys (items, older spells) heals exactly `power`.
static func heal_roll(record: Dictionary, magic: int, roller: RandomNumberGenerator) -> int:
	var low := int(record.get("power", 10))
	var high := maxi(low, int(record.get("power_max", low)))
	var base := roller.randi_range(low, high) if high > low else low
	return base + floori(maxf(0.0, float(magic) - float(record.get("magic_base", 0))) * float(record.get("magic_coef", 0.0)))

func setup(p_party: Array, p_enemies: Array, seed_value: int, p_win_condition: Dictionary = {}) -> void:
	party = p_party.duplicate(true)
	enemies = p_enemies.duplicate(true)
	_combatants = party + enemies
	rng.seed = seed_value
	win_condition = p_win_condition.duplicate(true)
	_victory_emitted = false
	_defeat_emitted = false
	for actor in _combatants:
		if not actor.has("max_hp"):
			actor["max_hp"] = actor.get("hp", 1)
		if not actor.has("mdef"):
			actor["mdef"] = actor.get("defense", 0)
		actor["guard_rate"] = 0.0
	start_round()

func start_round() -> void:
	turn_order.clear()
	for actor in _combatants:
		if int(actor.hp) > 0:
			turn_order.append(str(actor.id))
	turn_order.sort_custom(func(a, b): return _speed(a) > _speed(b))
	if str(win_condition.get("type", "")) == "enemy_hp_ratio":
		for enemy in enemies:
			if int(enemy.hp) <= 0 or not enemy.get("traits", []).has("teacher"):
				continue
			if float(enemy.hp) / maxf(1.0, float(enemy.max_hp)) <= 0.5 and rng.randf() < 0.5:
				turn_order.append(str(enemy.id))
	turn_order.sort_custom(func(a, b): return _speed(a) > _speed(b))
	turn_cursor = 0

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
	_check_victory(events)
	return events

func enemy_command(actor: Dictionary) -> Dictionary:
	var targets = _living(false)
	if targets.is_empty():
		return {"type": "attack"}
	var target_id = str(targets[rng.randi_range(0, targets.size() - 1)].id)
	var spells: Array = actor.get("spells", [])
	var hp_ratio = float(actor.hp) / maxf(1.0, float(actor.get("max_hp", 1)))
	if spells.size() > 1 and hp_ratio <= 0.5 and int(actor.get("mp", 0)) >= 6:
		return {"type": "spell", "target_id": target_id, "power": 20, "element": "fire", "mp_cost": 6}
	if not spells.is_empty() and int(actor.get("mp", 0)) >= 3:
		return {"type": "spell", "target_id": target_id, "power": 12, "element": "fire", "mp_cost": 3}
	return {"type": "attack", "target_id": target_id, "power": int(actor.get("attack", 1)), "element": "physical"}

func _resolve_action(actor: Dictionary, command: Dictionary, events: Array) -> void:
	var typ = str(command.get("type", "attack"))
	if typ == "defend":
		if int(actor.get("mp", 0)) < 2:
			actor["guard_rate"] = 0.0
			events.append({"type": "unavailable", "actor_id": actor.id})
			return
		actor.mp -= 2
		actor["guard_rate"] = minf(0.75, 0.30 + float(actor.get("mdef", 0)) * 0.02)
		events.append({"type": "defend", "actor_id": actor.id})
		return
	actor["guard_rate"] = 0.0
	if typ == "flee":
		var allies = _living(false)
		var foes = _living(true)
		var average_speed := 0.0
		for ally in allies:
			average_speed += float(ally.get("speed", 0))
		average_speed /= maxf(1.0, float(allies.size()))
		var enemy_speed := 0.0
		for foe in foes:
			enemy_speed = maxf(enemy_speed, float(foe.get("speed", 0)))
		var chance = clampf(0.5 + (average_speed - enemy_speed) * 0.04, 0.1, 0.9)
		events.append({"type": "flee" if rng.randf() < chance else "flee_failed", "actor_id": actor.id})
		return

	var element = str(command.get("element", ""))
	var is_healing = typ == "heal" or (typ in ["spell", "item"] and element in ["heal", "restore_mp"])
	var candidates = _living(false) if is_healing else _living(not actor.get("is_enemy", false))
	var target = _find(str(command.get("target_id", "")))
	if target.is_empty() or int(target.get("hp", 0)) <= 0:
		if candidates.is_empty():
			candidates = _living(actor.get("is_enemy", false))
		if candidates.is_empty():
			return
		target = candidates[0]

	if typ == "spell":
		var cost = int(command.get("mp_cost", 0))
		if int(actor.get("mp", 0)) < cost:
			events.append({"type": "unavailable", "actor_id": actor.id})
			return
		actor.mp -= cost
	if str(command.get("element", "")) == "buff_attack":
		actor["attack_multiplier"] = maxf(float(actor.get("attack_multiplier", 1.0)), float(command.get("power", 1.5)))
		events.append({"type": "buff", "actor_id": actor.id})
		return
	if element == "restore_mp":
		var mp_amount = maxi(0, mini(int(command.get("power", 10)), int(target.get("max_mp", target.get("mp", 0))) - int(target.get("mp", 0))))
		target.mp += mp_amount
		events.append({"type": "restore_mp", "actor_id": actor.id, "target_id": target.id, "amount": mp_amount})
		return
	if is_healing:
		var rolled := heal_roll(command, State.magic_of(actor), rng)
		var amount = maxi(0, mini(rolled, int(target.max_hp) - int(target.hp)))
		target.hp += amount
		events.append({"type": "heal", "actor_id": actor.id, "target_id": target.id, "amount": amount})
		return

	element = str(command.get("element", "physical"))
	var defense = int(target.get("mdef", target.get("defense", 0))) if element != "physical" else int(target.get("defense", 0))
	var raw = roundi(float(command.get("power", actor.get("attack", 1))) * float(actor.get("attack_multiplier", 1.0))) - defense
	var resistance = float(target.get("resistances", {}).get(element, 1.0))
	var amount = max(1, roundi(max(0, raw) * resistance * (1.0 - float(target.get("guard_rate", 0.0)))))
	target.hp = max(0, int(target.hp) - amount)
	events.append({"type": "damage", "actor_id": actor.id, "target_id": target.id, "amount": amount, "element": element, "action": typ})
	if target.hp == 0:
		events.append({"type": "defeat", "actor_id": actor.id, "target_id": target.id})

func _find(actor_id: String) -> Dictionary:
	for actor in _combatants:
		if str(actor.get("id", "")) == actor_id:
			return actor
	return {}

func _speed(actor_id: String) -> int:
	return int(_find(actor_id).get("speed", 0))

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

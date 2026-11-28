extends RefCounted
class_name BattleCore

var party: Array = []
var enemies: Array = []
var rng := RandomNumberGenerator.new()
var win_condition: Dictionary = {}
var _combatants: Array = []

func setup(p_party: Array, p_enemies: Array, seed_value: int, p_win_condition: Dictionary = {}) -> void:
	_victory_emitted = false
	_defeat_emitted = false
	party = p_party.duplicate(true)
	enemies = p_enemies.duplicate(true)
	_combatants = party + enemies
	rng.seed = seed_value
	win_condition = p_win_condition.duplicate(true)
	for actor in _combatants:
		if not actor.has("max_hp"):
			actor["max_hp"] = actor.get("hp", 1)

func submit_command(actor_id: String, command: Dictionary) -> Array:
	var actions: Array = [{"actor_id": actor_id, "command": command.duplicate(true)}]
	return resolve_round(actions)

func resolve_round(actions: Array) -> Array:
	var events: Array = []
	actions = actions.duplicate(true)
	for actor in _combatants:
		if actor.get("is_enemy", false) and actor.get("hp", 0) > 0:
			var targets = _living(false)
			if not targets.is_empty(): actions.append({"actor_id": actor.id, "command": {"type": "attack", "target_id": targets[rng.randi_range(0, targets.size()-1)].id}})
	# Guard takes effect for the round before speed ordering so even a faster enemy
	# cannot strike before the selected character has raised their guard.
	for action in actions:
		if str(action.command.get("type", "")) == "defend":
			var guarding_actor = _find(str(action.actor_id))
			if not guarding_actor.is_empty(): guarding_actor["defending"] = true
	actions.sort_custom(func(a, b): return _speed(a.actor_id) > _speed(b.actor_id))
	for action in actions:
		var actor = _find(action.actor_id)
		if actor.is_empty() or actor.get("hp", 0) <= 0: continue
		var cmd: Dictionary = action.command
		if str(cmd.get("type", "")) == "defend":
			events.append({"type":"defend", "actor_id":actor.id})
			continue
		if str(cmd.get("type", "")) == "buff_attack":
			actor["attack_multiplier"] = maxf(float(actor.get("attack_multiplier", 1.0)), float(cmd.get("multiplier", 1.5)))
			events.append({"type":"buff", "actor_id":actor.id, "multiplier":actor.attack_multiplier})
			continue
		var target = _find(str(cmd.get("target_id", "")))
		if target.is_empty() or target.get("hp", 0) <= 0:
			var candidates = _living(not actor.get("is_enemy", false))
			if candidates.is_empty(): candidates = _living(actor.get("is_enemy", false))
			if not candidates.is_empty(): target = candidates[0]
		if target.is_empty(): continue
		match str(cmd.get("type", "attack")):
			"heal":
				var amount = max(1, int(cmd.get("power", 10)))
				var actual = min(amount, int(target.max_hp) - int(target.hp))
				target.hp = int(target.hp) + actual
				events.append({"type":"heal", "actor_id":actor.id, "target_id":target.id, "amount":actual})
			_:
				var raw = roundi(float(cmd.get("power", actor.get("attack", 1))) * float(actor.get("attack_multiplier", 1.0))) - int(target.get("defense", 0))
				var element = str(cmd.get("element", "physical"))
				var mult = float(target.get("resistances", {}).get(element, 1.0))
				var amount = max(1, roundi(max(0, raw) * mult * (0.5 if target.get("defending", false) else 1.0)))
				target.hp = max(0, int(target.hp) - amount)
				target["defending"] = false
				events.append({"type":"damage", "actor_id":actor.id, "target_id":target.id, "amount":amount})
				if target.hp == 0: events.append({"type":"defeat", "actor_id":actor.id, "target_id":target.id})
		if _check_victory(events): break
	return events

func _find(actor_id: String) -> Dictionary:
	for actor in _combatants:
		if str(actor.get("id", "")) == actor_id: return actor
	return {}

func _speed(actor_id: String) -> int:
	return int(_find(actor_id).get("speed", 0))

func _living(enemies_side: bool) -> Array:
	var result: Array = []
	for actor in _combatants:
		if bool(actor.get("is_enemy", false)) == enemies_side and int(actor.get("hp", 0)) > 0: result.append(actor)
	return result

func _check_victory(events: Array) -> bool:
	var typ = str(win_condition.get("type", "all_enemies_defeated"))
	var won = false
	if typ == "enemy_hp_ratio":
		var threshold = float(win_condition.get("ratio", 0.2))
		for enemy in enemies:
			if float(enemy.get("hp", 0)) / maxf(1.0, float(enemy.get("max_hp", 1))) <= threshold: won = true
	else:
		won = _living(true).is_empty()
	if won and not _victory_emitted:
		events.append({"type":"victory"})
		_victory_emitted = true
		return true
	if _living(false).is_empty() and not _defeat_emitted:
		events.append({"type":"defeat_party"})
		_defeat_emitted = true
		return true
	return false

var _victory_emitted := false
var _defeat_emitted := false

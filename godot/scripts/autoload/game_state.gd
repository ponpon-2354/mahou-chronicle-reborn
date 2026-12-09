extends Node
const State = preload("res://scripts/core/game_state.gd")
const LevelUp = preload("res://scripts/core/level_up.gd")
var data = State.new()
var started_at := 0.0
# Opening-chapter balance (slice 3.21): hero, male companion, female companion. With defence 4 the enemies of the
# first cave and the forest take 3 to 5 HP a hit.
const START_HP := [20, 22, 17]
func _process(delta: float) -> void: data.playtime += delta
func new_game(names: Array) -> void:
	data = State.new(); data.location = "school"; started_at = Time.get_ticks_msec() / 1000.0
	data.gold = 10
	for i in range(3): data.party.append({"id":"student.%d" % i,"name":names[i],"level":1,"exp":0,"hp":START_HP[i],"max_hp":START_HP[i],"mp":40,"max_mp":40,"attack":12,"defense":4,"speed":10-i,"mdef":4,"magic":State.START_MAGIC,"joined":i==0,"spells":[]})
	for member in data.party: State.Gear.fit(member)
	data.inventory = {"item.herb":3,"item.magic_water":2,"item.antidote_herb":1,"item.return_feather":1}
func heal_party() -> void:
	for p in data.party: p.hp=p.max_hp; p.mp=p.max_mp
# A level up raises the maximum and adds the same amount to the current value, so damage already taken stays
# (slice 3.21: it used to refill HP and MP, which in the first cave happened after almost every battle).
# Someone who has fallen stays down until rest.
# Returns one report for each member with the hero who went up (however many levels): {"name", "level", "gains"}, in
# party order. The caller shows them (main.show_level_ups). Everyone gets the experience, also a companion who is away
# (the free period), so they come back at the hero's level.
func grant_exp(amount: int) -> Array:
	var reports: Array = []
	for i in range(data.party.size()):
		var p: Dictionary = data.party[i]
		var level_before := int(p.level)
		var before := LevelUp.snapshot(p)
		_gain_exp(p, amount)
		if int(p.level)>level_before and data.is_present(i):
			reports.append({"name":str(p.name),"level":int(p.level),"gains":LevelUp.gains(before, LevelUp.snapshot(p))})
	return reports
# Slice 3.37: the companions who are below `level` are brought up to it when they come back (the assembly), by the
# experience they are short of, so they grow exactly as by levelling up; then they are fully restored. Nobody is ever
# lowered, and the hero is left alone. Returns reports like grant_exp.
func raise_companions(level: int) -> Array:
	return _raise(range(1, data.party.size()), level)
# Slice 3.52: the same for the hero alone, on the way back from the holidays (the departure event).
func raise_hero(level: int) -> Array:
	return _raise(range(0, mini(1, data.party.size())), level)
# 2026-12-10 (Chiba): coming back from the holidays, everyone gains the same number of levels, each
# counted from their own current level (the departure event now uses this instead of raise_hero).
func raise_party_add(add_levels: int) -> Array:
	var reports: Array = []
	for i in range(data.party.size()):
		reports.append_array(_raise([i], int(data.party[i].level) + add_levels))
	return reports
func _raise(members: Array, level: int) -> Array:
	var reports: Array = []
	for i in members:
		var p: Dictionary = data.party[i]
		if int(p.level) >= level: continue
		var before := LevelUp.snapshot(p)
		var short := -int(p.exp)
		for l in range(int(p.level), level): short += l * 20
		_gain_exp(p, short)
		p.hp = p.max_hp; p.mp = p.max_mp
		reports.append({"name":str(p.name),"level":int(p.level),"gains":LevelUp.gains(before, LevelUp.snapshot(p))})
	return reports
# The one growth path: experience in, levels and stats up.
func _gain_exp(p: Dictionary, amount: int) -> void:
	p.exp += amount
	while p.exp >= int(p.level)*20:
		p["magic"] = State.magic_of(p) + 1 # before the level changes: old saves derive it from the level
		p.exp -= int(p.level)*20
		p.level += 1
		p.max_hp += 4
		p.max_mp += 3
		p.attack += 1
		if p.level%2==0:
			p.mdef += 1
			p["speed"] = int(p.get("speed", 0)) + 1 # slice462: speed grows on the same even levels as magic defence
		if p.level%3==1:
			p.defense += 1
		if int(p.hp)>0:
			p.hp = int(p.hp) + 4
			p.mp = int(p.mp) + 3

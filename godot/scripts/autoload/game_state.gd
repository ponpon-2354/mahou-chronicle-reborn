extends Node
const State = preload("res://scripts/core/game_state.gd")
var data = State.new()
var started_at := 0.0
func _process(delta: float) -> void: data.playtime += delta
func new_game(names: Array, colors: Array, difficulty: String) -> void:
	data = State.new(); data.difficulty = difficulty; data.location = "school"; started_at = Time.get_ticks_msec() / 1000.0
	data.gold = 10
	for i in range(3): data.party.append({"id":"student.%d" % i,"name":names[i],"color":colors[i],"level":1,"exp":0,"hp":100,"max_hp":100,"mp":40,"max_mp":40,"attack":12,"defense":4,"speed":10-i,"mdef":4,"joined":i==0,"spells":[]})
	data.inventory = {"item.herb":3,"item.magic_water":2,"item.antidote_herb":1,"item.return_feather":1}
func heal_party() -> void:
	for p in data.party: p.hp=p.max_hp; p.mp=p.max_mp
func grant_exp(amount: int) -> void:
	for p in data.party:
		p.exp += amount
		while p.exp >= int(p.level)*20:
			p.exp -= int(p.level)*20
			p.level += 1
			p.max_hp += 8
			p.max_mp += 3
			p.attack += 1
			if p.level%2==0:
				p.mdef += 1
			p.defense += 1
			p.hp=p.max_hp
			p.mp=p.max_mp

extends RefCounted
# What a level up changed (slice 3.25). The amounts are measured: the stats before the experience against the stats
# after it, so the message stays true when the growth rules change.

const State = preload("res://scripts/core/game_state.gd")
# [key, name on screen], in the order shown.
const STATS := [["max_hp", "さいだいHP"], ["max_mp", "さいだいMP"], ["attack", "こうげき"], ["defense", "ぼうぎょ"], ["mdef", "まほうぼうぎょ"], ["magic", "まりょく"], ["speed", "すばやさ"]]
# Stats on one line of the conversation window, so that every stat fits its three lines with the headline.
const PER_LINE := 3

static func snapshot(member: Dictionary) -> Dictionary:
	var result := {}
	for stat in STATS:
		result[stat[0]] = State.magic_of(member) if stat[0] == "magic" else int(member.get(stat[0], 0))
	return result

# Only the stats that went up: {key: amount}.
static func gains(before: Dictionary, after: Dictionary) -> Dictionary:
	var result := {}
	for stat in STATS:
		var amount := int(after[stat[0]]) - int(before[stat[0]])
		if amount > 0: result[stat[0]] = amount
	return result

# report: {"name", "level", "gains"}
static func message(report: Dictionary) -> String:
	var text := "%sは レベル%dに あがった！" % [report.name, report.level]
	var shown := 0
	for stat in STATS:
		if not report.gains.has(stat[0]): continue
		text += ("\n" if shown % PER_LINE == 0 else "　") + "%s +%d" % [stat[1], report.gains[stat[0]]]
		shown += 1
	return text

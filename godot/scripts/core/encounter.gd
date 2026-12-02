extends RefCounted
# Slice 3.40: who comes out of a random encounter, and how strong. The lists are data/maps/encounters.json;
# data/maps/encounter_groups.json says, per area, how likely 1 / 2 / ... enemies are ("sizes") and what is added
# to the enemies of that place ("attack", "hp"). An area without an entry gives one enemy as it is in the data.

# Each member is drawn on its own, so a group may be of one kind or mixed.
static func roll(list: Array, group: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	if list.is_empty(): return out
	var sizes: Array = group.get("sizes", [1.0])
	var pick := rng.randf()
	var count := 1
	for i in range(sizes.size()):
		count = i + 1
		pick -= float(sizes[i])
		if pick < 0.0: break
	for i in range(count): out.append(list[rng.randi_range(0, list.size() - 1)])
	return out

# The enemy of the data, made as strong as the place makes it.
static func strengthen(actor: Dictionary, group: Dictionary) -> void:
	actor["attack"] = int(actor.get("attack", 1)) + int(group.get("attack", 0))
	actor["hp"] = int(actor.get("hp", 1)) + int(group.get("hp", 0))

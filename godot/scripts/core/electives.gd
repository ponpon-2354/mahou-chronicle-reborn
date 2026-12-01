extends RefCounted
# Slice 3.23b: the hero's elective classes (docs/slice323-design.md 3). Pure functions over the flags: the number
# taken is never saved. The events are data/events/elective_<id>.json and set ch01.elective_<id>.

const LIMIT := 6
# id -> the teacher who gives the class (and is therefore not in the lab while it is still to be taken)
const TEACHERS := {"element": "npc.t02", "summon": "npc.t06", "barrier": "npc.t08", "alchemy": "npc.t10",
	"potion": "npc.t12", "stars": "npc.t14", "illusion": "npc.t16", "craft": "npc.t18"}

static func count(flags: Dictionary) -> int:
	return TEACHERS.keys().filter(func(id): return flags.get("ch01.elective_" + id, false)).size()

static func free_period(flags: Dictionary) -> bool:
	return bool(flags.get("ch01.free_started", false)) and not flags.get("ch01.exam_announced", false)

static func offered(id: String, flags: Dictionary) -> bool:
	return free_period(flags) and not flags.get("ch01.elective_" + id, false) and count(flags) < LIMIT

static func away_teachers(flags: Dictionary) -> Array:
	if not free_period(flags): return []
	return TEACHERS.keys().filter(func(id): return not flags.get("ch01.elective_" + id, false)).map(func(id): return TEACHERS[id])

# Text keys for the companion events that the class just taken has opened (design 6: the first after 1 class,
# the second after 3 once the first is done).
static func notices(flags: Dictionary) -> Array:
	var taken := count(flags)
	var out: Array = []
	for who in ["ben", "chloe"]:
		var first: bool = flags.get("ch01.%s_ev1" % who, false)
		if taken == 1 and not first: out.append("elective.notice.%s1" % who)
		elif taken == 3 and first and not flags.get("ch01.%s_ev2" % who, false): out.append("elective.notice.%s2" % who)
	return out

# The same for the end of a companion's first event: with 3 classes already taken the second one is open at once,
# and no later class would announce it ("" = nothing to announce).
static func follow_up(who: String, flags: Dictionary) -> String:
	if count(flags) < 3 or not flags.get("ch01.%s_ev1" % who, false) or flags.get("ch01.%s_ev2" % who, false): return ""
	return "elective.notice.%s2" % who

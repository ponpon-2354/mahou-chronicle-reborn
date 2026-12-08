extends RefCounted
# Slice 3.28: the hero's elective classes. In each classroom of the free period the hero picks one spell of its
# field. Pure functions over the flags and the hero's spells: the number taken is never saved. Each spell has its own
# flag; the eight classes of the old fixed system keep their flag names, so old saves count without a migration.
# Slice 3.30: Heal is not an elective (all three learn it in the second lesson). A 3.28 save that took it keeps the
# spell, and that class no longer counts toward the limit.

const LIMIT := 8
# Slice 3.46: the second term has two places of its own, counted by these flags and not by the spells' flags, so that
# the first term's count stays as it was. With both taken, READY_FLAG is set.
const TERM2_FLAGS := ["ch01.term2_class1", "ch01.term2_class2"]
const READY_FLAG := "ch01.term2_ready"
# field -> [classroom, the teacher who gives it (away from the lab in the free period), name in the talk window, subject].
# The lesson scripts are data/events/elective_<field>.json. Summoning (cls_03) has no spell to teach.
const FIELDS := {
	"element": ["cls_01", "npc.t02", "イリス先生", "元素魔法"],
	"healing": ["cls_02", "npc.t04", "ポーラ先生", "治癒術"],
	"barrier": ["cls_04", "npc.t08", "ダリア先生", "結界防護"],
	"alchemy": ["cls_05", "npc.t10", "フェリクス先生", "変成錬金"],
	"potion": ["cls_06", "npc.t12", "ハンナ先生", "魔法薬"],
	"stars": ["cls_07", "npc.t14", "ノルン先生", "占星予知"],
	"illusion": ["cls_08", "npc.t16", "エミール先生", "幻影精神"],
	"craft": ["cls_09", "npc.t18", "ガンツ先生", "魔導具工学"]}
# spell -> [field, flag set when taken as an elective, spell to know first ("" = none)]. Listed in menu order.
# tools/validate.py reads the spell ids and flags from these lines.
const SPELLS := {
	"spell.fire_1": ["element", "ch01.elective_fire", ""],
	"spell.aqua": ["element", "ch01.elective_element", ""],
	"spell.ice_needle": ["element", "ch01.elective_ice", ""],
	"spell.wind_bird": ["element", "ch01.elective_summon", ""],
	"spell.thunder": ["element", "ch01.elective_thunder", ""],
	"spell.heal_circle": ["healing", "ch01.elective_heal_circle", "spell.heal"],
	"spell.antidote": ["healing", "ch01.elective_antidote", "spell.heal"],
	"spell.shield": ["barrier", "ch01.elective_barrier", ""],
	"spell.protect": ["barrier", "ch01.elective_protect", "spell.shield"],
	"spell.barrier": ["barrier", "ch01.elective_barrier_spell", ""],
	"spell.multi_barrier": ["barrier", "ch01.elective_multi_barrier", "spell.barrier"],
	"spell.boost": ["craft", "ch01.elective_craft", ""],
	"spell.multi_boost": ["craft", "ch01.elective_multi_boost", "spell.boost"],
	"spell.mirage": ["illusion", "ch01.elective_illusion", ""],
	"spell.slow": ["illusion", "ch01.elective_slow", ""],
	"spell.power_down": ["illusion", "ch01.elective_power_down", ""],
	"spell.soften": ["alchemy", "ch01.elective_alchemy", ""],
	"spell.armor_break": ["alchemy", "ch01.elective_armor_break", ""],
	"spell.mana_share": ["potion", "ch01.elective_potion", ""],
	"spell.foresight": ["stars", "ch01.elective_stars", ""]}

# Slice 4.28 (Chiba's rule): the companions learn the same number of spells as the hero, at the same
# timings, and under the same ordering rule -- a multi spell only once its base spell is known (Ben's
# yard event used to hand him Multi-Shield with no Shield). Each companion has their own list, in the
# order they study it; the spells their events teach sit in the list at the place the event reaches.
# Whenever anyone learns a spell, sync_companions tops each companion up to the hero's elective count
# from this list (never unlearning, and a spell whose prerequisite is missing is passed over).
const COMPANION_SPELLS := {
	1: ["spell.shield", "spell.antidote", "spell.boost", "spell.protect", "spell.heal_circle", "spell.multi_boost", "spell.barrier", "spell.multi_barrier", "spell.mana_share", "spell.foresight", "spell.fire_1"],
	2: ["spell.ice_needle", "spell.slow", "spell.power_down", "spell.armor_break", "spell.thunder", "spell.mirage", "spell.soften", "spell.fire_1", "spell.aqua", "spell.wind_bird"]}

static func sync_companions(party: Array) -> void:
	if party.size() < 3: return
	var target := 0
	for id in SPELLS.keys():
		if party[0].spells.has(id): target += 1
	for member in [1, 2]:
		var known: Array = party[member].spells
		var have := 0
		for id in COMPANION_SPELLS[member]:
			if known.has(id): have += 1
		for id in COMPANION_SPELLS[member]:
			if have >= target: break
			if known.has(id): continue
			var pre := str(SPELLS[id][2])
			if pre != "" and not known.has(pre): continue
			known.append(id)
			have += 1

static func flag_of(spell: String) -> String:
	return str(SPELLS[spell][1])

static func count(flags: Dictionary) -> int:
	return SPELLS.keys().filter(func(id): return flags.get(flag_of(id), false)).size()

static func free_period(flags: Dictionary) -> bool:
	return bool(flags.get("ch01.free_started", false)) and not flags.get("ch01.exam_announced", false)

static func term2(flags: Dictionary) -> bool:
	return bool(flags.get("ch01.second_term", false)) and not flags.get(READY_FLAG, false)

# Classrooms hold electives: the free period of the first term, or the second term until both places are taken.
static func open(flags: Dictionary) -> bool:
	return term2(flags) or free_period(flags)

static func limit(flags: Dictionary) -> int:
	return TERM2_FLAGS.size() if flags.get("ch01.second_term", false) else LIMIT

# How many places of the current term are taken.
static func taken(flags: Dictionary) -> int:
	return TERM2_FLAGS.filter(func(f): return flags.get(f, false)).size() if flags.get("ch01.second_term", false) else count(flags)

# Slice 3.46/3.49: the hero goes alone from the report of the golem exam through the second-term free period.
# Companions are present only during the year-end exam attempt.
static func solo_term(flags: Dictionary) -> bool:
	return bool(flags.get("ch01.report_done", false)) and not bool(flags.get("ch01.year_end_exam_active", false))

# The spells of a field that can be picked now: not known, not taken, and what has to come first is known.
# The limit is not looked at here. The flag is looked at too: before slice 3.27 a class taught a spell that has
# since been replaced, and taking that flag again would not count.
static func available(field: String, flags: Dictionary, known: Array) -> Array:
	# In the second term only what the hero does not know matters (an old class flag does not close a spell).
	var later := bool(flags.get("ch01.second_term", false))
	return SPELLS.keys().filter(func(id): return SPELLS[id][0] == field and not known.has(id) \
		and (later or not flags.get(flag_of(id), false)) and (SPELLS[id][2] == "" or known.has(SPELLS[id][2])))

# The teachers who are on classroom duty, not in their labs.
static func away_teachers(flags: Dictionary) -> Array:
	return FIELDS.values().map(func(f): return f[1]) if open(flags) else []

# Text keys for the companion events that the class just taken has opened (design 6: the first after 1 class,
# the second after 3 once the first is done).
static func notices(flags: Dictionary) -> Array:
	var out: Array = []
	if flags.get("ch01.second_term", false): return out # the companion events belong to the first term
	var taken := count(flags)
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

extends Node2D
# Small spell effects drawn in code. They work in any canvas space: the field map (lesson, ceremony) and the
# battle stage, which draw a spell with the same functions here. Each one frees itself; the returned tween finishes with it.
const SELF := "res://scripts/ui/spell_fx.gd"
const SECONDS := {"fireball": 0.8, "fireball3": 0.8, "iceball": 0.8, "windblade": 0.8, "waterball": 0.8, "mana": 0.8, "lights": 2.2, "smoke": 0.8, "heal": 1.2, "aura": 1.1, "thunder": 0.8,
	"claw": 0.5,
	"burst": 0.8, "shape": 1.3, "ring": 1.4}
# The aura of a stat change: raised is warm and rises, lowered is cool and sinks. A negative strength lowers.
# Colours: glow, rings, lights.
const AURA_UP := [Color(1.0, 0.62, 0.12), Color(1.0, 0.8, 0.3), Color(1.0, 0.95, 0.65)]
const AURA_DOWN := [Color(0.25, 0.45, 1.0), Color(0.45, 0.7, 1.0), Color(0.82, 0.92, 1.0)]
# The stat spells of the battle share the aura; each has its own colours (glow, rings, lights). A raising one still
# rises and a lowering one sinks. "ward" adds a barrier around the target; every lowering spell dims it first.
const SPELL_AURAS := {
	"spell.boost": {"colors": [Color(0.75, 0.3, 1.0), Color(0.85, 0.5, 1.0), Color(1.0, 0.88, 1.0)]},
	"spell.multi_boost": {"colors": [Color(1.0, 0.3, 0.65), Color(1.0, 0.55, 0.8), Color(1.0, 0.9, 0.95)]},
	"spell.shield": {"colors": [Color(0.2, 0.8, 0.95), Color(0.45, 0.95, 1.0), Color(0.9, 1.0, 1.0)], "ward": true},
	"spell.foresight": {"colors": [Color(0.55, 1.0, 0.2), Color(0.75, 1.0, 0.4), Color(0.96, 1.0, 0.82)]},
	"spell.protect": {"colors": [Color(1.0, 0.62, 0.12), Color(1.0, 0.8, 0.3), Color(1.0, 0.95, 0.65)], "ward": true},
	"spell.barrier": {"colors": [Color(0.55, 0.6, 1.0), Color(0.7, 0.75, 1.0), Color(0.93, 0.95, 1.0)], "ward": true},
	"spell.multi_barrier": {"colors": [Color(0.75, 0.5, 1.0), Color(0.85, 0.7, 1.0), Color(0.98, 0.93, 1.0)], "ward": true},
	"spell.soften": {"colors": [Color(0.75, 0.15, 0.2), Color(1.0, 0.38, 0.35), Color(1.0, 0.75, 0.7)]},
	"spell.mirage": {"colors": [Color(0.5, 0.5, 0.65), Color(0.74, 0.72, 0.9), Color(0.93, 0.92, 1.0)]},
	"spell.slow": {"colors": [Color(0.2, 0.35, 0.9), Color(0.4, 0.62, 1.0), Color(0.8, 0.9, 1.0)]},
	"spell.power_down": {"colors": [Color(0.55, 0.1, 0.6), Color(0.84, 0.3, 0.9), Color(0.96, 0.76, 1.0)]},
	"spell.armor_break": {"colors": [Color(0.05, 0.52, 0.45), Color(0.2, 0.82, 0.68), Color(0.74, 1.0, 0.92)]}}

# Slice 3.33: the looks of the elective lessons, named as "effect:look"; since slice 3.42 the battle uses them too. burst: ring, debris, flash colours and the mark the blow leaves on the target.
const LESSON := {
	"fire": {"colors": [Color(1.0, 0.5, 0.12), Color(1.0, 0.78, 0.25), Color(1.0, 0.97, 0.75)], "mark": "scorch"},
	"aqua": {"colors": [Color(0.2, 0.55, 1.0), Color(0.55, 0.82, 1.0), Color(0.9, 0.98, 1.0)], "mark": "puddle"},
	"ice": {"colors": [Color(0.55, 0.85, 1.0), Color(0.85, 0.97, 1.0), Color(1.0, 1.0, 1.0)], "mark": "frost"},
	"wind": {"colors": [Color(0.4, 0.95, 0.65), Color(0.85, 1.0, 0.92), Color(1.0, 1.0, 1.0)], "mark": "cut"},
	"thunder": {"colors": [Color(1.0, 0.9, 0.25), Color(0.7, 0.85, 1.0), Color(1.0, 1.0, 0.9)], "afterglow": true},
	"heal_circle": {"colors": [Color(0.3, 0.95, 0.5), Color(0.7, 1.0, 0.75), Color(0.95, 1.0, 0.9)]}}

# Slice 3.42: what each spell looks like, in "effect" / "effect:look" parts joined by "+". The lessons name the same
# parts in data/events/elective_*.json (tests/drive_slice342.gd keeps the two alike); the battle looks them up here.
# A stat spell not listed has its aura, and its shape when it has colours of its own (SPELL_AURAS).
const CASTS := {
	"spell.fire_1": "fireball+burst:fire", "spell.fire_2": "fireball3+burst:fire", "spell.aqua": "waterball+burst:aqua",
	"spell.ice_needle": "iceball+burst:ice", "spell.wind_bird": "windblade+burst:wind", "spell.thunder": "thunder:thunder",
	"spell.heal": "heal", "spell.heal_high": "heal", "spell.heal_circle": "ring:heal_circle", "spell.mana_share": "mana"}
# A cast with no spell id (an enemy's fire) looks like the first spell of its element.
const ELEMENT_SPELLS := {"fire": "spell.fire_1", "water": "spell.aqua", "ice": "spell.ice_needle", "wind": "spell.wind_bird", "thunder": "spell.thunder"}

# Slice 3.51: the sound of an attack spell's blow, by element (AudioManager.SPELL_HIT). Keys are spell ids, the same as
# CASTS. A cast with no spell id uses its element's spell, as cast_of does. Healing and stat spells have no entry.
const SPELL_HIT_SE := {"spell.fire_1": "fire", "spell.fire_2": "fire", "spell.hellfire": "fire", "spell.aqua": "aqua",
	"spell.ice_needle": "ice", "spell.wind_bird": "wind", "spell.thunder": "thunder"}

static func hit_se_of(spell: String, element := "") -> String:
	if spell != "": return SPELL_HIT_SE.get(spell, "")
	return SPELL_HIT_SE.get(ELEMENT_SPELLS.get(element, ""), "")

static func cast_of(spell: String, element := "") -> String:
	if CASTS.has(spell): return CASTS[spell]
	if SPELL_AURAS.has(spell): return "aura:%s+shape:%s" % [spell, spell]
	return CASTS.get(ELEMENT_SPELLS.get(element, ""), "")

# "fireball+burst:fire" -> [["fireball", ""], ["burst", "fire"]]
static func parts(effect: String) -> Array:
	return Array(effect.split("+", false)).map(func(p): return [p.get_slice(":", 0), p.get_slice(":", 1) if p.contains(":") else ""])

# The jolt of a blow on a screen without a camera (the battle stage).
static func shake(node: Control, strength := 4.0, count := 6) -> void:
	var tween := node.create_tween()
	for i in range(count): tween.tween_property(node, "position", Vector2(randf_range(-1.0, 1.0), randf_range(-0.7, 0.7)) * strength * (1.0 - float(i) / count), 0.04)
	tween.tween_property(node, "position", Vector2.ZERO, 0.04)

const IMPACT := 0.7 # share of the fireball's time at which the ball reaches its target
# The thrown spells share one shape; only the colours differ: trail, glow, body, core, burst, sparks.
const BALLS := {
	"fireball": [Color(1.0, 0.45, 0.1), Color(1.0, 0.35, 0.05), Color(1.0, 0.6, 0.1), Color(1.0, 0.95, 0.6), Color(1.0, 0.55, 0.1), Color(1.0, 0.8, 0.25)],
	"iceball": [Color(0.45, 0.75, 1.0), Color(0.35, 0.65, 1.0), Color(0.65, 0.9, 1.0), Color(0.95, 1.0, 1.0), Color(0.55, 0.82, 1.0), Color(0.82, 0.96, 1.0)],
	"waterball": [Color(0.15, 0.4, 0.95), Color(0.1, 0.3, 0.9), Color(0.2, 0.55, 1.0), Color(0.75, 0.92, 1.0), Color(0.2, 0.5, 1.0), Color(0.5, 0.78, 1.0)]}

var kind := "fireball"
var from := Vector2.ZERO
var to := Vector2.ZERO
var power := 1.0
var spell := ""
var look: Dictionary = {} # an entry of SPELL_AURAS; empty: the plain aura
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

static func play(parent: Node, effect: String, start: Vector2, goal: Vector2, strength := 1.0, seconds := -1.0, spell := "", lag := 0.0, tail := -1.0) -> Tween:
	var fx: Node2D = load(SELF).new()
	fx.name = "SpellFx"
	fx.kind = effect; fx.from = start; fx.to = goal; fx.power = strength
	fx.look = SPELL_AURAS.get(spell, LESSON.get(spell, {}))
	fx.spell = spell
	fx.z_index = 20
	parent.add_child(fx)
	var tween := fx.create_tween()
	if lag > 0.0: # a bolt that waits its turn
		fx.visible = false
		tween.tween_interval(lag)
		tween.tween_callback(fx.set_visible.bind(true))
	var length := seconds if seconds > 0.0 else float(SECONDS.get(effect, 0.8))
	if tail > 0.0: # the blow lands when it would anyway; what follows it takes `tail` seconds
		tween.tween_property(fx, "progress", IMPACT, length * IMPACT)
		tween.tween_property(fx, "progress", 1.0, tail)
	else:
		tween.tween_property(fx, "progress", 1.0, length)
	tween.tween_callback(fx.queue_free)
	return tween

func _draw() -> void:
	match kind:
		"fireball", "iceball", "waterball": _draw_ball()
		"fireball3": _draw_volley()
		"windblade": _draw_wind()
		"mana": _draw_mana()
		"thunder": _draw_thunder()
		"hellfire": _draw_hellfire()
		"claw": _draw_claw()
		"lights": _draw_lights()
		"smoke": _draw_smoke()
		"heal": _draw_heal()
		"aura": _draw_aura()
		"burst": _draw_burst()
		"shape": _draw_shape()
		"ring": _draw_ring()

# The ball gathers at the caster, flies to the target (first 70%) and bursts there.
func _draw_ball() -> void:
	var c: Array = BALLS[kind]
	if progress < IMPACT:
		var t := _flight()
		_draw_thrown(c, func(at_t: float): return from.lerp(to, at_t), t)
	else:
		_draw_splash(c)

# Slice 3.52, Fira: three balls the size of Fire's, thrown at once side by side; they close in only at the end and
# all reach the target at IMPACT. It works from any caster to any target (an enemy's cast flies down to the party).
const VOLLEY := 3
const VOLLEY_SPREAD := 18.0
static func volley_point(start: Vector2, goal: Vector2, t: float, index: int, strength: float) -> Vector2:
	var side := (goal - start).orthogonal().normalized()
	var spread := (VOLLEY_SPREAD + 10.0 * sin(t * PI)) * (1.0 - pow(t, 4.0))
	return start.lerp(goal, t) + side * (index - 1) * spread * strength

func _draw_volley() -> void:
	var c: Array = BALLS.fireball
	if progress < IMPACT:
		for i in range(VOLLEY): _draw_thrown(c, func(at_t: float): return volley_point(from, to, at_t, i, power), _flight())
	else:
		_draw_splash(c)

func _flight() -> float:
	return clampf((progress - 0.15) / (IMPACT - 0.15), 0.0, 1.0)

# One ball with its trail at `t` of the way along `path`.
func _draw_thrown(c: Array, path: Callable, t: float) -> void:
	var grow := clampf(progress / 0.15, 0.2, 1.0) * power
	for i in range(5, 0, -1):
		var back: Vector2 = path.call(maxf(0.0, t - 0.05 * i))
		draw_circle(back + Vector2(0, sin(progress * 60.0 + i) * 1.5), (4.0 - i * 0.6) * grow, Color(c[0], 0.6 - i * 0.09))
	var at: Vector2 = path.call(t)
	draw_circle(at, 7.0 * grow, Color(c[1], 0.45))
	draw_circle(at, 4.5 * grow, c[2])
	draw_circle(at, 2.2 * grow, c[3])

func _draw_splash(c: Array) -> void:
	var t := (progress - IMPACT) / (1.0 - IMPACT)
	var fade := 1.0 - t
	draw_circle(to, (5.0 + 8.0 * t) * power, Color(c[4], 0.5 * fade))
	for i in range(10):
		var d := Vector2.from_angle(TAU * i / 10.0)
		var fall := Vector2(0, 16.0 * t * t * power) if kind == "waterball" else Vector2.ZERO # drops splash and fall
		draw_circle(to + d * (4.0 + 18.0 * t) * power + fall, 2.5 * fade * power, Color(c[5], fade))
	if kind == "waterball": # a crown of water and a ripple spreading under it
		for i in range(7):
			var way := (i - 3) / 3.0
			var drop := to + Vector2(way * 20.0 * t, -(26.0 - 10.0 * absf(way)) * sin(t * PI * 0.9) + 6.0) * power
			draw_line(to + Vector2(way * 5.0, 6.0) * power, drop, Color(c[2], 0.8 * fade), 2.6 * power)
			draw_circle(drop, 2.8 * power, Color(c[3], fade))
		draw_set_transform(to + Vector2(0, 8.0) * power, 0.0, Vector2(1.0, 0.35))
		draw_arc(Vector2.ZERO, (6.0 + 16.0 * t) * power, 0.0, TAU, 28, Color(c[5], fade), 2.0 * power)
		draw_set_transform(Vector2.ZERO)

# Wind: three crescent blades spin from the caster to the target; there a whirlwind rises and two cuts cross.
func _draw_wind() -> void:
	var pale := Color(0.9, 1.0, 0.95)
	var green := Color(0.4, 0.95, 0.65)
	if progress < IMPACT:
		var side := (to - from).orthogonal().normalized()
		for i in range(3):
			var t := clampf((progress - 0.1 - 0.07 * i) / (IMPACT - 0.24), 0.0, 1.0)
			if t <= 0.0: continue
			var at := from.lerp(to, t) + side * (i - 1) * 14.0 * sin(t * PI) * power
			var turn := progress * 38.0 + i * 2.1
			draw_arc(at, 7.0 * power, turn, turn + 3.4, 14, Color(green, 0.7), 3.5 * power)
			draw_arc(at, 7.6 * power, turn + 0.4, turn + 3.0, 14, pale, 1.2 * power)
	else:
		var t := (progress - IMPACT) / (1.0 - IMPACT)
		var fade := clampf((1.0 - t) * 1.6, 0.0, 1.0)
		draw_circle(to, (12.0 + 8.0 * t) * power, Color(green, 0.35 * fade))
		for i in range(5): # a funnel: narrow at the feet, wide at the top
			var turn := t * 14.0 + i * 1.7
			draw_set_transform(to + Vector2(sin(turn) * 2.0, 12.0 - 7.0 * i) * power, 0.0, Vector2(1.0, 0.45))
			draw_arc(Vector2.ZERO, (6.0 + 3.5 * i) * power, turn, turn + 4.4, 22, Color(0.05, 0.5, 0.3, 0.85 * fade), 5.0 * power)
			draw_arc(Vector2.ZERO, (6.0 + 3.5 * i) * power, turn, turn + 4.4, 22, Color(pale if i % 2 == 0 else green, fade), 2.8 * power)
			draw_set_transform(Vector2.ZERO)
		var cut := clampf(t * 2.5, 0.0, 1.0)
		for way in [-1.0, 1.0]:
			var head := Vector2(-16.0 * way, -14.0) * power
			draw_line(to + head, to + head.lerp(-head, cut), Color(pale, fade), 2.6 * power)

# Mana share: blue lights leave the caster in an arc and gather in the companion, where they arrive at IMPACT.
func _draw_mana() -> void:
	for i in range(14):
		var t := clampf((progress - 0.015 * i) / (IMPACT - 0.2), 0.0, 1.0)
		if t <= 0.0 or t >= 1.0: continue
		var lift := Vector2(0, -(26.0 + 14.0 * sin(i * 2.3)) * sin(t * PI)) * power * 0.7
		var at := from.lerp(to, t) + lift
		draw_circle(at, 3.0 * power, Color(0.25, 0.5, 1.0, 0.4))
		draw_circle(at, 1.4 * power, Color(0.82, 0.95, 1.0))
	var leaving := clampf((0.35 - progress) / 0.2, 0.0, 1.0)
	if leaving > 0.0: draw_circle(from, 9.0 * power, Color(0.3, 0.55, 1.0, 0.4 * leaving))
	if progress >= IMPACT - 0.15:
		var t := clampf((progress - IMPACT + 0.15) / (1.15 - IMPACT), 0.0, 1.0)
		draw_circle(to, 12.0 * power, Color(0.25, 0.5, 1.0, 0.4 * (1.0 - t)))
		draw_arc(to, (16.0 - 10.0 * t) * power, 0.0, TAU, 28, Color(0.7, 0.88, 1.0, 1.0 - t), 1.5 * power)

# Slice 3.41, Hellfire: the top of the fire spells, many times the size of Fire. A sun swells over the caster's hand
# (to HELL_CHARGE), comes down on the target (IMPACT) and bursts over the whole screen.
const HELL_CHARGE := 0.45
const HELL_RADIUS := 52.0
func _draw_hellfire() -> void:
	var held := from + Vector2(0, -44.0) * power
	if progress < IMPACT:
		var grow := clampf(progress / HELL_CHARGE, 0.05, 1.0)
		var t := clampf((progress - HELL_CHARGE) / (IMPACT - HELL_CHARGE), 0.0, 1.0)
		var at := held.lerp(to, t * t)
		var radius := HELL_RADIUS * grow * (1.0 + 0.25 * t) * power
		draw_rect(Rect2(0, 0, 480, 270), Color(0.12, 0.0, 0.0, 0.5 * grow)) # the world dims around it
		for i in range(8, 0, -1): # the tail
			var back := held.lerp(to, pow(maxf(0.0, t - 0.06 * i), 2.0))
			if t > 0.0: draw_circle(back, radius * (1.0 - i * 0.09), Color(1.0, 0.3, 0.02, 0.28))
		for i in range(18): # tongues of flame around the ball
			var turn := TAU * i / 18.0 + progress * 14.0
			var reach := radius * (1.22 + 0.22 * sin(progress * 70.0 + i * 2.3))
			draw_colored_polygon(PackedVector2Array([at + Vector2.from_angle(turn - 0.2) * radius * 0.9, at + Vector2.from_angle(turn + 0.5) * reach, at + Vector2.from_angle(turn + 0.2) * radius * 0.9]), Color(1.0, 0.35, 0.03, 0.9))
		draw_circle(at, radius * 1.18, Color(1.0, 0.18, 0.0, 0.4))
		draw_circle(at, radius, Color(0.95, 0.3, 0.02))
		draw_circle(at, radius * 0.76, Color(1.0, 0.58, 0.05))
		draw_circle(at, radius * 0.5, Color(1.0, 0.84, 0.22))
		draw_circle(at, radius * 0.26, Color(1.0, 0.98, 0.85))
		if t == 0.0: # sparks drawn in while it swells
			for i in range(24):
				var in_t := fposmod(progress * 5.0 + i * 0.618, 1.0)
				draw_circle(at + Vector2.from_angle(i * 2.4) * (radius + 46.0 * (1.0 - in_t)), 2.2, Color(1.0, 0.8, 0.3, in_t))
		return
	var t := (progress - IMPACT) / (1.0 - IMPACT)
	var fade := clampf((1.0 - t) * 1.6, 0.0, 1.0)
	var open := 1.0 - pow(1.0 - clampf(t * 2.2, 0.0, 1.0), 2.0)
	draw_rect(Rect2(0, 0, 480, 270), Color(1.0, 0.45, 0.05, 0.4 * fade))
	for i in range(9): # a wall of fire standing up from the ground
		var x := to.x + (i - 4) * 22.0 * open
		var tall := (130.0 - 18.0 * absf(i - 4)) * open * (0.85 + 0.15 * sin(t * 30.0 + i)) * power
		var base := Vector2(x, to.y + 46.0)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-16, 0), base + Vector2(0, -tall), base + Vector2(16, 0)]), Color(1.0, 0.3, 0.02, 0.75 * fade))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-8, 0), base + Vector2(0, -tall * 0.65), base + Vector2(8, 0)]), Color(1.0, 0.75, 0.15, 0.85 * fade))
	var radius := (50.0 + 80.0 * open) * power
	draw_circle(to, radius, Color(1.0, 0.22, 0.0, 0.45 * fade))
	draw_circle(to, radius * 0.7, Color(1.0, 0.55, 0.05, 0.65 * fade))
	draw_circle(to, radius * 0.42 * (1.0 - t * 0.5), Color(1.0, 0.9, 0.4, 0.85 * fade))
	for k in range(3):
		var spread := clampf(t * 1.8 - 0.22 * k, 0.0, 1.0)
		if spread > 0.0: draw_arc(to, 40.0 + 220.0 * spread, 0.0, TAU, 64, Color(1.0, 0.85, 0.4, 1.0 - spread), 6.0 * (1.0 - spread) + 1.0)
	for i in range(40):
		var way := Vector2.from_angle(i * 2.4)
		var at := to + way * (40.0 + 170.0 * fposmod(i * 0.37, 1.0)) * t + Vector2(0, 70.0 * t * t)
		draw_circle(at, 4.5 * fade, Color(1.0, 0.7 if i % 2 == 0 else 0.4, 0.1, fade))
	if t < 0.18: draw_rect(Rect2(0, 0, 480, 270), Color(1.0, 0.98, 0.9, 1.0 - t / 0.18)) # the flash of the blast

# Slice 3.41: three red claw marks torn across the target.
func _draw_claw() -> void:
	var cut := clampf(progress * 3.0, 0.0, 1.0)
	var fade := clampf((1.0 - progress) * 2.0, 0.0, 1.0)
	for i in range(3):
		var start := to + Vector2(-8.0 + 12.0 * i, -22.0) * power
		var end := start + Vector2(-18.0, 40.0) * cut * power
		draw_line(start, end, Color(0.9, 0.05, 0.1, fade), 4.0 * power)
		draw_line(start, end, Color(1.0, 0.9, 0.85, fade), 1.4 * power)

# A spark gathers at the caster; then a jagged bolt drops on the target and bursts there (same timing as a ball,
# so the blow lands at IMPACT).
func _draw_thunder() -> void:
	if progress < IMPACT:
		var gather := clampf(progress / 0.3, 0.2, 1.0) * clampf((IMPACT - progress) / 0.3, 0.0, 1.0)
		draw_circle(from, 7.0 * gather * power, Color(1.0, 0.9, 0.2, 0.45))
		draw_circle(from, 3.0 * gather * power, Color(1.0, 1.0, 0.85))
	var strike := clampf((progress - 0.45) / (IMPACT - 0.45), 0.0, 1.0)
	if strike <= 0.0: return
	var fade := clampf((1.0 - progress) / (1.0 - IMPACT), 0.0, 1.0)
	var top := to + Vector2(0, -70.0 * power)
	var points := PackedVector2Array([top])
	for i in range(1, 7):
		var t := strike * i / 6.0
		var side := 0.0 if i == 6 else (7.0 if i % 2 == 0 else -7.0) * power
		points.append(top.lerp(to, t) + Vector2(side, 0))
	draw_polyline(points, Color(1.0, 0.85, 0.15, 0.6 * fade), 5.0 * power)
	draw_polyline(points, Color(1.0, 1.0, 0.85, fade), 2.0 * power)
	if progress >= IMPACT and look.get("afterglow", false): # a lesson bolt leaves its light standing a while
		var held := (progress - IMPACT) / (1.0 - IMPACT)
		var glow := sqrt(maxf(0.0, 1.0 - held))
		draw_rect(Rect2(to + Vector2(-3.0, -62.0) * power, Vector2(6.0, 62.0) * power), Color(0.75, 0.88, 1.0, 0.28 * glow))
		draw_set_transform(to + Vector2(0, 6.0), 0.0, Vector2(1.0, 0.38))
		draw_circle(Vector2.ZERO, (14.0 + 6.0 * held) * power, Color(0.7, 0.85, 1.0, 0.35 * glow))
		draw_arc(Vector2.ZERO, (10.0 + 16.0 * held) * power, 0.0, TAU, 28, Color(1.0, 1.0, 0.85, 0.7 * glow), 2.0 * power)
		draw_set_transform(Vector2.ZERO)
	if progress >= IMPACT:
		var t := (progress - IMPACT) / (1.0 - IMPACT)
		draw_circle(to, (5.0 + 9.0 * t) * power, Color(1.0, 0.92, 0.3, 0.5 * fade))
		for i in range(8):
			var d := Vector2.from_angle(TAU * i / 8.0 + 0.4)
			draw_line(to + d * (5.0 + 12.0 * t) * power, to + d * (9.0 + 18.0 * t) * power, Color(1.0, 0.97, 0.6, fade), 1.5 * power)

# A flame at `from` that breaks into lights, which drift up and spread toward `to`.
func _draw_lights() -> void:
	var flame := clampf(progress / 0.2, 0.0, 1.0) * clampf((0.55 - progress) / 0.15, 0.0, 1.0)
	if flame > 0.0:
		var flicker := 1.0 + 0.12 * sin(progress * 90.0)
		draw_circle(from, 9.0 * flame * flicker, Color(1.0, 0.45, 0.05, 0.4))
		draw_circle(from, 5.0 * flame * flicker, Color(1.0, 0.7, 0.15))
		draw_circle(from + Vector2(0, -3) * flame, 2.5 * flame, Color(1.0, 0.97, 0.7))
	if progress <= 0.3: return
	var t := (progress - 0.3) / 0.7
	var fade := clampf((1.0 - t) * 2.0, 0.0, 1.0)
	for i in range(28):
		var side := (fposmod(i * 0.618, 1.0) - 0.5) * 2.0
		var reach := 0.4 + 0.6 * fposmod(i * 0.37, 1.0)
		var at := from + Vector2(side * 170.0 * t * reach + sin(t * 9.0 + i) * 4.0, (to.y - from.y) * t * reach - sin(t * PI) * 14.0)
		draw_circle(at, 3.0, Color(1.0, 0.75, 0.25, 0.3 * fade))
		draw_circle(at, 1.3, Color(1.0, 0.96, 0.7, fade))

# A failed spell: a few grey puffs rising from the wand.
func _draw_smoke() -> void:
	for i in range(4):
		var t := clampf(progress * 1.5 - i * 0.15, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0: continue
		draw_circle(from + Vector2(sin(i * 2.4) * 5.0 * t, -18.0 * t), 2.0 + 4.0 * t, Color(0.75, 0.75, 0.78, 0.8 * (1.0 - t)))

# Healing: a soft green glow on the target with small lights rising from it.
func _draw_heal() -> void:
	var fade := clampf(minf(progress / 0.2, (1.0 - progress) / 0.3), 0.0, 1.0)
	draw_circle(to, 11.0 * power, Color(0.35, 1.0, 0.5, 0.3 * fade))
	for i in range(12):
		var t := fposmod(progress * 1.6 + i * 0.618, 1.0)
		var at := to + Vector2((fposmod(i * 0.37, 1.0) - 0.5) * 20.0, 8.0 - 24.0 * t) * power
		var a := fade * (1.0 - t)
		draw_circle(at, 2.6 * power, Color(0.4, 1.0, 0.55, 0.35 * a))
		draw_circle(at, 1.2 * power, Color(0.9, 1.0, 0.85, a))

# Aura on the target: a soft glow, three flat rings that travel along the body and small streaks going the same
# way (up when raised, down when lowered).
func _draw_aura() -> void:
	var raised := power >= 0.0
	var c: Array = look.get("colors", AURA_UP if raised else AURA_DOWN)
	var size := absf(power)
	var way := -1.0 if raised else 1.0
	var fade := clampf(minf(progress / 0.15, (1.0 - progress) / 0.25), 0.0, 1.0)
	if not look.is_empty() and not raised: draw_circle(to, 16.0 * size, Color(0.03, 0.0, 0.08, 0.55 * fade))
	draw_circle(to, 12.0 * size, Color(c[0], 0.22 * fade))
	if look.get("ward", false):
		var hexagon := PackedVector2Array()
		for i in range(7): hexagon.append(to + Vector2.from_angle(TAU * i / 6.0 - PI / 2.0) * (16.0 + 5.0 * clampf(1.0 - progress / 0.25, 0.0, 1.0)) * size)
		draw_colored_polygon(hexagon.slice(0, 6), Color(c[0], 0.18 * fade))
		draw_polyline(hexagon, Color(c[2], 0.95 * fade), 1.5 * size)
	for i in range(3):
		var t := fposmod(progress * 1.5 + i / 3.0, 1.0)
		var a := fade * sin(t * PI)
		draw_set_transform(to + Vector2(0, way * (24.0 * t - 12.0)) * size, 0.0, Vector2(1.0, 0.35))
		draw_arc(Vector2.ZERO, 11.0 * size, 0.0, TAU, 24, Color(c[1], 0.9 * a), 2.0 * size)
		draw_set_transform(Vector2.ZERO)
	for i in range(10):
		var t := fposmod(progress * 1.8 + i * 0.618, 1.0)
		var at := to + Vector2((fposmod(i * 0.37, 1.0) - 0.5) * 24.0, way * (28.0 * t - 14.0)) * size
		var a := fade * (1.0 - t)
		draw_line(at, at - Vector2(0, way * 6.0) * size, Color(c[1], 0.6 * a), 1.0 * size)
		draw_circle(at, 1.3 * size, Color(c[2], a))

# --- Slice 3.33: lesson effects -------------------------------------------------------------------------------
# The blow of a thrown spell: a flash, shock rings along the floor, debris and a mark that stays on the target.
# It starts at IMPACT, so it plays together with a ball of the same length.
func _draw_burst() -> void:
	if progress < IMPACT: return
	var c: Array = look.get("colors", LESSON["fire"].colors)
	var t := (progress - IMPACT) / (1.0 - IMPACT)
	var fade := 1.0 - t
	if t < 0.35: draw_circle(to, (10.0 + 14.0 * t) * power, Color(c[2], 0.9 * (1.0 - t / 0.35)))
	for k in range(2):
		var spread := clampf(t * 1.4 - 0.18 * k, 0.0, 1.0)
		if spread <= 0.0: continue
		draw_set_transform(to + Vector2(0, 9.0 * power), 0.0, Vector2(1.0, 0.36))
		draw_arc(Vector2.ZERO, (6.0 + 30.0 * spread) * power, 0.0, TAU, 32, Color(c[0], 0.9 * (1.0 - spread)), 3.0 * power)
		draw_set_transform(Vector2.ZERO)
	for i in range(14):
		var way := Vector2.from_angle(TAU * i / 14.0 + 0.3)
		var speed := 14.0 + 22.0 * fposmod(i * 0.37, 1.0)
		var at := to + way * speed * t * power + Vector2(0, 26.0 * t * t * power)
		var bit := (1.5 + 1.5 * fposmod(i * 0.61, 1.0)) * power
		draw_rect(Rect2(at - Vector2(bit, bit) / 2.0, Vector2(bit, bit)), Color(c[1 if i % 2 == 0 else 0], fade))
	var mark: String = look.get("mark", "")
	var stay := clampf(fade * 1.6, 0.0, 1.0) # the mark outlasts the rest a little
	draw_set_transform(to + Vector2(0, 10.0 * power), 0.0, Vector2(1.0, 0.4))
	match mark:
		"scorch": draw_circle(Vector2.ZERO, 11.0 * power, Color(0.08, 0.04, 0.02, 0.6 * stay))
		"puddle": draw_circle(Vector2.ZERO, 13.0 * power * minf(1.0, t * 3.0), Color(c[0], 0.4 * stay))
		"frost":
			for i in range(6):
				var d := Vector2.from_angle(TAU * i / 6.0)
				draw_line(d * 3.0 * power, d * 15.0 * power, Color(c[2], stay), 1.6 * power)
		"cut":
			draw_line(Vector2(-14, -2) * power, Vector2(14, 2) * power, Color(c[2], stay), 1.8 * power)
	draw_set_transform(Vector2.ZERO)

# The healing circle: a green ring on the floor at the feet of the one healed, with a thread back to the caster that
# the others hang on, and petals of light rising from the whole ring at once.
func _draw_ring() -> void:
	var c: Array = look.get("colors", LESSON["heal_circle"].colors)
	var fade := clampf(minf(progress / 0.2, (1.0 - progress) / 0.3), 0.0, 1.0)
	var feet := to + Vector2(0, 9.0 * power)
	draw_line(from + Vector2(0, 9.0 * power), feet, Color(c[0], 0.55 * fade), 2.0 * power)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.38))
	var open := clampf(progress / 0.3, 0.0, 1.0)
	draw_circle(Vector2.ZERO, 19.0 * power * open, Color(c[0], 0.22 * fade))
	draw_arc(Vector2.ZERO, 19.0 * power * open, 0.0, TAU, 32, Color(c[1], 0.95 * fade), 2.4 * power)
	draw_arc(Vector2.ZERO, 12.0 * power * open, progress * 3.0, progress * 3.0 + 4.2, 24, Color(c[2], fade), 1.6 * power)
	draw_set_transform(Vector2.ZERO)
	for i in range(14):
		var t := fposmod(progress * 1.2 + i * 0.618, 1.0)
		var a := fade * sin(t * PI)
		var at := feet + Vector2(cos(i * 0.9) * 15.0, -30.0 * t - 2.0) * power
		draw_circle(at, 2.2 * power, Color(c[0], 0.4 * a))
		draw_circle(at, 1.1 * power, Color(c[2], a))

# Every stat spell has its own shape on top of the aura: the lesson shows what it does to the target.
func _draw_shape() -> void:
	var c: Array = look.get("colors", AURA_UP)
	var size := absf(power)
	var fade := clampf(minf(progress / 0.15, (1.0 - progress) / 0.25), 0.0, 1.0)
	match spell:
		"spell.boost": # one helix climbing the body, an arrow on top
			for i in range(16):
				var t := fposmod(progress * 1.3 + i / 16.0, 1.0)
				var turn := t * TAU * 2.0
				var at := to + Vector2(cos(turn) * 12.0, 10.0 - 40.0 * t) * size
				draw_circle(at, 2.0 * size, Color(c[2], fade * sin(t * PI)))
			var tip := to + Vector2(0, -34.0 - 4.0 * sin(progress * 14.0)) * size
			draw_polyline(PackedVector2Array([tip + Vector2(-6, 6) * size, tip, tip + Vector2(6, 6) * size]), Color(c[2], fade), 2.2 * size)
		"spell.multi_boost": # a pillar of light on each one, rising together
			var rise := clampf(progress / 0.35, 0.0, 1.0)
			draw_rect(Rect2(to + Vector2(-8.0, -44.0 * rise) * size, Vector2(16.0, 44.0 * rise) * size), Color(c[1], 0.3 * fade))
			draw_rect(Rect2(to + Vector2(-3.0, -48.0 * rise) * size, Vector2(6.0, 48.0 * rise) * size), Color(c[2], 0.7 * fade))
			for i in range(3):
				var t := fposmod(progress * 1.5 + i / 3.0, 1.0)
				draw_set_transform(to + Vector2(0, 8.0 - 36.0 * t) * size, 0.0, Vector2(1.0, 0.35))
				draw_arc(Vector2.ZERO, 12.0 * size, 0.0, TAU, 24, Color(c[2], 0.9 * fade * sin(t * PI)), 2.0 * size)
				draw_set_transform(Vector2.ZERO)
		"spell.shield": # one plate set in front of the target, turning edge-on
			var turn := progress * 5.0
			var plate := PackedVector2Array()
			for i in range(6): plate.append(to + Vector2(cos(TAU * i / 6.0) * 15.0 * absf(cos(turn)) , sin(TAU * i / 6.0) * 18.0) * size)
			draw_colored_polygon(plate, Color(c[0], 0.3 * fade))
			plate.append(plate[0])
			draw_polyline(plate, Color(c[2], fade), 2.0 * size)
		"spell.protect": # a dome over the whole party
			var grow := clampf(progress / 0.3, 0.0, 1.0)
			draw_arc(to + Vector2(0, 8.0 * size), 24.0 * size * grow, PI, TAU, 28, Color(c[2], fade), 2.4 * size)
			draw_arc(to + Vector2(0, 8.0 * size), 20.0 * size * grow, PI, TAU, 28, Color(c[0], 0.6 * fade), 6.0 * size)
			for i in range(5):
				var a := PI + PI * (i + 0.5) / 5.0
				draw_line(to + Vector2(0, 8.0 * size) + Vector2.from_angle(a) * 12.0 * size * grow, to + Vector2(0, 8.0 * size) + Vector2.from_angle(a) * 24.0 * size * grow, Color(c[1], 0.5 * fade), 1.0 * size)
		"spell.foresight": # speed lines tearing past, and the afterimages of a body already ahead
			for i in range(9):
				var t := fposmod(progress * 2.2 + i * 0.37, 1.0)
				var y := (fposmod(i * 0.43, 1.0) - 0.5) * 38.0
				draw_line(to + Vector2(-30.0 + 56.0 * t, y) * size, to + Vector2(-44.0 + 56.0 * t, y) * size, Color(c[2], 0.9 * fade * sin(t * PI)), 1.6 * size)
			for k in range(3):
				draw_set_transform(to + Vector2(-8.0 * k, 0), 0.0, Vector2(1.0, 1.0))
				draw_circle(Vector2(0, -8), 9.0 * size, Color(c[0], (0.28 - 0.08 * k) * fade))
				draw_set_transform(Vector2.ZERO)
		"spell.mirage": # flower shadows that blur and ripple away when something reaches for them
			for i in range(6):
				var at := to + Vector2.from_angle(TAU * i / 6.0 + progress * 1.5) * (14.0 + 5.0 * sin(progress * 8.0 + i)) * size
				for p in range(5):
					draw_circle(at + Vector2.from_angle(TAU * p / 5.0) * 3.0 * size, 2.0 * size, Color(c[1 if i % 2 == 0 else 2], 0.55 * fade))
				draw_circle(at, 1.4 * size, Color(1.0, 0.95, 0.7, 0.7 * fade))
			draw_set_transform(to + Vector2(0, 8.0 * size), 0.0, Vector2(1.0, 0.35))
			draw_arc(Vector2.ZERO, (6.0 + 22.0 * progress) * size, 0.0, TAU, 28, Color(c[2], 0.8 * fade * (1.0 - progress)), 1.6 * size)
			draw_set_transform(Vector2.ZERO)
		"spell.slow": # an hourglass over the target; the sand runs down and the whole thing is cool and still
			var top := to + Vector2(0, -34.0) * size
			draw_polyline(PackedVector2Array([top + Vector2(-9, -9) * size, top + Vector2(9, -9) * size, top + Vector2(-9, 9) * size, top + Vector2(9, 9) * size, top + Vector2(-9, -9) * size]), Color(c[2], fade), 1.6 * size)
			for i in range(6):
				var t := fposmod(progress * 1.1 + i / 6.0, 1.0)
				draw_circle(top + Vector2(0, -1.0 + 9.0 * t) * size, 1.2 * size, Color(c[2], fade * (1.0 - t)))
			draw_circle(top + Vector2(0, 8.0) * size, (2.0 + 4.0 * progress) * size, Color(c[1], 0.7 * fade))
		"spell.power_down": # rings shrinking down the body, arrows pointing down
			for i in range(3):
				var t := fposmod(progress * 1.4 + i / 3.0, 1.0)
				draw_set_transform(to + Vector2(0, -26.0 + 36.0 * t) * size, 0.0, Vector2(1.0, 0.35))
				draw_arc(Vector2.ZERO, (16.0 - 9.0 * t) * size, 0.0, TAU, 24, Color(c[1], 0.9 * fade * sin(t * PI)), 2.2 * size)
				draw_set_transform(Vector2.ZERO)
			for k in range(2):
				var at := to + Vector2((k - 0.5) * 20.0, -32.0 + 10.0 * fposmod(progress * 3.0 + k * 0.5, 1.0)) * size
				draw_polyline(PackedVector2Array([at + Vector2(-5, -4) * size, at + Vector2(0, 2) * size, at + Vector2(5, -4) * size]), Color(c[2], fade), 2.0 * size)
		"spell.soften": # cracks spreading over the surface
			var reach := clampf(progress / 0.55, 0.0, 1.0)
			for i in range(7):
				var d := Vector2.from_angle(TAU * i / 7.0 + 0.4)
				var mid := d * 9.0 * reach + d.orthogonal() * 3.0 * sin(i * 3.1)
				draw_polyline(PackedVector2Array([to + Vector2(0, -12) * size, to + Vector2(0, -12) * size + mid * size, to + Vector2(0, -12) * size + d * 17.0 * reach * size]), Color(c[1], fade), 1.8 * size)
		"spell.armor_break": # plates of armour split off and fall
			for i in range(6):
				var t := clampf((progress - 0.15 - 0.05 * i) / 0.6, 0.0, 1.0)
				var home := Vector2((i % 3 - 1) * 8.0, -22.0 + (i / 3) * 10.0)
				var at := to + (home + Vector2((i % 3 - 1) * 14.0 * t, 30.0 * t * t)) * size
				var turn := t * (2.0 + i)
				var plate := PackedVector2Array()
				for k in range(4): plate.append(at + Vector2.from_angle(turn + TAU * k / 4.0 + 0.8) * 5.0 * size)
				draw_colored_polygon(plate, Color(c[1], 0.8 * fade * (1.0 - t * 0.6)))
				plate.append(plate[0])
				draw_polyline(plate, Color(c[2], fade), 1.2 * size)

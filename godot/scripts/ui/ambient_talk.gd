extends Node
# NPC-to-NPC talk (ambient.md): scenes that play as a small bubble when the player stands near the host,
# voices heard while walking through an area, and talk to a participant in the conversation window.
# Nothing here changes flags, items or experience. Heard state lives in memory only (ambient.md 4-2).
const Story = preload("res://scripts/core/story.gd")
const DQWindow = preload("res://scripts/ui/dq_window.gd")
const NEAR_CELLS := 4
const FAR_CELLS := 7
const NEAR_SECONDS := 0.8
const VOICE_STEPS := 3
const VOICE_SECONDS := 1.5
const COOLDOWN_SECONDS := 1.5

var main: Node
var heard: Dictionary = {}
var talk_counts: Dictionary = {}
var prev_area := ""
var prev_visitors: Array = []
# The scene placed on the current map (empty when none) and the ids that answer to it.
var scene: Dictionary = {}
var member_ids: Array = []
var cooldown := 0.0
var near_time := 0.0
var entry_steps := 0
var entry_time := 0.0
var voice_started := false
# Playback of a bubble sequence: the id being heard, the lines left and the time left on this line.
var playing_id := ""
var queue: Array = []
var line_time := 0.0
var bubble: PanelContainer
var bubble_label: Label

func reset() -> void:
	heard.clear(); talk_counts.clear(); prev_area = ""; prev_visitors.clear()
	scene = {}; member_ids = []; stop()

# Called by the field map when it builds a map (events and battles rebuild it too).
func plan(area: String) -> Array:
	var result: Dictionary = Story.plan(area, GameState.data.flags, int(GameState.data.day), heard, prev_area, prev_visitors)
	prev_area = area
	prev_visitors = result.visitors
	scene = result.scene
	member_ids = Story.member_ids(scene) if not scene.is_empty() else []
	entry_steps = -1
	entry_time = 0.0
	voice_started = false
	stop()
	return result.entries

func scene_has(id: String) -> bool:
	return not scene.is_empty() and member_ids.has(id)

# Talking to a participant of the placed scene plays it in the conversation window (ambient.md 3-2).
func talk_to(id: String) -> bool:
	if not scene_has(id): return false
	var lines: Array = []
	for l in scene.lines:
		lines.append({"speaker": str(l.speaker), "text": DataDB.text(str(l.text_key))})
	var sid := str(scene.id)
	main.start_talk(lines, func(): heard[sid] = true)
	return true

# The next personal line of an NPC for the current stage: npc.<id>.<stage>.<n>, cycling (design 4-5).
func personal_key(id: String, st: String) -> String:
	var base := "%s.%s" % [id, st]
	var total := 0
	while DataDB.text("%s.%d" % [base, total + 1]) != "%s.%d" % [base, total + 1]: total += 1
	if total == 0: return ""
	var count: int = int(talk_counts.get(base, 0))
	talk_counts[base] = count + 1
	return "%s.%d" % [base, count % total + 1]

func update(delta: float) -> void:
	if cooldown > 0.0: cooldown = maxf(0.0, cooldown - delta)
	if not _allowed():
		stop(); return
	if playing_id != "":
		if not scene.is_empty() and playing_id == str(scene.id) and _distance_to_host() > FAR_CELLS:
			stop(); return
		line_time -= delta
		if line_time <= 0.0:
			if queue.is_empty():
				heard[playing_id] = true
				stop()
			else:
				_show_line(queue.pop_front())
		return
	entry_time += delta
	if entry_steps < 0: entry_steps = int(main.field_map.steps)
	# A scene in range comes first; a voice waits for it (ambient.md 3-5), otherwise the voice may play.
	if not scene.is_empty() and not heard.has(str(scene.id)) and _distance_to_host() <= NEAR_CELLS:
		near_time += delta
		if near_time >= NEAR_SECONDS: _start(str(scene.id), scene.lines)
		return
	near_time = 0.0
	if voice_started or entry_time < VOICE_SECONDS: return
	if int(main.field_map.steps) - entry_steps < VOICE_STEPS: return
	var voice: Dictionary = Story.voice_for(main.field_map.area_id, GameState.data.flags, heard)
	if voice.is_empty(): return
	voice_started = true
	_start(str(voice.id), voice.lines)

func stop() -> void:
	playing_id = ""
	queue.clear()
	near_time = 0.0
	if is_instance_valid(bubble): bubble.hide()

func _allowed() -> bool:
	if main.route_test or main.runner.active or main.dialogue_box != null or main.sleeping or main.field_transitioning: return false
	if not main.mock_return.is_empty() or cooldown > 0.0 or not is_instance_valid(main.field_map): return false
	return main.field_command == null or not main.field_command.is_open()

func _distance_to_host() -> int:
	if scene.is_empty(): return 999
	var host: Dictionary = scene.members[0]
	var cell: Array = host.cell
	var here: Vector2i = main.field_map.cell
	return maxi(absi(here.x - int(cell[0])), absi(here.y - int(cell[1])))

func _start(id: String, lines: Array) -> void:
	playing_id = id
	queue.clear()
	for l in lines: queue.append({"speaker": str(l.speaker), "text": DataDB.text(str(l.text_key))})
	if queue.is_empty():
		heard[id] = true; playing_id = ""; return
	_show_line(queue.pop_front())

func _show_line(line: Dictionary) -> void:
	_ensure_bubble()
	var text := str(line.text)
	var speaker := str(line.speaker)
	bubble_label.text = ("＊「%s」" % text) if speaker.is_empty() else "%s「%s」" % [speaker, text]
	bubble.show()
	line_time = clampf(1.2 + float(text.length()) * 0.08, 2.0, 4.5)

func _ensure_bubble() -> void:
	if is_instance_valid(bubble) and bubble.get_parent() == main.ui_layer: return
	bubble = DQWindow.box(main.ui_layer, Rect2(), 0.85)
	bubble.anchor_left = 0.15; bubble.anchor_right = 0.98; bubble.anchor_top = 0.015; bubble.anchor_bottom = 0.19
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble_label = Label.new()
	bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(bubble_label)
	bubble.hide()

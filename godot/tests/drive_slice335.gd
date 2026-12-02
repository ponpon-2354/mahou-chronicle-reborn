extends Node
# Slice 3.35: the morning line after sleeping follows the progress. xvfb-run -a godot --path godot res://tests/drive_slice335.tscn
var failures := 0
const Campus = preload("res://scripts/core/campus.gd")
const Runner = preload("res://scripts/core/event_runner.gd")
var said: Array = []

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _ready() -> void: call_deferred("_run")

# Sleeps once at the bed with the given day / flags; returns the morning line.
func _sleep(day: int, flags: Dictionary) -> String:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags = flags.duplicate()
	var runner = Runner.new(); add_child(runner)
	said.clear()
	runner.say.connect(func(_s, t): said.append(t); runner.advance.call_deferred())
	runner.choice_requested.connect(func(_p, _o): runner.choose.call_deferred(0))
	runner.sleep_requested.connect(func(): GameState.data.day = day; runner.async_done.call_deferred())
	runner.run("sleep")
	for i in range(10): await get_tree().process_frame
	runner.queue_free()
	return str(said.back()) if said.size() > 0 else ""

func _run() -> void:
	_check("event file loaded", DataDB.files.has("events/sleep.json"))
	var a: String = await _sleep(2, {"ch01.tour_done": true})
	_check("before lesson 1, day 2: common lesson day (%s)" % a, not a.contains("日目") and a.contains("共通授業の日"))
	var b: String = await _sleep(3, {"ch01.tour_done": true})
	_check("before lesson 1, day 3: no day number (%s)" % b, not b.contains("日目") and b.contains("共通授業の日"))
	var c: String = await _sleep(4, {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true})
	_check("after lesson 1: no 共通授業 (%s)" % c, not c.contains("日目") and not c.contains("共通授業の日") and not c.contains("{"))
	var goal: String = Campus.objective(GameState.data.flags, 4, {}, []).text
	_check("after lesson 1: says the current goal", c.contains(goal))
	var d: String = await _sleep(9, {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.cave_done": true, "ch01.exam.passed": true, "ch01.report_done": true, "ch01.practical_briefed": true, "ch01.lesson2_done": true})
	_check("after the exam: no 共通授業, no raw braces (%s)" % d, not d.contains("日目") and not d.contains("共通授業の日") and not d.contains("{"))
	print("FAILURES: %d" % failures)
	get_tree().quit(1 if failures else 0)

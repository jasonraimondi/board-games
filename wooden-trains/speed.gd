extends Node2D

## Measures how fast Board draws a full table, once for each setting of the view.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Paint := preload("res://paint.gd")
const View := preload("res://view.gd")
const SETTLE := 1.5
const MEASURE := 12.0
const GOAL_MEDIAN := 17.0
const GOAL_SLOW := 25.0
const TREES := 30
const PANEL := Rect2(470, 130, 980, 820)
const BACK := Rect2(1800, 872, 112, 88)
const LOOPS := [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 6), Vector2i(8, 6)]
## From the corner of a loop. The stroke of a finger lays 8 cells there and takes them up again.
const DRAG := [Vector2(1.5, 1.5), Vector2(5.0, 1.5), Vector2(5.6, 2.9), Vector2(6.5, 4.0)]
const DRAG_LENGTH := 6.44
const DRAG_TIME := 2.4
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

var hands := Hands.new()
var view: View
## Goes through all settings by itself until someone chooses one.
var is_auto := true
## By setting: {median, slow, count}.
var results := {}
var _frames := PackedFloat32Array()
var _elapsed := 0.0
var _counted_at := 0.0
var _clock := 0.0

func _init(on: View) -> void:
	view = on

func _ready() -> void:
	for corner in LOOPS:
		_lay_loop(corner)
	for x in range(3, 13):
		hands.layout.put("straight", Vector2i(x, 5), 0)
	for finger in LOOPS.size():
		hands.down(finger, _drag_place(finger, 0))
	_drag(DRAG_TIME)
	view.set_trees(_places_for_trees())
	_measure(0)

func _exit_tree() -> void:
	view.set_trees([])
	view.use(0)

func _lay_loop(corner: Vector2i) -> void:
	for piece in [[Vector2i(6, 0), 0], [Vector2i(7, 3), 1], [Vector2i(1, 4), 2], [Vector2i(0, 1), 3]]:
		hands.layout.put("curve", corner + piece[0], piece[1])
	for x in range(2, 6):
		hands.layout.put("straight", corner + Vector2i(x, 0), 0)
		hands.layout.put("straight", corner + Vector2i(x, 4), 0)
	for x in [0, 7]:
		hands.layout.put("straight", corner + Vector2i(x, 2), 1)
	for x in range(1, 6):
		for y in [2, 3]:
			hands.layout.put("straight", corner + Vector2i(x, y), 0)
	var train := hands.trains.landing(Vector2(corner) + Vector2(4, 0.5))
	train.goes = true
	hands.trains.add(train)

static func _drag_place(finger: int, part: float) -> Vector2:
	var left := part * DRAG_LENGTH
	for i in DRAG.size() - 1:
		var length: float = DRAG[i].distance_to(DRAG[i + 1])
		if left <= length:
			return Vector2(LOOPS[finger]) + DRAG[i].move_toward(DRAG[i + 1], left)
		left -= length
	return Vector2(LOOPS[finger]) + DRAG.back()

## Corners of four cells that no track touches, spread over the table.
func _places_for_trees() -> Array:
	var found := []
	for x in range(1, Kinds.SIZE.x):
		for y in range(1, Kinds.SIZE.y):
			if _distance_to_track(Vector2(x, y)) > 0.45:
				found.append(Vector2(x, y))
	return range(TREES).map(func(i): return found[i * found.size() / TREES])

func _distance_to_track(at: Vector2) -> float:
	var nearest := INF
	for id in hands.layout.pieces:
		for i in 11:
			nearest = minf(nearest, at.distance_to(hands.layout.spot(id, hands.layout.length(id) * i / 10.0).origin))
	return nearest

func _drag(delta: float) -> void:
	_clock += delta
	for finger in LOOPS.size():
		hands.move(finger, _drag_place(finger, pingpong(_clock / DRAG_TIME, 1.0)))

func _measure(setting: int) -> void:
	view.use(setting)
	results.erase(setting)
	restart()

## The time that Board's menu was open must not count as a slow frame.
func restart() -> void:
	_frames.clear()
	_elapsed = 0
	_counted_at = 0
	queue_redraw()

func choose(setting: int) -> void:
	is_auto = false
	_measure(setting)

func is_done() -> bool:
	return _elapsed >= SETTLE + MEASURE

func advance(delta: float) -> void:
	_drag(delta)
	if is_done():
		return
	_elapsed += delta
	if _elapsed < SETTLE:
		return
	_frames.append(delta * 1000)
	if is_done() or _elapsed - _counted_at > 0.5:
		_counted_at = _elapsed
		results[view.setting] = summary(_frames)
		queue_redraw()
	if is_done():
		var found: Dictionary = results[view.setting]
		print("Speed, %s: median %.1f ms, 99%% %.1f ms, %d frames" % [View.SETTINGS[view.setting], found.median, found.slow, found.count])
		if is_auto and view.setting + 1 < View.SETTINGS.size():
			_measure(view.setting + 1)

static func summary(frames: PackedFloat32Array) -> Dictionary:
	var sorted := frames.duplicate()
	sorted.sort()
	return {"median": sorted[sorted.size() / 2], "slow": sorted[sorted.size() * 99 / 100], "count": sorted.size()}

static func buttons() -> Dictionary:
	var found := {"back": BACK}
	for i in View.SETTINGS.size():
		found["setting %d" % i] = Rect2(PANEL.position + Vector2(20, 210 + i * 118), Vector2(PANEL.size.x - 40, 108))
	return found

func _draw() -> void:
	var at := PANEL.position
	Paint.box(self, PANEL, Color(Paint.DARK, 0.86), 28)
	Paint.text(self, at + Vector2(48, 62), "Speed test", 60, 800, Paint.CHALK, LEFT)
	Paint.text(self, at + Vector2(48, 122), "Each row keeps the savings above it.", 26, 500, Paint.CHALK_DIM, LEFT)
	Paint.text(self, at + Vector2(48, 164), "Tap a row to measure it again.", 26, 500, Paint.CHALK_DIM, LEFT)
	for column in [[700, "Median, ms", GOAL_MEDIAN], [932, "99%, ms", GOAL_SLOW]]:
		Paint.text(self, at + Vector2(column[0], 122), column[1], 28, 700, Paint.CHALK, RIGHT)
		Paint.text(self, at + Vector2(column[0], 164), "goal %d" % column[2], 26, 500, Paint.CHALK_DIM, RIGHT)
	for i in View.SETTINGS.size():
		var row: Rect2 = buttons()["setting %d" % i]
		var is_used := i == view.setting
		var middle := row.get_center().y
		Paint.box(self, row, Color(Paint.CHALK, 0.22 if is_used else 0.07))
		Paint.text(self, Vector2(at.x + 48, middle - (18 if is_used else 0)), View.SETTINGS[i], 36, 700, Paint.CHALK, LEFT)
		if is_used:
			Paint.text(self, Vector2(at.x + 48, middle + 28), "in use, measured" if is_done() else "in use, measuring", 26, 500, Paint.CHALK_DIM, LEFT)
		if results.has(i):
			_number(Vector2(at.x + 700, middle), results[i].median, GOAL_MEDIAN)
			_number(Vector2(at.x + 932, middle), results[i].slow, GOAL_SLOW)

func _number(at: Vector2, milliseconds: float, goal: float) -> void:
	Paint.text(self, at, "%.1f" % milliseconds, 84, 800, Paint.GOOD if milliseconds <= goal else Paint.BAD, RIGHT)

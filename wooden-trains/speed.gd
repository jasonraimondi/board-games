extends Node2D

## Measures how fast Board draws a full table, once for each setting of the view, and while the floor moves.

const Drawers := preload("res://drawers.gd")
const Follow := preload("res://follow.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Paint := preload("res://paint.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
## The last five are drawn as the first.
const ROWS := ["Everything on", "Less smoothing", "Small shadow map", "Painted shadows", "Flat parts as picture", "600 cells, zoomed out", "Following a train", "A lake with ten boats", "Four drawers open", "At night"]
const LARGE := 5
const FOLLOWING := 6
const LAKE := 7
const DRAWERS := 8
const NIGHT := 9
const FIELD := Vector2i(16, 11)
const SETTLE := 1.5
const MEASURE := 12.0
const GOAL_MEDIAN := 17.0
const GOAL_SLOW := 25.0
const TREES := 30
const PANEL := Rect2(470, 36, 980, 1008)
const BACK := Rect2(1664, 976, 112, 88)
## The halves of rings with two trains and a finger.
const HALVES := [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 6), Vector2i(8, 6)]
const HOUSES := [Vector2i(3, -1), Vector2i(8, -1), Vector2i(5, 11), Vector2i(10, 11)]
## With the trees and the smoke of the trains and the houses, these have all kinds of small motions.
const TOYS := [["pond", 0, 11], ["windmill", 15, 11], ["barn", 13, 11], ["bush", 3, 11], ["round_tree", 4, 11],
	["cow", 0, -1], ["cow", 9, 11], ["horse", 1, -1], ["horse", 12, 11], ["sheep", 2, -1], ["sheep", 5, -1], ["pig", 6, -1], ["pig", 10, -1], ["dog", 11, -1],
	["duck", 12, -1], ["farmer", 16, -1], ["conductor", 14, -1], ["girl", 15, -1]]
## By engine, the wagons of a train that does not have its usual ones. It has two, as the others, and a person in every seat.
const WAGONS := {
	Trains.Stock.DIESEL: [Trains.Stock.OPEN_WAGON, Trains.Stock.OPEN_WAGON],
	Trains.Stock.WESTERN: [Trains.Stock.COAL_CAR, Trains.Stock.LOOKOUT],
	Trains.Stock.ELECTRIC: [Trains.Stock.ELECTRIC_COACH, Trains.Stock.BALCONY],
}
## The corners of a field beside the track, and the gate in it.
const FENCE := [Vector2(16.5, 1.5), Vector2(19.5, 1.5), Vector2(19.5, 9.5), Vector2(16.5, 9.5)]
const GATE := Vector2i(16, 5)
const ROAD := Vector2i(0, 12)
const ROAD_LENGTH := 12
## One of each that drives there but the car and the truck.
const ON_ROAD := ["fire_engine", "ambulance", "police_car", "school_bus", "garbage_truck", "tractor"]
## Below the road. Everything is in sight there.
const WATER := Rect2i(0, 13, 16, 7)
const BOATS := 10
const LAKE_MIDDLE := Vector2(8, 9.5)
const LAKE_CELL := 50.0
## From the corner of a half. The stroke of a finger lays 8 cells there and takes them up again.
const DRAG := [Vector2(1.5, 1.5), Vector2(5.0, 1.5), Vector2(5.6, 2.9), Vector2(6.5, 4.0)]
const DRAG_LENGTH := 6.44
const DRAG_TIME := 2.4
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

var hands: Hands
var view: View
## Two are open at each side.
var drawers := Drawers.new()
var row := 0
## Goes through all settings by itself until someone chooses one.
var is_auto := true
## By row: {median, slow, count}.
var results := {}
var _frames := PackedFloat32Array()
var _elapsed := 0.0
var _counted_at := 0.0
var _clock := 0.0
var _view_before := []
var _follow := Follow.new()

func _init(on: View) -> void:
	view = on
	_view_before = [view.camera.middle, view.camera.cell]

func _ready() -> void:
	for side in Drawers.SIDES:
		for number in Drawers.RAILS:
			drawers.press(side, side * Drawers.RAILS + number, 0)
	drawers.advance(1, 0)
	_lay_table(0)
	view.set_trees(_places_for_trees())
	_measure(0)

func _lay_table(new_row: int) -> void:
	hands = Hands.new()
	if new_row == LARGE:
		for y in range(0, 24, 6):
			_lay_ring(Vector2i(0, y))
			_lay_ring(Vector2i(16, y))
			_lay_row(y + 5, range(3, 13) + range(19, 25))
		view.camera.look_at_floor(Vector2(16, 12), TableCamera.CELL_FAR)
	else:
		_lay_ring(Vector2i(0, 0))
		_lay_ring(Vector2i(0, 6))
		_lay_row(5, range(3, 13))
		for cell in HOUSES:
			hands.layout.put("house", cell, 0)
		for toy in TOYS:
			hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)
		hands.down(0, FENCE[0], FENCE[0], true, "fence")
		for corner in FENCE.slice(1) + [FENCE[0]]:
			hands.move(0, corner)
		hands.up(0, FENCE[0])
		hands.layout.take(hands.layout.fence_at(GATE))
		hands.layout.put("gate", GATE, 1)
		for i in ROAD_LENGTH - 1:
			hands.layout.join_street(ROAD + Vector2i(i, 0), 0)
		for i in ON_ROAD.size():
			hands.layout.put(ON_ROAD[i], ROAD + Vector2i(i * 2, 0), i % 2 * 2)
		view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	if new_row == LAKE:
		_lay_lake()
		view.camera.look_at_floor(LAKE_MIDDLE, LAKE_CELL)
	# So far apart that none has to wait for a bridge.
	for i in HALVES.size() * 2:
		var like := Trains.Train.new()
		like.engine = i % Trains.Stock.ENGINES
		like.kinds.assign(WAGONS.get(like.engine, []))
		var train := hands.trains.landing(Vector2(HALVES[i % HALVES.size()]) + (Vector2(4 + i % 2, 0.5) if i < HALVES.size() else Vector2(3 + i % 2, 4.5)), like)
		train.color = i
		train.goes = true
		hands.trains.add(train)
		for place in hands.trains.free_places(train, "girl"):
			if train.kind(place.x) == Trains.Stock.OPEN_WAGON:
				hands.trains.put_on(train, place, {"kind": Trains.Stock.Scenery.PEOPLE[place.y]})
	for finger in HALVES.size():
		hands.down(finger, _drag_place(finger, 0))
	_clock = 0
	_drag(DRAG_TIME)

func _exit_tree() -> void:
	view.set_trees([])
	view.use(0)
	view.camera.look_at_floor(_view_before[0], _view_before[1])

## A ring for two times two trains, with two switches, two bridges above a line that leads through its middle, and rows of track inside.
func _lay_ring(corner: Vector2i) -> void:
	for piece in [["curve", 14, 0, 0], ["curve", 15, 3, 1], ["curve", 1, 4, 2], ["curve", 0, 1, 3],
			["bridge", 6, 0, 0], ["bridge", 10, 4, 2], ["switch_left", 12, 0, 0], ["switch_left", 3, 4, 2],
			["straight", 0, 2, 1], ["straight", 15, 2, 1]]:
		hands.layout.put(piece[0], corner + Vector2i(piece[1], piece[2]), piece[3])
	for x in [2, 3, 4, 5, 11]:
		hands.layout.put("straight", corner + Vector2i(x, 0), 0)
	for x in [4, 5, 11, 12, 13]:
		hands.layout.put("straight", corner + Vector2i(x, 4), 2)
	for y in 5:
		hands.layout.put("straight", corner + Vector2i(8, y), 1)
	for half in 2:
		hands.layout.put("switch_right", corner + Vector2i(half * 8 + 1, 2), 0, hands.layout.pieces.size() + 1, half)
		for place in [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(1, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)]:
			hands.layout.put("straight", corner + Vector2i(half * 8, 0) + place, 0)

## A row between two rings, which other track crosses.
func _lay_row(y: int, places: Array) -> void:
	for x in places:
		hands.layout.put("straight", Vector2i(x, y), 0)
		if x % 2 == 0:
			hands.layout.put("straight", Vector2i(x, y), 1)

func _lay_lake() -> void:
	for x in WATER.size.x:
		for y in WATER.size.y:
			hands.layout.put("water", WATER.position + Vector2i(x, y), 0)
	for i in BOATS:
		hands.layout.put(Kinds.Scenery.BOATS[i % 5], WATER.position + Vector2i(2 + i % 5 * 3, 1 + i / 5 * 4), 0)

static func _drag_place(finger: int, part: float) -> Vector2:
	var left := part * DRAG_LENGTH
	for i in DRAG.size() - 1:
		var length: float = DRAG[i].distance_to(DRAG[i + 1])
		if left <= length:
			return Vector2(HALVES[finger]) + DRAG[i].move_toward(DRAG[i + 1], left)
		left -= length
	return Vector2(HALVES[finger]) + DRAG.back()

## Corners of four cells that no track touches, spread over the table.
func _places_for_trees() -> Array:
	var found := []
	for x in range(1, FIELD.x):
		for y in range(1, FIELD.y):
			if _distance_to_track(Vector2(x, y)) > 0.45:
				found.append(Vector2(x, y))
	return range(TREES).map(func(i): return found[i * found.size() / TREES])

func _distance_to_track(at: Vector2) -> float:
	var nearest := INF
	for id in hands.layout.pieces.keys().filter(func(id): return Kinds.paths[hands.layout.pieces[id].kind]):
		for i in 11:
			nearest = minf(nearest, at.distance_to(hands.layout.spot(id, hands.layout.length(id) * i / 10.0).origin))
	return nearest

func _drag(delta: float) -> void:
	_clock += delta
	for finger in HALVES.size():
		hands.move(finger, _drag_place(finger, pingpong(_clock / DRAG_TIME, 1.0)))

func _measure(new_row: int) -> void:
	if new_row != row and maxi(new_row, row) >= LARGE:
		_lay_table(new_row)
		if new_row == FOLLOWING:
			_follow.start(hands.trains.all[0], hands.trains, view.camera)
	row = new_row
	view.use(0 if row >= LARGE else row)
	# Only the night itself is measured, not its first dusk.
	while row == NIGHT and view.find_glass():
		pass
	results.erase(row)
	restart()

## The time that Board's menu was open must not count as a slow frame.
func restart() -> void:
	_frames.clear()
	_elapsed = 0
	_counted_at = 0
	queue_redraw()

func choose(new_row: int) -> void:
	is_auto = false
	_measure(new_row)

func shows_controls() -> bool:
	return row == DRAWERS

func is_at_night() -> bool:
	return row == NIGHT

func is_done() -> bool:
	return _elapsed >= SETTLE + MEASURE

func advance(delta: float) -> void:
	_drag(delta)
	if row == FOLLOWING:
		_follow.advance(hands.trains, view.camera, delta)
	if is_done():
		return
	_elapsed += delta
	if _elapsed < SETTLE:
		return
	_frames.append(delta * 1000)
	if is_done() or _elapsed - _counted_at > 0.5:
		_counted_at = _elapsed
		results[row] = summary(_frames)
		queue_redraw()
	if is_done():
		var found: Dictionary = results[row]
		print("Speed, %s: median %.1f ms, 99%% %.1f ms, %d frames" % [ROWS[row], found.median, found.slow, found.count])
		if is_auto and row + 1 < ROWS.size():
			_measure(row + 1)

static func summary(frames: PackedFloat32Array) -> Dictionary:
	var sorted := frames.duplicate()
	sorted.sort()
	return {"median": sorted[sorted.size() / 2], "slow": sorted[sorted.size() * 99 / 100], "count": sorted.size()}

static func buttons() -> Dictionary:
	var found := {"back": BACK}
	for i in ROWS.size():
		found["setting %d" % i] = Rect2(PANEL.position + Vector2(20, 205 + i * 79), Vector2(PANEL.size.x - 40, 72))
	return found

func _draw() -> void:
	var at := PANEL.position
	Paint.box(self, PANEL, Color(Paint.DARK, 0.86), 28)
	Paint.text(self, at + Vector2(48, 62), "Speed test", 60, 800, Paint.CHALK, LEFT)
	Paint.text(self, at + Vector2(48, 122), "Rows 2 to 5 keep the savings above them.", 26, 500, Paint.CHALK_DIM, LEFT)
	Paint.text(self, at + Vector2(48, 164), "Tap a row to measure it again.", 26, 500, Paint.CHALK_DIM, LEFT)
	for column in [[700, "Median, ms", GOAL_MEDIAN], [932, "99%, ms", GOAL_SLOW]]:
		Paint.text(self, at + Vector2(column[0], 122), column[1], 28, 700, Paint.CHALK, RIGHT)
		Paint.text(self, at + Vector2(column[0], 164), "goal %d" % column[2], 26, 500, Paint.CHALK_DIM, RIGHT)
	for i in ROWS.size():
		var place: Rect2 = buttons()["setting %d" % i]
		var is_used := i == row
		var middle := place.get_center().y
		Paint.box(self, place, Color(Paint.CHALK, 0.22 if is_used else 0.07))
		Paint.text(self, Vector2(at.x + 48, middle - (18 if is_used else 0)), ROWS[i], 36, 700, Paint.CHALK, LEFT)
		if is_used:
			Paint.text(self, Vector2(at.x + 48, middle + 28), "in use, measured" if is_done() else "in use, measuring", 26, 500, Paint.CHALK_DIM, LEFT)
		if results.has(i):
			_number(Vector2(at.x + 700, middle), results[i].median, GOAL_MEDIAN)
			_number(Vector2(at.x + 932, middle), results[i].slow, GOAL_SLOW)

func _number(at: Vector2, milliseconds: float, goal: float) -> void:
	Paint.text(self, at, "%.1f" % milliseconds, 74, 800, Paint.GOOD if milliseconds <= goal else Paint.BAD, RIGHT)

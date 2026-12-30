extends SceneTree

## The boxes of switches, bridges, trees and houses on the screen, with Board's touches, and what the table shows of them.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
## The buttons that follow a train stand here, one for each color.
const FOLLOW: Array[Rect2] = [Rect2(8, 16, 112, 376), Rect2(1800, 208, 112, 184), Rect2(1800, 688, 112, 184)]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://toys-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_boxes()
	_bring_each()
	_four_at_once()
	_ways_are_seen()
	_crossing_is_seen()
	_bridge_is_found()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Toys")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _touch(phase: int, finger: int, at: Vector2) -> void:
	_frame([[finger, phase, at.x, at.y]])

func _down(at: Vector2) -> int:
	next_id += 1
	_touch(BEGAN, next_id, at)
	return next_id

func _tap(at: Vector2) -> void:
	var finger := _down(at)
	_wait(60)
	_touch(ENDED, finger, at + Vector2(3, 0))

## Godot's own camera says where a place is on the screen.
func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _slot(kind: String, side := 0) -> Vector2:
	var box: Rect2 = main.TOY_BOXES[side]
	return box.position + box.size * Vector2(0.5, (main.TOYS.find(kind) + 0.5) / main.TOYS.size())

func _bring(kind: String, to: Vector2, side := 0) -> void:
	var finger := _down(_slot(kind, side))
	_touch(MOVED, finger, _seen(to))
	_touch(ENDED, finger, _seen(to))

func _lying() -> Array:
	return main.hands.layout.pieces.values()

func _count(shapes: Dictionary, shape: String) -> int:
	return shapes[shape].multimesh.visible_instance_count

func _clear() -> void:
	main._press("clear")

func _boxes() -> void:
	var others: Array = main.BOXES + [main.EXIT, main.SHOW_ALL, main.TAKE_BACK, main.KEPT] + FOLLOW
	for box in main.TOY_BOXES:
		check.yes(Rect2(0, 0, 1920, 1080).encloses(box) and not others.any(func(other): return box.intersects(other)), "%s covers no button and no other box" % box)
	check.yes(main.TOY_BOXES[0].size.y / main.TOYS.size() >= 120, "each piece has a place of 33 mm")

func _bring_each() -> void:
	for side in 2:
		for kind in main.TOYS:
			var finger := _down(_slot(kind, side))
			check.same([main.hands.held.size(), main.hands.landing(main.hands.held.keys()[0]).get("kind"), main.view._outline.values().all(func(many): return many.multimesh.visible_instance_count == 0)], [1, kind, true], "a touch in the box takes a %s, with no landing place there" % kind)
			_touch(MOVED, finger, _seen(Vector2(8.2, 5.4)))
			check.same([_count(main.view._held, kind), _count(main.view._outline, kind)], [1, 1], "it is seen in the hand, with an outline where it lands")
			_touch(ENDED, finger, _seen(Vector2(8.2, 5.4)))
			check.same([_lying().map(func(piece): return piece.kind), _count(main.view._track, kind)], [[kind], 1], "and it lies there")
			var middle: Vector2 = Vector2(_lying()[0].cell) + Kinds.middle(kind, 0)
			check.yes(middle.distance_to(Vector2(8.2, 5.4)) <= 0.75, "below the finger, found %s" % middle)
			finger = _down(_seen(middle))
			_wait(Feel.HOLD_TIME + 2 * FRAME)
			check.same(main.hands.held.size(), 1, "a finger that rests on it lifts it")
			_touch(MOVED, finger, main.BOXES[side].get_center())
			_touch(ENDED, finger, main.BOXES[side].get_center())
			check.same([_lying(), main.hands.layout.cells()], [[], []], "and any box takes it back")
			finger = _down(_slot(kind, side))
			_touch(MOVED, finger, _seen(Vector2(8.2, 5.4)))
			_touch(CANCELED, finger, Vector2.ZERO)
			check.same([_lying(), main.hands.held], [[], {}], "a canceled touch leaves nothing")

func _four_at_once() -> void:
	var fingers := range(4).map(func(i): return next_id + 1 + i)
	next_id += 4
	var goals := [Vector2(4.5, 2.5), Vector2(11.5, 2.5), Vector2(4.5, 8.5), Vector2(11, 8.5)]
	var starts := range(4).map(func(i): return _slot(main.TOYS[i], i % 2))
	for step in [[BEGAN, starts], [MOVED, goals.map(_seen)], [ENDED, goals.map(_seen)]]:
		_frame(range(4).map(func(i): return [fingers[i], step[0], step[1][i].x, step[1][i].y]))
	var kinds := _lying().map(func(piece): return piece.kind)
	kinds.sort()
	check.same(kinds, ["bridge", "house", "switch_right", "tree"], "four people bring four pieces at once")
	var before: int = _lying().filter(func(piece): return piece.kind == "house")[0].turn
	var house: Dictionary = _lying().filter(func(piece): return piece.kind == "house")[0]
	_tap(_seen(Vector2(house.cell) + Kinds.middle("house", 0), 0.6))
	check.same([before, _lying().filter(func(piece): return piece.kind == "house")[0].turn], [0, 1], "a tap on the roof turns the house")
	_clear()

func _ways_are_seen() -> void:
	var layout: RefCounted = main.hands.layout
	for x in range(1, 5):
		layout.put("straight", Vector2i(x, 5), 0)
	layout.put("switch_right", Vector2i(5, 5), 0)
	_frame()
	check.same([_count(main.view._track, "switch_right"), _count(main.view._track, "switch_right 1")], [1, 0], "a switch shows its straight way")
	_tap(_seen(Vector2(5.5, 5.5)))
	check.same([_count(main.view._track, "switch_right"), _count(main.view._track, "switch_right 1")], [0, 1], "and after a tap the other")
	layout.set_way(Vector2i(layout.owner_of(Vector2i(5, 5)), -1))
	_frame()
	check.same(_count(main.view._track, "switch_right"), 1, "also if a train has set it")
	for kind in ["switch_right", "switch_left"]:
		check.yes(_green(kind) != _green(kind + " 1"), "the arrows of a %s differ" % kind)
	_clear()

## The end of the painted arrow.
func _green(shape: String) -> Vector3:
	var arrays := Shapes.piece(shape).surface_get_arrays(0)
	var found := Vector3.ZERO
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if arrays[Mesh.ARRAY_COLOR][i].is_equal_approx(Shapes.WAY) and arrays[Mesh.ARRAY_VERTEX][i].length() > found.length():
			found = arrays[Mesh.ARRAY_VERTEX][i]
	return found

func _crossing_is_seen() -> void:
	var layout: RefCounted = main.hands.layout
	for i in range(3, 8):
		layout.put("straight", Vector2i(i, 5), 0)
		layout.put("straight", Vector2i(5, i), 1)
	_frame()
	check.same([_count(main.view._track, "crossing"), _count(main.view._track, "straight")], [1, 8], "a crossing is drawn as one piece")
	var finger := _down(_seen(Vector2(5.5, 5.5)))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	check.same([_count(main.view._track, "crossing"), _count(main.view._track, "straight"), _count(main.view._held, "straight")], [0, 9, 1], "and as a straight once the other is in the hand")
	_touch(CANCELED, finger, Vector2.ZERO)
	_clear()

func _bridge_is_found() -> void:
	var layout: RefCounted = main.hands.layout
	for x in range(1, 4):
		layout.put("straight", Vector2i(x, 5), 0)
		layout.put("straight", Vector2i(x + 8, 5), 0)
	layout.put("bridge", Vector2i(4, 5), 0)
	for y in range(1, 10):
		layout.put("straight", Vector2i(6, y), 1)
	var goal := _seen(Vector2(6.5, 5.5), Kinds.BRIDGE_HEIGHT)
	var finger := _down(main.BOXES[0].get_center())
	_touch(MOVED, finger, goal)
	_touch(ENDED, finger, goal)
	var train: RefCounted = main.hands.trains.all[0]
	var car: MeshInstance3D = main.view._cars[1]
	check.yes(absf(car.position.y - Kinds.BRIDGE_HEIGHT) < 0.001, "a train that is dropped on the deck is drawn on it")
	_tap(main.view.camera.unproject_position(car.position + Vector3(0, 0.33, 0)))
	check.same(train.goes, true, "a tap on it starts it")
	var tilted := 0.0
	for i in 100:
		_frame()
		tilted = maxf(tilted, absf(main.view._cars[0].basis.x.y))
	check.yes(tilted > 0.3 and tilted < 0.5, "and it leans on the ramp, found %.2f" % tilted)
	main.hands.trains.clear()
	finger = _down(_seen(Vector2(6.5, 5.5), Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	check.same(main.hands.held.values().map(func(held): return held.piece.kind), ["bridge"], "a finger that rests on the deck lifts the bridge, and not the track below")
	_touch(CANCELED, finger, Vector2.ZERO)
	check.yes(layout.below(layout.owner_of(Vector2i(6, 5))) > 0, "a canceled touch puts it back above the track")
	_clear()

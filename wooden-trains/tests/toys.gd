extends SceneTree

## The boxes of track toys and of what stands beside the track on the screen, with Board's touches, and what the table shows of them.

const Boxes := preload("res://boxes.gd")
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
	_slide()
	_tabs()
	_whole_list()
	_bring_each()
	_four_at_once()
	_ways_are_seen()
	_crossing_is_seen()
	_what_goes_is_seen()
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
	return Fixture.slot(main.boxes, kind, side)

func _bring(kind: String, to: Vector2, side := 0) -> void:
	var finger := _down(_slot(kind, side))
	_touch(MOVED, finger, _seen(to))
	_touch(ENDED, finger, _seen(to))

func _lying() -> Array:
	return main.hands.layout.pieces.values()

func _count(shapes: Dictionary, shape: String) -> int:
	if shapes == main.view._track:
		shape = {"turntable": "tray", "drawbridge": "banks"}.get(shape, shape)
	return shapes[shape].multimesh.visible_instance_count

func _clear() -> void:
	main._press("clear")

func _boxes() -> void:
	var others: Array = main.BOXES + [main.EXIT, main.SHOW_ALL, main.TAKE_BACK, main.KEPT] + FOLLOW
	for box in main.TOY_BOXES + Boxes.TRACKS:
		check.yes(Rect2(0, 0, 1920, 1080).encloses(box) and not others.any(func(other): return box.intersects(other)), "%s covers no button and no other box" % box)
	check.yes(Boxes.TOY_HEIGHT >= 110 and Boxes.TAB_HEIGHT >= 70, "each toy has a place of 31 mm, and the tabs 20 mm")
	for box in 2:
		var tabs := range(Boxes.GROUPS.size()).map(func(group): return Boxes.tab(box, group))
		check.yes(tabs.all(func(tab): return tab.size.x >= 56 and Boxes.PLACES[box].encloses(tab) and tab.end.y <= Boxes.list(box).position.y), "the tabs are 15 mm wide and lie above the list")
	check.yes(Boxes.GROUPS.all(func(group): return group.size() <= 10), "no list is longer than ten toys")
	for pair in [["switch_left", "switch_right"], ["short_left", "short_right"]]:
		check.yes(Boxes.GROUPS[0].find(pair[1]) == Boxes.GROUPS[0].find(pair[0]) + 1 and pair[0] in Boxes.GROUPS[0], "%s and %s lie side by side" % pair)
	var all := _all_toys()
	var drawn_only := ["straight", "curve", "bend_right", "bend_left", "street", "water"]
	check.same(Kinds.ALL.keys().filter(func(kind): return all.count(kind) != (0 if kind in drawn_only else 1)), [], "every piece that nobody can draw, and the tight curve, lies in the boxes once")

static func _all_toys() -> Array:
	return Boxes.GROUPS.reduce(func(all, group): return all + group, [])

## What a finger in the list does: up and down slides it, and out at the side takes a toy.
func _slide() -> void:
	var list := Boxes.list(0)
	var from := list.position + Vector2(56, 300)
	var finger := _down(from)
	_wait(500)
	check.same([main.hands.held, main.boxes.slid], [{}, [0.0, 0.0]], "a finger that rests in a box takes nothing")
	for i in 11:
		_touch(MOVED, finger, from - Vector2(0, i * 20))
	check.same([main.hands.held, main.boxes.slid], [{}, [200.0, 0.0]], "a finger that goes up slides its own list along")
	_touch(MOVED, finger, from - Vector2(0, 9000))
	var end: float = Boxes.GROUPS[0].size() * Boxes.TOY_HEIGHT - list.size.y
	check.same([main.boxes.slid[0], main.hands.held], [end, {}], "and no further than the last toy, also if the finger leaves the box above it")
	_touch(ENDED, finger, from)
	main.boxes.slid[0] = end
	finger = _down(Vector2(from.x, list.end.y - 30))
	for step in [Vector2(3, 40), Vector2(10, 80), Vector2(90, 90)]:
		_touch(MOVED, finger, Vector2(from.x, list.end.y - 30) + step)
	check.same(main.hands.held.values().map(func(held): return held.piece.kind), [Boxes.GROUPS[0].back()], "one that leaves at the side takes the toy that it came down on, although it slid the list before")
	_touch(CANCELED, finger, Vector2.ZERO)
	main.boxes.slid[0] = 0.0
	finger = _down(from)
	_touch(MOVED, finger, from + Vector2(20, 6))
	check.same(main.hands.held.values().map(func(held): return held.piece.kind), [Boxes.GROUPS[0][2]], "one that starts to the side takes it at once")
	_touch(ENDED, finger, from + Vector2(20, 6))
	check.same(_lying(), [], "and puts it back inside the box")
	var seen: Array = main.view._toy_boxes[0][0].toys.map(func(toy): return toy[0].visible)
	check.same(seen, range(Boxes.GROUPS[0].size()).map(func(i): return i < 4), "only the toys in the list are drawn, and one is cut off to show that there are more")

func _tabs() -> void:
	for box in 2:
		_tap(Boxes.tab(box, 1).get_center())
		check.same([main.boxes.shown[box], main.boxes.shown[1 - box]], [1, 0], "a tap on a tab shows its group, in this box alone")
		check.same(main.view._toy_boxes[box].map(func(group): return group.toys.any(func(toy): return toy[0].visible)), [false, true, false, false], "and hides the others")
		for group in [2, 3, 0]:
			_tap(Boxes.tab(box, main.boxes.shown[box]).get_center())
			check.same(main.boxes.shown[box], group, "a tap on the tab of the group that is shown brings the next one, and after the last the first")

## The longest list, slid by finger from its first toy to its last.
func _whole_list() -> void:
	for box in 2:
		var list := Boxes.list(box)
		var inward := 200 if box == 0 else -200
		main.boxes.press("tab %d 3" % box)
		_frame()
		var found := []
		for stroke in 12:
			var top := list.position + Vector2(56, 30)
			var finger := _down(top)
			_touch(MOVED, finger, top + Vector2(inward, 10))
			found.append_array(main.hands.held.values().map(func(held): return held.piece.kind))
			_touch(CANCELED, finger, Vector2.ZERO)
			var low := list.end - Vector2(56, 20)
			finger = _down(low)
			for step in range(1, 9):
				_touch(MOVED, finger, low - Vector2(0, step * Boxes.TOY_HEIGHT * 2 / 8))
			check.same(main.hands.held, {}, "a finger that slides the list takes nothing")
			_touch(ENDED, finger, low - Vector2(0, Boxes.TOY_HEIGHT * 2))
		var toys: Array = Boxes.GROUPS[3]
		check.same(found.slice(0, 3), range(0, 6, 2).map(func(i): return toys[i]), "after each slide by two places a finger takes the toy that is two further")
		var end := list.end - Vector2(56, 30)
		var last := _down(end)
		_touch(MOVED, last, end + Vector2(inward, 0))
		check.same(main.hands.held.values().map(func(held): return held.piece.kind), [toys.back()], "and the last toy can be taken")
		_touch(CANCELED, last, Vector2.ZERO)
		check.same([_lying(), main.view._toy_boxes[box][3].toys.back()[0].visible, main.view._toy_boxes[box][3].toys[0][0].visible], [[], true, false], "which is seen in the box")
		main.boxes.press("tab %d 0" % box)

func _bring_each() -> void:
	for side in 2:
		for kind in _all_toys():
			var finger := _down(_slot(kind, side))
			_touch(MOVED, finger, _slot(kind, side) + Vector2(20, 0))
			check.same([main.hands.held.size(), main.hands.landing(main.hands.held.keys()[0]).get("kind"), main.view._outline.values().all(func(many): return many.multimesh.visible_instance_count == 0)], [1, kind, true], "a finger that pulls in the box takes a %s, with no landing place there" % kind)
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
	var starts := [_slot("cross", 0), _slot("tree", 1), _slot("cross", 0), _slot("house", 1)]
	starts[2] -= Vector2(0, 2 * Boxes.TOY_HEIGHT)
	for step in [[BEGAN, starts], [MOVED, goals.map(_seen)], [ENDED, goals.map(_seen)]]:
		_frame(range(4).map(func(i): return [fingers[i], step[0], step[1][i].x, step[1][i].y]))
	var kinds := _lying().map(func(piece): return piece.kind)
	kinds.sort()
	check.same(kinds, ["cross", "house", "switch_y", "tree"], "four people bring four pieces at once")
	_clear()
	_bring("house", Vector2(11, 8.5))
	var before: int = _lying()[0].turn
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
	for kind in ["switch_right", "switch_left", "switch_y", "switch_three"]:
		for way in Kinds.ways(kind):
			var line := _green(kind + (" %d" % way if way else ""))
			var length: float = Kinds.paths[kind][way][3]
			var worst := 0.0
			for corner in line:
				var nearest := INF
				for i in 101:
					nearest = minf(nearest, corner.distance_to(Kinds.spot(kind, Vector2i.ZERO, 0, length * i / 100, way).origin))
				worst = maxf(worst, absf(nearest - 0.085))
			check.yes(line.size() >= 4 and worst < 0.01, "the line of a %s follows way %d and is equally wide everywhere, without a head, found %.3f" % [kind, way, worst])
			for end in [0.0, length]:
				var place := Kinds.spot(kind, Vector2i.ZERO, 0, end, way).origin
				check.yes(line.any(func(corner): return corner.distance_to(place) < 0.2), "from one end of the way to the other")
	_clear()

## The corners of the painted line, as places on the floor.
func _green(shape: String) -> Array:
	var arrays := Shapes.piece(shape).surface_get_arrays(0)
	return range(arrays[Mesh.ARRAY_VERTEX].size()).filter(func(i): return arrays[Mesh.ARRAY_COLOR][i].is_equal_approx(Shapes.WAY)).map(func(i):
		var corner: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		return Vector2(corner.x + 0.5, corner.z + 0.5))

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

func _what_goes_is_seen() -> void:
	for x in range(3, 13):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	var finger := _down(_slot("switch_left"))
	_touch(MOVED, finger, _seen(Vector2(8, 5.3)))
	check.same([_count(main.view._track, "straight"), _count(main.view._preview, "straight"), _count(main.view._outline, "switch_left"), main.view._marks.multimesh.visible_instance_count], [8, 2, 1, 2], "below a switch in the hand, the two straights that will go are pale, in an outline with a ring at both joints")
	_touch(ENDED, finger, _seen(Vector2(8, 5.3)))
	check.same([_count(main.view._track, "straight"), _count(main.view._preview, "straight"), _count(main.view._track, "switch_left")], [8, 0, 1], "and then the switch lies there")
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
	var car: Vector3 = main.view._cars_shown[1].origin
	check.yes(absf(car.y - Kinds.BRIDGE_HEIGHT) < 0.001, "a train that is dropped on the deck is drawn on it")
	_tap(main.view.camera.unproject_position(car + Vector3(0, 0.33, 0)))
	check.same(train.goes, true, "a tap on it starts it")
	var tilted := 0.0
	for i in 100:
		_frame()
		tilted = maxf(tilted, absf(main.view._cars_shown[0].basis.x.y))
	check.yes(tilted > 0.3 and tilted < 0.5, "and it leans on the ramp, found %.2f" % tilted)
	main.hands.trains.clear()
	finger = _down(_seen(Vector2(6.5, 5.5), Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	check.same(main.hands.held.values().map(func(held): return held.piece.kind), ["bridge"], "a finger that rests on the deck lifts the bridge, and not the track below")
	_touch(CANCELED, finger, Vector2.ZERO)
	check.yes(layout.below(layout.owner_of(Vector2i(6, 5))).size() == 1, "a canceled touch puts it back above the track")
	_clear()

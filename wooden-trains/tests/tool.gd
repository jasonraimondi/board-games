extends SceneTree

## What fingers do with the track piece picked and without it, with Board's touches.

const Boxes := preload("res://boxes.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const RED := Vector2(64, 348)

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
	Saved.path = "user://tool-test.json"
	for test in [_pick, _no_track, _loose_things, _joined_pieces, _taps, _trains, _boxes_and_eraser, _catch, _slide, _slide_not_alone, _pinch_after_one, _palm, _while_following, _first_step]:
		DirAccess.remove_absolute(Saved.path)
		_open()
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Tool")

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_wait(400)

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

## A drag in small steps, over about a third of a second, and never resting.
func _drag(from: Vector2, to: Vector2, lifts := true) -> int:
	var finger := _down(from)
	for i in range(1, 21):
		_touch(MOVED, finger, from.lerp(to, i / 20.0))
	if lifts:
		_touch(ENDED, finger, to)
	return finger

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _view() -> Array:
	return [main.view.camera.middle, main.view.camera.cell]

func _line(from: int, to: int, y := 5) -> void:
	for x in range(from, to):
		main.hands.layout.put("straight", Vector2i(x, y), 0)

func _lying() -> Array:
	var found: Array = main.hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])
	found.sort()
	return found

func _pick() -> void:
	check.same([main.boxes.is_track_picked, main.view._picked.map(func(plate): return plate.visible)], [false, [false, false]], "at the start no track is picked")
	for box in 2:
		var button: Vector2 = Boxes.TRACKS[box].get_center()
		_tap(button)
		check.same([main.boxes.is_track_picked, main.view._picked.map(func(plate): return plate.visible)], [true, [true, true]], "a tap on the track piece of box %d picks it, and both boxes show it" % box)
		_drag(_seen(Vector2(4.5, 3.5 + box * 4)), _seen(Vector2(11.5, 3.5 + box * 4)))
		check.yes(main.hands.layout.pieces.size() >= 7 * (box + 1), "then a finger draws")
		_tap(Boxes.TRACKS[1 - box].get_center())
		check.same([main.boxes.is_track_picked, main.view._picked.map(func(plate): return plate.visible)], [false, [false, false]], "a tap on the other box puts it away for both")
	_tap(Boxes.TRACKS[0].get_center())
	_wait(600)
	main.free()
	_open()
	check.same([main.boxes.is_track_picked, main.hands.layout.pieces.size() >= 14], [false, true], "after a restart the table is there, and no track is picked")
	_tap(Boxes.TRACKS[0].get_center())
	var finger := _drag(_seen(Vector2(4.5, 9.5)), _seen(Vector2(7.5, 9.5)), false)
	var drawn := _lying().size()
	_tap(Boxes.TRACKS[0].get_center())
	_touch(MOVED, finger, _seen(Vector2(11.5, 9.5)))
	check.yes(_lying().size() > drawn, "a line that someone draws goes on when another person puts the piece away")
	_touch(ENDED, finger, _seen(Vector2(11.5, 9.5)))

func _no_track() -> void:
	_line(4, 9)
	main.hands.layout.put("tree", Vector2i(6, 8), 0)
	var before := _lying()
	for from in [Vector2(3.5, 5.5), Vector2(4.5, 5.5), Vector2(8.9, 5.5), Vector2(9.4, 5.5), Vector2(9.5, 7.5), Vector2(6.5, 5.5)]:
		for wait in [0, 200, 500]:
			main.view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)
			if wait == 500 and from.y == 5.5 and from.x > 4 and from.x < 9:
				continue
			var finger := _down(_seen(from))
			_wait(wait)
			var goal := _seen(Vector2(12, 9))
			for i in range(1, 21):
				_touch(MOVED, finger, _seen(from).lerp(goal, i / 20.0))
				check.same(main.hands.strokes, {}, "no line begins")
			_touch(ENDED, finger, goal)
			check.same(_lying(), before, "a finger from %s after %d ms makes no track" % [from, wait])
	var hand := [_down(Vector2(500, 300)), _down(Vector2(1300, 900))]
	for i in 20:
		_frame([[hand[0], MOVED, 500 + i * 10, 300], [hand[1], MOVED, 1300 - i * 10, 900]])
	_frame([[hand[0], ENDED, 700, 300], [hand[1], ENDED, 1100, 900]])
	check.same(_lying(), before, "nor do two people")

func _loose_things() -> void:
	var goal := Vector2(10.5, 8.5)
	for kind in ["cow", "farmer", "tree", "switch_left", "cross", "straight", "station"]:
		main._press("clear")
		var id: int = main.hands.layout.put(kind, Vector2i(5, 3), 0)
		var at: Vector2 = main.hands.layout.walkers[id].at if main.hands.layout.walkers.has(id) else Vector2(5.5, 3.5)
		var view := _view()
		var finger := _down(_seen(at, 0.1))
		_wait(Feel.HAND_TIME)
		check.same(main.hands.held, {}, "a finger that only touches a %s leaves it there" % kind)
		_touch(MOVED, finger, _seen(at + Vector2(0.6, 0.2), 0.1))
		check.same(main.hands.held.size(), 1, "a drag moves a loose %s at once, before a hold could" % kind)
		check.yes(clock - main.landed.values()[0].time < Feel.HOLD_TIME, "found %d ms" % (clock - main.landed.values()[0].time))
		_touch(MOVED, finger, _seen(goal))
		_touch(ENDED, finger, _seen(goal))
		var piece: Dictionary = main.hands.layout.pieces.values()[0]
		check.same([main.hands.layout.pieces.size(), main.hands.held, _view()], [1, {}, view], "and it is set down, while the floor stands still")
		check.yes((Vector2(piece.cell) + Vector2(0.5, 0.5)).distance_to(goal) < 2.3, "there, found %s" % piece.cell)
		finger = _down(_seen(at, 0.1))
		_touch(ENDED, finger, _seen(at, 0.1))
	main._press("clear")
	main.hands.layout.put("tree", Vector2i(5, 3), 0)
	main.hands.layout.put("house", Vector2i(9, 3), 0)
	var fingers := [_down(_seen(Vector2(5.5, 3.5))), _down(_seen(Vector2(10, 3.5)))]
	_wait(200)
	for i in range(1, 11):
		_frame(range(2).map(func(f): return [fingers[f], MOVED, _seen(Vector2([5.5, 10][f], 3.5 + i * 0.4)).x, _seen(Vector2([5.5, 10][f], 3.5 + i * 0.4)).y]))
	check.same(main.hands.held.size(), 2, "two people move two things at once")

func _joined_pieces() -> void:
	_line(4, 10)
	var before := _lying()
	var view := _view()
	_drag(_seen(Vector2(6.5, 5.5)), _seen(Vector2(6.5, 9.5)))
	check.same([_lying(), main.hands.held, _view()], [before, {}, view], "a drag on joined track neither pulls it apart nor slides the floor")
	var finger := _down(_seen(Vector2(9.5, 5.5)))
	_wait(Feel.HOLD_TIME - 3 * FRAME)
	check.same(main.hands.held, {}, "a joined piece stays until the finger has rested on it")
	_wait(5 * FRAME)
	check.same(main.hands.held.size(), 1, "and then it lifts")
	_touch(MOVED, finger, _seen(Vector2(9.5, 8.5)))
	_touch(ENDED, finger, _seen(Vector2(9.5, 8.5)))
	check.same([_lying().size(), ["straight", Vector2i(9, 5), 0] in _lying()], [before.size(), false], "and can be put elsewhere")

func _taps() -> void:
	_line(2, 5)
	var id: int = main.hands.layout.put("switch_left", Vector2i(5, 5), 0)
	_tap(_seen(Vector2(5.5, 5.5)))
	check.same(main.hands.layout.pieces[id].way, 1, "a tap sets a switch")
	id = main.hands.layout.put("house", Vector2i(9, 8), 0)
	_tap(_seen(Vector2(9.5, 8.6)))
	check.same(main.hands.layout.pieces[id].turn, 1, "and turns a house")

func _bring_train(to: Vector2) -> void:
	_drag(main.BOXES[0].get_center(), _seen(to))

func _trains() -> void:
	_line(3, 13)
	_bring_train(Vector2(7.5, 5.5))
	check.same(main.hands.trains.all.size(), 1, "a train comes out of its box")
	var train: RefCounted = main.hands.trains.all[0]
	var at := func(): return _seen(main.hands.trains.cars(train)[1].origin, Shapes.CAR_MIDDLE)
	_tap(at.call())
	check.same(train.goes, true, "a tap starts it")
	_tap(at.call())
	_wait(1000)
	var view := _view()
	_drag(at.call(), _seen(Vector2(7.5, 9)), false)
	check.same([main.hands.carried.size(), main.hands.trains.all.size(), _view()], [1, 0, view], "and a drag lifts it at once")

func _boxes_and_eraser() -> void:
	_drag(Fixture.slot(main.boxes, "bridge"), _seen(Vector2(8, 5.5)))
	check.same(_lying().map(func(piece): return piece[0]), ["bridge"], "a toy comes out of its box")
	var view := _view()
	var tip := _seen(Vector2(8, 5.5), 0.5)
	var finger := _down(main.Eraser.PLACES[0].get_center())
	_touch(MOVED, finger, tip - main.Eraser.TIPS[0])
	_wait(Feel.ERASE_TIME + 3 * FRAME)
	_touch(ENDED, finger, tip - main.Eraser.TIPS[0])
	check.same([_lying(), _view()], [[], view], "and the eraser takes it, while the floor stands still")
	main.hands.layout.put("tree", Vector2i(6, 6), 0)
	_drag(_seen(Vector2(6.5, 6.5)), Boxes.TRACKS[0].get_center())
	check.same([_lying(), main.boxes.is_track_picked], [[], false], "a toy that is dropped into the box of the track piece is put away")

func _catch() -> void:
	for is_picked in [false, true]:
		main.boxes.is_track_picked = is_picked
		for kind in ["cow", "duck", "girl"]:
			main._press("clear")
			var it: RefCounted = main.hands.layout.walkers[main.hands.layout.put(kind, Vector2i(7, 5), 0)]
			it.goal = it.at + Vector2(1.8, 0)
			it.rest = 0
			_wait(500)
			check.yes(it.at.x > 7.7, "a %s walks" % kind)
			var from := _seen(it.at, 0.2)
			var finger := _down(from)
			_wait(Feel.HOLD_TIME + 2 * FRAME if is_picked else Feel.HAND_TIME)
			for i in range(1, 11):
				_touch(MOVED, finger, from + Vector2(-20 * i, 15 * i))
			check.same([main.hands.held.size(), main.hands.layout.pieces.size()], [1, 0], "a finger on it catches it, %s" % ("after a rest while track is picked" if is_picked else "with a drag"))
			_touch(ENDED, finger, from + Vector2(-200, 150))
			check.same(main.hands.layout.walkers.size(), 1, "and puts it down")

func _slide() -> void:
	_line(4, 7)
	var before := _lying()
	var from := Vector2(900, 800)
	var finger := _down(from)
	_wait(100)
	var view := _view()
	_touch(MOVED, finger, from + Vector2(10, 5))
	check.same(_view(), view, "a finger that trembles does not slide the floor")
	_touch(MOVED, finger, from + Vector2(40, 0))
	var held: Vector2 = main.view.camera.screen_to_ground(from + Vector2(40, 0))
	for i in 30:
		_touch(MOVED, finger, from + Vector2(40 + 10 * i, -8 * i))
	check.yes(_seen(held).distance_to(from + Vector2(330, -232)) < 0.5, "one finger on bare floor takes the floor along")
	check.same([main.view.camera.cell, _lying()], [TableCamera.CELL, before], "without a zoom or a change of the table")
	_touch(ENDED, finger, from + Vector2(330, -232))
	view = _view()
	_wait(300)
	check.same(_view(), view, "and the floor stays there")
	finger = _down(from)
	_wait(800)
	_drag_on(finger, from)
	check.yes(_view() != view, "also a finger that rested before")
	main.boxes.is_track_picked = true
	main._press("clear")
	view = _view()
	_drag(from, from + Vector2(500, 0))
	check.same([_view(), _lying().size() > 2], [view, true], "with the track piece it draws instead")

func _drag_on(finger: int, from: Vector2) -> void:
	for i in range(1, 21):
		_touch(MOVED, finger, from + Vector2(10 * i, 0))
	_touch(ENDED, finger, from + Vector2(200, 0))

func _slide_not_alone() -> void:
	_line(3, 6)
	main.hands.layout.put("tree", Vector2i(12, 2), 0)
	var from := Vector2(700, 900)
	for other_at in [_seen(Vector2(12.5, 2.5)), Vector2(1500, 300), _seen(Vector2(4.5, 5.5)), Fixture.slot(main.boxes, "cross", 1), main.BOXES[1].get_center(), main.Eraser.PLACES[1].get_center()]:
		var view := _view()
		var other := _down(other_at)
		_wait(400)
		var finger := _drag(from, from + Vector2(300, -50), false)
		check.same(_view(), view, "nobody moves the floor away while another finger is at %s" % other_at)
		_touch(ENDED, other, other_at)
		_touch(MOVED, finger, from + Vector2(400, -50))
		check.yes(_view() != view, "and then it slides")
		view = _view()
		other = _down(other_at)
		_touch(MOVED, finger, from + Vector2(300, -50))
		check.same(_view(), view, "until another one comes")
		_touch(ENDED, other, other_at)
		_touch(ENDED, finger, from + Vector2(300, -50))
		main._press("take back")
		main.view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)

func _pinch_after_one() -> void:
	var from := [Vector2(860, 500), Vector2(1060, 500)]
	var first := _down(from[0])
	_wait(96)
	_touch(MOVED, first, from[0] - Vector2(20, 0))
	var second := _down(from[1])
	check.same(main.pair.size(), 2, "a second finger that follows makes a hand")
	var before: float = main.view.camera.cell
	for i in range(1, 11):
		_frame([[first, MOVED, 840 + 6 * i, 500], [second, MOVED, 1060 - 6 * i, 500]])
	check.yes(main.view.camera.cell < before - 20, "which pinches, also if the first finger has begun to slide")
	_touch(ENDED, second, Vector2(1000, 500))
	var view := _view()
	for i in 20:
		_touch(MOVED, first, Vector2(900 + 10 * i, 600))
	check.same(_view(), view, "and the finger that stays does not slide the floor on")
	_touch(ENDED, first, Vector2(1100, 600))

func _palm() -> void:
	main.hands.layout.put("tree", Vector2i(8, 6), 0)
	var before := _lying()
	var view := _view()
	var spots := [Vector2(700, 700), Vector2(820, 760), Vector2(740, 850)]
	for on_tree in [false, true]:
		if on_tree:
			spots[0] = _seen(Vector2(8.5, 6.5))
			spots[1] = spots[0] + Vector2(120, 60)
			spots[2] = spots[0] + Vector2(40, 150)
		var ids := []
		for i in 3:
			ids.append(_down(spots[i]))
			_frame(ids.map(func(id): return [id, MOVED, spots[ids.find(id)].x + 40, spots[ids.find(id)].y + 20]))
		for i in 30:
			_frame(range(3).map(func(finger): return [ids[finger], MOVED, spots[finger].x + 15 * i, spots[finger].y]))
		check.same([_view(), _lying(), main.hands.held], [view, before, {}], "a palm neither slides the floor nor moves a tree")
		_frame(range(3).map(func(finger): return [ids[finger], ENDED, spots[finger].x, spots[finger].y]))
		_wait(300)

func _while_following() -> void:
	_line(3, 13)
	main.hands.layout.put("tree", Vector2i(8, 7), 0)
	_bring_train(Vector2(7.5, 5.5))
	_tap(RED)
	_wait(1000)
	var train: RefCounted = main.follow.train
	check.yes(train != null, "the screen follows a train")
	var from := Vector2(500, 900)
	var finger := _down(from)
	_wait(300)
	_touch(MOVED, finger, from + Vector2(60, 0))
	check.same(main.follow.train, train, "a finger that moves a little does not end it")
	for i in 10:
		_touch(MOVED, finger, from + Vector2(80 + 10 * i, 0))
	check.same([main.follow.train, main.follow.selected], [null, train], "one that slides the floor does, and the menu stays")
	var view := _view()
	_touch(MOVED, finger, from + Vector2(300, 0))
	check.yes(_view() != view, "and the floor goes along")
	_tap(RED)
	_wait(1000)
	_touch(MOVED, finger, from + Vector2(500, 0))
	check.same(main.follow.train, train, "the same finger does not fight a camera that is called back")
	_touch(ENDED, finger, from + Vector2(500, 0))
	var tree := _seen(Vector2(8.5, 7.5))
	_drag(tree, tree + Vector2(300, 150), false)
	check.same([main.hands.held.size(), main.follow.train], [1, train], "a tree can be moved while the screen follows")

func _first_step() -> void:
	check.same([main.hands.layout.pieces.is_empty(), main._needs_first_step()], [true, true], "an empty table says what to do first")
	_tap(Boxes.TRACKS[1].get_center())
	check.same(main._needs_first_step(), true, "and what to do next")
	_drag(_seen(Vector2(4.5, 5.5)), _seen(Vector2(9.5, 5.5)))
	check.same(main._needs_first_step(), false, "until something lies there")

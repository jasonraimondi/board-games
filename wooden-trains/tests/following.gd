extends SceneTree

## The whole screen follows a train, with simulated contacts for everything that people may do meanwhile.

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const BOX := Vector2(64, 540)
const RED := Vector2(64, 348)
const BLUE := Vector2(64, 252)
const MIDDLE := Vector2(960, 540)
const RING := [Vector2(3.5, 2.5), Vector2(11.0, 2.5), Vector2(12.5, 4.0), Vector2(12.5, 7.0), Vector2(11.0, 8.5), Vector2(4.0, 8.5), Vector2(2.5, 7.0), Vector2(2.5, 4.9)]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	# The SDK looks for its plugin once, when the Board autoload starts.
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://following-test.json"
	for test in [_buttons, _start_and_stop, _pinch, _slide, _draw_track, _rest, _tap_trains, _train_leaves, _palm, _other_buttons, _horn]:
		_open()
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Following")

## A ring with a red train that goes, and a blue one that stands on a line inside it, seen from the start.
func _open() -> void:
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	var finger := _down(_seen(RING[0]))
	_wait(Feel.HAND_TIME)
	for place in RING.slice(1):
		_move(finger, _seen(place))
	_up(finger, _seen(RING.back()))
	for x in range(5, 11):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	for place in [Vector2(6.5, 2.5), Vector2(8.0, 5.5)]:
		finger = _down(BOX)
		_move(finger, _seen(place))
		_up(finger, _seen(place))
	check.same([main.hands.layout.open_ends().size(), main.hands.trains.all.size()], [2, 2], "the table is ready")
	_train(0).goes = true
	_wait(200)

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _down(at: Vector2) -> int:
	next_id += 1
	_frame([[next_id, BEGAN, at.x, at.y]])
	return next_id

func _move(id: int, at: Vector2) -> void:
	_frame([[id, MOVED, at.x, at.y]])

func _up(id: int, at: Vector2) -> void:
	_frame([[id, ENDED, at.x, at.y]])

func _tap(at: Vector2) -> void:
	var finger := _down(at)
	_wait(100)
	_up(finger, at + Vector2(3, 0))

func _both(hand: Array, phase: int, one: Vector2, other: Vector2) -> void:
	_frame([[hand[0], phase, one.x, one.y], [hand[1], phase, other.x, other.y]])

## Moves two fingers in a straight line, as many frames as `steps`.
func _drag_both(hand: Array, from: Array, to: Array, steps := 20) -> void:
	for i in range(1, steps + 1):
		_both(hand, MOVED, from[0].lerp(to[0], float(i) / steps), from[1].lerp(to[1], float(i) / steps))

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _train(color: int) -> RefCounted:
	return main.hands.trains.all.filter(func(train): return train.color == color)[0]

func _train_place(color: int, height := 0.0) -> Vector2:
	return _seen(main.hands.trains.cars(_train(color))[1].origin, height)

func _is_in_middle(color: int) -> bool:
	return _train_place(color).distance_to(MIDDLE) < 0.5

func _lying() -> Array:
	return main.hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])

func _follows() -> int:
	return main.follow.train.color if main.follow.train else -1

func _follow_red() -> void:
	_tap(RED)
	_wait(1000)
	check.same([_follows(), _is_in_middle(0)], [0, true], "the screen follows the red train")

func _stays_still(what: String) -> void:
	var middle: Vector2 = main.view.camera.middle
	_wait(300)
	check.same([_follows(), main.view.camera.middle], [-1, middle], what)

func _buttons() -> void:
	var buttons := func(): return main.Follow.buttons(main.hands.trains)
	check.same(buttons.call().keys(), ["follow 0", "follow 1"], "there is a button for each train on the track, and none for the train in the box")
	check.same([main._button_at(RED), main._button_at(BLUE), main._button_at(Vector2(64, 156))], ["follow 0", "follow 1", ""], "in the place of its color")
	var kept: Array = [main.KEPT, main.EXIT, main.SHOW_ALL] + main.BOXES
	var places: Array = main.Follow.PLACES.map(func(place): return Rect2(place, main.Follow.SIZE))
	check.same(places.size(), main.hands.Trains.MOST, "every color has a place")
	for i in places.size():
		var others: Array = kept + places.slice(0, i)
		check.yes(Rect2(0, 0, 1920, 1080).encloses(places[i]) and not others.any(func(other): return other.intersects(places[i])), "place %d is free" % i)
	var id: int = _train(1).track[0].x
	main.hands.trains.free_piece(id)
	check.same([buttons.call().keys(), main.hands.trains.loose.size()], [["follow 0"], 1], "a loose train has none")
	_tap(BLUE)
	check.same(_follows(), -1, "and its place does nothing")

func _start_and_stop() -> void:
	var camera: TableCamera = main.view.camera
	_tap(RED)
	check.same(_follows(), 0, "a tap starts to follow")
	var last := camera.middle
	var furthest := 0.0
	var cells := [camera.cell]
	for i in 70:
		_frame()
		furthest = maxf(furthest, last.distance_to(camera.middle))
		last = camera.middle
		cells.append(camera.cell)
	check.yes(furthest < 0.25, "the camera goes there smoothly, at most %.2f cells in a frame" % furthest)
	check.yes(range(1, cells.size()).all(func(i): return cells[i] >= cells[i - 1]) and absf(camera.cell - 135.2) < 0.01, "and comes a bit closer, found %.1f" % camera.cell)
	var worst := 0.0
	var seen := {}
	for i in 900:
		_frame()
		worst = maxf(worst, _train_place(0).distance_to(MIDDLE))
		seen[_train(0).track[0].x] = true
	check.yes(worst < 0.5, "the train stays in the middle, at most %.2f pixels away" % worst)
	check.yes(seen.size() == main.hands.layout.pieces.size() - 6, "all around the ring")
	_tap(BLUE)
	_wait(1000)
	check.same([_follows(), _is_in_middle(1), absf(camera.cell - 135.2) < 0.01], [1, true, true], "another color switches to that train with the same zoom")
	_tap(RED)
	_tap(RED)
	_stays_still("the same button stops, also while the camera is on its way")
	_follow_red()
	_tap(RED)
	var cell := camera.cell
	_follow_red()
	check.yes(absf(camera.cell - cell) < 0.01, "to stop and start again does not come closer each time")

func _pinch() -> void:
	var camera: TableCamera = main.view.camera
	_follow_red()
	var pieces := _lying()
	var from := [Vector2(860, 500), Vector2(1060, 580)]
	var hand := [_down(from[0]), _down(from[1])]
	_wait(100)
	# The hand drifts to the side while it pinches.
	var to := [Vector2(1010, 520), Vector2(1110, 560)]
	for i in range(1, 31):
		_both(hand, MOVED, from[0].lerp(to[0], i / 30.0), from[1].lerp(to[1], i / 30.0))
		check.yes(_is_in_middle(0), "the train stays in the middle of a pinch")
	check.yes(camera.cell > 60 and camera.cell < 95, "a pinch zooms out, found %.1f" % camera.cell)
	var chosen := camera.cell
	_drag_both(hand, to, to.map(func(at): return at + Vector2(-500, 200)))
	check.same([_follows(), absf(camera.cell - chosen) < 0.01], [0, true], "a hand that has pinched does not end the following, wherever it goes")
	_both(hand, ENDED, Vector2(510, 720), Vector2(610, 760))
	_wait(2000)
	check.same([_follows(), absf(camera.cell - chosen) < 0.01, _is_in_middle(0)], [0, true, true], "the chosen zoom stays")
	_tap(BLUE)
	_wait(1000)
	check.same([_follows(), absf(camera.cell - chosen) < 0.01], [1, true], "also for another train")
	_tap(BLUE)
	_follow_red()
	check.yes(absf(camera.cell - chosen) < 0.01, "and for the next time")
	for one in [1, -1]:
		var still := Vector2(1000, 300)
		var goes := still + Vector2(200 if one > 0 else 390, 0)
		hand = [_down(still)]
		_wait(200)
		hand.append(_down(goes))
		_wait(100)
		for i in 20:
			goes.x += 8 * one
			_move(hand[1], goes)
		_both(hand, ENDED, still, goes)
		check.yes(_follows() == 0 and (camera.cell > chosen) == (one > 0), "a pinch may move one finger alone, and its second finger may come late, found %.1f" % camera.cell)
		chosen = camera.cell
	for limit in [[200, 390, TableCamera.CELL_NEAR], [390, 60, TableCamera.CELL_FAR]]:
		for i in 4:
			from = [MIDDLE - Vector2(limit[0] / 2.0, 0), MIDDLE + Vector2(limit[0] / 2.0, 0)]
			to = [MIDDLE - Vector2(limit[1] / 2.0, 0), MIDDLE + Vector2(limit[1] / 2.0, 0)]
			hand = [_down(from[0]), _down(from[1])]
			_wait(100)
			_drag_both(hand, from, to)
			_both(hand, ENDED, to[0], to[1])
		check.same([camera.cell, _follows()], [limit[2], 0], "the zoom ends at %d pixels for a cell" % limit[2])
	check.same([_lying(), _train(0).goes], [pieces, true], "no pinch draws or stops a train")

func _slide() -> void:
	_follow_red()
	var pieces := _lying()
	var from := [Vector2(860, 700), Vector2(1060, 740)]
	var hand := [_down(from[0]), _down(from[1])]
	_wait(100)
	var near := from.map(func(at): return at + Vector2(-40, 30))
	_drag_both(hand, from, near)
	check.same([_follows(), _is_in_middle(0)], [0, true], "a hand that trembles does not end the following")
	var far := from.map(func(at): return at + Vector2(-400, 200))
	_drag_both(hand, near, far, 10)
	check.same(_follows(), -1, "a slide does")
	var held: Vector2 = main.view.camera.screen_to_ground(far[0])
	var cell: float = main.view.camera.cell
	_drag_both(hand, far, from)
	check.yes(_seen(held).distance_to(from[0]) < 0.5 and absf(main.view.camera.cell - cell) < 0.01, "and the floor goes with the hand")
	_both(hand, ENDED, from[0], from[1])
	check.same(_lying(), pieces, "without new track")
	_stays_still("and stays there")

func _draw_track() -> void:
	_follow_red()
	var before := _lying().size()
	var at := Vector2(1100, 800)
	while main.hands.layout.owner_of(Vector2i(main.view.camera.screen_to_ground(at).floor())):
		_frame()
	var finger := _down(at)
	_wait(200)
	check.same([_follows(), _lying().size()], [0, before], "a finger that has not moved yet does not end the following")
	for i in 40:
		at += Vector2(6, 3)
		_move(finger, at)
	check.same([_follows(), _lying().size() > before], [-1, true], "a slow line does, and lays track")
	var middle: Vector2 = main.view.camera.middle
	_tap(RED)
	check.same([_follows(), main.view.camera.middle], [-1, middle], "nobody can move the floor away under a line")
	_up(finger, at)
	_stays_still("and the floor stays where the line is")

func _rest() -> void:
	for y in [120, 960]:
		_follow_red()
		var pieces := _lying()
		var at := Vector2(500, y)
		while main.hands.layout.owner_of(Vector2i(main.view.camera.screen_to_ground(at).floor())):
			_frame()
		var finger := _down(at)
		var ground: Vector2 = main.view.camera.screen_to_ground(at)
		var furthest := 0.0
		for i in 400:
			_move(finger, at + Vector2(i % 7, i % 5))
			furthest = maxf(furthest, ground.distance_to(main.view.camera.screen_to_ground(at)))
		check.yes(furthest > 5, "the floor moves %.1f cells below a finger" % furthest)
		check.same([_follows(), _lying(), main.hands.held], [0, pieces, {}], "that rests and draws nothing")
		_tap(RED)
		_wait(200)
		check.same([_follows(), _lying()], [-1, pieces], "nor when the following ends")
		_up(finger, at + Vector2(5, 5))
		check.same(_lying(), pieces, "nor when it lifts")

func _tap_trains() -> void:
	var red := _train(0)
	_tap(RED)
	_wait(300)
	_tap(_train_place(0, Shapes.CAR_MIDDLE))
	check.same([red.goes, _follows()], [false, 0], "a tap stops the train while the camera is on its way to it")
	_wait(1500)
	_tap(_train_place(0, Shapes.CAR_MIDDLE))
	check.same([red.goes, _follows()], [true, 0], "and starts it again")
	_wait(1500)
	var finger := _down(_train_place(0, Shapes.CAR_MIDDLE))
	_wait(600)
	_up(finger, MIDDLE)
	check.same([red.goes, main.hands.trains.all.has(red), _follows()], [false, true, 0], "so does a slow tap, though the floor moves below the finger")
	_wait(1000)
	_tap(MIDDLE - Vector2(0, 20))
	_wait(500)
	var blue := _train(1)
	var frames := 0
	while not Rect2(200, 100, 1520, 880).has_point(_train_place(1)) and frames < 2000:
		_frame()
		frames += 1
	_tap(_train_place(1, Shapes.CAR_MIDDLE))
	check.same([blue.goes, _follows()], [true, 0], "a tap starts another train that passes by")

func _train_leaves() -> void:
	_follow_red()
	var finger := _down(_train_place(0, Shapes.CAR_MIDDLE))
	_wait(200)
	for i in 30:
		_move(finger, MIDDLE + Vector2(0, -5 * i))
	check.same([main.hands.carried.size(), main.hands.trains.all.size()], [1, 1], "a slow drag takes the train off the track")
	_stays_still("which ends the following")
	check.same(main._button_at(RED), "", "and its button is gone")
	var place := Vector2(7.5, 2.5)
	_move(finger, _seen(place))
	_up(finger, _seen(place))
	check.same([_follows(), main._button_at(RED)], [-1, "follow 0"], "back on the track it has a button, and nobody follows it")
	_follow_red()
	main.hands.trains.free_piece(_train(0).track[0].x)
	_stays_still("track that is taken from under the train ends it too")

func _palm() -> void:
	_follow_red()
	var cell: float = main.view.camera.cell
	var spots := [Vector2(700, 700), Vector2(820, 760), Vector2(740, 850)]
	for push in [[Vector2(0, 0), Vector2(90, 0)], [Vector2(100, 0), Vector2(100, 0)]]:
		var ids := [_down(spots[0]), _down(spots[1])]
		_both(ids, MOVED, spots[0] + push[0], spots[1] + push[1])
		ids.append(_down(spots[2]))
		for i in 20:
			_frame(range(3).map(func(finger): return [ids[finger], MOVED, spots[finger].x + 15 * i, spots[finger].y - 9 * i * finger]))
		check.same([_follows(), main.view.camera.cell, _is_in_middle(0)], [0, cell, true], "a palm neither zooms nor ends the following, also if its first two touches move")
		_frame(range(3).map(func(finger): return [ids[finger], ENDED, spots[finger].x, spots[finger].y]))
		_wait(200)

func _other_buttons() -> void:
	_follow_red()
	_tap(main.SHOW_ALL.get_center())
	check.yes(main.hands.layout.cells().all(func(place): return Rect2(128, 0, 1664, 1080).has_point(_seen(Vector2(place) + Vector2(0.5, 0.5)))), "the button for all track shows it")
	_stays_still("and ends the following")
	_follow_red()
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	check.same([main.view.camera.middle, main.view.camera.cell], [TableCamera.START, TableCamera.CELL], "to clear the table brings the first view back")
	_stays_still("and ends the following too")

func _horn() -> void:
	var horn: AudioStreamPlayer = main.sound.players.horn
	var place := Vector2(200, 236)
	check.same(main._button_at(place), "", "there is no horn while no train is followed")
	_follow_red()
	check.same(main._button_at(place), "horn", "beside the button of the followed train is one")
	check.yes(main._seen_floor()[1].any(func(cover): return cover.has_point(main.view.camera.screen_to_ground(place))), "and no train that crashes lands below it")
	var pieces := _lying()
	var finger := _down(place)
	check.same(horn.playing, true, "it toots when the finger comes down")
	horn.stop()
	_wait(600)
	_up(finger, place)
	check.same([horn.playing, _follows(), _train(0).goes, _lying()], [false, 0, true, pieces], "and not again when it lifts, and changes nothing else")
	_tap(RED)
	check.same(main._button_at(place), "", "it goes when the following ends")
	var kept: Array = [main.KEPT, main.EXIT, main.SHOW_ALL, main.TAKE_BACK] + main.BOXES + main.TOY_BOXES + main.Follow.PLACES.map(func(corner): return Rect2(corner, main.Follow.SIZE))
	_tap(RED)
	for color in main.hands.Trains.MOST:
		main.follow.train.color = color
		var rect: Rect2 = main.follow.horn().horn
		check.yes(Rect2(0, 0, 1920, 1080).encloses(rect) and not kept.any(func(other): return other.intersects(rect)), "the horn of train %d covers nothing" % color)
		check.yes(rect.get_center().distance_to(main.Follow.buttons(main.hands.trains)["follow %d" % color].get_center()) < 200 and rect.size.x >= 110 and rect.size.y >= 100, "is near its button, and at least 30 by 28 mm")

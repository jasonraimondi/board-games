extends SceneTree

## The whole screen follows a train, with simulated contacts for everything that people may do meanwhile.

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
## On the front of a drawer. A train that is let go there is put away.
const CHEST := Vector2(64, 540)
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
	for test in [_buttons, _start_and_stop, _long_train, _long_train_on_turntable, _pinch, _slide, _draw_track, _rest, _tap_trains, _train_leaves, _palm, _other_buttons, _menu, _menu_buttons, _selection, _eyes, _hidden_controls, _in_hands_when_hidden, _controls_come_back]:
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
	main.drawers.picked = "track"
	var finger := _down(_seen(RING[0]))
	_wait(Feel.HAND_TIME)
	for place in RING.slice(1):
		_move(finger, _seen(place))
	_up(finger, _seen(RING.back()))
	for x in range(5, 11):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	for place in [Vector2(6.5, 2.5), Vector2(8.0, 5.5)]:
		finger = _down(Fixture.slot(main.drawers, "steam"))
		_move(finger, _seen(place))
		Fixture.shut(main.drawers)
		_up(finger, _seen(place))
	check.same([main.hands.layout.open_ends().size(), main.hands.trains.all.size()], [2, 2], "the table is ready")
	for color in 2:
		main.hands.trains.all[color].color = color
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
	return _seen(main.hands.trains.cars(_train(color))[0].origin, height)

func _is_in_middle(color: int) -> bool:
	return _train_place(color).distance_to(MIDDLE) < 0.5

func _lying() -> Array:
	return main.hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])

func _follows() -> int:
	return main.follow.train.color if main.follow.train else -1

func _follow_red() -> void:
	_tap_train(0)
	_wait(1000)
	check.same([_follows(), _is_in_middle(0)], [0, true], "the screen follows the red train")

## Another train can be chosen once the menu of the selected one is closed.
func _tap_train(color: int) -> void:
	if _selected() not in [-1, color]:
		_tap(main.Follow.MENU_BUTTONS.deselect.get_center())
	_tap(Fixture.button(main, "follow %d" % color))

func _selected() -> int:
	return main.follow.selected.color if main.follow.selected else -1

func _stays_still(what: String) -> void:
	var middle: Vector2 = main.view.camera.middle
	_wait(300)
	check.same([_follows(), main.view.camera.middle], [-1, middle], what)

func _buttons() -> void:
	var buttons := func(): return main.follow.buttons(main.hands.trains.all)
	check.same(buttons.call().keys(), ["show all", "follow 0", "follow 1", "take back"], "there is a button for each train on the track, and none for those in the drawers")
	check.same([main._button_at(Fixture.button(main, "follow 0")), main._button_at(Fixture.button(main, "follow 1"))], ["follow 0", "follow 1"], "where it is drawn")
	var kept: Array = Fixture.controls(main).filter(func(control): return control != main.Follow.MENU_SHELF) + main.Bins.PLACES
	var every := range(main.hands.Trains.MOST).map(func(color):
		var train: Trains.Train = Trains.Train.new()
		train.color = color
		return train)
	var places: Array = main.follow.buttons(every).values()
	check.same(places.size(), main.hands.Trains.MOST + 2, "every color has a place")
	for i in places.size():
		var others: Array = kept + places.slice(0, i)
		check.yes(Rect2(0, 0, 1920, 1080).encloses(places[i]) and not others.any(func(other): return other.intersects(places[i])), "place %d is free" % i)
	var id: int = _train(1).track[0].x
	var blue := Fixture.button(main, "follow 1")
	main.hands.trains.free_piece(id)
	check.same([buttons.call().keys(), main.hands.trains.loose.size()], [["show all", "follow 0", "take back"], 1], "a loose train has none")
	_tap(blue)
	check.same(_follows(), -1, "and its place does nothing")

func _start_and_stop() -> void:
	var camera: TableCamera = main.view.camera
	_tap_train(0)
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
	check.yes(worst < 0.5, "the engine stays in the middle, at most %.2f pixels away" % worst)
	check.yes(seen.size() == main.hands.layout.pieces.size() - 6, "all around the ring")
	_tap_train(1)
	_wait(1000)
	check.same([_follows(), _is_in_middle(1), absf(camera.cell - 135.2) < 0.01], [1, true, true], "another color switches to that train with the same zoom")
	_tap_train(0)
	_tap_train(0)
	_stays_still("the same button stops, also while the camera is on its way")
	_follow_red()
	_tap_train(0)
	var cell := camera.cell
	_follow_red()
	check.yes(absf(camera.cell - cell) < 0.01, "to stop and start again does not come closer each time")

## Goes on for some frames, in which the engine must stay in the middle and the floor must move evenly. Returns the cells that it moved.
func _ride(frames: int, fastest: float, what: String) -> float:
	var last: Vector2 = main.view.camera.middle
	var last_step := Vector2.INF
	var apart := 0.0
	var longest := 0.0
	var jerk := 0.0
	var way := 0.0
	for i in frames:
		_frame()
		var step: Vector2 = main.view.camera.middle - last
		last = main.view.camera.middle
		apart = maxf(apart, _train_place(0).distance_to(MIDDLE))
		longest = maxf(longest, step.length())
		if last_step != Vector2.INF:
			jerk = maxf(jerk, step.distance_to(last_step))
		last_step = step
		way += step.length()
	var second := FRAME / 1000.0
	check.yes(apart < 0.5, "%s: the engine stays in the middle, at most %.2f pixels away" % [what, apart])
	check.yes(longest < fastest * second * 1.02, "%s: the floor never jumps, at most %.4f cells in a frame" % [what, longest])
	check.yes(jerk < 0.005, "%s: and moves evenly, its step changes by at most %.4f cells" % [what, jerk])
	return way

func _long_train() -> void:
	var red := _train(0)
	_follow_red()
	for wagons in range(3, Trains.MOST_WAGONS + 1):
		main._press("more")
		_ride(20, Feel.SPEEDS[2], "with %d wagons" % wagons)
		check.same(red.wagons, wagons, "a wagon more")
	red.set_step(3)
	_ride(100, Feel.SPEEDS[3], "faster")
	check.yes(_ride(700, Feel.SPEEDS[3], "15 wagons around the ring") > 30, "it goes around")
	main._press("eye 0")
	main._press("turn")
	_ride(200, Feel.SPEEDS[3], "15 wagons that brake and turn, without the controls")
	check.same([red.way, red.goes], [-1, true], "the engine pushes")
	_ride(700, Feel.SPEEDS[3], "15 wagons ahead, around the ring")
	main._press("eye 0")
	for wagons in range(Trains.MOST_WAGONS - 1, -1, -1):
		main._press("fewer")
		_ride(20, Feel.SPEEDS[3], "with %d wagons, pushed" % wagons)
		check.same(red.wagons, wagons, "a wagon less")

func _long_train_on_turntable() -> void:
	var layout: RefCounted = main.hands.layout
	for at in [Vector2i(20, 6), Vector2i(21, 6), Vector2i(26, 6), Vector2i(27, 6)]:
		layout.put("straight", at, 0)
	var table: int = layout.put("turntable", Vector2i(23, 5), 0)
	var train: RefCounted = main.hands.trains.landing(Vector2(24.5, 6.5))
	main.hands.trains.remove(_train(0))
	main.hands.trains.add(train)
	check.same([train.color, train.track[0].x], [0, table], "a train stands on the turntable")
	_follow_red()
	layout.wishes[table] = true
	var way := _ride(200, 3.0, "on a turntable that turns")
	check.yes(way > 1, "the floor goes along with the engine, %.2f cells" % way)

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
	_tap_train(1)
	_wait(1000)
	check.same([_follows(), absf(camera.cell - chosen) < 0.01], [1, true], "also for another train")
	_tap_train(1)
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
	main.drawers.picked = "track"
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
	_tap_train(0)
	check.same([_follows(), main.view.camera.middle], [-1, middle], "nobody can move the floor away under a line")
	_up(finger, at)
	_stays_still("and the floor stays where the line is")

func _rest() -> void:
	for y in [120, 890]:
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
		_tap_train(0)
		_wait(200)
		check.same([_follows(), _lying()], [-1, pieces], "nor when the following ends")
		_up(finger, at + Vector2(5, 5))
		check.same(_lying(), pieces, "nor when it lifts")

func _tap_trains() -> void:
	var red := _train(0)
	_tap_train(0)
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
	check.same(main.follow.buttons(main.hands.trains.all).has("follow 0"), false, "and its button is gone")
	var place := Vector2(7.5, 2.5)
	_move(finger, _seen(place))
	_up(finger, _seen(place))
	check.same([_follows(), main._button_at(Fixture.button(main, "follow 0"))], [-1, "follow 0"], "back on the track it has a button, and nobody follows it")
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
	_tap(Fixture.button(main, "show all"))
	check.yes(main.hands.layout.cells().all(func(place): return Rect2(128, 0, 1664, 1080).has_point(_seen(Vector2(place) + Vector2(0.5, 0.5)))), "the button for all track shows it")
	_stays_still("and ends the following")
	for y in range(9, 14):
		main.hands.layout.put("straight", Vector2i(8, y), 1)
	for is_open in [true, false]:
		if not is_open:
			main._deselect()
		_tap(Fixture.button(main, "show all"))
		var hidden: Array = main.hands.layout.cells().filter(func(cell):
			var place := Rect2(_seen(cell), Vector2.ZERO).expand(_seen(cell + Vector2i.ONE))
			return not Rect2(0, 0, 1920, 1080).encloses(place) or main._covers().any(func(cover): return cover.intersects(place)))
		check.same([_selected(), hidden], [0 if is_open else -1, []], "all of a high layout is seen, and above the menu of a train if that is open")
	_follow_red()
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	check.same([main.view.camera.middle, main.view.camera.cell], [TableCamera.START, TableCamera.CELL], "to clear the table brings the first view back")
	_stays_still("and ends the following too")

func _menu() -> void:
	var menu: Rect2 = main.Follow.MENU
	var shelf: Rect2 = main.Follow.MENU_SHELF
	var buttons: Dictionary = main.Follow.MENU_BUTTONS
	var kept: Array = Fixture.controls(main).filter(func(control): return control != shelf) + main.Bins.PLACES
	check.yes(Rect2(0, 0, 1920, 1080).encloses(shelf) and shelf.encloses(menu) and not kept.any(func(other): return other.intersects(shelf)), "the shelf with the menu covers no drawer, eraser, bin or button")
	check.yes(buttons.has("caboose") and shelf.position.x > 275 and shelf.end.x < 1645, "with the key for the caboose it still fits between the bins, found %s" % shelf)
	for button in buttons:
		var others: Array = buttons.keys().filter(func(other): return other != button).map(func(other): return buttons[other])
		check.yes(menu.encloses(buttons[button]) and not others.any(func(other): return other.intersects(buttons[button])) and buttons[button].size.x >= 80 and buttons[button].size.y >= 84, "its button %s has a place, and at least 22 mm" % button)
		check.yes(main._button_at(buttons[button].get_center()) != button, "which does nothing while no train is selected")
	_follow_red()
	check.yes(main._seen_floor()[1].any(func(cover): return cover.has_point(main.view.camera.screen_to_ground(menu.get_center()))), "no train that crashes lands below it")
	_tap_train(0)
	_wait(300)
	main.view.camera.look_at_floor(TableCamera.START, 104)
	_train(0).goes = false
	var table := _lying()
	main._press_follow(0)
	main._stop_following()
	main.view.camera.look_at_floor(TableCamera.START, 104)
	for from in [menu.position + Vector2(3, 3), buttons.turn.get_center(), Vector2(buttons.horn.end.x + 2, menu.get_center().y)]:
		var finger := _down(from)
		_wait(600)
		for i in 40:
			_move(finger, from + Vector2(0, -8 * i))
		_up(finger, from + Vector2(0, -320))
		check.same([_lying(), main.hands.held, _selected(), _train(0).way], [table, {}, 0, 1], "a finger that comes down on the menu draws, lifts and turns nothing, wherever it goes")

func _menu_buttons() -> void:
	var buttons: Dictionary = main.Follow.MENU_BUTTONS
	_follow_red()
	var pieces := _lying()
	for sound in ["horn", "bell"]:
		var player: AudioStreamPlayer2D = main.sound.players[sound]
		var finger := _down(buttons[sound].get_center())
		check.same(player.playing, true, "the %s is heard when the finger comes down" % sound)
		player.stop()
		_wait(600)
		_up(finger, buttons[sound].get_center())
		check.same([player.playing, _follows(), _train(0).goes, _train(0).way, _lying()], [false, 0, true, 1, pieces], "and not again when it lifts, and changes nothing else")
	_tap(buttons.turn.get_center())
	check.same([_train(0).heads(), main.shown_menu.heads, _follows()], [-1, -1, 0], "a tap on the arrows sends the train back and shows it, and the screen follows it")
	_wait(1000)
	check.same([_train(0).way, _train(0).goes, _is_in_middle(0)], [-1, true, true], "with the wagons ahead")
	_tap_train(1)
	_wait(300)
	check.same([main.shown_menu.heads, _train(1).goes], [1, false], "for the blue train it shows forward")
	_tap(buttons.turn.get_center())
	check.same([_train(1).way, _train(1).goes, _train(0).way], [-1, false, -1], "which stands, turns, and still stands")
	_train(1).goes = true
	var was: int = _train(1).way
	for i in 1000:
		_frame()
		if _train(1).way != was:
			break
	_frame()
	check.same([_train(1).way, main.shown_menu.heads], [1, 1], "a train that turns by itself at the end of its track turns in the menu too")
	_tap(buttons.deselect.get_center())
	check.same([_selected(), _follows(), main.follow.buttons(main.hands.trains.all).has("deselect")], [-1, -1, false], "the cross closes the menu")
	_stays_still("and ends the following")

func _selection() -> void:
	var camera: TableCamera = main.view.camera
	_follow_red()
	check.same(_selected(), 0, "a train that is followed is selected")
	var hand := [_down(Vector2(860, 300)), _down(Vector2(1060, 340))]
	_wait(100)
	_drag_both(hand, [Vector2(860, 300), Vector2(1060, 340)], [Vector2(500, 500), Vector2(700, 540)])
	_both(hand, ENDED, Vector2(500, 500), Vector2(700, 540))
	check.same([_follows(), _selected(), main._button_at(main.Follow.MENU_BUTTONS.turn.get_center())], [-1, 0, "turn"], "two fingers that slide the floor leave the menu")
	_wait(300)
	_tap(main.Follow.MENU_BUTTONS.turn.get_center())
	check.same([_train(0).heads(), _follows()], [-1, -1], "which works without the camera")
	_follow_red()
	check.same(_selected(), 0, "the button of the train brings the camera back")
	var eraser := _down(main.Eraser.PLACES[0].get_center())
	_move(eraser, Vector2(900, 200))
	check.same([_follows(), _selected()], [-1, 0], "an eraser leaves the menu too")
	_tap_train(1)
	check.same([_follows(), _selected()], [-1, 1], "another button selects its train even then, and moves no floor")
	_up(eraser, main.Eraser.PLACES[0].get_center())
	_tap_train(1)
	_wait(1000)
	check.same([_follows(), _is_in_middle(1)], [1, true], "and follows it at the next tap")
	_tap_train(0)
	check.same([_follows(), _selected()], [0, 0], "the button of another train selects that one instead")
	_tap(Fixture.button(main, "show all"))
	check.same([_follows(), _selected()], [-1, 0], "the button for all track leaves the menu")
	_follow_red()
	_tap_train(0)
	check.same([_follows(), _selected()], [-1, -1], "a second tap on a train that is followed deselects it")
	_follow_red()
	main._stop_following()
	main.hands.trains.free_piece(_train(0).track[0].x)
	_frame()
	check.same(_selected(), -1, "a train that loses its track loses the menu")
	_tap_train(1)
	main._stop_following()
	camera.look_at_floor(TableCamera.START, 104)
	var finger := _down(_train_place(1, Shapes.CAR_MIDDLE))
	_wait(200)
	for i in 30:
		_move(finger, _seen(Vector2(8, 5.5)) + Vector2(0, -8 * i))
	check.same([main.hands.carried.size(), _selected()], [1, -1], "so does one that is taken off the table")
	_up(finger, CHEST)

const LEFT_EYE := Vector2(960, 904)
const RIGHT_EYE := Vector2(960, 176)

func _covers() -> Array:
	return [main.KEPT, main.EXIT, main.Follow.MENU_SHELF] + main.Drawers.fixed() + main.Drawers.buttons().values() + main.Eraser.PLACES + main.Follow.MENU_BUTTONS.values()

func _eyes() -> void:
	check.same([main._button_at(LEFT_EYE), main._button_at(RIGHT_EYE)], ["", ""], "without a train in the middle there is no eye")
	var eyes: Array = main.Follow.EYES
	check.yes(eyes.all(func(eye): return Rect2(0, 0, 1920, 1080).encloses(eye) and not _covers().any(func(cover): return cover.grow(8).intersects(eye))), "the eyes have a place of their own")
	check.same(eyes[1].get_center(), Vector2(1920, 1080) - eyes[0].get_center(), "and people at both long sides see the same")
	_follow_red()
	for eye in [LEFT_EYE, RIGHT_EYE]:
		check.same(main.view._cabinet.visible, true, "the drawers are seen")
		_tap(eye)
		_frame()
		check.same([main.follow.hides, main.view._cabinet.visible, _follows()], [true, false, 0], "a tap on an eye hides them, and the screen still follows")
		check.same([main._button_at(LEFT_EYE), main._button_at(RIGHT_EYE)], ["eye 0", "eye 1"], "the eyes stay where they are")
		_wait(2000)
		check.same([main.follow.hides, _is_in_middle(0)], [true, true], "for as long as people like")
		_tap(eye)
		_frame()
		check.same([main.follow.hides, main.view._cabinet.visible, _follows()], [false, true, 0], "another tap brings all back")
	_tap(LEFT_EYE)
	board.pause_result_received.emit("RESUME", "", [])
	_wait(400)
	check.same([main.follow.hides, _follows()], [true, 0], "Board's menu changes nothing of that")
	_tap(RIGHT_EYE)
	check.same(main.follow.hides, false, "and the eyes still work after it")
	_tap(LEFT_EYE)
	var quits := board.quits
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, quits + 1, "Quit in Board's menu works while all is hidden")

func _hidden_controls() -> void:
	_follow_red()
	_train(1).goes = false
	# So that the train goes on, and yet each place on the screen has bare floor.
	_tap(LEFT_EYE)
	var table := _lying()
	var before := [_train(0).wagons, _train(0).heads(), _train(0).step(), main.drawers.open.size(), main.drawers.picked]
	var quits := board.quits
	for cover in _covers():
		if cover == main.KEPT:
			continue
		var at: Vector2 = cover.get_center()
		check.same([main._button_at(at), main._is_in_drawers(at)], ["", false], "nothing is hidden at %s that takes a touch" % at)
		var finger := _down(at)
		check.same([main.hands._touched.size() + main.hands._taps.size(), main.drawers._touches, main.eraser._touches, main.hands.carried], [1, {}, {}, {}], "a finger there reaches the table")
		_up(finger, at)
		_wait(200)
	check.same([main.follow.hides, board.quits, _lying().size(), main.hands.trains.all.size()], [true, quits, table.size(), 2], "taps on hidden buttons do nothing")
	check.same([_train(0).wagons, _train(0).heads(), _train(0).step(), main.drawers.open.size(), main.drawers.picked], before, "nor change anything")
	var finger := _down(Vector2(64, 640))
	for i in 60:
		_move(finger, Vector2(64 + 6 * i, 640))
	check.same([_follows(), main.follow.hides, main.view._cabinet.visible], [-1, false, true], "a line that begins where a drawer was ends the following, and so the controls are back")
	_up(finger, Vector2(424, 640))

func _in_hands_when_hidden() -> void:
	_follow_red()
	# A toy and a train from their drawers and a piece from the table, each above a place that a control covers.
	var goals := {"toy": Vector2(64, 500), "train": Vector2(64, 540), "piece": Vector2(64, 330)}
	main.hands.layout.put("tree", Vector2i(60, 60), 0, 900)
	for what in goals:
		var at := Fixture.slot(main.drawers, "tree" if what == "toy" else "steam")
		var finger := _down(at)
		if what == "piece":
			var touch: int = main.places.keys()[0]
			main.hands.cancel(touch)
			main.drawers.let_go(touch)
			main.hands._pick_up(touch, 900, Vector2(60.5, 60.5))
		_move(finger, Vector2(700, 300))
		check.same(main.hands.held.size() + main.hands.carried.size(), 1, "a finger holds the %s" % what)
		_tap(LEFT_EYE)
		_wait(100)
		check.same([main.follow.hides, main.hands.held.size() + main.hands.carried.size()], [true, 1], "and still does after all is hidden")
		var count: int = main.hands.layout.pieces.size()
		for i in 10:
			_move(finger, goals[what] + Vector2(i, 0))
		if what == "train":
			# Below the chest there is track now.
			var ground := Vector2i(main.view.camera.screen_to_ground(goals[what]).floor())
			for x in range(-4, 5):
				main.hands.layout.put("straight", ground + Vector2i(x, 0), 0)
			count = main.hands.layout.pieces.size()
			_move(finger, main.view.camera.ground_to_screen(Vector2(ground) + Vector2(0.5, 0.5)))
			_up(finger, main.view.camera.ground_to_screen(Vector2(ground) + Vector2(0.5, 0.5)))
			check.same([main.hands.trains.all.size(), main.hands.layout.pieces.size()], [3, count], "the train lands on the track there")
		else:
			_up(finger, goals[what] + Vector2(9, 0))
			var trees: Array = main.hands.layout.pieces.values().filter(func(piece): return piece.kind == "tree" and piece.cell != Vector2i(60, 60))
			check.same([main.hands.held, main.hands.layout.pieces.size(), trees.size()], [{}, count + 1, 1 if what == "toy" else 2], "the %s lands on the table there" % what)
		check.same(main.follow.hides, true, "with all still hidden")
		_tap(LEFT_EYE)
	var toy := _down(Fixture.slot(main.drawers, "tree"))
	_tap(LEFT_EYE)
	_move(toy, Vector2(700, 200))
	check.same([main.follow.hides, main.hands.held.size()], [true, 1], "a toy that a finger already has in the drawer still comes out")
	_up(toy, Vector2(700, 200))
	_tap(LEFT_EYE)
	main.needs_exit = true
	var pressed := _down(main.EXIT.get_center())
	var quits := board.quits
	_tap(LEFT_EYE)
	_up(pressed, main.EXIT.get_center())
	check.same([main.follow.hides, board.quits], [true, quits], "a button that is hidden below a finger does nothing when it lifts")

func _controls_come_back() -> void:
	var ends := {
		"the train is lifted": func(): main.hands.trains.free_piece(_train(0).track[0].x),
		"the train crashes": func(): main.hands.trains._throw_off([_train(0)] as Array[Trains.Train]),
		"the table is cleared": func(): board.pause_result_received.emit("CUSTOM_ACTION", "clear", []),
		"the speed test begins": func(): board.pause_result_received.emit("CUSTOM_ACTION", "speed", []),
		"two fingers slide the floor": func():
			var hand := [_down(Vector2(860, 300)), _down(Vector2(1060, 340))]
			_wait(100)
			_drag_both(hand, [Vector2(860, 300), Vector2(1060, 340)], [Vector2(500, 500), Vector2(700, 540)])
			_both(hand, ENDED, Vector2(500, 500), Vector2(700, 540)),
	}
	for what in ends:
		if what != ends.keys()[0]:
			main.free()
			_open()
		_follow_red()
		_tap(LEFT_EYE)
		check.same([main._button_at(Fixture.button(main, "show all")), main.follow.hides], ["", true], "the button for all track is hidden")
		ends[what].call()
		_frame()
		var button := ["back", main.Speed.BACK.get_center()] if main.speed else ["show all", Fixture.button(main, "show all")]
		check.same([main._button_at(button[1]), main.follow.hides], [button[0], false], "when %s, the buttons are back" % what)
	main.free()
	_open()
	_follow_red()
	_tap(LEFT_EYE)
	main.needs_exit = true
	# Whatever goes wrong with the train and in the frames, a touch alone must bring Exit back.
	for stuck in ["the train is gone and no frame comes", "nobody is followed"]:
		var train: RefCounted = main.follow.train
		if stuck == "nobody is followed":
			main.follow.train = null
		else:
			main.hands.trains.all.clear()
		next_id += 1
		board.report([[next_id, BEGAN, RIGHT_EYE.x, RIGHT_EYE.y]])
		board.report([[next_id, ENDED, RIGHT_EYE.x, RIGHT_EYE.y]])
		var quits := board.quits
		next_id += 1
		board.report([[next_id, BEGAN, main.EXIT.get_center().x, main.EXIT.get_center().y]])
		board.report([[next_id, ENDED, main.EXIT.get_center().x, main.EXIT.get_center().y]])
		check.same([main.follow.hides, board.quits], [false, quits + 1], "if %s, the eye brings Exit back, and it works" % stuck)
		main.follow.train = train
		main.follow.hides = true

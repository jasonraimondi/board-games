extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
const BOX := Vector2(64, 540)
const OTHER_BOX := Vector2(1856, 540)
const EXIT := Vector2(1856, 1020)
const BACK := Vector2(1856, 916)
const OVAL := [Vector2(4.5, 2.5), Vector2(9.0, 2.5), Vector2(10.5, 4.0), Vector2(10.5, 6.0), Vector2(9.0, 7.5), Vector2(4.0, 7.5), Vector2(2.5, 6.0), Vector2(2.5, 4.9)]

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
	check.same(root.get_final_transform(), Transform2D.IDENTITY, "the window is as large as Board's screen")
	_open()
	_menu_waits_for_the_services()
	_the_camera()
	_draw_and_ride()
	_raised_parts()
	_menu_and_touches()
	_pieces_and_corners()
	_window()
	_two_people()
	_glide_around()
	_show_all()
	_speed()
	_exit()
	_broken_start()
	check.finish(self, "Table")

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)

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
	var id := _down(at)
	_wait(60)
	_up(id, at + Vector2(3, 0))

## Godot's own camera, and not the two functions of the game, says where a place is on the screen.
func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _draw(points: Array, lifts := true) -> int:
	var id := _down(_seen(points[0]))
	_wait(Feel.HAND_TIME)
	for point in points.slice(1):
		_move(id, _seen(point))
	if lifts:
		_up(id, _seen(points.back()))
	return id

func _pieces() -> int:
	return main.hands.layout.pieces.size()

func _cars() -> Array:
	return main.view._cars.filter(func(car): return car.visible)

func _shown_track() -> int:
	return main.view._track.values().map(func(many): return many.multimesh.visible_instance_count).reduce(func(sum, count): return sum + count)

func _shown_preview() -> int:
	return main.view._preview.values().map(func(many): return many.multimesh.visible_instance_count).reduce(func(sum, count): return sum + count)

func _menu_waits_for_the_services() -> void:
	_wait(100)
	check.same(board.contexts, [], "no menu before the services are bound")
	check.same(main.menu_offered, false, "and none is counted as set")
	board.bound = true
	_wait(50)
	check.same(board.contexts, [{"gameName": "Wooden Trains", "offerSaveOption": false, "customButtons": [
		{"id": "clear", "title": "Clear the table", "icon": "circulararrow"},
		{"id": "speed", "title": "Speed test", "icon": "square"}]}], "Board's settings button has a menu, once")

func _the_camera() -> void:
	var camera: TableCamera = main.view.camera
	for view in [[TableCamera.START, 104.0], [Vector2(3, -7), 40.0], [Vector2(5000.3, -3000.7), 156.0], [Vector2(-4000, 2500), 60.0]]:
		camera.look_at_floor(view[0], view[1])
		for corner in [Vector2.ZERO, Vector2(1920, 0), Vector2(0, 1080), Vector2(1920, 1080), Vector2(960, 540)]:
			var place := camera.screen_to_ground(corner)
			check.yes(_seen(place).distance_to(corner) < 0.2, "a touch at %s reaches the place that is drawn there, %s" % [corner, view])
			check.yes(_seen(camera.screen_to_ground(corner, 0.5), 0.5).distance_to(corner) < 0.2, "and at half a cell above the ground")
			check.yes(camera.ground_to_screen(place).distance_to(corner) < 0.2, "and back")
	camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	for rect in main.BOXES + [main.EXIT, main.SHOW_ALL, Speed.BACK, Speed.PANEL]:
		check.yes(not rect.intersects(main.KEPT), "%s leaves Board's settings button free" % rect)
		check.yes(Rect2(0, 0, 1920, 1080).encloses(rect), "%s is on the screen" % rect)

func _draw_and_ride() -> void:
	var finger := _draw(OVAL, false)
	var drawn := _pieces()
	check.yes(_shown_preview() > 0 and _shown_track() == drawn, "the missing pieces show pale")
	_up(finger, _seen(OVAL.back()))
	check.same([main.hands.layout.open_ends().size(), _shown_track(), _shown_preview()], [0, _pieces(), 0], "an oval closes when the finger lifts")
	check.yes(_pieces() > drawn, "with new pieces")
	check.same(_cars().size(), 6, "a train in each box")
	var second := _down(BOX)
	_move(second, _seen(Vector2(6, 3)))
	check.same(_cars().size(), 6, "the train under the finger and its landing place, and none in the boxes")
	_up(second, _seen(Vector2(6, 3)))
	check.same([main.hands.trains.all.size(), _cars().size()], [1, 3], "a second finger brings the train")
	var stands: Vector3 = _cars()[0].position
	_wait(500)
	check.same(_cars()[0].position, stands, "it stands until a tap")
	_tap(_seen(Vector2(stands.x, stands.z), 0.3))
	var turned := 0.0
	var worst := 0.0
	var frames := 0
	var last := Vector2(stands.x, stands.z)
	while turned < 3 * TAU and frames < 5000:
		_frame()
		frames += 1
		for car in _cars():
			worst = maxf(worst, _off_the_line(Vector2(car.position.x, car.position.z)))
		var at := Vector2(_cars()[0].position.x, _cars()[0].position.z)
		turned += (last - Vector2(6.5, 5)).angle_to(at - Vector2(6.5, 5))
		last = at
	check.yes(turned >= 3 * TAU, "a tap starts it, and it goes three times around")
	check.yes(worst < 0.01, "within 0.01 cell of the middle of the track, found %.4f" % worst)

## The distance from the middle line of a track of 8 by 5 cells with corners of 1.5 cells, around (6.5, 5).
static func _off_the_line(at: Vector2) -> float:
	var out := (at - Vector2(6.5, 5)).abs() - Vector2(2.5, 1.0)
	return absf(out.max(Vector2.ZERO).length() + minf(maxf(out.x, out.y), 0) - 1.5)

func _raised_parts() -> void:
	var train: RefCounted = main.hands.trains.all[0]
	var headings := {}
	var missed := []
	for i in 40:
		_wait(700)
		var car: Transform3D = _cars()[0].transform
		var quarter := posmod(roundi(car.basis.x.signed_angle_to(Vector3.RIGHT, Vector3.DOWN) / (PI / 2)), 4)
		if headings.has(quarter):
			continue
		headings[quarter] = true
		for part in [Vector3(0.38, 0.45, 0), Vector3(-0.23, 0.63, 0), Vector3(0.24, 0.6, 0), Vector3(-0.2, 0.3, 0.13)]:
			var went: bool = train.goes
			car = _cars()[0].transform
			_down(main.view.camera.unproject_position(car * part))
			_up(next_id, main.view.camera.unproject_position(car * part))
			if train.goes == went:
				missed.append([quarter, part])
		train.goes = true
	check.same(headings.size(), 4, "the train was seen in all four directions")
	check.same(missed, [], "a tap on the nose, the roof, the chimney or the side hits the train")
	var before := _pieces()
	_tap(_seen(Vector2(14.5, 9.5)))
	check.same([train.goes, _pieces()], [true, before], "a tap on the bare table does nothing")

func _menu_and_touches() -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	_wait(400)
	check.same([_pieces(), main.hands.trains.all.size(), _shown_track(), _cars().size()], [0, 0, 0, 6], "Clear the table, and the train is back in the boxes")
	var held := _down(_seen(Vector2(2.5, 2.5)))
	_wait(Feel.HAND_TIME)
	_move(held, _seen(Vector2(6.5, 2.5)))
	var laid := _pieces()
	check.yes(laid >= 4, "a finger draws")
	board.pause_result_received.emit("RESUME", "", [])
	_frame([[held, MOVED, _seen(Vector2(9.5, 2.5)).x, _seen(Vector2(9.5, 2.5)).y]])
	_draw([Vector2(3.5, 8.5), Vector2(8, 8.5)])
	check.same([_pieces(), main.hands.strokes.size()], [laid, 0], "touches held under the menu, and right after it, do nothing")
	check.same(board.quits, 0, "Resume does not quit")
	_wait(400)
	_draw([Vector2(3.5, 8.5), Vector2(8, 8.5)])
	check.yes(_pieces() > laid, "drawing goes on after the menu")
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	_wait(400)
	var finger := _draw([Vector2(2.5, 5.5), Vector2(8, 5.5)], false)
	laid = _pieces()
	_frame([[finger, CANCELED, 900, 500]])
	check.same([_pieces(), main.hands.strokes.size()], [laid, 0], "a canceled stroke leaves its track")
	finger = _down(OTHER_BOX)
	_move(finger, _seen(Vector2(5, 5.5)))
	_frame([[finger, CANCELED, 900, 500]])
	check.same([main.hands.trains.all.size(), main.hands.has_train_in_box()], [0, true], "a canceled train is back in its box")
	finger = _down(OTHER_BOX)
	_move(finger, _seen(Vector2(5, 5.5)))
	_up(finger, _seen(Vector2(5, 5.5)))
	check.same(main.hands.trains.all.size(), 1, "the other box gives the train too")
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	_wait(400)

func _pieces_and_corners() -> void:
	next_id += 1
	for x in range(300, 1200, 60):
		_frame([[next_id, BEGAN if x == 300 else MOVED, x, 500, 7]])
	_frame([[next_id, ENDED, 1200, 500, 7]])
	check.same(_pieces(), 0, "an Arcade Piece lays no track")
	var finger := _down(Vector2(1864, 60))
	_move(finger, Vector2(1000, 500))
	_up(finger, Vector2(1000, 500))
	check.same(_pieces(), 0, "a touch on Board's settings button lays no track")
	var all := []
	for row in 4:
		next_id += 1
		all.append(next_id)
	for row in 4:
		_frame([[all[row], BEGAN, _seen(Vector2(1.5, 1.5 + row * 2)).x, _seen(Vector2(1.5, 1.5 + row * 2)).y]])
		_wait(Feel.HAND_TIME)
	for x in [4.0, 8.0, 13.0]:
		_frame(range(4).map(func(row): return [all[row], MOVED, _seen(Vector2(x, 1.5 + row * 2)).x, _seen(Vector2(x, 1.5 + row * 2)).y]))
	check.yes(_pieces() >= 44 and main.hands.strokes.size() == 4, "four fingers draw at once, found %d pieces" % _pieces())
	for row in 4:
		_up(all[row], _seen(Vector2(13, 1.5 + row * 2)))

func _clear() -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	_wait(400)

func _view() -> Array:
	return [main.view.camera.middle, main.view.camera.cell]

func _two_down(first: Vector2, second: Vector2) -> Array:
	return [_down(first), _down(second)]

func _window() -> void:
	_clear()
	_draw([Vector2(3.5, 5.5), Vector2(12.0, 5.5)])
	var layout: Dictionary = main.hands.layout.pieces.duplicate(true)
	var before := _view()
	var hand := _two_down(Vector2(800, 200), Vector2(1000, 260))
	var held: Vector2 = main.view.camera.screen_to_ground(Vector2(900, 230))
	for step in range(1, 21):
		_frame([[hand[0], MOVED, 800 - step * 20, 200 + step * 10], [hand[1], MOVED, 1000 - step * 20, 260 + step * 10]])
	check.yes(_seen(held).distance_to(Vector2(500, 430)) < 0.5, "two fingers of one hand take the floor along, found %s" % _seen(held))
	check.yes(absf(main.view.camera.cell - TableCamera.CELL) < 0.01, "without a zoom")
	_up(hand[0], Vector2(400, 400))
	var after := _view()
	_move(hand[1], Vector2(1300, 900))
	_wait(300)
	_up(hand[1], Vector2(1300, 900))
	check.same([_view(), main.hands.layout.pieces], [after, layout], "the finger that stays neither slides nor draws, and the layout is as it was")
	check.yes(before != after, "though the view is not")
	for spread in [[300, 100, 40.0], [60, 390, 156.0]]:
		for i in 3:
			hand = _two_down(Vector2(960 - spread[0] / 2, 540), Vector2(960 + spread[0] / 2, 540))
			_frame([[hand[0], MOVED, 960 - spread[1] / 2, 540], [hand[1], MOVED, 960 + spread[1] / 2, 540]])
			_up(hand[0], Vector2.ZERO)
			_up(hand[1], Vector2.ZERO)
		check.same(main.view.camera.cell, spread[2], "a pinch stops at %d pixels for a cell" % spread[2])
	check.same(main.hands.layout.pieces, layout, "and lays nothing")
	for view in [[Vector2(300, -200), 40.0], [Vector2(-5000, 4000), 104.0], [Vector2(5000, -4000), 156.0]]:
		main.view.camera.look_at_floor(view[0], view[1])
		var cell := Vector2i(view[0])
		var known: Array = main.hands.layout.pieces.keys()
		_draw([Vector2(cell) + Vector2(0.5, 0.5), Vector2(cell) + Vector2(3.4, 0.5)])
		var fresh: Array = main.hands.layout.pieces.keys().filter(func(id): return id not in known)
		check.same(fresh.map(func(id): return main.hands.layout.pieces[id].cell), [cell, cell + Vector2i(1, 0), cell + Vector2i(2, 0)], "a finger draws in the cells that it touches, with the view at %s" % [view])
	_clear()
	check.same(_view(), [TableCamera.START, TableCamera.CELL], "Clear the table also brings the first view back")
	for view in [[Vector2(40, 30), 40.0], [Vector2(-60, -30), 130.0]]:
		main.view.camera.look_at_floor(view[0], view[1])
		var row: Vector2 = view[0].floor() + Vector2(-3.5, 0.5)
		_draw([row, row + Vector2(7, 0)])
		_frame()
		var boxed := _cars().map(func(car): return main.view.camera.unproject_position(car.position))
		check.yes(boxed.size() == 6 and boxed.all(func(at): return main.BOXES.any(func(box): return box.grow(12).has_point(at))), "the trains stay in the boxes on the screen, found %s" % [boxed])
		var finger := _down(BOX)
		_move(finger, _seen(row + Vector2(1, -2)))
		hand = _two_down(Vector2(900, 200), Vector2(1100, 200))
		_frame([[hand[0], MOVED, 940, 300], [hand[1], MOVED, 1120, 300]])
		check.yes(_view() != view, "a second person slides the floor under a carried train")
		_up(finger, _seen(row + Vector2(3.5, 0.3)))
		_up(hand[0], Vector2(940, 300))
		_up(hand[1], Vector2(1120, 300))
		check.same(main.hands.trains.all.size(), 1, "and the train lands on the track below the finger")
		check.yes(main.hands.trains.cars(main.hands.trains.all[0]).all(func(car): return absf(car.origin.x - row.x - 3.5) < 1.6 and absf(car.origin.y - row.y) < 0.01), "at that place")
		_clear()

func _two_people() -> void:
	var before := _view()
	var fingers := [_down(Vector2(700, 500))]
	_wait(160)
	fingers.append(_down(Vector2(860, 500)))
	_wait(160)
	for step in range(1, 11):
		_frame([[fingers[0], MOVED, 700 - step * 30, 500], [fingers[1], MOVED, 860 + step * 30, 500]])
	check.same([_view(), main.hands.strokes.size()], [before, 2], "two people who start one after the other draw side by side")
	var hand := _two_down(Vector2(900, 200), Vector2(1100, 200))
	_frame([[hand[0], MOVED, 900, 400], [hand[1], MOVED, 1100, 400]])
	check.same(_view(), before, "the floor stays still for a hand while someone draws")
	for i in 2:
		_up(fingers[i], [Vector2(400, 500), Vector2(1160, 500)][i])
	_frame([[hand[0], MOVED, 900, 450], [hand[1], MOVED, 1100, 450]])
	check.yes(_view() != before, "and slides once they have lifted")
	_frame([[hand[0], CANCELED, 900, 450], [hand[1], CANCELED, 1100, 450]])
	check.same([main.places, main.landed, main.pair, main.hands.strokes], [{}, {}, [], {}], "a canceled hand leaves nothing behind")
	_clear()
	fingers = _two_down(Vector2(600, 500), Vector2(1010, 500))
	_wait(Feel.HAND_TIME)
	_frame([[fingers[0], MOVED, 600, 300], [fingers[1], MOVED, 1010, 300]])
	check.same([_view(), main.hands.strokes.size(), _pieces() >= 4], [before, 2, true], "two fingers more than a hand apart draw, even if they land together")
	_frame([[fingers[0], CANCELED, 600, 300], [fingers[1], CANCELED, 1010, 300]])
	_clear()
	hand = _two_down(Vector2(900, 500), Vector2(1100, 500))
	board.pause_result_received.emit("RESUME", "", [])
	_wait(400)
	check.same([main.places, main.pair], [{}, []], "Board's menu ends a slide")
	var resting := _down(Vector2(1500, 900))
	_wait(400)
	hand = _two_down(Vector2(700, 300), Vector2(900, 300))
	for step in range(1, 11):
		_frame([[hand[0], MOVED, 700, 300 + step * 40], [hand[1], MOVED, 900, 300 + step * 40]])
	check.yes(_view() != before, "a sleeve that rests does not hold the floor")
	check.same(_pieces(), 0, "and draws nothing when the floor moves below it")
	_up(resting, Vector2(1500, 900))
	_up(hand[0], Vector2(700, 700))
	_up(hand[1], Vector2(900, 700))
	_clear()

## The finger stays on the screen, and rests near one side after the other.
func _glide_around() -> void:
	var finger := _down(Vector2(960, 540))
	_wait(Feel.HAND_TIME)
	var start: Vector2 = main.view.camera.screen_to_ground(Vector2(960, 540))
	var at := Vector2(960, 540)
	var camera: TableCamera = main.view.camera
	var steer := func(to: Vector2):
		while at != to:
			at = at.move_toward(to, 12)
			_move(finger, at)
	steer.call(Vector2(1850, 540))
	_wait(6000)
	check.yes(camera.middle.x > 25, "the floor glides while a finger rests near the right side, found %s" % camera.middle)
	var other := _down(Vector2(400, 300))
	var still := _view()
	_wait(1000)
	check.same(_view(), still, "but not while another finger touches the floor")
	_up(other, Vector2(400, 300))
	_wait(200)
	check.yes(_view() != still, "then it goes on")
	other = _down(BOX)
	still = _view()
	_wait(1000)
	check.same(_view(), still, "nor while one takes a train out of a box")
	_frame([[other, CANCELED, BOX.x, BOX.y]])
	for turn in [[Vector2(1300, 1040), func(): return camera.middle.y > 25], [Vector2(70, 700), func(): return camera.middle.x < -20], [Vector2(600, 40), func(): return camera.middle.y < -10]]:
		steer.call(turn[0])
		var frames := 0
		while not turn[1].call() and frames < 3000:
			_frame()
			frames += 1
		check.yes(frames < 3000, "the floor glides to the next side, found %s" % camera.middle)
	steer.call(Vector2(1850, 400))
	var frames := 0
	while camera.screen_to_ground(at).x < start.x - 3 and frames < 3000:
		_frame()
		frames += 1
	steer.call(Vector2(960, 540))
	for i in 3:
		var goal := camera.ground_to_screen(start - Vector2(1.5, 0)).clamp(Vector2(60, 40), Vector2(1860, 1040))
		steer.call(goal)
		_wait(1500)
	_up(finger, at)
	var layout: RefCounted = main.hands.layout
	check.same(layout.open_ends().size(), 0, "a loop much larger than the screen closes, from %s, lifted at %s" % [start, camera.screen_to_ground(at)])
	var bounds := Rect2i(layout.cells()[0], Vector2i.ONE)
	for cell in layout.cells():
		bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
	check.yes(bounds.size.x > 40 and bounds.size.y > 30, "it is %s cells large" % bounds.size)
	_tap(main.SHOW_ALL.get_center())
	finger = _down(BOX)
	var piece: int = layout.pieces.keys()[layout.pieces.size() / 2]
	camera.look_at_floor(layout.spot(piece, 0.5).origin, 70)
	_move(finger, Vector2(960, 540))
	_up(finger, Vector2(960, 540))
	check.same(main.hands.trains.all.size(), 1, "a train lands on it")
	if main.hands.trains.all.is_empty():
		return
	var train: RefCounted = main.hands.trains.all[0]
	train.goes = true
	var first: int = train.track[0].x
	var seen := {}
	var laps := 0
	var is_on_first := true
	for i in 30000:
		_frame()
		seen[train.track[0].x] = true
		var now_on_first: bool = train.track[0].x == first
		if now_on_first and not is_on_first:
			laps += 1
		is_on_first = now_on_first
		if laps == 3:
			break
	check.same([laps, seen.size(), train.way], [3, layout.pieces.size(), 1], "and goes three times around, over every piece")

func _show_all() -> void:
	var camera: TableCamera = main.view.camera
	_clear()
	_draw([Vector2(0.5, 1.5), Vector2(14.5, 1.5), Vector2(14.5, 9.5)])
	camera.look_at_floor(Vector2(900, 900), 156)
	_tap(main.SHOW_ALL.get_center())
	check.yes(main.hands.layout.cells().all(func(cell): return Rect2(128, 0, 1664, 1080).has_point(_seen(Vector2(cell) + Vector2(0.5, 0.5)))), "one button brings all track back between the boxes")
	for x in range(100, 200):
		main.hands.layout.put("straight", Vector2i(x, 40), 0)
	camera.look_at_floor(Vector2(150.5, 900), 104)
	_tap(main.SHOW_ALL.get_center())
	check.yes(_seen(Vector2(150.5, 40.5)).distance_to(Vector2(960, 540)) < 1, "or the nearest track, if the layout is too large")
	var before := _view()
	var finger := _draw([Vector2(150.5, 44.5), Vector2(156, 44.5)], false)
	_tap(main.SHOW_ALL.get_center())
	check.same(_view(), before, "but not while someone draws")
	_up(finger, _seen(Vector2(156, 44.5)))
	_clear()
	_draw([Vector2(3.5, 3.5), Vector2(9, 3.5)])
	main.view.camera.look_at_floor(Vector2(7, 6), 90)

func _speed() -> void:
	var view_before := _view()
	var kept := _pieces()
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	_wait(400)
	check.yes(main.speed != null, "Board's menu opens the speed test")
	var layout: RefCounted = main.speed.hands.layout
	var most := 0
	var least := 999
	for i in 400:
		_frame()
		var cells: int = layout.pieces.values().map(func(piece): return Kinds.ALL[piece.kind].cells.size()).reduce(func(sum, count): return sum + count)
		most = maxi(most, cells)
		least = mini(least, cells)
	check.same(most, 170, "170 cells of track")
	check.yes(least < 150, "that four fingers lay and take up again, found %d" % least)
	check.same([main.speed.hands.trains.all.size(), main.speed.hands.strokes.size(), main.view._trees.multimesh.visible_instance_count], [4, 4, 30], "four trains, four drags and 30 trees")
	check.yes(main.speed.hands.trains.all.all(func(train): return train.speed == 2.0), "all trains run")
	_wait(64000)
	check.same([main.speed.row, main.view.setting, _view()], [5, 0, [Vector2(16, 12), TableCamera.CELL_FAR]], "a large table comes last, zoomed out, with everything on")
	most = 0
	for i in 400:
		_frame()
		most = maxi(most, main.speed.hands.layout.cells().size())
	check.same([most, main.speed.hands.trains.all.size(), _shown_track()], [600, 4, main.speed.hands.layout.pieces.size()], "600 cells of track, all drawn, and four trains")
	_wait(12000)
	check.same(main.speed.results.keys(), [0, 1, 2, 3, 4, 5], "it measures every row by itself")
	check.yes(main.speed.results.values().all(func(result): return result.median == 16.0 and result.count >= 740), "for twelve seconds each")
	check.same(Speed.summary(PackedFloat32Array(range(1, 201))), {"median": 101.0, "slow": 199.0, "count": 200}, "the median and the 99% of 200 frames")
	_tap(Vector2(700, 480))
	_wait(3000)
	check.same([main.view.setting, main.speed.is_done(), root.msaa_3d, main.view.sun.shadow_enabled], [1, false, Viewport.MSAA_2X, true], "a tap measures one setting again")
	_wait(12000)
	check.same([main.view.setting, main.speed.is_done()], [1, true], "and stays with it")
	_draw([Vector2(1.5, 5.5), Vector2(3.0, 5.5)])
	check.same(main.hands.layout.pieces.size(), kept, "touches do not reach the game below")
	_tap(BACK)
	check.same([main.speed, main.view.setting, _shown_track(), main.view._trees.multimesh.visible_instance_count], [null, 0, kept, 0], "Back returns to the table as it was")
	check.same(_view(), view_before, "and to the same view")

func _exit() -> void:
	board.quits = 0
	var finger := _down(EXIT)
	_up(finger, Vector2(1500, 500))
	check.same(board.quits, 0, "a finger that slides off Exit")
	_tap(EXIT)
	check.same(board.quits, 1, "Exit")
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 2, "Quit in Board's menu")
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	_wait(400)
	_tap(EXIT)
	check.same(board.quits, 3, "Exit in the speed test")

func _broken_start() -> void:
	main.free()
	board.model_works = false
	board.quits = 0
	_open()
	check.same(main.trouble[0], "Board cannot read touches.", "a start without touches says so")
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 1, "and Quit in Board's menu works")
	_wait(400)
	_tap(EXIT)
	check.same(board.quits, 2, "and so does Exit, if touches come after all")

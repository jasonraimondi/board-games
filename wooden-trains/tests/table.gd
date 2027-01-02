extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
## On the fronts of drawers. What is let go there is put away.
const CHEST := Vector2(64, 540)
const OTHER_CHEST := Vector2(1856, 540)
const EXIT := Vector2(1856, 1020)
const BACK := Vector2(1720, 1020)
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
	Saved.path = "user://table-test.json"
	_forget()
	_open()
	_menu_waits_for_the_services()
	_the_camera()
	_draw_and_ride()
	_raised_parts()
	_many_trains()
	_menu_and_touches()
	_pieces_and_corners()
	_window()
	_two_people()
	_hold_and_move()
	_joining()
	_hold_or_not()
	_palms()
	_glide_around()
	_show_all()
	_speed()
	_exit()
	_saves()
	_take_back()
	_broken_start()
	_forget()
	check.finish(self, "Table")

func _forget() -> void:
	for ending in [".json", ".json.new", ".bad.json"]:
		DirAccess.remove_absolute(Saved.path.get_basename() + ending)

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)

## Every finger here has the track piece picked, also after a drawer has put it away.
func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		main.drawers.picked = "track"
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
	return main.view._cars_shown.duplicate()

func _shown_track() -> int:
	return main.view._track.values().map(func(many): return many.multimesh.visible_instance_count).reduce(func(sum, count): return sum + count)

func _shown_preview() -> int:
	return main.view._preview.values().map(func(many): return many.multimesh.visible_instance_count).reduce(func(sum, count): return sum + count)

func _menu_waits_for_the_services() -> void:
	_wait(100)
	check.same(board.contexts, [], "no menu before the services are bound")
	check.same(main.menu_offered, false, "and none is counted as set")
	check.same([main._button_at(EXIT), main.EXIT in main._covers()], ["", false], "nor is there an Exit at once")
	_wait(4600)
	check.same(main._button_at(EXIT), "", "nor after 4.7 seconds")
	_wait(400)
	check.same([main._button_at(EXIT), main.EXIT in main._covers()], ["exit", true], "but after 5 seconds without a menu there is one")
	_tap(EXIT)
	check.same(board.quits, 1, "which works")
	board.quits = 0
	board.bound = true
	_wait(50)
	check.same([main._button_at(EXIT), main.EXIT in main._covers()], ["", false], "it goes away once the menu is ready")
	check.same(board.contexts, [{"gameName": "Wooden Trains", "offerSaveOption": false, "customButtons": [
		{"id": "tables", "title": "Saved tables", "icon": "square"}, {"id": "clear", "title": "Clear the table", "icon": "circulararrow"},
		{"id": "crashes", "title": "Turn crashes on", "icon": "square"},
		{"id": "sound", "title": "Turn sound off", "icon": "square"},
		{"id": "sizes", "title": "Toys: in scale", "icon": "square"},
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
	for rect in Fixture.controls(main).filter(func(control): return control != main.KEPT) + [Speed.BACK, Speed.PANEL]:
		check.yes(not rect.intersects(main.KEPT), "%s leaves Board's settings button free" % rect)
		check.yes(Rect2(0, 0, 1920, 1080).encloses(rect), "%s is on the screen" % rect)

func _draw_and_ride() -> void:
	var finger := _draw(OVAL, false)
	var drawn := _pieces()
	check.yes(_shown_preview() > 0 and _shown_track() == drawn, "the missing pieces show pale")
	_up(finger, _seen(OVAL.back()))
	check.same([main.hands.layout.open_ends().size(), _shown_track(), _shown_preview()], [0, _pieces(), 0], "an oval closes when the finger lifts")
	check.yes(_pieces() > drawn, "with new pieces")
	check.same(_cars().size(), 0, "no train on the table")
	var second := _down(_engine())
	_move(second, _seen(Vector2(6, 3)))
	Fixture.shut(main.drawers)
	check.same(_cars().size(), 6, "the train under the finger, and its landing place")
	_up(second, _seen(Vector2(6, 3)))
	check.same([main.hands.trains.all.size(), _cars().size()], [1, 3], "a second finger brings the train")
	var stands: Vector3 = _cars()[0].origin
	_wait(500)
	check.same(_cars()[0].origin, stands, "it stands until a tap")
	_tap(_seen(Vector2(stands.x, stands.z), 0.3))
	var turned := 0.0
	var worst := 0.0
	var frames := 0
	var last := Vector2(stands.x, stands.z)
	while turned < 3 * TAU and frames < 5000:
		_frame()
		frames += 1
		for car in _cars().slice(0, 3):
			for axle in [-Trains.AXLE, Trains.AXLE]:
				var wheels: Vector3 = car.origin + car.basis.x.normalized() * axle
				worst = maxf(worst, _off_the_line(Vector2(wheels.x, wheels.z)))
		var at := Vector2(_cars()[0].origin.x, _cars()[0].origin.z)
		turned += (last - Vector2(6.5, 5)).angle_to(at - Vector2(6.5, 5))
		last = at
	check.yes(turned >= 3 * TAU, "a tap starts it, and it goes three times around")
	check.yes(worst < 0.01, "every axle within 0.01 cell of the middle of the track, found %.4f" % worst)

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
		var car: Transform3D = _cars()[0]
		var quarter := posmod(roundi(car.basis.x.signed_angle_to(Vector3.RIGHT, Vector3.DOWN) / (PI / 2)), 4)
		if headings.has(quarter):
			continue
		headings[quarter] = true
		for part in [Vector3(0.38, 0.45, 0), Vector3(-0.23, 0.63, 0), Vector3(0.24, 0.6, 0), Vector3(-0.2, 0.3, 0.13)]:
			var went: bool = train.goes
			car = _cars()[0]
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

func _colors() -> Array:
	return main.hands.trains.all.map(func(train): return train.color)

func _touches(fingers: Array, phase: int, places: Array) -> void:
	_frame(range(fingers.size()).map(func(i): return [fingers[i], phase, places[i].x, places[i].y]))

## Where the steam engine lies in its drawer, which opens for that.
func _engine(side := 0) -> Vector2:
	return Fixture.slot(main.drawers, "steam", side)

func _bring(places: Array) -> void:
	var fingers := range(places.size()).map(func(i): return next_id + 1 + i)
	next_id += places.size()
	var goals := places.map(func(place): return _seen(place))
	_touches(fingers, BEGAN, range(places.size()).map(_engine))
	_touches(fingers, MOVED, goals)
	Fixture.shut(main.drawers)
	_touches(fingers, ENDED, goals)

func _many_trains() -> void:
	_clear()
	check.same([Shapes.TRAIN_COLORS.size(), Shapes.TRAIN_COLORS.all(func(color): return Shapes.TRAIN_COLORS.count(color) == 1)], [main.hands.Trains.MOST, true], "every train has a color of its own")
	for y in [2.5, 4.5, 6.5, 8.5]:
		_draw([Vector2(2.5, y), Vector2(14.5, y)])
	var pieces := _pieces()
	_bring([Vector2(4.5, 2.5), Vector2(12.5, 2.5)])
	check.same([_colors(), _cars().size()], [[1, 2], 6], "two fingers bring two trains at once")
	_bring([Vector2(4.5, 2.7)])
	check.same([_colors(), main.hands.next_color()], [[1, 2], 3], "a train that is put down on another goes back into its drawer")
	for y in [4.5, 6.5, 8.5]:
		_bring([Vector2(4.5, y), Vector2(12.5, y)])
	check.same([_colors(), _cars().size()], [[1, 2, 3, 4, 5, 6, 7, 0], 24], "with eight trains on the track no color is left")
	_bring([Vector2(8.5, 2.5)])
	check.same([_colors().size(), main.hands.carried], [8, {}], "there is no ninth")
	var trains: Array = main.hands.trains.all.duplicate()
	var place := func(train): return _seen(main.hands.trains.cars(train)[0].origin, Shapes.CAR_MIDDLE)
	_tap(place.call(trains[4]))
	var before := trains.map(main.hands.trains.cars)
	_wait(300)
	check.same(range(8).filter(func(i): return main.hands.trains.cars(trains[i]) != before[i]), [4], "a tap starts only its own train")
	_tap(place.call(trains[1]))
	_tap(place.call(trains[4]))
	check.same(range(8).filter(func(i): return trains[i].goes), [1], "and stops only its own")
	var hand := _down(place.call(trains[2]))
	_wait(Feel.HAND_TIME)
	_move(hand, _seen(Vector2(8.5, 10.5)))
	check.same([_colors(), main.hands.next_color()], [[1, 2, 4, 5, 6, 7, 0], -1], "a drag lifts a train off the track, and no color comes free")
	_move(hand, OTHER_CHEST)
	_up(hand, OTHER_CHEST)
	check.same([_colors().size(), main.hands.next_color(), _cars().size()], [7, 3, 21], "in the chest it is off the track, and its color is the next")
	_bring([Vector2(4.5, 4.5)])
	check.same(_colors(), [1, 2, 4, 5, 6, 7, 0, 3], "it can be brought again")
	check.same(_pieces(), pieces, "and none of this lays or takes track")
	var held := range(8).map(func(i): return next_id + 1 + i)
	next_id += 8
	var over := range(8).map(func(i): return _seen(Vector2([4.5, 12.5][i % 2], [2.5, 4.5, 6.5, 8.5][i / 2])))
	_touches(held, CANCELED, over)
	_clear()
	for y in [2.5, 4.5, 6.5, 8.5]:
		_draw([Vector2(2.5, y), Vector2(14.5, y)])
	_touches(held, BEGAN, range(8).map(func(i): return _engine() + Vector2(0, i * 5 - 20)))
	_touches(held, MOVED, over)
	Fixture.shut(main.drawers)
	check.same([_cars().size(), main.view._car_blobs.multimesh.instance_count >= 48], [48, true], "eight trains can be in the air at once, each with its landing place")
	_touches(held, ENDED, over)
	check.same(_colors(), [1, 2, 3, 4, 5, 6, 7, 0], "and land in one frame")
	main.view.camera.look_at_floor(main.view.camera.middle + Vector2(9, -1), TableCamera.CELL)
	hand = _down(place.call(main.hands.trains.all[7]))
	_wait(Feel.HAND_TIME)
	_move(hand, CHEST)
	check.yes(main.hands.trains.landing(main.view.camera.screen_to_ground(CHEST)) != null, "track lies below a chest")
	_up(hand, CHEST)
	check.same(_colors().size(), 7, "and a train that is put into that chest does not land on it")
	hand = _down(place.call(main.hands.trains.all[6]))
	_wait(200)
	var other_hand := _two_down(Vector2(700, 900), Vector2(900, 900))
	_touches(other_hand, MOVED, [Vector2(1000, 900), Vector2(1200, 900)])
	_wait(100)
	check.same([_colors().size(), main.hands.carried], [7, {}], "a floor that slides below a finger on a train does not lift the train")
	_touches([hand] + other_hand, CANCELED, [CHEST, CHEST, CHEST])

func _menu_and_touches() -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	_wait(400)
	check.same([_pieces(), main.hands.trains.all.size(), _shown_track(), _cars().size()], [0, 0, 0, 0], "Clear the table, and the train is gone")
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
	finger = _down(_engine(1))
	_move(finger, _seen(Vector2(5, 5.5)))
	Fixture.shut(main.drawers)
	_frame([[finger, CANCELED, 900, 500]])
	check.same([main.hands.trains.all.size(), main.hands.next_color() >= 0], [0, true], "a canceled train is back in its drawer")
	finger = _down(_engine(1))
	_move(finger, _seen(Vector2(5, 5.5)))
	Fixture.shut(main.drawers)
	_up(finger, _seen(Vector2(5, 5.5)))
	check.same(main.hands.trains.all.size(), 1, "the other side gives the train too")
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
		var racks: Array = main.view._cabinet._racks.map(func(rack): return main.view.camera.unproject_position(rack.global_position))
		check.yes(range(2).all(func(side): return racks[side].distance_to(main.Drawers.rack(side).get_center()) < 0.5), "the racks stay in their places on the screen, found %s" % [racks])
		var finger := _down(_engine())
		_move(finger, _seen(row + Vector2(1, -2)))
		Fixture.shut(main.drawers)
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

func _hold(place: Vector2) -> int:
	var finger := _down(_seen(place))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	return finger

## The table without ids, which change when a piece is moved.
func _lying() -> Array:
	var all: Array = main.hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])
	all.sort()
	return all

func _outlines() -> Array:
	return main.view._outline.values().map(func(many): return many.multimesh.visible_instance_count).filter(func(count): return count > 0)

func _hold_and_move() -> void:
	for cell in [[2, 2], [3, 2], [4, 2], [5, 2], [6, 2], [3, 6], [4, 6], [6, 6], [7, 6]]:
		main.hands.layout.put("straight", Vector2i(cell[0], cell[1]), 0)
	var before := _lying()
	var other := _down(_seen(Vector2(10.5, 3.5)))
	_wait(Feel.HAND_TIME)
	_move(other, _seen(Vector2(12, 3.5)))
	var drawn := _lying()
	var finger := _down(_seen(Vector2(4.5, 2.5)))
	_wait(350 - 3 * FRAME)
	check.same(main.hands.held, {}, "a finger that rests a little less than 0.35 seconds lifts nothing")
	_wait(4 * FRAME)
	check.same([main.hands.held.size(), _pieces(), _outlines()], [1, drawn.size() - 1, [1]], "a finger that rests lifts the piece below it, and an outline shows its old place")
	check.same(main.view._held.straight.multimesh.visible_instance_count, 1, "and it is drawn in the hand")
	_move(finger, _seen(Vector2(5.5, 6.2)))
	check.same(main.hands.landing(main.hands.held.keys()[0]), {"kind": "straight", "cell": Vector2i(5, 6), "turn": 0}, "it is offered the gap between two lines")
	_move(other, _seen(Vector2(13, 3.5)))
	check.yes(main.hands.strokes.size() == 1 and _pieces() == drawn.size(), "another person goes on drawing")
	_up(finger, _seen(Vector2(5.5, 6.2)))
	_frame([[other, CANCELED, 0, 0]])
	var wanted := before + [["straight", Vector2i(5, 6), 0]]
	wanted.erase(["straight", Vector2i(4, 2), 0])
	check.yes(wanted.all(func(piece): return piece in _lying()) and _lying().size() == drawn.size() + 1 and _outlines() == [], "and it lands there")
	_clear()
	for x in range(2, 7):
		main.hands.layout.put("straight", Vector2i(x, 2), 0)
	for y in range(6, 9):
		main.hands.layout.put("straight", Vector2i(9, y), 1)
	before = _lying()
	finger = _hold(Vector2(6.5, 2.5))
	_move(finger, _seen(Vector2(9.3, 5.6)))
	check.same(main.hands.landing(main.hands.held.keys()[0]).turn % 2, 1, "a held piece turns to fit a line across")
	_frame([[finger, CANCELED, 900, 500]])
	check.same([_lying(), main.hands.held], [before, {}], "a canceled touch puts the piece back exactly")
	finger = _hold(Vector2(6.5, 2.5))
	_move(finger, _seen(Vector2(9.3, 5.6)))
	board.pause_result_received.emit("RESUME", "", [])
	check.same([_lying(), main.hands.held, main.places, main.landed, main.resting, main.palm], [before, {}, {}, {}, {}, {}], "and so does the end of Board's menu")
	_wait(400)
	finger = _hold(Vector2(6.5, 2.5))
	_move(finger, CHEST)
	check.same(_outlines(), [], "over a chest there is no landing place")
	_up(finger, CHEST)
	before.erase(["straight", Vector2i(6, 2), 0])
	check.same([_lying(), main.hands.layout.is_free(Vector2i(6, 2)), main.hands.held], [before, true, {}], "in a chest the piece is put away")
	_clear()

func _rings() -> int:
	return main.view._marks.multimesh.visible_instance_count

func _joining() -> void:
	for line in [[2, 7, 3], [10, 14, 4], [2, 7, 8], [9, 14, 8], [9, 10, 1]]:
		for x in range(line[0], line[1]):
			main.hands.layout.put("straight", Vector2i(x, line[2]), 0)
	var before := _pieces()
	check.same(_rings(), 0, "no ring without a finger")
	var finger := _draw([Vector2(7.3, 3.5), Vector2(8.8, 4.0)], false)
	check.same([_shown_preview(), _rings()], [1, 1], "a line near another end shows the missing piece and a ring")
	check.same(main.hands.joins(), [Vector3i(20, 9, 2)], "around the end that it will join")
	var held := _hold(Vector2(9.5, 1.5))
	_move(held, _seen(Vector2(7.8, 8.9)))
	check.same([_shown_preview(), _rings()], [2, 3], "a held piece shows both ends of its gap, and the piece that is still missing")
	_up(held, _seen(Vector2(7.8, 8.9)))
	_up(finger, _seen(Vector2(8.8, 4.0)))
	check.same([_rings(), _shown_preview(), main.hands.layout.loose_ends().size(), _pieces()], [0, 0, 4, before + 2], "both lines are joined after the lift")
	check.same(main.hands.layout.pieces.values().filter(func(piece): return piece.kind == "bend_right").map(func(piece): return piece.cell), [Vector2i(7, 3)], "one with a bend")
	_clear()

func _hold_or_not() -> void:
	for start in [[Vector2(3.5, 9.5), 0], [Vector2(6.5, 2.5), 5]]:
		_draw([Vector2(2.5, 2.5), Vector2(6.9, 2.5)])
		var finger := _down(_seen(start[0]))
		var lifted := 0
		for step in 60:
			_move(finger, _seen(start[0]) + Vector2(step, 0))
			lifted += main.hands.held.size()
		check.same(lifted, 0, "a slow drag never lifts")
		_move(finger, _seen(start[0] + Vector2(4, 0)))
		_up(finger, _seen(start[0] + Vector2(4, 0)))
		check.yes(_pieces() >= 8, "a slow start from %s still draws, found %d pieces" % [start[0], _pieces()])
		_clear()
	_draw([Vector2(2.5, 2.5), Vector2(9.0, 2.5)])
	_bring([Vector2(5.5, 2.5)])
	var pieces := _pieces()
	var train: RefCounted = main.hands.trains.all[0]
	var nose: Vector2 = _seen(main.hands.trains.cars(train)[0].origin, Shapes.CAR_MIDDLE)
	var finger := _down(nose)
	_wait(800)
	_up(finger, nose)
	check.same([train.goes, _pieces(), main.hands.trains.loose.size()], [true, pieces, 0], "a long tap on a train only starts it")
	_clear()
	_draw([Vector2(2.5, 5.5), Vector2(9.0, 5.5)])
	var layout := _lying()
	finger = _down(_seen(Vector2(5.5, 5.5)))
	var second := _down(_seen(Vector2(6.8, 5.5)))
	_wait(800)
	check.same([main.hands.held, _lying()], [{}, layout], "two fingers of one hand that rest on track lift nothing")
	_up(finger, Vector2(900, 500))
	_up(second, Vector2(900, 500))
	_clear()

func _palms() -> void:
	_draw([Vector2(5.5, 5.5), Vector2(11.0, 5.5)])
	_bring([Vector2(8.5, 5.5)])
	var layout := _lying()
	var before := _view()
	var train: RefCounted = main.hands.trains.all[0]
	var nose: Vector2 = _seen(main.hands.trains.cars(train)[0].origin, Shapes.CAR_MIDDLE)
	var spots := [nose, nose + Vector2(120, 60), nose + Vector2(40, 150)]
	for gap in [0, 1]:
		var palm := range(3).map(func(i): return next_id + 1 + i)
		next_id += 4
		var slid := false
		for i in 3:
			_frame([[palm[i], BEGAN, spots[i].x, spots[i].y]])
			_wait(gap * FRAME)
			if i == 1:
				_touches(palm.slice(0, 2), MOVED, spots.map(func(at): return at + Vector2(0, 30)))
				slid = _view() != before
		check.yes(slid and _view() == before, "the floor returns once the third touch shows that it is a palm")
		var fourth := next_id
		_wait(5 * FRAME)
		_frame([[fourth, BEGAN, nose.x - 100, nose.y + 50]])
		_wait(800)
		_touches(palm + [fourth], MOVED, (spots + [nose]).map(func(at): return at + Vector2(200, 90)))
		_wait(100)
		check.same([main.hands.held, main.hands.strokes, main.hands.carried, _view()], [{}, {}, {}, before], "a palm neither lifts, draws nor slides")
		_touches(palm + [fourth], ENDED, spots + [nose])
		check.same([_lying(), train.goes, main.hands.trains.all.size(), main.palm, main.landed, main.places], [layout, false, 1, {}, {}, {}], "and leaves nothing behind")
	var exits: int = board.quits
	var on_exit := range(3).map(func(i): return next_id + 1 + i)
	next_id += 3
	var places := [EXIT, EXIT + Vector2(-20, -20), EXIT + Vector2(20, 20)]
	main.needs_exit = true
	_touches(on_exit, BEGAN, places)
	_touches(on_exit, ENDED, places)
	check.same(board.quits, exits, "a palm does not press Exit")
	main.needs_exit = false
	var drawer := _draw([Vector2(2.5, 9.5), Vector2(6.5, 9.5)], false)
	var stroke: RefCounted = main.hands.strokes.values()[0]
	var hand := range(3).map(func(i): return next_id + 1 + i)
	next_id += 3
	for i in 3:
		_frame([[hand[i], BEGAN, 1100 + i * 60, 200]])
	check.yes(main.hands.strokes.values() == [stroke] and main.palm.size() == 3, "a palm does not end the stroke of another person")
	_touches([drawer] + hand, CANCELED, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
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
	var engine := _engine()
	other = _down(engine)
	still = _view()
	_wait(1000)
	check.same(_view(), still, "nor while one takes a train out of a drawer")
	_frame([[other, CANCELED, engine.x, engine.y]])
	Fixture.shut(main.drawers)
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
	_tap(Fixture.button(main, "show all"))
	finger = _down(_engine())
	var piece: int = layout.pieces.keys()[layout.pieces.size() / 2]
	camera.look_at_floor(layout.spot(piece, 0.5).origin, 70)
	_move(finger, Vector2(960, 540))
	_up(finger, Vector2(960, 540))
	Fixture.shut(main.drawers)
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
	_draw([Vector2(1.5, 1.5), Vector2(14.5, 1.5), Vector2(14.5, 9.5)])
	camera.look_at_floor(Vector2(900, 900), 156)
	_tap(Fixture.button(main, "show all"))
	check.yes(main.hands.layout.cells().all(func(cell): return Rect2(128, 0, 1664, 1080).has_point(_seen(Vector2(cell) + Vector2(0.5, 0.5)))), "one button brings all track back between the drawers")
	for x in range(100, 200):
		main.hands.layout.put("straight", Vector2i(x, 40), 0)
	camera.look_at_floor(Vector2(150.5, 900), 104)
	_tap(Fixture.button(main, "show all"))
	check.yes(_seen(Vector2(150.5, 40.5)).distance_to(Vector2(960, 494)) < 1, "or the nearest track, if the layout is too large")
	var before := _view()
	var finger := _draw([Vector2(150.5, 44.5), Vector2(156, 44.5)], false)
	_tap(Fixture.button(main, "show all"))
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
	check.same(most, 185 + _cells_of_toys(), "185 cells of track and houses, and the toys that move")
	check.same(layout.pieces.values().filter(func(piece): return piece.kind in ["fence", "gate"]).size(), 22, "and a field")
	check.same(layout.pieces[layout.fence_at(Vector2i(16, 5))].kind, "gate", "with a gate")
	check.yes(least < 160 + _cells_of_toys(), "that four fingers lay and take up again, found %d" % least)
	check.same([main.speed.hands.trains.all.size(), main.speed.hands.strokes.size(), main.view._trees.multimesh.visible_instance_count], [8, 4, 30], "eight trains, four drags and 30 trees")
	check.yes(main.speed.hands.trains.all.all(func(train): return train.speed == 2.0), "all trains run")
	check.same([layout.walkers.size(), layout.cars.size()], [13, 6], "animals and people walk, and cars drive")
	check.yes(main.view._smoke_of == main.speed.hands.motion and main.view._puffs_shown > 80 and main.view._lying.get_shader_parameter("clock") > 5, "it measures with smoke and all that sways")
	_wait(64000)
	check.same([main.speed.row, main.view.setting, _view()], [5, 0, [Vector2(16, 12), TableCamera.CELL_FAR]], "then comes a large table, zoomed out, with everything on")
	most = 0
	for i in 400:
		_frame()
		most = maxi(most, main.speed.hands.layout.cells().size())
	layout = main.speed.hands.layout
	# Two that cross are drawn as one, and what a stroke would take back is not drawn.
	var undrawn: int = layout.pieces.keys().filter(func(id): return layout.across(id) > id).size()
	for stroke in main.speed.hands.strokes.values():
		undrawn += stroke.plan().get("take", []).size()
	check.same([most, main.speed.hands.trains.all.size(), _shown_track() + undrawn], [600, 8, layout.pieces.size()], "600 cells of track, all drawn, and eight trains")
	_wait(8000)
	var train: RefCounted = main.speed.hands.trains.all[0]
	var before := _view()
	_wait(3000)
	check.same([main.speed.row, main.view.setting, _view() != before], [6, 0, true], "the next row moves the floor")
	check.yes(_view()[0].distance_to(main.speed.hands.trains.cars(train)[0].origin) < 0.1, "with a train")
	_wait(12000)
	layout = main.speed.hands.layout
	var boats: Array = layout.boats.values()
	var from := boats.map(func(boat): return boat.at)
	check.same([main.speed.row, main.view.setting, boats.size(), layout.pieces.values().filter(func(piece): return piece.kind == "water").size()], [7, 0, 10, 112], "the next row has a large lake with ten boats")
	check.same([main.speed.hands.trains.all.size(), main.speed.hands.strokes.size(), layout.cars.size(), layout.walkers.size()], [8, 4, 6, 13], "beside all that the first has")
	check.yes([Vector2(0, -1), Vector2(17, 20)].all(func(corner): return Rect2(0, 0, 1920, 1080).has_point(_seen(corner))), "all of it in sight")
	_wait(3000)
	check.yes(range(boats.size()).filter(func(i): return boats[i].at.distance_to(from[i]) > 0.5).size() >= 5, "the boats sail")
	check.yes(not main.view._cabinet.visible, "no controls are drawn there")
	_wait(12000)
	check.same([main.speed.row, main.view._cabinet.visible, main.view._cabinet._pulled.filter(func(drawer): return drawer.visible).size()], [8, true, 4], "the next row draws the controls with four open drawers")
	_wait(13500)
	check.same([main.speed.row, main.view.night.level, main.view._cabinet.visible], [9, 1.0, false], "the last row is at night")
	_wait(13500)
	check.same(main.speed.results.keys(), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], "it measures every row by itself")
	check.yes(main.speed.results.values().all(func(result): return result.median == 16.0 and result.count >= 740), "for twelve seconds each")
	check.same(Speed.summary(PackedFloat32Array(range(1, 201))), {"median": 101.0, "slow": 199.0, "count": 200}, "the median and the 99% of 200 frames")
	_tap(Vector2(700, 370))
	_wait(3000)
	check.same([main.view.setting, main.speed.is_done(), root.msaa_3d, main.view.sun.shadow_enabled], [1, false, Viewport.MSAA_2X, true], "a tap measures one setting again")
	_wait(12000)
	check.same([main.view.setting, main.speed.is_done()], [1, true], "and stays with it")
	_draw([Vector2(1.5, 5.5), Vector2(3.0, 5.5)])
	check.same(main.hands.layout.pieces.size(), kept, "touches do not reach the game below")
	_tap(BACK)
	check.same([main.speed, main.view.setting, _shown_track(), main.view._trees.multimesh.visible_instance_count], [null, 0, kept, 0], "Back returns to the table as it was")
	check.same(_view(), view_before, "and to the same view")

## The 22 are a fence.
func _cells_of_toys() -> int:
	return 22 + Speed.ROAD_LENGTH + Speed.ON_ROAD.size() + Speed.TOYS.map(func(toy): return Kinds.ALL[toy[0]].cells.size()).reduce(func(sum, count): return sum + count)

func _exit() -> void:
	board.quits = 0
	_clear()
	_wait(400)
	main.view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	var corner := Vector2i(main.view.camera.screen_to_ground(EXIT).floor())
	_tap(EXIT)
	check.same(board.quits, 0, "a tap in the corner at the lower right does not end the game")
	_draw([Vector2(corner) + Vector2(0.5, 0.5), Vector2(corner) + Vector2(-3.5, 0.5)])
	check.yes(main.hands.layout.owner_of(corner) != 0, "a finger lays track there")
	_clear()
	_wait(400)
	main.view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	main.hands.layout.put("tree", corner, 0)
	var finger := _down(_seen(Vector2(corner) + Vector2(0.5, 0.5)))
	_wait(Feel.HOLD_TIME + 100)
	check.same(main.hands.held.size(), 1, "and lifts a tree there")
	_up(finger, _seen(Vector2(corner) + Vector2(0.5, 0.5)))
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 1, "Quit in Board's menu ends it")
	main.needs_exit = true
	finger = _down(EXIT)
	_up(finger, Vector2(1500, 500))
	check.same(board.quits, 1, "a finger that slides off Exit")
	_tap(EXIT)
	check.same(board.quits, 2, "Exit without a menu")
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	_wait(400)
	_tap(EXIT)
	check.same(board.quits, 3, "Exit in the speed test")

func _reopen() -> void:
	main.free()
	board.contexts.clear()
	_open()

func _track() -> Array:
	return main.hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])

## How every train stands, by color, on whole thousandths of a cell.
func _standing() -> Dictionary:
	var found := {}
	for train in main.hands.trains.all + main.hands.trains.loose:
		found[train.color] = [train in main.hands.trains.loose, main.hands.trains.cars(train).map(func(car): return (Vector4(car.origin.x, car.origin.y, car.x.x, car.x.y) * 1000).round())]
	return found

func _quit_by_menu() -> void:
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])

func _saves() -> void:
	_clear()
	_wait(1000)
	_reopen()
	check.same([_track(), _view(), main.save_at], [[], [TableCamera.START, TableCamera.CELL], -1], "an empty table stays empty after a restart")
	var ways := {"Exit": func():
			main.needs_exit = true
			_tap(EXIT),
		"Quit in Board's menu": _quit_by_menu,
		"a pause of the app": func(): main.notification(NOTIFICATION_APPLICATION_PAUSED)}
	var lines := [2.5, 6.5, 10.5].map(func(y): return [Vector2(2.5, y), Vector2(9.5, y)])
	for way in ways:
		var before := _pieces()
		_draw(lines.pop_back())
		var drawn := _track()
		ways[way].call()
		_reopen()
		check.same([_track(), drawn.size() > before], [drawn, true], "%s saves the track of a moment before" % way)
	var kept := _track()
	_draw([Vector2(12.5, 1.5), Vector2(12.5, 9.5)])
	var all := _track()
	_wait(400)
	_reopen()
	check.same(_track(), kept, "nothing is saved within 0.4 seconds")
	_draw([Vector2(12.5, 1.5), Vector2(12.5, 9.5)])
	_wait(500)
	_reopen()
	check.same(_track(), all, "but it is after 0.5 seconds")
	DirAccess.make_dir_absolute(Saved.path + ".new")
	_draw([Vector2(14.5, 1.5), Vector2(14.5, 9.5)])
	_wait(600)
	all = _track()
	DirAccess.remove_absolute(Saved.path + ".new")
	_wait(5000)
	_reopen()
	check.same(_track(), all, "a save that fails is tried again without another change")
	_clear()
	var finger := _down(_seen(Vector2(2.5, 0.5)))
	_wait(Feel.HAND_TIME)
	for i in 50:
		_move(finger, _seen(Vector2(3.5 + i * 0.2, 0.5)))
	_reopen()
	check.yes(_pieces() > 0, "someone who draws without a rest does not hold the save up")
	_clear()
	_draw(OVAL)
	_bring([Vector2(6, 2.5), Vector2(6, 7.5)])
	var train: RefCounted = main.hands.trains.all[0]
	train.goes = true
	_wait(1000)
	var places := _standing()
	ways["a pause of the app"].call()
	_reopen()
	check.same(_standing(), places, "trains are where they were at the last save")
	_wait(1000)
	check.same(_standing(), places, "and they stand still")
	finger = _down(_seen(_middle(1), Shapes.CAR_MIDDLE))
	_wait(Feel.HAND_TIME)
	_move(finger, _seen(Vector2(14, 10)))
	check.same(main.hands.carried.size(), 1, "a train is in a hand")
	_quit_by_menu()
	ways["a pause of the app"].call()
	_reopen()
	check.same(_standing(), places, "Quit, and the pause that follows it, keeps a train in a hand where it stood")
	finger = _down(_seen(_middle(1), Shapes.CAR_MIDDLE))
	_wait(Feel.HAND_TIME)
	_move(finger, _seen(Vector2(14, 10)))
	_wait(600)
	_move(finger, CHEST)
	_up(finger, CHEST)
	_wait(600)
	_reopen()
	check.same(_standing().keys(), [2], "a train that is put away is gone after a restart")
	_clear()
	main.view.camera.look_at_floor(Vector2(-300, 200), 104)
	_draw([Vector2(-303.5, 200.5), Vector2(-296.5, 200.5)])
	_wait(600)
	_reopen()
	check.yes(_pieces() > 0 and main.hands.layout.cells().all(func(cell): return Rect2(128, 0, 1664, 1080).has_point(_seen(Vector2(cell) + Vector2(0.5, 0.5)))), "track that lies far away is in view after a restart")

func _middle(color: int) -> Vector2:
	for train in main.hands.trains.all:
		if train.color == color:
			return main.hands.trains.cars(train)[1].origin
	return Vector2.INF

func _take_back() -> void:
	var button: Vector2 = Fixture.button(main, "take back")
	_clear()
	_draw(OVAL)
	_bring([Vector2(6, 2.5), Vector2(6, 7.5)])
	main.hands.trains.free_piece(main.hands.trains.all[1].track[0].x)
	main.hands.trains.all[0].goes = true
	_wait(700)
	var track := _track()
	var places := _standing()
	check.same(places.values().map(func(train): return train[0]), [false, true], "one train on track and one loose")
	_tap(button)
	check.same(_track(), track, "there is nothing to take back yet")
	places = _standing()
	_clear()
	check.same([_pieces(), _standing()], [0, {}], "the table is cleared")
	_clear()
	_tap(button)
	check.same([_track(), _standing()], [track, places], "the button brings exactly the same table back, also after a second Clear")
	_wait(600)
	_reopen()
	check.same([_track(), _standing()], [track, places], "and it is saved")
	_clear()
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	_wait(400)
	_tap(button)
	_tap(BACK)
	check.same(_pieces(), 0, "the speed test does not have the button")
	_draw([Vector2(5.5, 5.5), Vector2(7.5, 5.5)])
	var laid := _track()
	check.same([laid.size() > 0, main.cleared], [true, ""], "it goes away with the next piece")
	_tap(button)
	check.same(_track(), laid, "and brings nothing back")
	_clear()

func _broken_start() -> void:
	main.free()
	board.model_works = false
	board.quits = 0
	_open()
	check.same(main.trouble[0], "Board cannot read touches.", "a start without touches says so")
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 1, "and Quit in Board's menu works")
	board.bound = false
	_reopen()
	_wait(5100)
	_tap(EXIT)
	check.same(board.quits, 2, "and so does Exit, if touches come after all")

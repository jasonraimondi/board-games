extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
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
	var size := Vector2(Kinds.SIZE)
	for place in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size, size / 2]:
		var seen := _seen(place)
		check.yes(TableCamera.screen_to_ground(seen).distance_to(place) < 0.001, "a touch at %s reaches the ground there" % place)
		check.yes(TableCamera.ground_to_screen(place).distance_to(seen) < 0.05, "%s is drawn where the camera sees it" % place)
		check.yes(TableCamera.screen_to_ground(_seen(place, 0.5), 0.5).distance_to(place) < 0.001, "and at half a cell above the ground")
		check.yes(Rect2(0, 0, 1920, 1080).has_point(seen) and not main.KEPT.has_point(seen), "%s is on the screen" % place)
	check.yes(not Rect2(_seen(Vector2.ZERO), _seen(size) - _seen(Vector2.ZERO)).intersects(main.KEPT), "the field leaves Board's settings button free")
	for rect in main.BOXES + [main.EXIT, Speed.BACK, Speed.PANEL]:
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
	_draw([Vector2(-0.5, 3.5), Vector2(6, 3.5)])
	check.same(_pieces(), 0, "a drag from beside the field lays no track")
	var all := []
	for row in 4:
		next_id += 1
		all.append(next_id)
	for x in [1.5, 4.0, 8.0, 13.0]:
		_frame(range(4).map(func(row): return [all[row], BEGAN if x == 1.5 else MOVED, _seen(Vector2(x, 1.5 + row * 2)).x, _seen(Vector2(x, 1.5 + row * 2)).y]))
	check.yes(_pieces() >= 44 and main.hands.strokes.size() == 4, "four fingers draw at once, found %d pieces" % _pieces())
	for row in 4:
		_up(all[row], _seen(Vector2(13, 1.5 + row * 2)))

func _speed() -> void:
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
	_wait(75000)
	check.same(main.speed.results.keys(), [0, 1, 2, 3, 4], "it measures every setting by itself")
	check.yes(main.speed.results.values().all(func(result): return result.median == 16.0 and result.count >= 740), "for twelve seconds each")
	check.same(Speed.summary(PackedFloat32Array(range(1, 201))), {"median": 101.0, "slow": 199.0, "count": 200}, "the median and the 99% of 200 frames")
	_tap(Vector2(700, 512))
	_wait(3000)
	check.same([main.view.setting, main.speed.is_done(), root.msaa_3d, main.view.sun.shadow_enabled], [1, false, Viewport.MSAA_2X, true], "a tap measures one setting again")
	_wait(12000)
	check.same([main.view.setting, main.speed.is_done()], [1, true], "and stays with it")
	_draw([Vector2(1.5, 5.5), Vector2(3.0, 5.5)])
	check.same(main.hands.layout.pieces.size(), kept, "touches do not reach the game below")
	_tap(BACK)
	check.same([main.speed, main.view.setting, _shown_track(), main.view._trees.multimesh.visible_instance_count], [null, 0, kept, 0], "Back returns to the table as it was")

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

extends SceneTree

## The two trash bins that come up while somebody holds a toy, with Board's touches.

const Bins := preload("res://bins.gd")
const Drawers := preload("res://drawers.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Follow := preload("res://follow.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
const FREE := Vector2(900, 300)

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
	Saved.path = "user://bins-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	# Board's menu never gets ready here, and Exit would come up.
	main.exit_at = 1 << 40
	for test in [_places, _come_and_go, _taps, _each_kind, _out_of_the_box, _trains, _under_a_train, _traffic, _two_people, _finger_decides, _no_preview,
			_picked_up_below, _out_and_down_in_one_frame, _ends, _take_back, _drawer_still_works, _following, _every_scale, _exit]:
		test.call()
		_frame()
		check.same(_shown(), [], "no bin is left after %s" % test.get_method())
		main._press("clear")
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Bins")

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

## The game's number for a touch, which the SDK chooses.
func _hand(touch: int) -> int:
	return root.get_node("Board").ui_input._slots.get(touch, -1)

## Rests on what lies here until it lifts.
func _lift(at: Vector2) -> int:
	var finger := _down(at)
	_wait(Feel.HOLD_TIME + FRAME)
	check.yes(main.hands.held.has(_hand(finger)), "a finger that rests lifts what is at %s" % at)
	return finger

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _bin(number := 0) -> Vector2:
	return Bins.PLACES[number].get_center()

## The bins that are drawn, by number.
func _shown() -> Array:
	return range(2).filter(func(bin): return main.view._bins[bin].visible)

func _put(kind: String, cell: Vector2i, turn := 0) -> int:
	var id: int = main.hands.layout.put(kind, cell, turn)
	check.yes(id > 0, "a %s fits at %s" % [kind, cell])
	return id

func _line(from: int, to: int, y := 5) -> void:
	for x in range(from, to):
		_put("straight", Vector2i(x, y))

func _kinds() -> Array:
	var found: Array = main.hands.layout.pieces.values().map(func(piece): return piece.kind)
	found.sort()
	return found

func _count(shapes: Dictionary) -> int:
	return shapes.values().reduce(func(sum, many): return sum + many.multimesh.visible_instance_count, 0)

## What is on the table and in the file after the next save.
func _left() -> Array:
	_wait(1000)
	var saved: RefCounted = Saved.read()
	return [main.hands.layout.pieces.size(), main.hands.trains.all.size() + main.hands.trains.loose.size(), saved.layout.pieces.size(), saved.trains.all.size() + saved.trains.loose.size()]

func _places() -> void:
	var others: Array = Fixture.controls(main)
	for bin in 2:
		var place: Rect2 = Bins.PLACES[bin]
		check.yes(Rect2(0, 0, 1920, 1080).encloses(place), "bin %d is on the screen" % bin)
		check.same(others.filter(func(other): return other.intersects(place)), [], "bin %d covers no drawer, no button and no menu" % bin)
		check.yes(place.size.x >= 112 and place.size.y >= 96, "bin %d is as large as the eraser at least" % bin)

func _come_and_go() -> void:
	_line(4, 9)
	_frame()
	check.same([_shown(), main._button_at(Fixture.button(main, "show all"))], [[], "show all"], "with empty hands there is no bin")
	var at := _seen(Vector2(6.5, 5.5))
	var finger := _lift(at)
	check.same([_shown(), main._button_at(_bin()), main._button_at(_bin(1)), main._button_at(Fixture.button(main, "show all"))], [[0, 1], "bin 0", "bin 1", "show all"], "a piece in a hand brings both, beside the other buttons")
	var camera: Vector2 = main.view.camera.middle
	_touch(ENDED, _down(_bin()), _bin())
	_touch(ENDED, _down(_bin(1)), _bin(1))
	check.same([main.view.camera.middle, _shown(), main.hands.held.has(_hand(finger))], [camera, [0, 1], true], "a tap on a bin does nothing")
	_touch(MOVED, finger, FREE)
	_touch(ENDED, finger, FREE)
	check.same([_shown(), main._button_at(Fixture.button(main, "show all")), main.hands.layout.pieces.size()], [[], "show all", 5], "a piece that is laid down sends them away")
	main.drawers.picked = "track"
	finger = _down(_seen(Vector2(3.5, 8.5)))
	for i in 40:
		_touch(MOVED, finger, _seen(Vector2(3.5 + i / 8.0, 8.5)))
	check.same([_shown(), main.hands.is_drawing()], [[], true], "a finger that draws holds nothing")
	_touch(ENDED, finger, _seen(Vector2(8.5, 8.5)))
	main.drawers.picked = ""
	finger = _down(Eraser.PLACES[0].get_center())
	_touch(MOVED, finger, FREE)
	check.same(_shown(), [], "nor does one with an eraser")
	_touch(ENDED, finger, FREE)

func _taps() -> void:
	_line(3, 13)
	main.hands.trains.add(main.hands.trains.landing(Vector2(7.5, 5.5)))
	var tree := _put("fence", Vector2i(7, 8))
	var switch := _put("switch_left", Vector2i(13, 5))
	for at in [_seen(Vector2(7.5, 8.5)), _seen(Vector2(7.5, 5.5), 0.33), _seen(Vector2(13.6, 5.5)), Fixture.slot(main.drawers, "tree"), Fixture.slot(main.drawers, "steam"), Drawers.front(0, 1).get_center()]:
		var finger := _down(at)
		var seen := _shown()
		for i in 18:
			_touch(MOVED, finger, at + Vector2(i % 5, 0))
			seen += _shown()
		_touch(ENDED, finger, at)
		check.same(seen + _shown(), [], "a slow tap at %s never shows a bin" % at)
	check.same([main.hands.layout.pieces[tree].turn, main.hands.layout.pieces[switch].way, main.hands.trains.all[0].goes, main.drawers.open.back().number], [1, 1, true, 1], "though each of them did its work")

func _each_kind() -> void:
	for kind in Kinds.ALL:
		if kind in ["street", "water"]:
			continue
		for bin in 2:
			main._press("clear")
			_put(kind, Vector2i(7, 5))
			_frame()
			var place := Vector2(7.5, 5.5) if Kinds.ALL[kind].ends else Vector2(7, 5) + Kinds.middle(kind, 0)
			var finger := _lift(_seen(place))
			_touch(MOVED, finger, _bin(bin))
			check.same([_shown(), main.hands.layout.pieces.size()], [[0, 1], 0], "a %s is above bin %d" % [kind, bin])
			_touch(ENDED, finger, _bin(bin))
			check.same([main.hands.held, main.hands.layout.pieces, main.hands.layout.cells(), main.sound.players.knock.playing], [{}, {}, [], true], "and gone with a knock when the finger lifts")
	check.same(_left(), [0, 0, 0, 0], "also from the file")

func _out_of_the_box() -> void:
	_line(4, 9)
	for bin in 2:
		for kind in ["tight_curve", "station", "house", "shepherd", "car", "boat", "tractor", "sailboat"]:
			var slot := Fixture.slot(main.drawers, kind, bin)
			var finger := _down(slot)
			_touch(MOVED, finger, FREE)
			check.same([main.hands.held[_hand(finger)].piece.kind, _shown()], [kind, [0, 1]], "a new %s in a hand" % kind)
			_touch(MOVED, finger, _bin(bin))
			_touch(ENDED, finger, _bin(bin))
			check.same([main.hands.held, main.hands.layout.pieces.size(), main.hands.is_out(kind)], [{}, 5, false], "never comes to the table")
	check.same(main._button_at(Fixture.button(main, "take back")), "shelf", "and there is nothing to bring back")

func _trains() -> void:
	_line(-6, 22)
	var finger := _down(Fixture.slot(main.drawers, "steam", 1))
	_touch(MOVED, finger, FREE)
	check.same([main.hands.carried.has(_hand(finger)), _shown()], [true, [0, 1]], "a new train in a hand")
	_touch(MOVED, finger, _bin(1))
	_touch(ENDED, finger, _bin(1))
	check.same([main.hands.carried, _left()], [{}, [28, 0, 28, 0]], "is gone from the bin")
	for wagons in [0, 2, 15]:
		var like: RefCounted = main.hands.Trains.Train.new()
		like.wagons = wagons
		var train: RefCounted = main.hands.trains.landing(Vector2(8, 5.5), like)
		train.goes = wagons == 2
		main.hands.trains.add(train)
		main._press("follow 0")
		_wait(1500)
		check.same(_left(), [28, 1, 28, 1], "a train with %d wagons" % wagons)
		var engine: Vector2 = main.hands.trains.cars(train)[0].origin
		finger = _down(_seen(engine, 0.33))
		for i in 15:
			_touch(MOVED, finger, _seen(engine, 0.33).lerp(_bin(), i / 14.0))
		check.same(main.hands.carried.has(_hand(finger)), true, "is in a hand")
		_touch(ENDED, finger, _bin())
		check.same([_left(), main.follow.selected, main.hands.next_color() >= 0], [[28, 0, 28, 0], null, true], "goes as a whole, with its menu, and leaves the track")
	check.same(main._button_at(Fixture.button(main, "take back")), "shelf", "no arrow brings a train back")
	var row := floori(main.view.camera.screen_to_ground(_bin()).y)
	_line(-6, 22, row)
	finger = _down(Fixture.slot(main.drawers, "steam"))
	_touch(MOVED, finger, _seen(Vector2(7.5, row + 0.5)))
	check.same([main.hands.train_landing(_hand(finger)) != null, main.view._car_count], [true, 6], "a train above track is drawn in the hand and where it will stand")
	_touch(MOVED, finger, _bin())
	check.same([main.view._car_count, main.view._in_bins[0].is_visible_in_tree()], [0, true], "and above a bin only there, also with track below the bin")
	_touch(ENDED, finger, _bin())
	check.same(main.hands.trains.all, [], "where it goes")

func _under_a_train() -> void:
	_line(3, 13)
	var train: RefCounted = main.hands.trains.landing(Vector2(7.5, 5.5))
	main.hands.trains.add(train)
	var under: int = train.track[0].x
	var finger := _lift(_seen(Vector2(main.hands.layout.pieces[under].cell) + Vector2(0.5, 0.9)))
	check.same(main.hands.held[_hand(finger)].id, under, "the piece below a train")
	_touch(MOVED, finger, _bin())
	_touch(ENDED, finger, _bin())
	check.same([main.hands.layout.pieces.has(under), main.hands.trains.all, main.hands.trains.loose], [false, [], [train]], "goes alone, and the train stands beside the track")
	check.same(_left(), [9, 1, 9, 1], "as the file has it")

func _traffic() -> void:
	var layout: RefCounted = main.hands.layout
	for y in range(3, 9):
		layout.put("street", Vector2i(6, y), 1, layout._last_id + 1, 10)
	_line(4, 9)
	layout.lay_on_road(400, "car", Vector2i(6, 5), Vector2i(3, 1), 0.5)
	for x in range(9, 14):
		for y in range(7, 10):
			layout.put("water", Vector2i(x, y), 0)
	layout.lay({"kind": "boat", "cell": Vector2i(11, 8), "turn": 0}, 401)
	var before: int = layout.pieces.size()
	check.same([layout.cars.keys(), layout.boats.keys()], [[400], [401]], "a car on a crossing and a boat on a lake")
	var finger := _lift(_seen(layout.cars[400].place().origin))
	_touch(MOVED, finger, _bin())
	_touch(ENDED, finger, _bin())
	check.same([layout.cars, layout.pieces.size(), layout.track_across(Vector2i(6, 5)) > 0], [{}, before - 1, true], "the car goes and the crossing stays")
	finger = _lift(_seen(layout.boats[401].at))
	_touch(MOVED, finger, _bin(1))
	_touch(ENDED, finger, _bin(1))
	check.same([layout.boats, layout.pieces.size(), layout.water_at(Vector2i(11, 8)) > 0], [{}, before - 2, true], "the boat goes and the water stays")
	check.same(_left(), [before - 2, 0, before - 2, 0], "and the file agrees")

func _two_people() -> void:
	# The pink one from the tests before would lie over the third place.
	Fixture.shut(main.drawers)
	for x in [4, 8, 12]:
		_put("fence", Vector2i(x, 4))
	var fingers := [4, 8, 12].map(func(x): return _lift(_seen(Vector2(x + 0.5, 4.5))))
	_touch(MOVED, fingers[0], _bin())
	_touch(MOVED, fingers[1], _bin(1))
	check.same(main.hands.over_bin, {_hand(fingers[0]): 0, _hand(fingers[1]): 1}, "two people at two bins")
	_touch(ENDED, fingers[0], _bin())
	check.same([_shown(), main.hands.held.keys()], [[0, 1], fingers.slice(1).map(_hand)], "one throws a piece away, and the bins stay for the others")
	_touch(MOVED, fingers[2], _bin(1))
	_frame([[fingers[1], ENDED, _bin(1).x, _bin(1).y]])
	check.same([_shown(), main.hands.held.keys()], [[0, 1], [_hand(fingers[2])]], "two pieces at one bin go one by one")
	_touch(MOVED, fingers[2], FREE)
	_touch(ENDED, fingers[2], FREE)
	check.same([_shown(), _kinds()], [[], ["fence"]], "the last hand decides otherwise, and the bins go")

func _finger_decides() -> void:
	var middle: Vector2 = main.view.camera.middle
	_put("long_bridge", Vector2i(5, 5))
	var finger := _lift(_seen(Vector2(11.3, 5.5)))
	var beside: Vector2 = Bins.PLACES[0].end + Vector2(60, -52)
	_touch(MOVED, finger, beside)
	_touch(ENDED, finger, beside)
	check.same(_kinds(), ["long_bridge"], "a bridge whose middle is over the bin or beyond stays if the finger is beside it")
	main._press("clear")
	_put("long_bridge", Vector2i(5, 5))
	finger = _lift(_seen(Vector2(5.7, 5.5)))
	_touch(MOVED, finger, _bin())
	_touch(ENDED, finger, _bin())
	check.same([_kinds(), main.view.camera.middle], [[], middle], "one that a finger holds at its end goes, though its middle is three cells away")

func _no_preview() -> void:
	for bin in 2:
		main._press("clear")
		var below: Vector2 = main.view.camera.screen_to_ground(_bin(bin))
		for x in range(-2, 3):
			if x:
				_put("straight", Vector2i(below.floor()) + Vector2i(x, 0))
		var finger := _down(Fixture.slot(main.drawers, "tight_curve"))
		var beside := _bin(bin) + Vector2(300 - 600 * bin, -250)
		_touch(MOVED, finger, beside)
		check.same([main.hands.landing(_hand(finger)).is_empty(), _count(main.view._outline), main.hands.over_bin], [false, 1, {}], "a piece beside a bin shows where it will lie")
		_touch(MOVED, finger, _bin(bin))
		check.same([main.hands.landing(_hand(finger)), main.hands.joins(), _count(main.view._outline), _count(main.view._preview)], [{}, [], 0, 0], "above it, nothing of it is on the table")
		check.same(range(2).filter(func(i): return main.view._bin_lights[i].visible), [bin], "but the bin lights up")
		_touch(MOVED, finger, beside)
		check.same([_count(main.view._outline), range(2).filter(func(i): return main.view._bin_lights[i].visible)], [1, []], "until the finger moves on")
		_touch(ENDED, finger, beside)
		check.same(main.hands.layout.pieces.size(), 5, "and lays it down")

func _picked_up_below() -> void:
	var cell := Vector2i(main.view.camera.screen_to_ground(_bin(1)).floor())
	var at := _seen(Vector2(cell) + Vector2(0.5, 0.5))
	check.yes(Bins.PLACES[1].has_point(at), "a cell in the corner of the screen")
	_put("fence", cell)
	var finger := _lift(at)
	check.same([_shown(), main.hands.over_bin], [[0], {}], "no bin comes up below a finger that lifts a toy there")
	_touch(ENDED, finger, at)
	check.same([_kinds(), main.hands.layout.pieces.values()[0].cell], [["fence"], cell], "so that nobody throws it away by accident")
	finger = _lift(at)
	_touch(MOVED, finger, FREE)
	check.same(_shown(), [0, 1], "it comes once the finger has left the corner")
	_touch(MOVED, finger, at)
	check.same(main.hands.over_bin, {_hand(finger): 1}, "and then works for this finger too")
	_touch(ENDED, finger, at)
	check.same(_kinds(), [], "and takes the toy")

func _out_and_down_in_one_frame() -> void:
	_put("fence", Vector2i(7, 5))
	var finger := _lift(_seen(Vector2(7.5, 5.5)))
	_touch(MOVED, finger, _bin())
	_frame([[finger, ENDED, FREE.x, FREE.y]])
	check.same(_kinds(), ["fence"], "a finger that has just left the bin lays its toy on the table")
	finger = _lift(_seen(Vector2(main.hands.layout.pieces.values()[0].cell) + Vector2(0.5, 0.5)))
	_touch(MOVED, finger, FREE)
	_frame([[finger, ENDED, _bin().x, _bin().y]])
	check.same(_kinds(), [], "and one that has just come to it throws it away")

func _ends() -> void:
	_line(3, 13)
	_put("fence", Vector2i(7, 8))
	var before: Array = main.hands.layout.pieces.values().duplicate(true)
	var finger := _lift(_seen(Vector2(7.5, 8.5)))
	_touch(MOVED, finger, _bin())
	_touch(CANCELED, finger, _bin())
	check.same(main.hands.layout.pieces.values(), before, "a canceled touch above a bin throws nothing away")
	finger = _lift(_seen(Vector2(7.5, 8.5)))
	_touch(MOVED, finger, _bin())
	_wait(1000)
	check.same(Saved.read().layout.pieces.values(), before, "the file keeps a piece until the finger lifts")
	board.pause_result_received.emit("RESUME", "", [])
	_wait(1000)
	check.same([main.hands.layout.pieces.values(), _shown()], [before, []], "nor does one that Board's menu cuts off")

func _take_back() -> void:
	_line(4, 11)
	main.hands.layout.put("switch_left", Vector2i(11, 5), 0, 50, 1)
	main.hands.layout.let_alternate(50, true)
	var arrow: Vector2 = Fixture.button(main, "take back")
	for at in [Vector2(5.5, 5.5), Vector2(11.5, 5.5)]:
		var finger := _lift(_seen(at))
		_touch(MOVED, finger, _bin())
		_touch(ENDED, finger, _bin())
	check.same([main.hands.layout.pieces.size(), main._button_at(arrow)], [6, "take back"], "after a piece is thrown away there is an arrow")
	_touch(ENDED, _down(arrow), arrow)
	check.same(main.hands.layout.pieces.values().back(), {"kind": "switch_left", "cell": Vector2i(11, 5), "turn": 0, "way": 1, "alternates": true}, "it brings the last one back where and as it lay")
	_touch(ENDED, _down(arrow), arrow)
	check.same([main.hands.layout.pieces.size(), main._button_at(arrow)], [8, "shelf"], "and then the one before")

func _drawer_still_works() -> void:
	_put("fence", Vector2i(7, 5))
	var finger := _lift(_seen(Vector2(7.5, 5.5)))
	var box: Vector2 = Drawers.front(1, 1).get_center()
	_touch(MOVED, finger, box)
	check.same([_shown(), main.hands.over_bin], [[0, 1], {}], "a drawer is no bin")
	_touch(ENDED, finger, box)
	check.same([_kinds(), main._button_at(Fixture.button(main, "take back"))], [[], "shelf"], "but still takes a toy back")

func _following() -> void:
	_line(-6, 22)
	main.hands.trains.add(main.hands.trains.landing(Vector2(7.5, 5.5)))
	main._press("follow 0")
	_wait(1500)
	for hides in [false, true]:
		main.follow.hides = hides
		var finger := _down(_seen(Vector2(10.5 if hides else 9.5, 5.5)))
		_wait(Feel.HOLD_TIME + FRAME)
		check.same([_shown(), main.view._cabinet.visible, main.follow.train != null], [[0, 1], not hides, true], "the bins come while the screen follows a train, also when all else is hidden")
		check.same([main._button_at(Follow.MENU.get_center()) != "", main._button_at(_bin()), main._button_at(_bin(1))], [not hides, "bin 0", "bin 1"], "beside its menu")
		var before: int = main.hands.layout.pieces.size()
		_touch(MOVED, finger, _bin(1))
		_touch(ENDED, finger, _bin(1))
		check.same(main.hands.layout.pieces.size(), before, "and take a piece")
	main.follow.hides = false
	main._press("deselect")

func _every_scale() -> void:
	for scale in Sizes.SCALES:
		Sizes.show(scale)
		for cell in [40.0, 104.0, 156.0]:
			for kind in ["duck", "tree", "windmill", "long_bridge"]:
				main._press("clear")
				main.view.camera.look_at_floor(Vector2(7.5, 5.5), cell)
				_put(kind, Vector2i(7, 5))
				_frame()
				var finger := _lift(_seen(Vector2(7.5, 5.5) if Kinds.ALL[kind].ends else Vector2(7, 5) + Kinds.middle(kind, 0)))
				_touch(MOVED, finger, _bin(1))
				var toy: MeshInstance3D = main.view._in_bins[1]
				check.same([toy.is_visible_in_tree(), _count(main.view._held)], [true, 0], "a %s is seen in the bin alone" % kind)
				var box: AABB = toy.global_transform * toy.mesh.get_aabb()
				var on_screen := range(8).map(func(corner): return main.view.camera.unproject_position(box.get_endpoint(corner)))
				check.yes(on_screen.all(func(corner): return Bins.PLACES[1].grow(20).has_point(corner)), "a %s in scale '%s' at %d pixels for a cell is drawn in the bin, found %s" % [kind, scale, cell, on_screen])
				var picture: MeshInstance3D = main.view._bins[1].get_child(0)
				check.yes(main.view.camera.unproject_position(picture.global_transform * Vector3(0, picture.mesh.get_aabb().end.y, 0)).distance_to(_bin(1)) < 2, "which stays in its corner")
				_touch(ENDED, finger, _bin(1))
				check.same(_kinds(), [], "and takes it")
	Sizes.show(Sizes.USUAL)

func _exit() -> void:
	main.needs_exit = true
	_put("fence", Vector2i(7, 5))
	var finger := _lift(_seen(Vector2(7.5, 5.5)))
	check.same([_shown(), main._button_at(main.EXIT.get_center())], [[0, 1], "exit"], "both bins come up beside Exit")
	_touch(ENDED, finger, _seen(Vector2(7.5, 5.5)))
	main.needs_exit = false

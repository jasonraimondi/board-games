extends SceneTree

## The kinds of engines and wagons: how people choose them with simulated contacts, and tables with and without them.

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Motion := preload("res://motion.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const LEFT := Vector2(64, 540)
const RIGHT := Vector2(1856, 540)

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
	Saved.path = "user://stock-test.json"
	for test in [_tap_in_box, _tap_is_no_drag, _drag_is_no_tap, _both_sides, _red_comes_last, _empty_boxes, _usual_wagons, _change_wagons, _in_hand_and_loose, _after_restart]:
		_open()
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	_table_of_today()
	_bad_files()
	_smoke()
	_sizes()
	check.finish(self, "Stock")

## Four long rows of track.
func _open(is_new := true) -> void:
	if is_new:
		DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	if is_new:
		for y in [1, 3, 5, 7]:
			for x in range(2, 15):
				main.hands.layout.put("straight", Vector2i(x, y), 0)
	_frame()

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _down(at: Vector2) -> int:
	next_id += 1
	_frame([[next_id, BEGAN, at.x, at.y]])
	return next_id

func _move(finger: int, at: Vector2) -> void:
	_frame([[finger, MOVED, at.x, at.y]])

func _up(finger: int, at: Vector2) -> void:
	_frame([[finger, ENDED, at.x, at.y]])

func _tap(at: Vector2) -> void:
	_up(_down(at), at)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

func _bring(box: Vector2, to: Vector2) -> Trains.Train:
	var finger := _down(box)
	_move(finger, _seen(to))
	_up(finger, _seen(to))
	return main.hands.trains.all.back()

func _engines() -> Array:
	return main.hands.trains.all.map(func(train): return train.engine)

func _colors() -> Array:
	return main.hands.trains.all.map(func(train): return train.color)

static func _kinds(train: Trains.Train) -> Array:
	return range(train.wagons + 1).map(func(car): return Stock.NAMES[train.kind(car)])

func _tap_in_box() -> void:
	var seen := []
	for i in 5:
		_tap(LEFT)
		seen.append(main.hands.offered.duplicate())
	check.same(seen, [[1, 0], [2, 0], [3, 0], [0, 0], [1, 0]], "each tap offers the next engine, and after the last the first, on that side alone")
	check.same(main.hands.trains.all.size(), 0, "and brings no train")
	var train := _bring(LEFT, Vector2(6, 1.5))
	check.same([_engines(), main.hands.offered], [[Stock.DIESEL], [1, 0]], "a drag brings the engine that the box shows, and the box still offers it")
	check.same(train.wagons, 2, "with two wagons")

func _tap_is_no_drag() -> void:
	main.view.camera.look_at_floor(Vector2(16.5, 5.5), main.view.camera.cell)
	check.yes(main.hands.trains.landing(main.view.camera.screen_to_ground(LEFT)) != null or main.hands.trains.landing(main.view.camera.screen_to_ground(LEFT + Vector2(0, 60))) != null, "track lies below the box")
	for way in [Vector2.ZERO, Vector2(0, 60), Vector2(50, 0)]:
		var before: int = main.hands.offered[0]
		var at: Vector2 = LEFT + way
		var finger := _down(at)
		var held := [main.hands.carried.size()]
		for step in [Vector2(8, 5), Vector2(-9, 6), Vector2(9, 0)]:
			_move(finger, at + step)
			held.append(main.hands.carried.size())
		for i in 60:
			_frame()
		_up(finger, at + Vector2(9, 0))
		check.same([held, main.hands.offered[0], main.hands.trains.all.size()], [[0, 0, 0, 0], before + 1, 0], "a finger that trembles at %s, also over the edge of the box, only chooses" % at)

func _drag_is_no_tap() -> void:
	var finger := _down(LEFT)
	_move(finger, LEFT + Vector2(0, 40))
	check.same(main.hands.carried.size(), 1, "a finger that moves takes the train")
	_move(finger, LEFT)
	_up(finger, LEFT)
	check.same([main.hands.offered, main.hands.carried.size()], [[0, 0], 0], "if it comes back to where it began, the train is in its box again and the engine is the same")
	finger = _down(LEFT)
	_up(finger, _seen(Vector2(6, 1.5)))
	check.same([main.hands.offered, _engines()], [[0, 0], [Stock.STEAM]], "a finger that is on the table when it lifts brings the train, even if no move was reported")
	finger = _down(_seen(main.hands.trains.cars(main.hands.trains.all[0])[0].origin))
	for i in 10:
		_frame()
	_move(finger, LEFT)
	_up(finger, LEFT)
	check.same([main.hands.offered, main.hands.trains.all.size()], [[0, 0], 0], "nor does a train that is put away change what is offered")

func _both_sides() -> void:
	main.hands.offered = [Stock.EXPRESS, Stock.STEAM]
	var one := _down(LEFT)
	var other := _down(RIGHT)
	_frame([[one, ENDED, LEFT.x, LEFT.y], [other, ENDED, RIGHT.x, RIGHT.y]])
	check.same(main.hands.offered, [0, 1], "two people choose at once")
	one = _down(LEFT)
	other = _down(RIGHT)
	var goal := _seen(Vector2(6, 1.5))
	_frame([[one, MOVED, goal.x, goal.y], [other, MOVED, RIGHT.x + 5, RIGHT.y]])
	_frame([[one, ENDED, goal.x, goal.y], [other, ENDED, RIGHT.x + 5, RIGHT.y]])
	check.same([main.hands.offered, _engines()], [[0, 2], [Stock.STEAM]], "one takes a train while the other chooses")
	one = _down(LEFT)
	other = _down(RIGHT)
	goal = _seen(Vector2(6, 3.5))
	var other_goal := _seen(Vector2(6, 5.5))
	_frame([[one, MOVED, goal.x, goal.y], [other, MOVED, other_goal.x, other_goal.y]])
	_frame([[one, ENDED, goal.x, goal.y], [other, ENDED, other_goal.x, other_goal.y]])
	check.same([main.hands.offered, _engines(), _colors()], [[0, 2], [Stock.STEAM, Stock.STEAM, Stock.TANK_ENGINE], [1, 2, 3]], "and both take one, each with its own engine and color")

func _red_comes_last() -> void:
	main.hands.offered = [Stock.STEAM, Stock.EXPRESS]
	for y in [1.5, 3.5]:
		_bring(LEFT, Vector2(5, y))
	_bring(RIGHT, Vector2(5, 5.5))
	check.same(_colors(), [1, 2, 0], "the first train is blue, the next green, and red waits for the express")
	_bring(RIGHT, Vector2(5, 7.5))
	for y in [1.5, 3.5, 5.5]:
		_bring(LEFT, Vector2(11, y))
	check.same(_colors(), [1, 2, 0, 3, 4, 5, 6], "a second express gets another color")
	main.hands.trains.remove(main.hands.trains.all[2])
	for engine in [Stock.STEAM, Stock.DIESEL, Stock.TANK_ENGINE]:
		check.same([main.hands.next_color(engine), main.hands.next_color(Stock.EXPRESS)], [7, 0], "a %s takes the last other color before red" % Stock.NAMES[engine])
	_bring(LEFT, Vector2(5, 5.5))
	_bring(LEFT, Vector2(11, 7.5))
	check.same(_colors(), [1, 2, 3, 4, 5, 6, 7, 0], "and red if nothing else is left")

func _empty_boxes() -> void:
	for i in 8:
		_bring(LEFT, Vector2([5, 11][i % 2], [1.5, 3.5, 5.5, 7.5][i / 2]))
	_tap(LEFT)
	check.same([main.hands.trains.all.size(), main.hands.offered], [8, [0, 0]], "a tap in an empty box chooses nothing")

func _usual_wagons() -> void:
	var found := []
	for engine in Stock.ENGINES:
		main.hands.offered[0] = engine
		var train := _bring(LEFT, Vector2(7, 1.5 + engine * 2))
		for i in 2:
			main.hands.trains.add_wagon(train)
		found.append(_kinds(train))
	check.same(found, [["steam", "box", "box", "box", "box"], ["diesel", "coach", "coach", "coach", "coach"],
		["tank_engine", "logs", "tanker", "logs", "tanker"], ["express", "tender", "salon", "salon", "salon"]], "each engine has its own wagons, also those that come later")

func _change_wagons() -> void:
	var train := _bring(LEFT, Vector2(13, 1.5))
	var buttons: Dictionary = main.Follow.MENU_BUTTONS
	main._press("follow 1")
	main._stop_following()
	_frame()
	var heard := []
	for i in 6:
		main.sound.players.click.stop()
		for wait in 50:
			_frame()
		_tap(buttons.kind.get_center())
		heard.append(main.sound.players.click.playing)
	check.same([_kinds(train), heard.count(true)], [["steam", "box", "box"], 6], "six taps on the picture of the train go through all kinds of its last wagon, each with a click")
	var seen := []
	for i in 6:
		_tap(buttons.kind.get_center())
		seen.append(_kinds(train)[2])
	check.same(seen, ["coach", "logs", "tanker", "tender", "salon", "box"], "one after the other")
	for i in 2:
		_tap(buttons.kind.get_center())
	check.same(main.shown_menu.kinds, [Stock.BOX, Stock.LOGS], "which the menu shows")
	_tap(buttons.more.get_center())
	check.same(_kinds(train), ["steam", "box", "logs", "logs"], "a new wagon is like the last one")
	_tap(buttons.kind.get_center())
	check.same(_kinds(train), ["steam", "box", "logs", "tanker"], "and can be changed again, without the others")
	_tap(buttons.fewer.get_center())
	check.same(_kinds(train), ["steam", "box", "logs"], "the last one is taken off")
	for i in 2:
		_tap(buttons.fewer.get_center())
	_tap(buttons.kind.get_center())
	check.same([_kinds(train), train.goes], [["steam"], false], "an engine alone has nothing to change")
	for i in 2:
		_tap(buttons.more.get_center())
	check.same(_kinds(train), ["steam", "box", "box"], "and then gets its usual wagons again")
	while main.hands.trains.has_room_for_wagon(train):
		_tap(buttons.more.get_center())
	_tap(buttons.kind.get_center())
	check.yes(train.wagons > 8 and train.kinds.size() == train.wagons, "a long train too, found %d wagons" % train.wagons)
	var finger := _down(buttons.kind.get_center())
	_move(finger, Vector2(900, 700))
	var before := _kinds(train)
	_up(finger, Vector2(900, 700))
	check.same([_kinds(train), main.hands.layout.pieces.size()], [before, 52], "a finger that slides off the button changes nothing")

## Gives a train at this place a wagon of every kind.
func _mixed(at: Vector2) -> Trains.Train:
	var train := _bring(LEFT, at)
	for kind in range(Stock.ENGINES, Stock.NAMES.size()):
		if train.wagons < kind - Stock.ENGINES + 1:
			main.hands.trains.add_wagon(train)
	train.kinds.assign(range(Stock.ENGINES, Stock.NAMES.size()))
	return train

const MIXED := ["express", "box", "coach", "logs", "tanker", "tender", "salon"]

func _in_hand_and_loose() -> void:
	main.hands.offered[0] = Stock.EXPRESS
	var train := _mixed(Vector2(8, 1.5))
	check.same(_kinds(train), MIXED, "one train can have all kinds of wagons")
	var finger := _down(_seen(main.hands.trains.cars(train)[2].origin))
	for i in 10:
		_frame()
	_move(finger, _seen(Vector2(8, 5.5)))
	check.same(main.hands.carried.size(), 1, "it is lifted")
	_up(finger, _seen(Vector2(8, 5.5)))
	train = main.hands.trains.all[0]
	check.same([_kinds(train), main.hands.trains.cars(train)[0].origin.y], [MIXED, 5.5], "and is the same on other track")
	main.hands.trains.call("_throw_off", [train] as Array[Trains.Train])
	check.same([main.hands.trains.loose.size(), _kinds(main.hands.trains.loose[0])], [1, MIXED], "and after a crash")

func _after_restart() -> void:
	main.hands.offered[0] = Stock.EXPRESS
	_mixed(Vector2(8, 1.5))
	var usual := _bring(LEFT, Vector2(8, 3.5))
	var loose := _mixed(Vector2(8, 5.5))
	main.hands.trains.call("_throw_off", [loose] as Array[Trains.Train])
	for i in 200:
		_frame()
	main._save()
	main.free()
	_open(false)
	check.same([main.hands.trains.all.map(_kinds), main.hands.trains.loose.map(_kinds)], [[MIXED, ["express", "tender", "salon"]], [MIXED]], "after a restart all trains have their engines and wagons")
	var train: Trains.Train = main.hands.trains.all[0]
	for i in 200:
		_frame()
	main.hands.trains.change_wagon(train)
	for i in 200:
		_frame()
	main.free()
	_open(false)
	check.same(_kinds(main.hands.trains.all[0]), MIXED.slice(0, 6) + ["box"], "a wagon that is changed is saved by itself")

## Written by the game before it had more than one kind.
func _table_of_today() -> void:
	var text := FileAccess.get_file_as_string("res://tests/wagons-60542fd.json")
	var hands := Saved.from_text(text)
	check.same(Saved.to_text(hands), text, "a table from before there were kinds is written back as it was")
	var looks := (hands.trains.all + hands.trains.loose).map(func(train): return range(train.wagons + 1).map(func(car): return View._car_key(train, car, train.color)))
	check.same(looks, [
		[Vector3i(0, 1, 0), Vector3i(4, 1, 0), Vector3i(4, 1, 1), Vector3i(4, 1, 0), Vector3i(4, 1, 1), Vector3i(4, 1, 0)],
		[Vector3i(0, 4, 0)],
		[Vector3i(0, 0, 0), Vector3i(4, 0, 0), Vector3i(4, 0, 1)]], "its trains have the same colors, and wagons that are lighter by turns")
	# Its own meshes, with the colors that they had.
	var blue := Color("2f66b0")
	for look in [[Stock.STEAM, 0, Shapes.engine(blue)], [Stock.BOX, 0, Shapes.wagon(blue)], [Stock.BOX, 1, Shapes.wagon(blue.lightened(0.12))]]:
		var made: ArrayMesh = Stock.meshes(look[0], Shapes.TRAIN_COLORS.map(Stock.in_shade.bind(look[1])))[1]
		check.yes(made.surface_get_arrays(0) == look[2].surface_get_arrays(0), "a blue %s, shade %d, looks as before" % [Stock.NAMES[look[0]], look[1]])

func _bad_files() -> void:
	var text := FileAccess.get_file_as_string("res://tests/wagons-60542fd.json")
	var with := func(more: String) -> Hands: return Saved.from_text(text.replace('"wagons":0,', '"wagons":2,' + more).replace('[29,0,1]]', '[29,0,1],[28,0,1]]').replace('"at":0.4099999999999999', '"at":0.9'))
	check.yes(with.call('"engine":"diesel","kinds":["logs","tanker"],') != null, "a train with two known wagons loads")
	for bad in ['"engine":"zeppelin",', '"engine":"box",', '"engine":3,', '"kinds":["logs"],', '"kinds":["logs","logs","logs"],', '"kinds":["logs","steam"],', '"kinds":["logs","sofa"],', '"kinds":["logs",4],', '"kinds":"logs",']:
		check.yes(with.call(bad) == null, "a file with %s is refused" % bad)

func _smoke() -> void:
	var sizes := []
	for engine in Stock.ENGINES:
		var hands := Hands.new()
		for x in 12:
			hands.layout.put("straight", Vector2i(x, 0), 0)
		var like := Trains.Train.new()
		like.engine = engine
		var train := hands.trains.landing(Vector2(3, 0.5), like)
		hands.trains.add(train)
		train.goes = true
		var middle := []
		for i in 60:
			var before := hands.motion.puffed
			hands.trains.advance(1 / 60.0)
			hands.motion.advance(1 / 60.0)
			if hands.motion.puffed > before:
				var puff: Dictionary = hands.motion.puffs[-1]
				var from: Vector2 = hands.trains.cars(train)[0].affine_inverse() * Vector2(puff.at.x, puff.at.z)
				var top := Stock.mesh(engine, Color.RED).get_aabb().end.y
				middle = [from.is_equal_approx(Vector2(Stock.FUNNELS[engine].x, 0)), absf(puff.at.y - top) < 0.05]
				sizes.append(puff.size)
				break
		check.same(middle, [true, true], "smoke comes out of the top of a %s" % Stock.NAMES[engine])
	check.same(sizes, [0.17, 0.08, 0.17, 0.17], "and a diesel makes less of it")

func _sizes() -> void:
	var most := Stock.mesh(Stock.STEAM, Color.RED).get_aabb().merge(Stock.mesh(Stock.BOX, Color.RED).get_aabb()).grow(0.011)
	for kind in Stock.NAMES.size():
		var bounds := Stock.mesh(kind, Color.RED).get_aabb()
		check.yes(most.encloses(bounds) or kind < Stock.ENGINES and bounds.end.x <= 0.436 and bounds.position.x >= -0.45 and bounds.size.z <= 0.39 and bounds.end.y <= 0.73, "a %s is no larger than today's cars, found %s" % [Stock.NAMES[kind], bounds])

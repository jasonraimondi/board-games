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
	for test in [_tap_in_drawer, _tap_is_no_drag, _drag_is_no_tap, _both_sides, _red_comes_last, _no_more_trains, _usual_wagons, _wagons_of_the_smoke_stack, _change_wagons, _open_door, _on_the_way_to_a_seat, _in_hand_and_loose, _after_restart]:
		_open()
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	_table_of_today()
	_smoke_stack_without_names()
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
			for x in 16:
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

func _slot(engine: int, side := 0) -> Vector2:
	return Fixture.slot(main.drawers, Stock.NAMES[engine], side)

func _bring(engine: int, to: Vector2, side := 0) -> Trains.Train:
	var finger := _down(_slot(engine, side))
	_move(finger, _seen(to))
	Fixture.shut(main.drawers)
	_up(finger, _seen(to))
	return main.hands.trains.all.back()

func _engines() -> Array:
	return main.hands.trains.all.map(func(train): return train.engine)

func _colors() -> Array:
	return main.hands.trains.all.map(func(train): return train.color)

static func _kinds(train: Trains.Train) -> Array:
	return range(train.wagons + 1).map(func(car): return Stock.NAMES[train.kind(car)])

func _tap_in_drawer() -> void:
	for side in 2:
		for engine in Stock.ENGINES:
			_tap(_slot(engine, side))
	check.same([main.hands.trains.all.size(), main.hands.carried], [0, {}], "a tap on an engine in its drawer brings no train")
	for engine in Stock.ENGINES:
		_bring(engine, _place(engine), engine % 2)
	check.same(_engines(), range(Stock.ENGINES), "a drag brings the engine that it began on")
	check.same(main.hands.trains.all.map(func(train): return train.wagons), [2, 2, 2, 2, 3, 2, 2], "with two wagons, and the one with the smoke stack with three")
	check.same(_colors(), [1, 2, 3, 0, 6, 4, 5], "in the color that is best for it, or the next free one")

## Two trains fit in each row.
func _place(number: int) -> Vector2:
	return Vector2([6, 12][number % 2], 1.5 + number / 2 * 2)

func _tap_is_no_drag() -> void:
	var at := _slot(Stock.DIESEL)
	main.view.camera.pull(_seen(Vector2(6, 3.5)), at)
	check.yes(main.hands.trains.landing(main.view.camera.screen_to_ground(at)) != null, "track lies below the drawer")
	for way in [Vector2.ZERO, Vector2(0, 40), Vector2(90, 0)]:
		var finger := _down(at + way)
		var held := [main.hands.carried.size()]
		for step in [Vector2(8, 5), Vector2(-9, 6), Vector2(9, 0)]:
			_move(finger, at + way + step)
			held.append(main.hands.carried.size())
		for i in 60:
			_frame()
		_up(finger, at + way + Vector2(9, 0))
		check.same([held, main.hands.trains.all.size()], [[0, 0, 0, 0], 0], "a finger that trembles at %s, also over the edge of its place, takes nothing" % way)

func _drag_is_no_tap() -> void:
	var from := _slot(Stock.STEAM)
	var finger := _down(from)
	_move(finger, from + Vector2(0, 40))
	check.same(main.hands.carried.size(), 1, "a finger that moves takes the train")
	_move(finger, from)
	_up(finger, from)
	check.same([main.hands.trains.all.size(), main.hands.carried.size()], [0, 0], "if it comes back to where it began, the train is in its drawer again")
	finger = _down(from)
	_up(finger, _seen(Vector2(8, 1.5)))
	check.same(_engines(), [Stock.STEAM], "a finger that is on the table when it lifts brings the train, even if no move was reported")
	finger = _down(_seen(main.hands.trains.cars(main.hands.trains.all[0])[0].origin))
	for i in 10:
		_frame()
	_move(finger, from)
	_up(finger, from)
	check.same(main.hands.trains.all.size(), 0, "and a train from the table can be put away there")

func _both_sides() -> void:
	var froms := [_slot(Stock.STEAM, 0), _slot(Stock.TANK_ENGINE, 1)]
	var one := _down(froms[0])
	var other := _down(froms[1])
	var goal := _seen(Vector2(6, 3.5))
	var other_goal := _seen(Vector2(6, 5.5))
	_frame([[one, MOVED, goal.x, goal.y], [other, MOVED, other_goal.x, other_goal.y]])
	Fixture.shut(main.drawers)
	_frame([[one, ENDED, goal.x, goal.y], [other, ENDED, other_goal.x, other_goal.y]])
	check.same([_engines(), _colors()], [[Stock.STEAM, Stock.TANK_ENGINE], [1, 2]], "two people take a train at once, each with its own engine and color")

## In the drawer, each engine has the color with which it would come.
func _red_comes_last() -> void:
	for y in [1.5, 3.5]:
		_bring(Stock.STEAM, Vector2(5, y))
	_frame()
	check.same(main.view._cabinet._drawn_for[1], [3, 3, 3, 0, 6, 3, 3], "after two trains, the engines are purple in the drawer, but the express is red and the one with the smoke stack turquoise")
	_bring(Stock.EXPRESS, Vector2(5, 5.5), 1)
	check.same(_colors(), [1, 2, 0], "the first train is blue, the next green, and red waits for the express")
	_bring(Stock.EXPRESS, Vector2(5, 7.5), 1)
	for y in [1.5, 3.5, 5.5]:
		_bring(Stock.STEAM, Vector2(11, y))
	check.same(_colors(), [1, 2, 0, 3, 4, 5, 6], "a second express gets another color")
	main.hands.trains.remove(main.hands.trains.all[2])
	for engine in [Stock.STEAM, Stock.DIESEL, Stock.TANK_ENGINE]:
		check.same([main.hands.next_color(engine), main.hands.next_color(Stock.EXPRESS)], [7, 0], "a %s takes the last other color before red" % Stock.NAMES[engine])
	_bring(Stock.STEAM, Vector2(5, 5.5))
	_bring(Stock.STEAM, Vector2(11, 7.5))
	check.same(_colors(), [1, 2, 3, 4, 5, 6, 7, 0], "and red if nothing else is left")

func _no_more_trains() -> void:
	for i in 8:
		_bring(Stock.STEAM, Vector2([5, 11][i % 2], [1.5, 3.5, 5.5, 7.5][i / 2]))
	for engine in Stock.ENGINES:
		var finger := _down(_slot(engine))
		_move(finger, _seen(Vector2(8, 9.5)))
		check.same([main.hands.trains.all.size(), main.hands.carried], [8, {}], "once there are eight trains, a finger takes none out")
		_up(finger, _seen(Vector2(8, 9.5)))

func _usual_wagons() -> void:
	var found := []
	for engine in Stock.ENGINES:
		main.hands.trains.clear()
		var train := _bring(engine, Vector2(9, 1.5))
		for i in 2:
			main.hands.trains.add_wagon(train)
		found.append(_kinds(train))
	check.same(found, [["steam", "box", "flat", "flat", "flat"], ["diesel", "coach", "coach", "coach", "coach"],
		["tank_engine", "logs", "tanker", "logs", "tanker"], ["express", "tender", "salon", "salon", "salon"],
		["western", "coal_car", "open_wagon", "open_wagon", "open_wagon", "lookout"], ["bullet", "bullet_coach", "bullet_coach", "bullet_coach", "bullet_coach"],
		["electric", "electric_coach", "electric_coach", "electric_coach", "electric_coach"]], "each engine has its own wagons, also those that come later")

func _wagons_of_the_smoke_stack() -> void:
	var trains: Trains = main.hands.trains
	var train := _bring(Stock.WESTERN, Vector2(9, 1.5))
	check.same(_kinds(train), ["western", "coal_car", "open_wagon", "lookout"], "the engine with the smoke stack brings an open wagon")
	trains.take_wagon(train)
	trains.add_wagon(train)
	check.same(_kinds(train), ["western", "coal_car", "open_wagon", "lookout"], "which is back after minus and plus")
	for i in 2:
		trains.change_caboose(train)
	check.same(_kinds(train), ["western", "coal_car", "open_wagon"], "without its caboose")
	for is_read in [false, true]:
		if is_read:
			main._save()
			main.free()
			_open(false)
			trains = main.hands.trains
			train = trains.all[0]
			check.same(_kinds(train), ["western", "coal_car", "open_wagon"], "it has the same wagons after a restart")
		trains.take_wagon(train)
		trains.take_wagon(train)
		for i in 2:
			trains.add_wagon(train)
		check.same(_kinds(train), ["western", "coal_car", "open_wagon"], "and gets them again after two times minus and plus")

func _change_wagons() -> void:
	var train := _bring(Stock.STEAM, Vector2(13, 1.5))
	var buttons: Dictionary = main.Follow.MENU_BUTTONS
	main._press("follow 1")
	main._stop_following()
	_frame()
	var heard := []
	for i in 11:
		main.sound.players.click.stop()
		for wait in 50:
			_frame()
		_tap(buttons.kind.get_center())
		heard.append(main.sound.players.click.playing)
	check.same([_kinds(train), heard.count(true)], [["steam", "box", "flat"], 11], "eleven taps on the picture of the train go through all kinds of its last wagon, each with a click")
	var seen := []
	for i in 11:
		_tap(buttons.kind.get_center())
		seen.append(_kinds(train)[2])
	check.same(seen, ["coal_car", "bullet_coach", "electric_coach", "box", "coach", "logs", "tanker", "tender", "salon", "open_wagon", "flat"], "one after the other, and never a caboose")
	for i in 6:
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
	check.same([_kinds(train), main.hands.layout.pieces.size()], [before, 64], "a finger that slides off the button changes nothing")

## Gives a train at this place a wagon of every kind, and one caboose.
func _open_door() -> void:
	var train := _bring(Stock.WESTERN, Vector2(9, 1.5))
	for side in [-1, 1]:
		train.doors = {Vector2i(2, side): {"open": 1.0, "stays": 1.0}}
		main.view.present(main.hands, true)
		var wagon: Transform3D = main.view._cars_shown[2]
		# From the middle of the track to the end of each door, which is 0.16 wide.
		var ends: Array = main.view._doors_shown.map(func(door): return snappedf((wagon.affine_inverse() * door * Vector3(0.16, 0.345, 0)).z, 0.01))
		check.same(ends, [-0.28, 0.15] if side < 0 else [-0.15, 0.28], "the door on side %d opens to the outside, and the other one is shut" % side)

## She is drawn standing until she sits.
func _on_the_way_to_a_seat() -> void:
	var train := _bring(Stock.WESTERN, Vector2(9, 1.5))
	var girl := {"kind": "girl", "from": Vector2(9, 3)}
	main.hands.trains.put_on(train, Vector2i(2, 0), girl)
	for it in [[0.3, -0.245, [1, 0]], [0.15, 0.0125, [1, 0]], [0.0, 0.274, [0, 1]]]:
		girl.walks = it[0]
		main.view.present(main.hands, true)
		var wagon: Transform3D = main.view._cars_shown[2]
		var at: Vector3 = wagon.affine_inverse() * main.view._load_pose(wagon, train, Vector2i(2, 0)).origin
		check.yes(absf(at.x - it[1]) < 0.002, "%.2f s before she sits, she is %.3f before the middle of the wagon, found %.3f" % [it[0], it[1], at.x])
		check.same([main.view._loads, main.view._seated].map(func(shapes): return shapes.girl.multimesh.visible_instance_count), it[2], "and stands or sits")

func _mixed(at: Vector2) -> Trains.Train:
	var train := _bring(Stock.EXPRESS, at)
	var kinds := range(Stock.ENGINES, Stock.FIRST_CABOOSE) + [Stock.BALCONY]
	while main.hands.trains.has_room_for_wagon(train) and train.wagons < kinds.size():
		main.hands.trains.add_wagon(train)
	check.same(train.wagons, kinds.size(), "there is track for a wagon of every kind")
	train.kinds.assign(kinds)
	return train

const MIXED := ["express", "box", "coach", "logs", "tanker", "tender", "salon", "open_wagon", "flat", "coal_car", "bullet_coach", "electric_coach", "balcony"]

func _in_hand_and_loose() -> void:
	var train := _mixed(Vector2(14, 1.5))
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
	_mixed(Vector2(14, 1.5))
	var usual := _bring(Stock.EXPRESS, Vector2(8, 3.5))
	var loose := _mixed(Vector2(14, 5.5))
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
	check.same(_kinds(main.hands.trains.all[0]), MIXED.slice(0, 11) + ["box", "balcony"], "a wagon that is changed is saved by itself")

## Written by the game before it had more than one kind.
func _table_of_today() -> void:
	var text := FileAccess.get_file_as_string("res://tests/wagons-60542fd.json")
	var hands := Saved.from_text(text)
	check.same(Saved.to_text(hands), text, "a table from before there were kinds is written back as it was")
	var looks := (hands.trains.all + hands.trains.loose).map(func(train): return range(train.wagons + 1).map(func(car): return View._car_key(train, car, train.color)))
	var box := Stock.BOX
	check.same(looks, [
		[Vector3i(0, 1, 0), Vector3i(box, 1, 0), Vector3i(box, 1, 1), Vector3i(box, 1, 0), Vector3i(box, 1, 1), Vector3i(box, 1, 0)],
		[Vector3i(0, 4, 0)],
		[Vector3i(0, 0, 0), Vector3i(box, 0, 0), Vector3i(box, 0, 1)]], "its trains have the same colors, and wagons that are lighter by turns")
	# Its own meshes, with the colors that they had.
	var blue := Color("2f66b0")
	for look in [[Stock.STEAM, 0, Shapes.engine(blue)], [Stock.BOX, 0, Shapes.wagon(blue)], [Stock.BOX, 1, Shapes.wagon(blue.lightened(0.12))]]:
		var made: ArrayMesh = Stock.meshes(look[0], Shapes.TRAIN_COLORS.map(Stock.in_shade.bind(look[1])))[1]
		check.yes(made.surface_get_arrays(0) == look[2].surface_get_arrays(0), "a blue %s, shade %d, looks as before" % [Stock.NAMES[look[0]], look[1]])

## As the game wrote them before there was an open wagon: without the names of their wagons.
func _smoke_stack_without_names() -> void:
	for it in [[2, 1, ["western", "coal_car", "open_wagon"]], [1, 0, ["western", "coal_car", "open_wagon"]], [3, 1, ["western", "coal_car", "flat", "flat"]]]:
		var hands := Hands.new()
		for x in 14:
			hands.layout.put("straight", Vector2i(x, 0), 0)
		var like := Trains.Train.new()
		like.engine = Stock.WESTERN
		like.wagons = it[0]
		hands.trains.add(hands.trains.landing(Vector2(7, 0.5), like))
		var table: Dictionary = JSON.parse_string(Saved.to_text(hands))
		table.trains[0].erase("kinds")
		hands = Saved.from_text(JSON.stringify(table))
		var train := hands.trains.all[0]
		check.same(_kinds(train), ["western", "coal_car", "flat", "flat"].slice(0, it[0] + 1), "an old smoke-stack train with %d wagons has a coal car and flat ones" % it[0])
		for i in it[1]:
			hands.trains.take_wagon(train)
		hands.trains.add_wagon(train)
		check.same(_kinds(train), it[2], "after minus, %d times, and plus" % it[1])
		check.same(_kinds(Saved.from_text(Saved.to_text(hands)).trains.all[0]), it[2], "and after a restart")

func _bad_files() -> void:
	var text := FileAccess.get_file_as_string("res://tests/wagons-60542fd.json")
	var with := func(more: String) -> Hands: return Saved.from_text(text.replace('"wagons":0,', '"wagons":2,' + more).replace('[29,0,1]]', '[29,0,1],[28,0,1]]').replace('"at":0.4099999999999999', '"at":0.9'))
	check.yes(with.call('"engine":"diesel","kinds":["logs","tanker"],') != null, "a train with two known wagons loads")
	check.yes(with.call('"engine":"bullet","kinds":["bullet_coach","lookout"],') != null, "also with a caboose at its end")
	for bad in ['"engine":"zeppelin",', '"engine":"box",', '"engine":3,', '"kinds":["logs"],', '"kinds":["logs","logs","logs"],', '"kinds":["logs","steam"],', '"kinds":["logs","sofa"],', '"kinds":["lookout","logs"],', '"kinds":["balcony","lookout"],', '"kinds":["logs",4],', '"kinds":"logs",']:
		check.yes(with.call(bad) == null, "a file with %s is refused" % bad)

## By engine, how far ahead of its middle and how high its smoke begins.
const SMOKE := {"steam": Vector2(0.23, 0.71), "diesel": Vector2(-0.03, 0.59), "tank_engine": Vector2(0.24, 0.72), "express": Vector2(0.27, 0.68), "western": Vector2(0.19, 0.7)}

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
		if Stock.NAMES[engine] in ["bullet", "electric"]:
			for i in 300:
				hands.trains.advance(1 / 60.0)
				hands.motion.advance(1 / 60.0)
			check.same([hands.motion.puffed, hands.motion.puffs.size(), train.gone > 1], [0, 0, true], "a %s drives without smoke" % Stock.NAMES[engine])
			continue
		var middle := []
		for i in 60:
			var before := hands.motion.puffed
			hands.trains.advance(1 / 60.0)
			hands.motion.advance(1 / 60.0)
			if hands.motion.puffed > before:
				var puff: Dictionary = hands.motion.puffs[-1]
				var from: Vector2 = hands.trains.cars(train)[0].affine_inverse() * Vector2(puff.at.x, puff.at.z)
				var top := Stock.mesh(engine, Color.RED).get_aabb().end.y
				middle = [from.is_equal_approx(Vector2(SMOKE[Stock.NAMES[engine]].x, 0)), is_equal_approx(puff.at.y, SMOKE[Stock.NAMES[engine]].y), absf(puff.at.y - top) < 0.05]
				sizes.append(puff.size)
				break
		check.same(middle, [true, true, true], "smoke comes out of the top of a %s" % Stock.NAMES[engine])
	check.same(sizes, [0.17, 0.08, 0.17, 0.17, 0.17], "and a diesel makes less of it")

func _sizes() -> void:
	var most := Stock.mesh(Stock.STEAM, Color.RED).get_aabb().merge(Stock.mesh(Stock.BOX, Color.RED).get_aabb()).grow(0.012)
	for kind in Stock.NAMES.size():
		var bounds := Stock.mesh(kind, Color.RED).get_aabb()
		check.yes(most.encloses(bounds) or kind < Stock.ENGINES and bounds.end.x <= 0.436 and bounds.position.x >= -0.45 and bounds.size.z <= 0.39 and bounds.end.y <= 0.73, "a %s is no larger than today's cars, found %s" % [Stock.NAMES[kind], bounds])

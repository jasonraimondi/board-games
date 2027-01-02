extends SceneTree

## Trains that crash: what makes them fall, where they land, and what is left after a change of the menu or a restart.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const Traffic := preload("res://tests/traffic.gd")
const STEP := 1 / 60.0
const FRAME := 16

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	Saved.path = "user://crashes-test.json"
	Sound.path = "user://crashes-test.cfg"
	seed(5)
	_head_on()
	_from_behind()
	_from_the_side()
	_three()
	_bridge()
	_loose_on_the_track()
	_little_room()
	_lift_a_shared_piece()
	_switch_off()
	_shared_switch_in_a_file()
	_random_tables()
	board.bound = true
	for test in [_menu, _in_the_hand, _hidden_floor, _restart]:
		_forget()
		_open()
		test.call()
		main.free()
	_forget()
	check.finish(self, "Crashes")

func _table(pieces: Array) -> Hands:
	var hands := Hands.new()
	hands.trains.let_crash(true)
	for piece in pieces:
		hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	return hands

func _row(y: int, from: int, to: int) -> Array:
	return range(from, to).map(func(x): return ["straight", x, y, 0])

func _column(x: int, from: int, to: int) -> Array:
	return range(from, to).map(func(y): return ["straight", x, y, 1])

func _place(hands: Hands, at: Vector2, goes := true, way := 1) -> Trains.Train:
	var before := hands.trains.all.size()
	hands.carry(9, at)
	hands.up(9, at)
	if hands.trains.all.size() == before:
		return null
	var train: Trains.Train = hands.trains.all.back()
	train.goes = goes
	train.way = way
	return train

## Returns whether a crash came in this time.
func _drive(hands: Hands, seconds: float) -> bool:
	var before := hands.trains.crashes_version
	for frame in roundi(seconds / STEP):
		hands.trains.advance(STEP)
		if hands.trains.crashes_version != before:
			return true
	return false

## What is wrong with the trains that lie on the floor.
func _wrongly_lying(hands: Hands) -> Array:
	var wrong := []
	for i in hands.trains.loose.size():
		var train := hands.trains.loose[i]
		for car in train.stands:
			var corners := Traffic._outline(car)
			for corner in corners:
				if not hands.layout.is_free(Vector2i(corner.floor())):
					wrong.append("%s lies on a piece" % car.origin)
		for other in hands.trains.all + hands.trains.loose.slice(i + 1):
			if Traffic._touch(train.stands, hands.trains.cars(other)):
				wrong.append("%s touches another train" % train.stands[1].origin)
	return wrong

func _all_loose(hands: Hands, count: int, what: String) -> void:
	check.same([hands.trains.all.size(), hands.trains.loose.size(), hands.layout.busy.size()], [0, count, 0], "%s throws %d trains off the track" % [what, count])
	check.same(_wrongly_lying(hands), [], "and they lie on free floor, apart from each other")
	for train in hands.trains.loose:
		check.yes(train.stands[1].origin.distance_to(train.fell_from[1].origin) < 3, "beside the place of the crash")

func _head_on() -> void:
	var hands := _table(_row(0, 0, 20))
	var left := _place(hands, Vector2(3, 0.5))
	var right := _place(hands, Vector2(17, 0.5), true, -1)
	check.yes(not _drive(hands, 2), "two trains drive toward each other")
	check.same([left.waits, right.waits, left.speed], [0.0, 0.0, Feel.CRUISE], "and do not wait")
	check.yes(_drive(hands, 3), "until they touch")
	var gap := right.fell_from[2].origin.x - left.fell_from[0].origin.x
	check.yes(gap > 0.7 and gap < 0.83, "nose to nose, found %.2f between the middles of the cars" % gap)
	_all_loose(hands, 2, "a head-on crash")
	check.same([left.goes, left.tumbles > 0], [false, true], "they tumble")
	_drive(hands, 1)
	check.same(left.tumbles, 0.0, "and then lie still")
	for train in [left, right]:
		var at: Vector2 = train.stands[2].origin
		hands.down(1, at)
		hands.move(1, at + Vector2(1, 1))
		hands.up(1, Vector2(4 if train == left else 14, 0.5))
	check.same([hands.trains.all.size(), hands.trains.loose.size()], [2, 0], "a finger puts each of them back")

func _from_behind() -> void:
	var hands := _table(_row(0, 0, 20))
	_place(hands, Vector2(3, 0.5))
	_place(hands, Vector2(12, 0.5), false)
	check.yes(_drive(hands, 6), "a train runs into one that stands")
	_all_loose(hands, 2, "a crash from behind")

func _from_the_side() -> void:
	var hands := _table(_row(5, 0, 11) + _column(5, 0, 5) + _column(5, 6, 11) + [["straight", 5, 5, 1]])
	_place(hands, Vector2(2, 5.5))
	_place(hands, Vector2(5.5, 2))
	check.yes(_drive(hands, 4), "two trains meet on a crossing")
	_all_loose(hands, 2, "that crash")
	hands = _table(_row(5, 0, 6) + [["switch_right", 7, 5, 2]] + _row(5, 8, 14) + _column(6, -3, 4))
	# The stem of the switch points to the right, and its branch up.
	_place(hands, Vector2(2, 5.5))
	_place(hands, Vector2(6.5, -0.4))
	check.same([hands.trains.all.size(), hands.layout.is_joined(7)], [2, true], "a train on each branch of a switch")
	check.yes(_drive(hands, 4), "that meet on it")
	_all_loose(hands, 2, "that crash")

func _three() -> void:
	var hands := _table(_row(5, 0, 20) + _column(9, 0, 5) + [["straight", 9, 5, 1]] + _column(9, 6, 11))
	for i in 3:
		_place(hands, [Vector2(4, 5.5), Vector2(15, 5.5), Vector2(9.5, 9.6)][i], i < 2, -1 if i == 1 else 1)
	var third := hands.trains.all[2]
	third.track.assign([Vector2i(hands.layout.across(10), 1)])
	third.at = 0.6
	hands.trains._extend_back(third)
	check.yes(_drive(hands, 5), "two trains reach one that stands on a crossing")
	_drive(hands, 2)
	_all_loose(hands, 3, "a crash of three")

func _bridge() -> void:
	var hands := _table(_row(5, 0, 4) + [["bridge", 4, 5, 0]] + _row(5, 9, 14) + _column(6, 0, 11))
	var above := _place(hands, Vector2(6.5, 5.5) - Layout.lean * Kinds.BRIDGE_HEIGHT, false)
	var below := _place(hands, Vector2(6.5, 2))
	var is_above := false
	var crash := false
	for i in 300:
		crash = crash or _drive(hands, STEP)
		is_above = is_above or hands.trains.cars(below)[1].origin.distance_to(hands.trains.cars(above)[1].origin) < 0.5
	check.same([is_equal_approx(hands.trains.heights(above)[1].x, Kinds.BRIDGE_HEIGHT), is_above, crash], [true, true, false], "a train passes below another one on a bridge")
	_place(hands, Vector2(1.5, 5.5))
	check.yes(_drive(hands, 5), "one that comes up the ramp runs into it")
	check.same([hands.trains.all, hands.trains.loose.size(), _wrongly_lying(hands)], [[below] as Array[Trains.Train], 2, []], "and both fall down, but not the one below")
	check.same(hands.trains.heights(above), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO] as Array[Vector2], "to the floor")

func _loose_on_the_track() -> void:
	var hands := _table(_row(0, 0, 20))
	_place(hands, Vector2(12, 0.5), false)
	hands.down(1, Vector2(11.05, 1.4))
	hands._touched[1] = 12
	hands.trains.free_piece(12)
	hands.cancel(1)
	check.same(hands.trains.loose.size(), 1, "a loose train stands on the track")
	_place(hands, Vector2(3, 0.5))
	check.yes(_drive(hands, 6), "another one runs into it")
	_all_loose(hands, 2, "that")

## Track everywhere for ten cells around, apart from a few single cells.
func _little_room() -> void:
	var hands := _table([])
	for x in range(-10, 30):
		for y in range(-10, 11):
			if (x + 3 * y) % 7 or y == 0:
				hands.layout.put("straight", Vector2i(x, y), 0)
	_place(hands, Vector2(3, 0.5))
	_place(hands, Vector2(15, 0.5), true, -1)
	check.yes(_drive(hands, 6), "two trains crash on a floor full of track")
	check.same([hands.trains.all.size(), hands.trains.loose.size(), _wrongly_lying(hands)], [0, 2, []], "and find room outside of it")

func _lift_a_shared_piece() -> void:
	for lifted in [0, 1]:
		var hands := _share_a_bridge()
		var trains := hands.trains.all.duplicate()
		var id: int = trains[0].track[0].x
		if lifted:
			hands.trains.remove(trains[0])
			check.yes(not hands.layout.take(id), "a piece stays in use when one of its two trains is taken")
		else:
			hands.trains.free_piece(id)
			hands.layout.release(hands.layout.lift(id), id)
			check.same([hands.trains.all.size(), hands.trains.loose, hands.trains.crashes_version], [0, trains, 1], "both trains on a bridge that is lifted become loose")
			check.yes(not Traffic._touch(trains[0].stands, trains[1].stands), "without lying on each other")
			check.yes(trains[0].cells.keys().all(func(cell): return not trains[1].cells.has(cell)), "or sharing a cell")
			hands.trains.advance(STEP)
			check.same(hands.trains.loose.size(), 2, "and stay so")

## Two trains on one bridge that do not touch.
func _share_a_bridge() -> Hands:
	var hands := _table(_row(5, 0, 4) + [["bridge", 4, 5, 0]] + _row(5, 9, 14))
	var first := _place(hands, Vector2(1.7, 5.5))
	var second := _place(hands, Vector2(11.3, 5.5), true, -1)
	while first.track[0].x != second.track.back().x:
		hands.trains.advance(STEP)
	check.same(hands.trains.crashes_version, 0, "two trains are on one bridge and do not touch yet")
	return hands

func _switch_off() -> void:
	var hands := _share_a_bridge()
	var first := hands.trains.all[0]
	hands.trains.let_crash(false)
	check.same([hands.trains.all, hands.trains.loose.size(), _wrongly_lying(hands)], [[first] as Array[Trains.Train], 1, []], "without crashes only one stays on it")
	check.yes(not _drive(hands, 30) and first.goes, "and drives on")
	hands = _table(_row(0, 0, 20))
	var left := _place(hands, Vector2(3, 0.5))
	_place(hands, Vector2(16, 0.5), true, -1)
	_drive(hands, 1)
	hands.trains.let_crash(false)
	check.same(hands.trains.all.size(), 2, "trains that share nothing stay on the track")
	check.yes(not _drive(hands, 20) and left.goes, "and wait for each other again")
	hands.trains.let_crash(true)
	check.yes(_drive(hands, 20), "until crashes are on again")

## One train leaves by the branch while the other comes out of the stem, so the switch can be set for one only.
func _shared_switch_in_a_file() -> void:
	var hands := _table(_row(5, 0, 4) + [["switch_right", 4, 5, 0]] + _row(5, 6, 14) + _column(5, 7, 14))
	var first := _place(hands, Vector2(1.7, 5.5), false)
	var second := _place(hands, Vector2(11, 5.5), false, -1)
	first.track.assign([Vector2i(16, 1), Vector2i(15, 1), Vector2i(14, 1), Vector2i(5, 2)])
	first.at = 0.2
	second.track.assign([Vector2i(4, -1), Vector2i(5, -1), Vector2i(6, -1)])
	second.at = 0.3
	hands.trains._claim_anew()
	check.yes(not _drive(hands, STEP), "two trains on one switch do not touch")
	var again := Saved.from_text(Saved.to_text(hands))
	check.yes(again != null, "a table with two trains on a switch can be read again")
	if again:
		check.same(again.trains.all.map(func(train): return train.track), hands.trains.all.map(func(train): return train.track), "with both where they were")
		again.trains.let_crash(false)
		check.same([again.trains.all.size(), again.trains.loose.size()], [1, 1], "and without crashes one of them makes room")

func _random_tables() -> void:
	var crashes := 0
	var wrong := []
	var lost := 0
	var moved := 0
	var uninvited := 0
	var unread := 0
	var changed := 0
	var shared := 0
	var slowest := 0
	for i in 30:
		var hands := Hands.new()
		hands.trains.let_crash(true)
		for stroke in randi_range(3, 6):
			var middle := Vector2(randf_range(4, 14), randf_range(3, 10))
			var half := Vector2(randf_range(1.8, 7), randf_range(1.8, 5))
			var points := range(61).map(func(step): return middle + half * Vector2.from_angle(step / 60.0 * TAU * 0.97))
			hands.down(1, points[0])
			for point in points:
				hands.move(1, point)
			hands.up(1, points.back())
		for frame in 60 * 60:
			if frame % 60 == 0 and hands.next_color() >= 0 and hands.layout.pieces:
				_place(hands, hands.layout.spot(hands.layout.pieces.keys().pick_random(), 0.5).origin, true, [1, -1].pick_random())
			var count := hands.trains.all.size() + hands.trains.loose.size()
			var before := hands.trains.crashes_version
			var lying := hands.trains.loose.map(func(train): return train.stands)
			if frame % 110 == 109 and hands.trains.all:
				hands.trains.reverse(hands.trains.all.pick_random())
			var began := Time.get_ticks_usec()
			hands.trains.advance(STEP)
			slowest = maxi(slowest, Time.get_ticks_usec() - began)
			lost += int(hands.trains.all.size() + hands.trains.loose.size() != count)
			if hands.trains.crashes_version != before:
				crashes += 1
				uninvited += int(not hands.trains.crashes)
				moved += int(hands.trains.loose.slice(0, lying.size()).map(func(train): return train.stands) != lying)
				wrong.append_array(_wrongly_lying(hands))
			if frame % 20 == 0:
				var text := Saved.to_text(hands)
				shared += int("shared" in text)
				var again := Saved.from_text(text)
				if again == null:
					unread += 1
				else:
					changed += int(again.trains.all.size() != hands.trains.all.size() or again.trains.loose.size() != hands.trains.loose.size())
			if hands.trains.loose.size() > 5:
				var back: Trains.Train = hands.trains.loose.pick_random()
				hands.trains.remove(back)
			if frame % 900 == 899:
				hands.trains.let_crash(not hands.trains.crashes)
				if not hands.trains.crashes:
					before = hands.trains.crashes_version
					hands.trains.let_crash(false)
					uninvited += int(hands.trains.crashes_version != before)
				wrong.append_array(_wrongly_lying(hands))
	print("%d crashes; %d of the saved tables had trains that share a piece; the slowest step took %d us" % [crashes, shared, slowest])
	check.yes(crashes > 100 and shared > 20, "random tables have many crashes")
	check.same(uninvited, 0, "none of them without crashes, also not when they are turned off twice")
	check.same([wrong, moved, lost, unread, changed], [[], 0, 0, 0, 0], "no train lands on another or on track, is hit again where it lies, or is lost, and every table can be read again with all its trains")

func _forget() -> void:
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

func _open() -> void:
	board.contexts.clear()
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_wait(100)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)

func _titles() -> Array:
	return board.contexts.back().customButtons.map(func(button): return button.title)

func _press(button: String) -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", button, [])
	_wait(400)

func _menu() -> void:
	check.same([main.hands.trains.crashes, _titles()], [false, ["Saved tables", "Clear the table", "Turn crashes on", "Turn sound off", "Toys: in scale", "Speed test"]], "at first trains wait, and Board's menu offers crashes")
	_press("crashes")
	_press("sound")
	check.same([main.hands.trains.crashes, _titles().slice(2, 4)], [true, ["Turn crashes off", "Turn sound on"]], "both can be changed")
	main.free()
	_open()
	check.same([main.hands.trains.crashes, _titles().slice(2, 4)], [true, ["Turn crashes off", "Turn sound on"]], "and stay so after a restart")
	main.hands.layout.put("straight", Vector2i(3, 3), 0)
	_press("clear")
	check.same([main.cleared != "", main.hands.trains.crashes], [true, true], "also after the table is cleared")
	main._press("take back")
	check.same([main.hands.layout.pieces.size(), main.hands.trains.crashes], [1, true], "and taken back")
	_press("crashes")
	check.same([main.hands.trains.crashes, _titles().slice(2, 4)], [false, ["Turn crashes on", "Turn sound on"]], "crashes can be turned off again, and the sound stays off")

## Two trains that crash after about two seconds.
func _two_trains() -> void:
	_press("crashes")
	for x in range(2, 14):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	_place(main.hands, Vector2(3.5, 5.5))
	_place(main.hands, Vector2(12.5, 5.5), true, -1)

func _touch(finger: int, phase: int, at: Vector2) -> void:
	board.report([[finger, phase, at.x, at.y]])
	_wait(FRAME)

func _in_the_hand() -> void:
	_two_trains()
	var camera: TableCamera = main.view.camera
	var tree: int = main.hands.layout.put("tree", Vector2i(8, 6), 0)
	_touch(50, 1, camera.ground_to_screen(Vector2(8.5, 6.5)))
	_wait(500)
	check.same(main.hands.held.keys(), [0], "a finger lifts a tree")
	var on_train := camera.ground_to_screen(main.hands.trains.cars(main.hands.trains.all[0])[1].origin, 0.33)
	_touch(51, 1, on_train)
	check.same(main.hands._taps.keys(), [1], "and another one is on a train")
	main._press_follow(1)
	var followed: RefCounted = main.follow.train
	while main.hands.trains.crashes_version == 0 and clock < 1000000:
		_wait(FRAME)
	var knocks := int(main.sound.players.knock.playing)
	check.same([followed != null, main.follow.train, knocks], [true, null, 1], "a train that is followed crashes with a knock, and is not followed any longer")
	check.same(main.follow.selected, null, "and its menu goes")
	var middle: Vector2 = camera.middle
	_wait(300)
	check.same([camera.middle, _wrongly_lying(main.hands)], [middle, []], "the floor stands still, and no train lies in the place of the tree")
	_touch(51, 3, on_train)
	_touch(50, 4, camera.ground_to_screen(Vector2(8.5, 6.5)))
	check.same([main.hands.held.size(), main.hands.layout.pieces.values().filter(func(piece): return piece.kind == "tree").map(func(piece): return piece.cell)], [0, [Vector2i(8, 6)]], "which goes back to it")
	check.same(main.hands.trains.all.size() + main.hands.trains.loose.size(), 2, "both trains are still there")

func _hidden_floor() -> void:
	_press("crashes")
	var camera: TableCamera = main.view.camera
	Fixture.slot(main.drawers, "tree", 1)
	Fixture.slot(main.drawers, "cow", 1)
	var covers: Array = Fixture.controls(main) + main.drawers.covers()
	check.same(covers.size(), 15, "with two open drawers")
	for corner in [Vector2(1780, 40), Vector2(1864, 56), Vector2(1700, 540), Vector2(60, 1020), Vector2(960, 1060), Vector2(960, 20), Vector2(960, 540)]:
		for cell in [TableCamera.CELL_FAR, TableCamera.CELL, TableCamera.CELL_NEAR]:
			main.hands.clear()
			camera.look_at_floor(TableCamera.START, cell)
			var at := Vector2i(camera.screen_to_ground(corner).floor())
			for x in range(-6, 7):
				main.hands.layout.put("straight", at + Vector2i(x, 0), 0)
			for side in [-4, 4]:
				var train: RefCounted = main.hands.trains.landing(Vector2(at) + Vector2(side + 0.5, 0.5))
				train.color = main.hands.next_color()
				train.goes = true
				train.way = -signi(side)
				main.hands.trains.add(train)
			var before: int = main.hands.trains.crashes_version
			while main.hands.trains.crashes_version == before:
				main.hands.trains.advance(STEP)
			var hidden := []
			for train in main.hands.trains.loose:
				for car in train.stands:
					for up in [0.0, 0.6]:
						for point in Traffic._outline(car):
							var seen := camera.ground_to_screen(point, up)
							if covers.any(func(cover): return cover.has_point(seen)) or not Rect2(0, 0, 1920, 1080).has_point(seen):
								hidden.append(seen)
			check.same([hidden, _wrongly_lying(main.hands)], [[], []], "after a crash at %s, %d pixels for a cell, both trains are seen beside the drawers and buttons" % [corner, cell])

func _restart() -> void:
	_two_trains()
	while main.hands.trains.crashes_version == 0:
		_wait(FRAME)
	main.notification(main.NOTIFICATION_APPLICATION_PAUSED)
	var places := func(): return main.hands.trains.loose.map(func(train): return [train.color, train.stands.map(func(car): return car.origin)])
	var before: Array = places.call()
	main.free()
	_open()
	check.same([main.hands.trains.all.size(), places.call()], [0, before], "after a restart in the middle of a crash both trains lie where they fell")
	main.view.camera.look_at_floor(Vector2(500, 500), 104)
	main.hands.layout.clear()
	main._press("show all")
	check.yes(main.view.camera.middle.distance_to(before[0][1][1]) < 8, "and the button that shows all finds them without any track")

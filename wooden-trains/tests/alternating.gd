extends SceneTree

## Switches that go to their next way after each train, and the buttons beside them, by the rules and with simulated contacts.

const Alternating := preload("res://alternating.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const STEP := 1 / 60.0
const SWITCH := 500
## By kind, how many ways it has.
const KINDS := {"switch_left": 2, "switch_right": 2, "switch_y": 2, "switch_three": 3}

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
	seed(3)
	_from_the_stem()
	_from_a_branch()
	_turns_back_on_it()
	_close_behind()
	_by_hand()
	_back_and_forth()
	_wagons_that_come_and_go()
	_keeps_it()
	_file()
	_places()
	_in_a_crowd()
	Saved.path = "user://alternating-test.json"
	for test in [_buttons, _tap_or_drag, _hides, _follows]:
		_open()
		test.call()
		main.free()
	_restart()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Alternating")

## A switch with a line at each of its ends.
func _star(kind: String, turn := 0, length := 24, is_on := true) -> Hands:
	var hands := Hands.new()
	hands.layout.put(kind, Vector2i.ZERO, turn, SWITCH)
	for end in hands.layout.ends(SWITCH):
		_line(hands, end, length)
	if is_on:
		hands.layout.let_alternate(SWITCH, true)
	return hands

func _line(hands: Hands, from: Vector3i, length: int) -> void:
	for i in length:
		hands.layout.put("straight", Kinds.cell_ahead(from) + Kinds.STEPS[from.z] * i, from.z % 2)

## A train on the line at this end of the switch, that drives toward it. Its nose is at least `away` cells from it.
func _send(hands: Hands, number: int, wagons: int, is_pushed := false, away := 1.0, step := 3) -> Trains.Train:
	var end := hands.layout.ends(SWITCH)[number]
	var out := Vector2(Kinds.STEPS[end.z])
	var like := Trains.Train.new()
	like.wagons = wagons
	like.pace = step
	var middle := Kinds.place_of(end) + out * (away + like.length() / 2)
	var train := hands.trains.landing(middle, like)
	train.color = hands.next_color()
	hands.trains.add(train)
	train.goes = true
	var is_engine_ahead := hands.trains.cars(train)[0].x.dot(out) < 0
	if wagons and is_pushed == is_engine_ahead or not wagons and not is_engine_ahead:
		train.way = -1
	return train

func _is_on(hands: Hands, train: Trains.Train) -> bool:
	return train.track.any(func(entry): return entry.x == SWITCH)

func _way(hands: Hands) -> int:
	return hands.layout.pieces[SWITCH].way

## The end of the switch beyond which the whole train is, or -1.
func _beyond(hands: Hands, train: Trains.Train) -> int:
	if _is_on(hands, train):
		return -1
	var ends := hands.layout.ends(SWITCH)
	var at := hands.trains.cars(train)[0].origin
	for i in ends.size():
		if (at - Kinds.place_of(ends[i])).dot(Vector2(Kinds.STEPS[ends[i].z])) > 0 and absf((at - Kinds.place_of(ends[i])).cross(Vector2(Kinds.STEPS[ends[i].z]))) < 0.1:
			return i
	return -1

## Drives until the whole train has gone over the switch. Returns the end where it is then, and counts the moves of the switch, and
## those while a train was on it.
func _pass(hands: Hands, train: Trains.Train, moves: Array) -> int:
	var was_on := false
	for i in 60 * 60:
		var before := _way(hands)
		var stood := hands.trains.all.any(func(other): return _is_on(hands, other))
		hands.trains.advance(STEP)
		var stands := hands.trains.all.any(func(other): return _is_on(hands, other))
		if _way(hands) != before:
			moves[0] += 1
			moves[1] += int(stood and stands)
		was_on = was_on or _is_on(hands, train)
		if was_on and not _is_on(hands, train):
			return _beyond(hands, train)
	return -1

func _from_the_stem() -> void:
	for kind in KINDS:
		for wagons in [0, 2, 5, 15]:
			for is_pushed in [false, true]:
				var hands := _star(kind, wagons % 4)
				var went := []
				var moves := [0, 0]
				for i in 7:
					var train := _send(hands, 0, wagons, is_pushed)
					went.append(_pass(hands, train, moves))
					hands.trains.remove(train)
				var wanted := range(7).map(func(i): return i % KINDS[kind] + 1)
				check.same([went, moves], [wanted, [7, 0]], "over a %s, trains with %d wagons, pushed %s, take one way after the other, and it moves once for each and under none" % [kind, wagons, is_pushed])
		var off := _star(kind, 0, 24, false)
		var ends := []
		var still := [0, 0]
		for i in 3:
			var train := _send(off, 0, 2)
			ends.append(_pass(off, train, still))
			off.trains.remove(train)
		check.same([ends, still], [[1, 1, 1], [0, 0]], "a %s that is off stays" % kind)

func _from_a_branch() -> void:
	for kind in KINDS:
		for branch in KINDS[kind]:
			for wagons in [2, 15]:
				var hands := _star(kind)
				var train := _send(hands, branch + 1, wagons)
				var set_to := -1
				while not _is_on(hands, train):
					hands.trains.advance(STEP)
					set_to = _way(hands)
				var end := _pass(hands, train, [0, 0])
				check.same([set_to, end, _way(hands)], [branch, 0, (branch + 1) % KINDS[kind]], "a train that comes out of way %d of a %s sets it, and it goes on from there once the train is gone" % [branch, kind])

func _turns_back_on_it() -> void:
	for wagons in [0, 2, 15]:
		for is_pushed in [false, true]:
			var hands := _star("switch_y")
			var train := _send(hands, 0, wagons, is_pushed)
			while not _is_on(hands, train):
				hands.trains.advance(STEP)
			for i in 20:
				hands.trains.advance(STEP)
			hands.trains.reverse(train)
			var moves := [0, 0]
			check.same([_pass(hands, train, moves), moves, _way(hands)], [0, [0, 0], 0], "a train with %d wagons that goes back before it is over it leaves it as it is" % wagons)
			hands.trains.reverse(train)
			check.same([_pass(hands, train, moves), moves, _way(hands)], [1, [1, 0], 1], "and then takes the same way, which counts once")

func _close_behind() -> void:
	for crashes in [false, true]:
		for wagons in [[2, 2, 2], [15, 0, 5]]:
			var hands := _star("switch_three", 0, 50)
			hands.trains.let_crash(crashes)
			var trains := []
			var away := 1.0
			for number in 3:
				trains.append(_send(hands, 0, wagons[number], false, away, 2))
				away += trains[-1].length() + 2.6
			var moved := [0, 0]
			var went := trains.map(func(train): return _pass(hands, train, moved))
			check.same([went, moved, hands.trains.crashes_version], [[1, 2, 3], [3, 0], 0], "crashes %s: trains with %s wagons, close behind each other, go three ways" % [crashes, wagons])
	for is_second_older in [false, true]:
		var hands := _star("switch_y", 0, 50)
		hands.trains.let_crash(true)
		var first := _send(hands, 0, 2, false, 1, 2)
		var second := _send(hands, 0, 2, false, 4.1, 2)
		if is_second_older:
			hands.trains.all.reverse()
		var moved := [0, 0]
		var went := [_pass(hands, first, moved)]
		check.same([_is_on(hands, second), moved], [true, [0, 0]], "with crashes on, the second can be on the switch before the first is off it, and then it does not move")
		went.append(_pass(hands, second, moved))
		check.same([went, moved, _way(hands)], [[1, 1], [1, 0], 1], "so both go the same way, and it moves after them")

func _by_hand() -> void:
	var hands := _star("switch_three")
	var went := []
	var moves := [0, 0]
	for taps in [0, 1, 2, 0]:
		for i in taps:
			hands._tap(SWITCH)
		var train := _send(hands, 0, 2)
		while not _is_on(hands, train):
			hands.trains.advance(STEP)
		hands._tap(SWITCH)
		went.append(_pass(hands, train, moves))
		hands.trains.remove(train)
	# 1, then 2 is next and a tap makes it 3, then 1 is next and two taps make it 3, then 1.
	check.same([went, moves, hands.layout.pieces[SWITCH].alternates], [[1, 3, 3, 1], [4, 0], true], "a tap on the switch sets it by hand, but not under a train, and it goes on from there")
	hands.layout.let_alternate(SWITCH, false)
	hands._tap(SWITCH)
	check.same(_way(hands), 2, "it can also be set while it is off")

## One train alone between the ends of the track.
func _back_and_forth() -> void:
	for kind in KINDS:
		var hands := _star(kind, 0, 6)
		var train := _send(hands, 0, 2)
		var visits := []
		for i in 60 * 120:
			hands.trains.advance(STEP)
			var end := _beyond(hands, train)
			if end > 0 and (visits.is_empty() or visits[-1] != end) and train.waits > 0:
				visits.append(end)
		var steps := range(1, visits.size()).map(func(i): return posmod(visits[i] - visits[i - 1], KINDS[kind]))
		# It moves after the way out and after the way back.
		check.same([visits.size() > 6, steps.all(func(step): return step == 1)], [true, true], "a train that goes back and forth over a %s comes to one branch after the other, found %s" % [kind, visits])

func _wagons_that_come_and_go() -> void:
	var hands := _star("switch_y")
	var train := _send(hands, 0, 2)
	_pass(hands, train, [0, 0])
	train.set_step(0)
	for i in 60:
		hands.trains.advance(STEP)
	while not _is_on(hands, train):
		hands.trains.add_wagon(train)
	check.same(_way(hands), 0, "a wagon that is hung on above the switch sets it back below itself")
	hands.trains.take_wagon(train)
	hands.trains.advance(STEP)
	check.same(_way(hands), 0, "and is no train that goes over it when it is taken off")
	var before := _way(hands)
	for at in range(-20, 20):
		hands.trains.landing(Vector2(at * 0.5, 0.5))
	check.same(_way(hands), before, "nor is one that a finger holds above the track")

func _keeps_it() -> void:
	var hands := _star("switch_left")
	hands.down(1, Vector2(0.5, 0.5), Vector2(-99, -99), false)
	hands.hold(1, Vector2(0.5, 0.5))
	check.same(hands.held.size(), 1, "the switch is in a hand")
	hands.up(1, Vector2(0.5, 0.5))
	check.same(hands.layout.pieces.values().filter(func(piece): return piece.get("alternates", false)).size(), 1, "and alternates when it is back")
	var id: int = hands.layout.pieces.keys().filter(func(id): return Kinds.is_switch(hands.layout.pieces[id].kind))[0]
	hands.erase(id)
	hands.take_back()
	check.same(hands.layout.pieces.values().filter(func(piece): return piece.get("alternates", false)).size(), 1, "also when it was erased and taken back")

func _file() -> void:
	var hands := _star("switch_three")
	hands.layout.put("switch_left", Vector2i(40, 40), 2, 900, 1)
	hands.layout.set_next_way(SWITCH)
	var text := Saved.to_text(hands)
	var again := Saved.from_text(text)
	check.same([again.layout.pieces[SWITCH].get("alternates"), again.layout.pieces[SWITCH].way, again.layout.pieces[900].get("alternates", false), text.count("alternates")], [true, 1, false, 1], "a file keeps which switches alternate, and where they are")
	check.same(Saved.to_text(again), text, "and is written again as it was")
	for bad in [['"alternates":true', '"alternates":1'], ['"alternates":true', '"alternates":"yes"'], ['"kind":"straight"', '"alternates":true,"kind":"straight"']]:
		check.same([text.contains(bad[0]), Saved.from_text(text.replace(bad[0], bad[1]))], [true, null], "%s is on no table" % bad[1])
	var switches := 0
	for name in DirAccess.get_files_at("res://tests"):
		if name.begins_with("table-") and name.ends_with(".json"):
			var older := Saved.from_text(FileAccess.get_file_as_string("res://tests/" + name))
			for piece in older.layout.pieces.values():
				switches += int(Kinds.is_switch(piece.kind))
				check.yes(not piece.get("alternates", false), "in %s nothing alternates" % name)
	check.yes(switches > 3, "and those old tables have switches")

## How near the button comes to the middle line of any track, seen from above and with the tilt of the screen.
func _nearest_track(layout: Layout, cell: Vector2i) -> float:
	var nearest := INF
	var middle := Vector2(cell) + Vector2(0.5, 0.5)
	for i in 48:
		var edge := middle + Vector2.from_angle(i / 48.0 * TAU) * Alternating.RADIUS * Vector2(1, 1 / cos(TableCamera.TILT))
		for id in layout.pieces:
			for path in Kinds.paths[layout.pieces[id].kind].size():
				for part in 21:
					nearest = minf(nearest, edge.distance_to(layout.spot(id, layout.length(id, path) * part / 20.0, path).origin))
	return nearest

func _places() -> void:
	for kind in KINDS:
		for turn in 4:
			var hands := _star(kind, turn, 4)
			var cell: Vector2i = Alternating.places(hands.layout)[SWITCH]
			var is_beside := hands.layout.cells_of(SWITCH).any(func(own): return (own - cell).length_squared() == 1)
			check.same([hands.layout.owners_of(cell), is_beside], [[], true], "the button of a %s, turn %d, lies on free floor right beside it" % [kind, turn])
			check.yes(_nearest_track(hands.layout, cell) > 0.2, "and leaves the track free, found %.2f" % _nearest_track(hands.layout, cell))
	var alone := Hands.new()
	alone.layout.put("switch_y", Vector2i.ZERO, 0, SWITCH)
	check.same(Alternating.places(alone.layout), {}, "a switch that is joined to nothing has no button")
	alone.layout.put("turntable", Vector2i(-3, 0), 0)
	alone.layout.put("cross", Vector2i(1, 2), 0)
	check.same(Alternating.places(alone.layout).keys(), [SWITCH], "and among other pieces only a switch has one")

func _in_a_crowd() -> void:
	# A ladder of switches, each at the end of the one before it.
	var hands := Hands.new()
	for i in 6:
		hands.layout.put(["switch_right", "switch_left"][i % 2], Vector2i(i * 2, 0), 0, 100 + i)
	var places := Alternating.places(hands.layout)
	var cells := {}
	for id in places:
		cells[places[id]] = true
		check.yes(hands.layout.owners_of(places[id]).is_empty(), "it covers no other switch")
	check.same([places.size(), cells.size()], [6, 6], "switches close together have a button each, on places of their own")
	hands = _star("switch_right", 0, 6)
	var usual: Vector2i = Alternating.places(hands.layout)[SWITCH]
	hands.layout.put("tree", usual, 0)
	var other: Vector2i = Alternating.places(hands.layout)[SWITCH]
	check.same([other != usual, hands.layout.owners_of(other)], [true, []], "beside a tree the button goes to another free place")
	var cow := hands.layout.put("cow", other, 0)
	var third: Vector2i = Alternating.places(hands.layout)[SWITCH]
	check.same([third not in [usual, other], hands.layout.owners_of(third)], [true, []], "and it goes away from the home of a cow")
	hands.layout.release(hands.layout.lift(cow), cow)
	for x in range(-4, 5):
		for y in range(-4, 5):
			hands.layout.put("bush" if (x + y) % 2 else "street", Vector2i(x, y), 0 if (x + y) % 2 else 2)
	var above: Vector2i = Alternating.places(hands.layout)[SWITCH]
	check.same([above, hands.layout.owners_of(above).size()], [usual, 1], "with toys and roads all around, it lies on one of them")
	hands = _star("switch_right", 0, 6)
	for x in range(-4, 5):
		for y in range(-4, 5):
			hands.layout.put("straight", Vector2i(x, y), 0)
	check.same(Alternating.places(hands.layout), {}, "but never on track")

func _open() -> void:
	DirAccess.remove_absolute(Saved.path)
	_start()
	for kind in [["switch_right", Vector2i(5, 4), 0, 501], ["switch_y", Vector2i(10, 4), 0, 502]]:
		main.hands.layout.put(kind[0], kind[1], kind[2], kind[3])
	for x in [2, 3, 4, 7, 8, 9]:
		main.hands.layout.put("straight", Vector2i(x, 4), 0)
	_wait(200)

func _start() -> void:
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

func _tap(at: Vector2, time := 100) -> void:
	var finger := _down(at)
	_wait(time)
	_up(finger, at + Vector2(3, 0))
	_wait(200)

func _on(id: int) -> bool:
	return main.hands.layout.pieces[id].get("alternates", false)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

func _buttons() -> void:
	var shown: Dictionary = main.alternating.shown
	check.same(shown.keys(), [501, 502], "both switches have a button")
	check.yes(Alternating.RADIUS * 2 * TableCamera.CELL >= 85, "it is 24 mm wide until someone zooms")
	for id in [501, 502]:
		var ways := [main.hands.layout.pieces[501].way, main.hands.layout.pieces[502].way]
		_tap(shown[id])
		check.same([_on(id), _on(1003 - id)], [true, false], "a tap turns this one on, and no other")
		_tap(shown[id])
		check.same(_on(id), false, "and the next one off")
		_tap(shown[id], 700)
		check.same([_on(id), main.hands.held], [true, {}], "a slow tap does the same")
		check.same([main.hands.layout.pieces[501].way, main.hands.layout.pieces[502].way], ways, "and none sets a switch")
		_tap(shown[id])
	for x in 20:
		var at := _seen(Vector2(5.05 + x * 0.1, 4.5))
		check.same(main.alternating.switch_at(at), 0, "the switch itself is not covered")
	_tap(_seen(Vector2(5.5, 4.5)))
	check.same([main.hands.layout.pieces[501].way, _on(501)], [1, false], "a tap on the switch sets it, and leaves the button")

func _tap_or_drag() -> void:
	var at: Vector2 = main.alternating.shown[501]
	var middle: Vector2 = main.view.camera.middle
	var finger := _down(at)
	_wait(200)
	for i in 30:
		_move(finger, at + Vector2(8 * i, 0))
	_up(finger, at + Vector2(240, 0))
	check.same([_on(501), main.view.camera.middle != middle], [false, true], "a finger that slides the floor from there turns nothing on")
	main.view.camera.look_at_floor(middle, TableCamera.CELL)
	_wait(100)
	main.drawers.picked = "track"
	var count: int = main.hands.layout.pieces.size()
	finger = _down(at)
	_wait(200)
	for i in 40:
		_move(finger, at + Vector2(0, 8 * i))
	_up(finger, at + Vector2(0, 320))
	check.same([_on(501), main.hands.layout.pieces.size() > count], [false, true], "and one that draws from there lays track")
	at = main.alternating.shown[501]
	finger = _down(at)
	_move(finger, at + Vector2(60, 0))
	_move(finger, at)
	_up(finger, at)
	check.same(_on(501), false, "one that comes back to it is no tap either")
	_up(_down(at), at + Vector2(80, 0))
	check.same(_on(501), false, "nor one that is far away when it lifts")
	at = main.alternating.shown[502]
	var hand := [_down(at), _down(at + Vector2(200, 0))]
	_wait(200)
	_frame([[hand[0], ENDED, at.x, at.y], [hand[1], ENDED, at.x + 200, at.y]])
	check.same(_on(502), false, "nor is one of two fingers that zoom")

func _hides() -> void:
	main.view.camera.look_at_floor(main.view.camera.middle + Vector2(5, 0), TableCamera.CELL)
	_frame()
	var covers: Array = main._covers()
	for step in 60:
		main.view.camera.look_at_floor(Vector2(step * 0.3, 4 + step % 7), TableCamera.CELL)
		_frame()
		for at in main.alternating.shown.values():
			var size := Vector2.ONE * Alternating.RADIUS * TableCamera.CELL
			check.yes(not covers.any(func(cover): return cover.intersects(Rect2(at - size, size * 2))), "none lies below a drawer, a button or Board's settings button")
	main.view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	var train: RefCounted = main.hands.trains.landing(Vector2(3.4, 4.5))
	main.hands.trains.add(train)
	_frame()
	_tap(Fixture.button(main, "follow %d" % train.color))
	_wait(1000)
	check.yes(main.alternating.shown.size() > 0, "it is there while the screen follows a train")
	var at: Vector2 = main.alternating.shown.values()[0]
	_tap(main.Follow.EYES[0].get_center())
	check.same([main.follow.hides, main.alternating.shown, main.alternating.switch_at(at)], [true, {}, 0], "the eye hides it")
	var id: int = 501
	_tap(at)
	check.same([_on(501), _on(502)], [false, false], "and then it takes no touch")
	_tap(main.Follow.EYES[0].get_center())
	check.yes(main.alternating.shown.size() > 0, "and brings it back")

## The floor moves below the finger.
func _follows() -> void:
	for x in range(-30, 2):
		main.hands.layout.put("straight", Vector2i(x, 4), 0)
	var like := Trains.Train.new()
	like.pace = 3
	var train: RefCounted = main.hands.trains.landing(Vector2(-3, 4.5), like)
	train.goes = true
	main.hands.trains.add(train)
	_frame()
	_tap(Fixture.button(main, "follow %d" % train.color))
	while not main.alternating.shown.has(501) or main.alternating.shown[501].x > 1300:
		_frame()
	var before: Vector2 = main.view.camera.middle
	_tap(main.alternating.shown[501], 200)
	check.same([_on(501), main.follow.train == train, main.view.camera.middle.distance_to(before) > 0.4], [true, true, true], "a tap also works while the floor moves, and does not end the following")

func _restart() -> void:
	_open()
	_tap(main.alternating.shown[502])
	_wait(1000)
	main.free()
	_start()
	_wait(100)
	check.same([_on(501), _on(502), main.alternating.shown.size()], [false, true, 2], "after a restart the same switch alternates")
	main.free()

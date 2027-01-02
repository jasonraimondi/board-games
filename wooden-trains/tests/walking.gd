extends SceneTree

## Animals and people that walk around: alone, among track and trains, below fingers, and in a file.

const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fences := preload("res://tests/fences.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Trains := preload("res://trains.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const STEP := 1 / 30.0
## How far the mesh of each reaches from its middle, at the nose or the tail.
const REACH := {"cow": 0.48, "horse": 0.48, "sheep": 0.393, "pig": 0.424, "dog": 0.39, "shepherd": 0.471, "duck": 0.321, "farmer": 0.193, "conductor": 0.176, "girl": 0.206, "boy": 0.186, "grandmother": 0.172, "grandfather": 0.17, "traveler": 0.246, "red_haired_girl": 0.188}
const KINDS := ["cow", "horse", "sheep", "pig", "dog", "duck", "farmer", "conductor", "girl", "shepherd", "boy", "grandmother", "grandfather", "traveler", "red_haired_girl"]
const PLACES := [Vector2(3.5, 8.5), Vector2(11, 8.5), Vector2(12, 0.5), Vector2(7.5, 5)]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(11)
	_reach()
	_alone()
	_calm()
	_long_time(false)
	_long_time(true)
	_pond()
	_crowd()
	_falling_train()
	_as_before()
	_fields()
	_open_gate()
	_gate_to_a_tree()
	_gate_shut_in_between()
	_fence_through_them()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://walking-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	main.drawers.picked = "track"
	for test in [_let_go, _grab, _beside, _two_fingers, _draw_through, _drop_onto, _erase, _seen_walking, _save, _old_table]:
		test.call()
		main._press("clear")
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Walking")

func _put(hands: Hands, kind: String, x: int, y: int, turn := 0) -> Layout.Walker:
	return hands.layout.walkers[hands.layout.put(kind, Vector2i(x, y), turn)]

func _reach() -> void:
	for kind in KINDS:
		var most := 0.0
		for place in Shapes.piece(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			most = maxf(most, Vector2(place.x, place.z).length())
		check.yes(most <= REACH[kind] and most > REACH[kind] - 0.002, "a %s reaches %.3f cells from its middle" % [kind, most])
		var layout := Layout.new()
		layout.put("straight", Vector2i(5, 5), 0)
		check.same([layout.is_open(kind, Vector2(5.5, 6 + REACH[kind] - 0.01)), layout.is_open(kind, Vector2(5.5, 6.5))], [false, true], "and has no room where that would lie over track, whichever way it is turned")

func _alone() -> void:
	for kind in KINDS:
		var hands := Hands.new()
		var it := _put(hands, kind, 5, 5)
		var version := hands.layout.version
		var furthest := 0.0
		var fastest := 0.0
		var walks := 0
		var walked := 0
		var last := it.at
		var was_walking := false
		for i in 30 * 600:
			hands.walkers.advance(STEP)
			furthest = maxf(furthest, it.at.distance_to(Vector2(5.5, 5.5)))
			fastest = maxf(fastest, it.at.distance_to(last) / STEP)
			var is_walking := it.at != last
			walked += int(is_walking)
			walks += int(is_walking and not was_walking)
			was_walking = is_walking
			last = it.at
		check.yes(walks >= 70 and furthest > 1 and furthest <= 1.801, "in ten minutes a %s goes for %d walks, at most %.2f cells from home" % [kind, walks, furthest])
		check.yes(fastest <= 0.801, "no faster than a child can catch, found %.3f cells in a second" % fastest)
		check.yes(walked > 4500 and walked < 11000, "and walks and rests by turns, found %d of 18000 frames" % walked)
		check.same(hands.layout.version, version, "a walk is no change of the table that anything else has to look at")

func _calm() -> void:
	var hands := Hands.new()
	for i in 20:
		_put(hands, KINDS[i % KINDS.size()], i % 5 * 3, i / 5 * 3)
	var most := 0
	var sum := 0
	for i in 30 * 600:
		hands.walkers.advance(STEP)
		var walking := hands.layout.walkers.values().filter(func(it): return it.at != it.goal).size()
		# At first all of them have just been put down.
		if i > 30 * 10:
			most = maxi(most, walking)
		sum += walking
	print("Of 20, %.1f walk at a time, and at most %d" % [sum / 18000.0, most])
	check.yes(sum / 18000.0 > 5 and sum / 18000.0 < 11 and most <= 11, "of 20 animals several walk at any time, and about half rest")

## Every cell with something on it, from the pieces alone.
func _taken(hands: Hands) -> Dictionary:
	var found := {}
	for piece in hands.layout.pieces.values():
		if piece.kind not in KINDS + Kinds.FENCES:
			for cell in Kinds.cells(piece.kind, piece.cell, piece.turn):
				found[cell] = piece.kind
	return found

## [over something, touching a car, touching another animal], in this moment.
func _faults(hands: Hands, taken: Dictionary) -> Array:
	var found := [0, 0, 0]
	var ids := hands.layout.walkers.keys()
	var cars := []
	for train in hands.trains.all + hands.trains.loose:
		for car in hands.trains.cars(train):
			cars.append([car.origin, car * PackedVector2Array([Vector2(-0.41, -0.17), Vector2(0.41, -0.17), Vector2(0.41, 0.17), Vector2(-0.41, 0.17)])])
	for i in ids.size():
		var kind: String = hands.layout.pieces[ids[i]].kind
		var at: Vector2 = hands.layout.walkers[ids[i]].at
		for x in range(-1, 2):
			for y in range(-1, 2):
				var cell := Vector2i(at.floor()) + Vector2i(x, y)
				if taken.has(cell) and not (kind == "duck" and taken[cell] == "pond") and at.distance_to(at.clamp(cell, cell + Vector2i.ONE)) < REACH[kind]:
					found[0] += 1
		found[0] += int(Fences.away(hands.layout, at) < REACH[kind])
		for car in cars:
			if at.distance_to(car[0]) < 1:
				var body := PackedVector2Array(range(16).map(func(corner): return at + Vector2.from_angle(corner * TAU / 16) * REACH[kind]))
				found[1] += int(not Geometry2D.intersect_polygons(car[1], body).is_empty())
		for j in i:
			if at.distance_to(hands.layout.walkers[ids[j]].at) < REACH[kind] + REACH[hands.layout.pieces[ids[j]].kind]:
				found[2] += 1
	return found

## A farm in a ring with a line below its bridge, four trains, and someone who changes the table all the time.
func _long_time(crashes: bool) -> void:
	var hands := Hands.new()
	var layout := hands.layout
	for piece in [["curve", 14, 0, 0], ["curve", 15, 7, 1], ["curve", 1, 8, 2], ["curve", 0, 1, 3], ["bridge", 5, 0, 0], ["pond", 3, 3, 0], ["barn", 11, 3, 0], ["tree", 2, 6, 0]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 14):
		layout.put("straight", Vector2i(x, 0), 0)
		layout.put("straight", Vector2i(x, 8), 2)
	for y in range(3, 7):
		layout.put("straight", Vector2i(0, y), 1)
	for y in range(2, 7):
		layout.put("straight", Vector2i(15, y), 1)
	layout.put("straight", Vector2i(0, 2), 1)
	for y in range(-2, 11):
		layout.put("straight", Vector2i(7, y), 1)
	check.same(layout.loose_ends().size(), 2, "a ring, and a line below its bridge")
	hands.trains.let_crash(crashes)
	for place in PLACES:
		var train := hands.trains.landing(place)
		train.color = hands.trains.all.size()
		train.goes = true
		train.way = 1 if train.color % 2 else -1
		hands.trains.add(train)
	for i in 400:
		if layout.walkers.size() < 24:
			layout.put(KINDS[layout.walkers.size() % KINDS.size()], Vector2i(randi_range(-2, 17), randi_range(-2, 10)), randi_range(0, 3))
	check.same(layout.walkers.size(), 24, "24 animals stand among them")
	var wrong := [0, 0, 0]
	var walked := 0.0
	var last := {}
	var added := []
	var jumps := 0
	for i in 30 * 60 * 15:
		hands.trains.advance(STEP)
		if i % 90 == 0:
			if added.size() > 6:
				layout.take(added.pop_front())
			var id := layout.put(["straight", "curve", "house", "fence", "switch_left"].pick_random(), Vector2i(randi_range(-2, 17), randi_range(-2, 10)), randi_range(0, 3))
			if id:
				added.append(id)
		if crashes and i % 600 == 0:
			for train in hands.trains.loose.duplicate():
				hands.trains.remove(train)
				var again: Trains.Train = hands.trains.landing(PLACES.pick_random())
				if again:
					again.color = train.color
					again.goes = true
					hands.trains.add(again)
		hands.walkers.advance(STEP)
		if i % 3 == 0:
			var found := _faults(hands, _taken(hands))
			for fault in 3:
				wrong[fault] += found[fault]
		for id in layout.walkers:
			var it: Layout.Walker = layout.walkers[id]
			if last.has(id) and it.at.distance_to(last[id]) > 0.1:
				jumps += 1
			else:
				walked += it.at.distance_to(last.get(id, it.at))
			last[id] = it.at
	print("In 15 minutes 24 animals went %d cells and jumped aside %d times, with %d crashes" % [walked, jumps, hands.trains.crashes_version])
	check.same([wrong, layout.walkers.size()], [[0, 0, 0], 24], "no nose or tail ever is over track or another piece, touches a train or another animal, and no animal gets lost")
	check.yes(walked > 500 and jumps > 20 and (hands.trains.crashes_version > 1) == crashes, "while they walk and trains %s" % ("crash" if crashes else "run"))

func _pond() -> void:
	var hands := Hands.new()
	hands.layout.put("pond", Vector2i(5, 5), 0)
	check.same([hands.layout.put("cow", Vector2i(5, 5), 0), hands.layout.put("duck", Vector2i(5, 5), 0) > 0], [0, true], "a duck can go onto a pond, and a cow cannot")
	var duck: Layout.Walker = hands.layout.walkers.values()[0]
	var wet := 0
	var dry := 0
	for i in 30 * 1200:
		hands.walkers.advance(STEP)
		if duck.at.x > 5 and duck.at.x < 7 and duck.at.y > 5 and duck.at.y < 6:
			wet += 1
		else:
			dry += 1
	check.yes(wet > 1000 and dry > 1000, "it swims and walks, found %d and %d" % [wet, dry])

func _crowd() -> void:
	var hands := Hands.new()
	for i in 3:
		hands.layout.lay({"kind": "cow", "cell": Vector2i(5, 5), "turn": 0})
	hands.walkers.advance(STEP)
	check.same([hands.layout.walkers.size(), _faults(hands, {})], [3, [0, 0, 0]], "three cows on one place make room for each other at once")

func _falling_train() -> void:
	var hands := Hands.new()
	for x in 12:
		hands.layout.put("straight", Vector2i(x, 5), 0)
	for x in 12:
		for y in [4, 6]:
			hands.layout.put("sheep", Vector2i(x, y), 0)
	var train := hands.trains.landing(Vector2(6, 5.5))
	hands.trains.add(train)
	hands.trains._throw_off([train] as Array[Trains.Train])
	check.same([hands.trains.loose.size(), _faults(hands, _taken(hands))], [1, [0, 0, 0]], "a train that falls off its track lies on no sheep")

## Six toys in a field from (2, 2) to (9, 8).
func _field(toys := ["cow", "sheep", "pig", "dog", "girl", "farmer"]) -> Hands:
	var hands := Hands.new()
	Fences.draw(hands, [Vector2(2.5, 2.5), Vector2(9.5, 2.5), Vector2(9.5, 8.5), Vector2(2.5, 8.5), Vector2(2.5, 3.5)])
	for i in toys.size():
		_put(hands, toys[i], 4 + i % 3 * 2, 4 + i / 3 * 2)
	return hands

static func _is_outside(at: Vector2, field := Rect2(2.5, 2.5, 7, 6)) -> bool:
	return not field.has_point(at)

## The places are those of a game in which nobody knew open gates.
func _as_before() -> void:
	seed(3)
	var hands := _field()
	hands.layout.put("tree", Vector2i(6, 5), 0)
	Fences.bring(hands, Vector2(5.5, 8.5))
	for i in 30 * 60:
		hands.walkers.advance(STEP)
	check.same(hands.layout.walkers.values().map(func(it): return Vector2i((it.at * 100).round())), [Vector2i(393, 408), Vector2i(665, 452), Vector2i(895, 480), Vector2i(489, 543), Vector2i(651, 737), Vector2i(828, 618)], "with a shut gate everybody walks as in a game without open ones")

func _fields() -> void:
	seed(20)
	var wrong := {"outside": 0, "too near": 0}
	var walked := 0.0
	for number in 20:
		var hands := Hands.new()
		var size := Vector2i(randi_range(6, 8), randi_range(5, 7))
		var field := Rect2(Vector2(2.5, 2.5), size)
		var side: String = ["fence", "house", "river"][number % 3]
		if side == "house":
			hands.layout.put("house", Vector2i(4, 2), 0)
		elif side == "river":
			for y in range(0, size.y + 6):
				hands.layout.put("water", Vector2i(2, y), 0)
		Fences.draw(hands, [Vector2(3.5, 2.5), Vector2(field.end.x, 2.5), field.end, Vector2(2.5, field.end.y), Vector2(2.5, 2.5), Vector2(4.5, 2.5)])
		if number % 2:
			Fences.bring(hands, Vector2(field.end.x, 4.5))
		for i in 6:
			hands.layout.put(["cow", "horse", "sheep", "pig", "girl", "farmer"][i], Vector2i(3 + i % 3 * 2, 4 + i / 3 * 2), 0)
		check.same(hands.layout.walkers.size(), 6, "six stand in the field with a %s" % side)
		var last := {}
		for i in 30 * 600:
			hands.walkers.advance(STEP)
			for id in hands.layout.walkers if i % 5 == 0 else []:
				var at: Vector2 = hands.layout.walkers[id].at
				wrong["outside"] += int(_is_outside(at, field))
				wrong["too near"] += int(Fences.away(hands.layout, at) < REACH[hands.layout.pieces[id].kind])
				walked += at.distance_to(last.get(id, at))
				last[id] = at
	check.same(wrong, {"outside": 0, "too near": 0}, "in ten minutes nobody leaves one of 20 closed fields or stands in a fence")
	check.yes(walked > 5000, "while they walk, found %d cells" % walked)

func _open_gate() -> void:
	seed(4)
	var hands := _field()
	Fences.bring(hands, Vector2(5.5, 8.5))
	Fences.tap(hands, Vector2(5.5, 8.5))
	var went := {}
	var back := {}
	var wrong := 0
	for i in 30 * 600:
		hands.walkers.advance(STEP)
		for id in hands.layout.walkers:
			var it: Layout.Walker = hands.layout.walkers[id]
			if _is_outside(it.at):
				went[id] = true
			elif went.has(id):
				back[id] = true
			wrong += int(Fences.away(hands.layout, it.at) < REACH[hands.layout.pieces[id].kind])
	check.yes(went.size() >= 2 and back.size() >= 1, "through an open gate %d of 6 go out, and %d come back in" % [went.size(), back.size()])
	check.same([wrong, hands.layout.walkers.size()], [0, 6], "and nobody touches the fence beside it or gets lost")

func _gate_to_a_tree() -> void:
	seed(4)
	var hands := _field()
	Fences.bring(hands, Vector2(5.5, 8.5))
	Fences.tap(hands, Vector2(5.5, 8.5))
	hands.layout.put("tree", Vector2i(5, 9), 0)
	var outside := 0
	for i in 30 * 300:
		hands.walkers.advance(STEP)
		outside += hands.layout.walkers.values().filter(func(it): return _is_outside(it.at)).size()
	check.same(outside, 0, "nobody walks through an open gate into a tree")

func _gate_shut_in_between() -> void:
	var stuck := []
	for number in 10:
		seed(number)
		var hands := _field(["cow"])
		Fences.bring(hands, Vector2(5.5, 8.5))
		Fences.tap(hands, Vector2(5.5, 8.5))
		var cow: int = hands.layout.walkers.keys()[0]
		for i in 30 * 1200:
			hands.walkers.advance(STEP)
			if hands.layout.pieces[cow].cell.y > 8 or _is_outside(hands.layout.walkers[cow].at):
				break
		Fences.tap(hands, Vector2(5.5, 8.5))
		hands.walkers.advance(STEP)
		var at: Vector2 = hands.layout.walkers[cow].at
		var walked := 0.0
		for i in 30 * 300:
			hands.walkers.advance(STEP)
			walked += hands.layout.walkers[cow].at.distance_to(at)
			at = hands.layout.walkers[cow].at
		if walked < 20 or Fences.away(hands.layout, at) < REACH.cow:
			stuck.append([number, walked])
	check.same(stuck, [], "a cow on its way through a gate that somebody shuts walks on at one of its sides")

## A fence along y 5.5 that is drawn while an animal stands near to it.
func _fence_through_them() -> void:
	seed(6)
	var crossed := 0
	for i in 200:
		var hands := Hands.new()
		var kind: String = KINDS[i % KINDS.size()]
		var at := Vector2(randf_range(4, 8), 5.5 + randf_range(0.05, 0.45) * (1 if i % 2 else -1))
		var it: Layout.Walker = hands.layout.walkers[hands.layout.arrive(kind, at, 0)]
		Fences.start(hands, [Vector2(0.5, 5.5)])
		for step in 55:
			var tip := Vector2(0.7 + step * 0.2, 5.5)
			hands.move(0, tip)
			hands.walkers.advance(0.0, [tip])
		crossed += int((it.at.y > 5.5) != (at.y > 5.5))
		if Fences.away(hands.layout, it.at) < REACH[kind]:
			crossed += 1000
	check.same(crossed, 0, "an animal where a fence is drawn jumps aside, and stays on its side")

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

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

## One that is on its way to the right, half a second after it began.
func _walking(kind := "cow", x := 7, y := 5) -> Layout.Walker:
	var it := _put(main.hands, kind, x, y)
	it.goal = it.at + Vector2(1.6, 0)
	it.rest = 0
	_wait(500)
	check.yes(it.at.x > x + 0.8 and it.at.x < x + 1.0, "a %s is on its way, found %s" % [kind, it.at])
	return it

func _let_go() -> void:
	var layout: Layout = main.hands.layout
	for i in 12:
		_put(main.hands, KINDS[i % 9], i % 6 * 2 + 2, 1 + i / 6 * 2)
	_wait(3000)
	for kind in KINDS:
		var finger := _down(Fixture.slot(main.drawers, kind))
		for way in [Vector2(8.5, 8), Vector2(8.5, 8.5)]:
			_touch(MOVED, finger, _seen(way))
		_touch(ENDED, finger, _seen(Vector2(8.5, 8.5)))
		var it: Layout.Walker = layout.walkers.values().back()
		var stood := [it.at, it.heading]
		_wait(1000)
		check.yes(it.heading != stood[1] or it.at != stood[0], "a %s from the box turns or sets off within a second, also while others walk" % kind)
		it.at = Vector2(8.5, 8.5)
		it.goal = it.at
		finger = _down(_seen(it.at, 0.2))
		_wait(Feel.HOLD_TIME + 2 * FRAME)
		check.same(main.hands.held.size(), 1, "one that is lifted again")
		_touch(MOVED, finger, _seen(Vector2(10.5, 8.5)))
		_touch(ENDED, finger, _seen(Vector2(10.5, 8.5)))
		it = layout.walkers.values().back()
		stood = [it.at, it.heading]
		_wait(1000)
		check.yes(it.heading != stood[1] or it.at != stood[0], "does so too")
		layout.take(layout.walkers.keys().back())
	for x in range(7, 10):
		for y in range(7, 10):
			if Vector2i(x, y) != Vector2i(8, 8):
				layout.put("tree", Vector2i(x, y), 0)
	var cow := _put(main.hands, "cow", 8, 8)
	_wait(1000)
	check.yes(cow.heading != 0 and cow.at.distance_to(Vector2(8.5, 8.5)) < 0.05, "a cow with no way to go turns")

func _grab() -> void:
	for kind in KINDS:
		var layout: Layout = main.hands.layout
		var it := _walking(kind)
		var head := _seen(it.at, Kinds.tall(kind).y * 0.8)
		var stood := it.at
		var finger := _down(head)
		_wait(100)
		_touch(ENDED, finger, head)
		check.same([it.at, snappedf(it.heading, 0.001), layout.pieces.values()[0].turn], [stood, 1.571, 1], "a tap on a walking %s stops it at once and turns it" % kind)
		_wait(1500)
		check.same(it.at, stood, "and it waits a moment")
		it.goal = it.at + Vector2(0, 1.2)
		it.rest = 0
		_wait(500)
		finger = _down(_seen(it.at, 0.2))
		stood = it.at
		_wait(Feel.HOLD_TIME + 2 * FRAME)
		check.same([main.hands.held.size(), layout.walkers.size()], [1, 0], "a finger that rests on it lifts it")
		_touch(MOVED, finger, _seen(Vector2(11.5, 8.5)))
		_touch(ENDED, finger, _seen(Vector2(11.5, 8.5)))
		check.same([layout.walkers.values()[0].at, layout.pieces.values()[0].cell], [Vector2(11.5, 8.5), Vector2i(11, 8)], "and sets it down elsewhere, where its home is now")
		main._press("clear")

func _beside() -> void:
	var it := _walking()
	var stood := it.at
	var aside := _seen(it.at + Vector2(1.1, 0))
	var finger := _down(aside)
	_wait(3000)
	check.same([it.at, main.hands.held.size()], [stood, 0], "a finger beside a cow stops it, and one that is a cell away does not take it")
	_touch(ENDED, finger, aside)
	aside = _seen(it.at + Vector2(-0.55, 0.1))
	finger = _down(aside)
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	check.same(main.hands.held.size(), 1, "one that just misses it does")
	_touch(ENDED, finger, aside)
	check.same(main.hands.layout.walkers.size(), 1, "and leaves it on the table")

func _two_fingers() -> void:
	var cow := _walking("cow", 4, 3)
	var pig := _walking("pig", 10, 7)
	var fingers := [next_id + 1, next_id + 2]
	next_id += 2
	var both := func(phase: int, places: Array) -> void:
		_frame(range(2).map(func(i): return [fingers[i], phase, places[i].x, places[i].y]))
	both.call(BEGAN, [_seen(cow.at, 0.3), _seen(pig.at, 0.3)])
	_wait(400)
	check.same(main.hands.held.size(), 2, "two people take two animals")
	var goals := [_seen(Vector2(5.5, 8.5)), _seen(Vector2(12.5, 2.5))]
	both.call(MOVED, goals)
	both.call(ENDED, goals)
	check.same(main.hands.layout.walkers.values().map(func(it): return it.at), [Vector2(5.5, 8.5), Vector2(12.5, 2.5)], "and put them down")
	var at := _seen(Vector2(5.5, 8.5), 0.3)
	var first := _down(at)
	_wait(500)
	var second := _down(at)
	_wait(500)
	_touch(ENDED, second, at)
	_touch(ENDED, first, at)
	check.same(main.hands.layout.walkers.size(), 2, "two fingers on one animal neither lose nor double it")

func _draw(from: Vector2, to: Vector2) -> void:
	main.drawers.picked = "track"
	var finger := _down(_seen(from))
	_wait(200)
	var faults := [0, 0, 0]
	for i in range(1, 41):
		_touch(MOVED, finger, _seen(from.lerp(to, i / 40.0)))
		var found := _faults(main.hands, _taken(main.hands))
		faults = range(3).map(func(fault): return faults[fault] + found[fault])
	_touch(ENDED, finger, _seen(to))
	check.same(faults, [0, 0, 0], "no animal is on the new track in any frame while it is drawn")

func _track() -> Array:
	var found: Array = main.hands.layout.pieces.values().filter(func(piece): return piece.kind not in KINDS).map(func(piece): return [piece.kind, piece.cell, piece.turn])
	found.sort()
	return found

func _draw_through() -> void:
	_draw(Vector2(3.5, 5.5), Vector2(12.5, 5.5))
	var alone := _track()
	check.yes(alone.size() >= 9, "a line of %d" % alone.size())
	main._press("clear")
	var resting := _put(main.hands, "horse", 6, 5)
	resting.rest = 100
	var walking := _walking("cow", 9, 5)
	_draw(Vector2(3.5, 5.5), Vector2(12.5, 5.5))
	check.same(_track(), alone, "goes down in the same way through a horse that rests and a cow that walks")
	for it in [resting, walking]:
		check.yes(absf(it.at.y - 5.5) >= 0.98 and absf(it.at.y - 5.5) < 2.1, "which step aside, found %s" % it.at)
	check.same(main.hands.layout.walkers.size(), 2, "and are still there")
	main._press("clear")
	for x in [3, 4, 5, 9, 10, 11]:
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	var pig := _put(main.hands, "pig", 7, 5)
	var finger := _down(_seen(Vector2(5.7, 5.5)))
	_wait(200)
	_touch(MOVED, finger, _seen(Vector2(6.6, 5.5)))
	_touch(ENDED, finger, _seen(Vector2(6.6, 5.5)))
	check.same([_track().size(), main.hands.layout.loose_ends().size()], [9, 2], "the game closes a gap in which a pig stands")
	check.yes(absf(pig.at.y - 5.5) >= 0.95, "and the pig leaves it")

func _drop_onto() -> void:
	var it := _walking()
	var stood := it.at
	var finger := _down(Fixture.slot(main.drawers, "house"))
	_touch(MOVED, finger, _seen(it.at))
	_touch(ENDED, finger, _seen(it.at))
	check.same(_track().map(func(piece): return piece[0]), ["house"], "a house can be dropped onto a cow")
	check.yes((Vector2(_track()[0][1]) + Vector2(1, 0.5)).distance_to(stood) < 0.8, "and lands where the cow was")
	check.same([_faults(main.hands, _taken(main.hands)), it.jumps > 0], [[0, 0, 0], true], "which jumps out from below it")
	for x in range(3, 13):
		main.hands.layout.put("straight", Vector2i(x, 9), 0)
	finger = _down(Fixture.slot(main.drawers, "sheep"))
	_touch(MOVED, finger, _seen(Vector2(8.5, 9.4)))
	_touch(ENDED, finger, _seen(Vector2(8.5, 9.4)))
	check.same([_track().size(), main.hands.layout.walkers.size(), _faults(main.hands, _taken(main.hands))], [11, 2, [0, 0, 0]], "a sheep that is dropped onto track lands beside it")

func _erase() -> void:
	var it := _walking()
	for is_blocked in [false, true]:
		var stood := it.at
		var tip := _seen(it.at, 0.3)
		var finger := _down(Eraser.PLACES[0].get_center())
		_touch(MOVED, finger, tip)
		_frame()
		check.same([main.hands.fading.size(), main.view._track.cow.multimesh.visible_instance_count, main.view._preview.cow.multimesh.visible_instance_count], [1, 0, 1], "a cow below an eraser is pale")
		check.same([main.view._shown[4][0][3].origin, it.at.distance_to(stood) < 0.02], [Vector3(it.at.x, 0, it.at.y), true], "where it stands")
		_wait(Feel.ERASE_TIME)
		check.same(main.hands.layout.pieces.size(), 0, "and goes")
		_touch(ENDED, finger, tip)
		if is_blocked:
			main.hands.layout.put("straight", Vector2i(stood.floor()), 0)
		check.same(main._button_at(Fixture.button(main, "take back")), "take back", "the arrow is there")
		_touch(ENDED, _down(Fixture.button(main, "take back")), Fixture.button(main, "take back"))
		check.same([main.hands.layout.walkers.size(), _faults(main.hands, _taken(main.hands))], [1, [0, 0, 0]], "and brings it back, also where track lies now")
		it = main.hands.layout.walkers.values()[0]
		check.yes(it.at.distance_to(stood) < (1.8 if is_blocked else 0.71), "near its place, found %s and %s" % [it.at, stood])

func _seen_walking() -> void:
	var it := _walking("farmer")
	var drawn: Transform3D = main.view._walkers_shown.farmer[0]
	check.yes(absf(drawn.origin.x - it.at.x) < 0.001 and drawn.origin.z == 5.5, "a farmer is drawn where he is")
	var tilts := []
	for i in 30:
		_frame()
		tilts.append(main.view._walkers_shown.farmer[0].basis.y.angle_to(Vector3.UP))
	check.yes(tilts.max() > 0.08 and tilts.min() < 0.03, "and waddles")
	# Not for a fixed time, because after a short rest he walks on.
	for i in 250:
		if it.at == it.goal:
			break
		_frame()
	_frame()
	drawn = main.view._walkers_shown.farmer[0]
	check.yes(it.at.distance_to(Vector2(9.1, 5.5)) < 0.001 and drawn.basis.y.angle_to(Vector3.UP) < 0.001 and absf(drawn.origin.y) < 0.001, "until he arrives and stands upright")

func _save() -> void:
	var it := _walking()
	it.heading = 0.7
	var other := _put(main.hands, "girl", 2, 2, 3)
	Saved.write(main.hands)
	var again := Saved.read()
	check.same(again.layout.pieces, main.hands.layout.pieces, "after a restart the same animals are there")
	var loaded: Array = again.layout.walkers.values()
	check.yes(loaded[0].at.distance_to(it.at) < 0.001 and absf(loaded[0].heading - 0.7) < 0.001, "each where it had walked to")
	check.same([loaded[1].at, loaded[1].goal], [other.at, other.at], "or where it stood")
	var text := '{"format": 1, "pieces": [{"id": 1, "kind": "cow", "cell": [1, 1], "turn": 0, "at": %s, "heading": 0}], "trains": []}'
	check.same(["[1.5, 1.5]", "[1.5]", '"here"', "[1e12, 0]"].map(func(place): return Saved.from_text(text % place) != null), [true, false, false, false], "a place that is none is refused")

## Written by the game of 4a7c467, in which they stood still: two rows of every kind, side by side between two lines of track.
func _old_table() -> void:
	var hands := Saved.from_text(FileAccess.get_file_as_string("res://tests/table-4a7c467.json"))
	check.yes(hands != null, "a table of the last game loads")
	if not hands:
		return
	check.same([hands.layout.pieces.size(), hands.layout.walkers.size(), hands.trains.all.size()], [49, 18, 1], "with everything on it")
	var ids := hands.layout.walkers.keys()
	hands.walkers.advance(STEP)
	for i in 9:
		for row in 2:
			var id: int = ids[i * 2 + row]
			var it: Layout.Walker = hands.layout.walkers[id]
			check.same([hands.layout.pieces[id].kind, it.at, roundi(rad_to_deg(it.heading))], [KINDS[i], Vector2(i + 0.5, 5.5 + row), (i + row) % 4 * 90], "a %s stands where it stood" % KINDS[i])
	var starts := ids.map(func(id): return hands.layout.walkers[id].at)
	for i in 30 * 300:
		hands.walkers.advance(STEP)
	check.yes(range(18).filter(func(i): return hands.layout.walkers[ids[i]].at != starts[i]).size() >= 3, "and then some of them begin to walk")
	check.same(_faults(hands, _taken(hands)), [0, 0, 0], "between the tracks")
	check.same(Saved.from_text(Saved.to_text(hands)).layout.pieces, hands.layout.pieces, "and the table is saved again")

extends SceneTree

## Where the parts of the game meet: following a train over a bridge and through a switch, the sounds of the new pieces, what the
## toy boxes hide, and trains of all kinds on water with boats.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Sound := preload("res://sound.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const Pictures := preload("res://tests/water_pictures.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const SHORT := ["click", "knock", "bump", "whistle"]
const RING := [["curve", 14, 0, 0], ["curve", 15, 3, 1], ["curve", 1, 4, 2], ["curve", 0, 1, 3], ["straight", 0, 2, 1], ["straight", 15, 2, 1],
	["bridge", 6, 0, 0], ["straight", 11, 0, 0], ["switch_left", 12, 0, 0]]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100
var heard := []

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://joined-test.json"
	Sound.path = "user://joined-test.cfg"
	for test in [_follow_around, _tap_while_following, _lift_the_bridge, _sounds, _show_all, _glide_beside_boxes, _arrows_and_buttons, _water_after_restart]:
		DirAccess.remove_absolute(Saved.path)
		main = load("res://main.tscn").instantiate()
		main.now = func(): return clock
		root.add_child(main)
		main.set_process(false)
		main.boxes.is_track_picked = true
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	_all_kinds_on_water()
	_tables_of_the_parts()
	_all_of_it_loads_again()
	check.finish(self, "Joined")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)
	for sound in SHORT:
		# A short sound can be over before a busy computer comes to ask its player.
		if main.sound._began.get(sound, -INF) == main.sound._clock:
			heard.append(sound)
			main.sound.players[sound].stop()

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _touch(phase: int, finger: int, at: Vector2) -> void:
	_frame([[finger, phase, at.x, at.y]])

func _down(at: Vector2) -> int:
	next_id += 1
	_touch(BEGAN, next_id, at)
	return next_id

func _tap(at: Vector2) -> void:
	var finger := _down(at)
	_wait(100)
	_touch(ENDED, finger, at)

func _drag(from: Vector2, to: Vector2) -> void:
	var finger := _down(from)
	_wait(200)
	for i in range(1, 21):
		_touch(MOVED, finger, from.lerp(to, i / 20.0))
	_touch(ENDED, finger, to)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

## The sounds that begin with this and shortly after.
func _hear(what: Callable) -> Array:
	_wait(1000)
	heard.clear()
	what.call()
	_wait(200)
	return heard.duplicate()

## A ring with a bridge and a switch, and a red train that goes toward them and is followed.
func _follow_on_ring() -> RefCounted:
	var layout: RefCounted = main.hands.layout
	for piece in RING:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 6):
		layout.put("straight", Vector2i(x, 0), 0)
	for x in range(2, 14):
		layout.put("straight", Vector2i(x, 4), 2)
	var train: RefCounted = main.hands.trains.landing(Vector2(4, 0.5))
	main.hands.trains.add(train)
	train.goes = true
	_tap(main.Follow.buttons(main.hands.trains)["follow 0"].get_center())
	_wait(1000)
	return train

func _id_of(kind: String) -> int:
	var layout: RefCounted = main.hands.layout
	return layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == kind)[0]

func _follow_around() -> void:
	var train := _follow_on_ring()
	var ids := {}
	var highest := 0.0
	var furthest := 0.0
	for i in 1200:
		_frame()
		for entry in train.track:
			ids[entry.x] = true
		var up: Vector2 = main.hands.trains.heights(train)[1]
		highest = maxf(highest, up.x)
		var middle: Vector2 = main.hands.trains.cars(train)[0].origin
		furthest = maxf(furthest, main.view.camera.unproject_position(Vector3(middle.x, up.x, middle.y)).distance_to(Vector2(960, 540)))
	check.same(ids.size(), main.hands.layout.pieces.size(), "a followed train goes around, over the bridge and through the switch")
	check.same([is_equal_approx(highest, Kinds.BRIDGE_HEIGHT), main.follow.train], [true, train], "up to the deck, and is still followed")
	check.yes(furthest < 80, "it stays in the middle of the screen, also on the deck, found %.1f pixels" % furthest)

func _tap_while_following() -> void:
	var train := _follow_on_ring()
	var layout: RefCounted = main.hands.layout
	var id := _id_of("switch_left")
	while train.track[0].x != _id_of("bridge"):
		_frame()
	var sounds := _hear(func():
		# The floor moves on below a finger that stays where it is.
		_tap(_seen(Vector2(12.9, 0.5))))
	check.same([layout.pieces[id].way, main.follow.train, sounds], [1, train, ["click"]], "a tap on a switch sets it with a click, and the train is still followed")
	_wait(4000)
	check.yes(Vector2i(main.hands.trains.cars(train)[0].origin.floor()) in layout.cells_of(id) and main.follow.train == train, "the train takes the branch")
	check.same(layout.pieces[id].way, 1, "that was set")

func _lift_the_bridge() -> void:
	var train := _follow_on_ring()
	var id := _id_of("bridge")
	while train.track[0].x != id or train.at < 4.2:
		_frame()
	var finger := _down(_seen(Vector2(7.0, 0.5)))
	_wait(Feel.HOLD_TIME + 50)
	check.same([main.hands.held.size(), main.hands.trains.loose], [1, [train]], "a finger lifts the bridge from under a followed train")
	check.same(main.follow.train, null, "which is not followed any longer")
	var middle: Vector2 = main.view.camera.middle
	_wait(500)
	check.same(main.view.camera.middle, middle, "and the floor stands still")
	_touch(ENDED, finger, _seen(Vector2(7.0, 0.5)))

func _slot(kind: String) -> Vector2:
	return Fixture.slot(main.boxes, kind)

func _sounds() -> void:
	var layout: RefCounted = main.hands.layout
	var x := 500
	for kind in ["switch_left", "bridge", "station", "tree", "house"]:
		x += 200
		check.same(_hear(_drag.bind(_slot(kind), Vector2(x, 300))), ["click", "knock"], "a %s from the box sounds like other pieces" % kind)
	check.same(layout.pieces.size(), 5, "and lies on the table")
	check.same(_hear(_drag.bind(_slot("house"), main.BOXES[0].get_center())), ["knock"], "one that is put back knocks")
	main.hands.clear()
	var id: int = layout.put("switch_right", Vector2i(6, 5), 0)
	check.same([_hear(func(): _tap(_seen(Vector2(6.5, 5.5)))), layout.pieces[id].turn], [["click"], 1], "a tap that turns a switch clicks")
	main.hands.clear()
	layout.put("switch_right", Vector2i(6, 5), 0)
	for y in range(7, 12):
		layout.put("straight", Vector2i(7, y), 1)
	var train: RefCounted = main.hands.trains.landing(Vector2(7.5, 9.5))
	main.hands.trains.add(train)
	_wait(1000)
	check.same(_hear(func():
		train.way = -1
		train.goes = true
		_wait(1500)), ["whistle"], "a train that sets a switch does not click")
	check.same(layout.pieces.values()[0].way, 1, "although it has set it")

func _show_all() -> void:
	var boxes: Array = main.BOXES + main.TOY_BOXES
	for width in [4, 14, 20, 35]:
		main.hands.clear()
		for x in width:
			for y in [0, 6]:
				main.hands.layout.put("straight", Vector2i(x, y), 0)
		main._press("show all")
		var hidden: Array = main.hands.layout.cells().filter(func(cell):
			var place := Rect2(_seen(cell), Vector2.ZERO).expand(_seen(cell + Vector2i.ONE))
			return not Rect2(0, 0, 1920, 1080).encloses(place) or boxes.any(func(box): return box.intersects(place)))
		check.same(hidden, [], "all of a table %d cells wide is seen beside the boxes" % width)

## A finger that draws must not have to go under a box to move the floor.
func _glide_beside_boxes() -> void:
	for side in [[1650.0, 1500.0, 1], [270.0, 420.0, -1]]:
		main.hands.clear()
		main.view.camera.show_all([])
		var from := Vector2(960, 540)
		var finger := _down(from)
		_wait(200)
		for goal in [[side[1], 0], [side[0], side[2]]]:
			for i in range(1, 41):
				_touch(MOVED, finger, from.lerp(Vector2(goal[0], 540), i / 40.0))
			from.x = goal[0]
			var before: float = main.view.camera.middle.x
			_wait(1000)
			check.same(signi(roundi((main.view.camera.middle.x - before) * 10)), goal[1], "a line at x %d moves the floor by %d" % [goal[0], goal[1]])
		_touch(ENDED, finger, Vector2(side[0], 540))

## A finger that misses the arrow in a box of trains by 12 mm must not follow a train.
func _arrows_and_buttons() -> void:
	for y in 4:
		for x in range(2, 15):
			main.hands.layout.put("straight", Vector2i(x, y * 2 + 1), 0)
	for i in 7:
		var train: Trains.Train = main.hands.trains.landing(Vector2([5, 11][i % 2], i / 2 * 2 + 1.5))
		train.color = [0, 1, 2, 3, 4, 6, 7][i]
		main.hands.trains.add(train)
	var view := [main.view.camera.middle, main.view.camera.cell]
	var arrows: Array = main.BOXES.map(func(box): return Vector2(box.get_center().x, box.end.y - 24))
	var wrong := []
	for away in [0, 20, 44]:
		for eighth in 8:
			var ats := arrows.map(func(arrow): return arrow + Vector2.from_angle(eighth * PI / 4) * away)
			var before: Array = main.hands.offered.duplicate()
			next_id += 2
			_frame(range(2).map(func(i): return [next_id + i, BEGAN, ats[i].x, ats[i].y]))
			_wait(100)
			_frame(range(2).map(func(i): return [next_id + i, ENDED, ats[i].x, ats[i].y]))
			next_id += 1
			_wait(300)
			var offers: Array = before if ats[0].y >= main.BOXES[0].end.y else before.map(func(engine): return (engine + 1) % Stock.ENGINES)
			if main.follow.selected or main.hands.offered != offers or main.hands.trains.all.size() != 7 or [main.view.camera.middle, main.view.camera.cell] != view:
				wrong.append([away, eighth])
				main._deselect()
	check.same(wrong, [], "two people tap on the arrows at once, or beside them, and at most the boxes change")
	for color in [2, 6]:
		_tap(main.Follow.buttons(main.hands.trains)["follow %d" % color].get_center())
		check.same([main.follow.selected.color, main.hands.offered], [color, main.hands.offered], "the button below the box selects train %d" % color)

## A ring with low track, a drawbridge and a high bridge over water, each on a river of its own that ends in a lake.
func _water_ring(hands: RefCounted) -> void:
	var layout: RefCounted = hands.layout
	for piece in [["curve", 16, 0, 0], ["curve", 17, 10, 1], ["curve", 1, 11, 2], ["curve", 0, 1, 3], ["drawbridge", 10, 0, 0], ["bridge", 6, 11, 0]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 16):
		for y in [0, 11]:
			layout.put("straight", Vector2i(x, y), 0)
	for y in range(2, 10):
		for x in [0, 17]:
			layout.put("straight", Vector2i(x, y), 1)
	for y in range(3, 8):
		Pictures.flood(hands, [Vector2i(3, y), Vector2i(14, y)])
	var bridge := _find(layout, "bridge")
	var below: Vector2i = layout.cells_of(bridge)[layout.cells_of(bridge).size() / 2]
	for line in [[Vector2i(5, 3), Vector2i(5, -4)], [Vector2i(11, 3), Vector2i(11, -4)], [Vector2i(below.x, 7), Vector2i(below.x, 15)], [Vector2i(14, 5), Vector2i(21, 5)]]:
		Pictures.flood(hands, line)

static func _find(layout: RefCounted, kind: String) -> int:
	return layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == kind)[0]

func _mixed(hands: RefCounted, at: Vector2, engine: int, wagons: int, color: int) -> Trains.Train:
	var like := Trains.Train.new()
	like.engine = engine
	like.wagons = wagons
	like.pace = 3
	like.kinds.assign(range(wagons).map(func(i): return Stock.ENGINES + (i + engine) % (Stock.NAMES.size() - Stock.ENGINES)))
	var train: Trains.Train = hands.trains.landing(at, like)
	train.color = color
	hands.trains.add(train)
	train.goes = true
	return train

func _advance(hands: RefCounted, delta: float) -> void:
	hands.trains.advance(delta)
	hands.boats.advance(delta, hands.waiting())

## With the outline of every engine and wagon as it is drawn, since the bridges only know the track that a train has.
func _all_kinds_on_water() -> void:
	seed(7)
	var outlines := range(Stock.NAMES.size()).map(func(kind):
		var box := Stock.mesh(kind, Color.RED).get_aabb()
		return PackedVector2Array([Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z), Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)]))
	for engine in Stock.ENGINES:
		var hands: RefCounted = _new_hands()
		_water_ring(hands)
		var layout: RefCounted = hands.layout
		for cell in [Vector2i(5, -3), Vector2i(11, -3), Vector2i(8, 14), Vector2i(20, 5), Vector2i(6, 5)]:
			layout.put("boat", cell, 0)
		var train := _mixed(hands, Vector2(17.5, 6), engine, 15, 0)
		var drawbridge := _find(layout, "drawbridge")
		var is_up := {}
		var hit := []
		var ridden := {}
		var opened := {}
		for frame in 12 * 1800:
			if frame % 600 == 0:
				layout.wishes[drawbridge] = true
			_advance(hands, 1 / 30.0)
			is_up.clear()
			for cell in layout.lifts:
				if layout.lifts[cell] > 0.2:
					is_up[cell] = true
			if layout.pieces[drawbridge].way == 1 or layout.moves.has(drawbridge):
				is_up[Vector2i(11, 0)] = true
			opened.merge(is_up)
			for entry in train.track:
				ridden[entry.x] = true
			var cars: Array = hands.trains.cars(train)
			for cell in is_up:
				var place := Rect2(cell, Vector2.ONE).grow(-0.01)
				var corners := PackedVector2Array([place.position, Vector2(place.end.x, place.position.y), place.end, Vector2(place.position.x, place.end.y)])
				for i in cars.size():
					if Geometry2D.intersect_polygons(cars[i] * outlines[train.kind(i)], corners):
						hit.append([frame, cell, Stock.NAMES[train.kind(i)]])
		var what := "a %s with 15 wagons of all kinds" % Stock.NAMES[engine]
		check.same(hit.slice(0, 3), [], "%s: no car is on or over the edge of a bridge that is up" % what)
		check.same([Vector2i(5, 0), Vector2i(17, 5), Vector2i(11, 0)].filter(func(cell): return not opened.has(cell)), [], "%s: each bridge opens when it is away" % what)
		check.same([hands.trains.all, layout.boats.size(), train.wagons], [[train] as Array[Trains.Train], 5, 15], "%s: it stays on its track, and the boats on the water" % what)
		check.same(layout.pieces.keys().filter(func(id): return Kinds.paths[layout.pieces[id].kind] and layout.pieces[id].kind != "crossing" and not ridden.has(id)), [], "%s: it goes over all of them" % what)

static func _new_hands() -> RefCounted:
	return load("res://hands.gd").new()

## Boats that sail, trains of all kinds that drive, and one that lies beside its track.
func _water_after_restart() -> void:
	seed(3)
	var hands: RefCounted = main.hands
	_water_ring(hands)
	for cell in [Vector2i(5, -3), Vector2i(11, -3), Vector2i(8, 14), Vector2i(20, 5), Vector2i(6, 5)]:
		hands.layout.put("boat", cell, 0)
	_mixed(hands, Vector2(17.5, 7), Stock.EXPRESS, 9, 0)
	_mixed(hands, Vector2(0.5, 5), Stock.TANK_ENGINE, 6, 5)
	for x in range(3, 9):
		hands.layout.put("straight", Vector2i(x, 17), 0)
	var loose := _mixed(hands, Vector2(7, 17.5), Stock.DIESEL, 3, 2)
	hands.trains._throw_off([loose] as Array[Trains.Train])
	for i in 2000:
		_frame()
	while hands.layout.lifts.is_empty() or hands.layout.boats.values().all(func(boat): return boat.speed == 0):
		_frame()
	var boats: Dictionary = hands.layout.boats
	var before := _describe(hands)
	var places := {}
	for id in boats:
		if hands.layout.is_sea(Vector2i(boats[id].at.floor())):
			places[id] = [boats[id].at, boats[id].heading]
	check.yes(places.size() >= 3, "boats are on open water")
	main._save()
	main.free()
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	hands = main.hands
	check.same(_describe(hands), before, "after a restart in the middle of play, all trains have their kinds, wagons and places")
	check.same([hands.layout.boats.size(), hands.layout.lifts], [5, {}], "with all boats, and shut bridges")
	check.same(places.keys().filter(func(id): return hands.layout.boats[id].at.distance_to(places[id][0]) > 0.001 or absf(angle_difference(hands.layout.boats[id].heading, places[id][1])) > 0.001), [], "which are where they were")
	for train in hands.trains.all:
		train.goes = true
	var from: Array = hands.layout.boats.values().map(func(boat): return boat.at)
	for i in 1500:
		_frame()
	check.yes(hands.trains.all.all(func(train): return absf(train.gone) > 5), "the trains drive on")
	check.yes(hands.layout.boats.values().any(func(boat): return boat.at.distance_to(from[hands.layout.boats.values().find(boat)]) > 1), "and boats sail on")

static func _describe(hands: RefCounted) -> Array:
	return (hands.trains.all + hands.trains.loose).map(func(train): return [train.color, train.engine, train.pace, range(train.wagons + 1).map(train.kind), hands.trains.cars(train).map(func(car): return car.origin.snappedf(0.001))])

## Written by the games before the join: one with engines and wagons, the other with water and boats.
func _tables_of_the_parts() -> void:
	for wanted in [["engines-a7e4d87", [[3, 2, 1, 0, 3], [15, 6, 3, 2, 0], 1, 0, 0]], ["water-48e76e8", [[0, 0], [3, 2], 0, 5, 64]],
			["everything-a7e4d87", [[1, 2, 3], [3, 2, 5], 1, 0, 0]]]:
		var text := FileAccess.get_file_as_string("res://tests/%s.json" % wanted[0])
		var hands: RefCounted = Saved.from_text(text)
		check.yes(hands != null, "%s loads" % wanted[0])
		if not hands:
			continue
		var layout: RefCounted = hands.layout
		check.same([hands.trains.all.map(func(train): return train.engine), hands.trains.all.map(func(train): return train.wagons), hands.trains.loose.size(), layout.boats.size(), layout.pieces.values().filter(func(piece): return piece.kind == "water").size()], wanted[1], "%s has its trains, boats and water" % wanted[0])
		check.same(_rounded(Saved.to_text(hands)), _rounded(text), "%s is written back as it was" % wanted[0])

## A table that the game before the join wrote, with switches that alternate beside a turntable and drawbridges, a shepherd, people and
## cars, and then with water and boats on it, at many moments of play.
func _all_of_it_loads_again() -> void:
	seed(9)
	var hands: RefCounted = Saved.from_text(FileAccess.get_file_as_string("res://tests/everything-a7e4d87.json"))
	var layout: RefCounted = hands.layout
	check.same(layout.pieces.values().filter(func(piece): return piece.get("alternates", false)).map(func(piece): return piece.kind), ["switch_right", "switch_left"], "both switches still alternate")
	for y in range(-7, -2):
		Pictures.flood(hands, [Vector2i(22, y), Vector2i(28, y)])
	Pictures.flood(hands, [Vector2i(9, -2), Vector2i(9, 1), Vector2i(10, 1), Vector2i(10, 7)])
	Pictures.flood(hands, [Vector2i(16, -2), Vector2i(16, 7)])
	for place in [Vector2i(23, -6), Vector2i(27, -4), Vector2i(9, -2), Vector2i(16, -2)]:
		check.yes(layout.put("boat", place, 0) > 0, "a boat lies on the water at %s" % place)
	for train in hands.trains.all:
		train.goes = true
	var gates: Array = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind in Kinds.MOVING)
	var bad := []
	var last: RefCounted = null
	for moment in 60:
		if moment % 3 == 0:
			layout.wishes[gates.pick_random()] = true
		for i in 170:
			_play(hands)
		last = Saved.from_text(Saved.to_text(hands))
		if last == null or _summary(last) != _summary(hands):
			bad.append([moment, last != null])
	check.same(bad, [], "the table with all of it loads again at any moment as it was")
	if not last:
		return
	for train in last.trains.all:
		train.goes = true
	var from: Array = last.trains.all.map(func(train): return train.gone)
	for i in 3600:
		_play(last)
	check.same([range(from.size()).filter(func(i): return last.trains.all[i].gone == from[i]), last.layout.boats.size(), last.visits.heart < INF], [[], 4, true], "and play goes on: every train drives, the boats sail, and the shepherd visits someone")
	for table in [hands, last]:
		table.trains.clear()

func _play(hands: RefCounted) -> void:
	hands.trains.advance(1 / 60.0)
	hands.walkers.advance(1 / 60.0)
	hands.visits.advance(1 / 60.0)
	hands.cars.advance(1 / 60.0, [])
	hands.boats.advance(1 / 60.0, [])
	hands.woofs.advance(1 / 60.0)

## Everything on the table but the places of boats, since one below a bridge comes back beside it.
static func _summary(hands: RefCounted) -> Array:
	var pieces: Array = hands.layout.pieces.keys().map(func(id):
		var piece: Dictionary = hands.layout.pieces[id]
		var place: Variant = hands.layout.walkers[id].at.snappedf(0.001) if hands.layout.walkers.has(id) else piece.cell
		return [id, piece.kind, place if piece.kind not in ["boat", "car"] else 0, piece.get("way"), piece.get("alternates", false)])
	pieces.sort()
	return [pieces, hands.layout.boats.size(), hands.layout.cars.size(), _describe(hands)]

## Turning degrees into an angle and back changes the last digits. Boats and cars come after what they are on.
static func _rounded(text: String) -> Dictionary:
	var table: Dictionary = JSON.parse_string(text)
	table.pieces.sort_custom(func(one, other): return one.id < other.id)
	for piece in table.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	return table

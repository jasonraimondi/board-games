extends SceneTree

## Trains that meet at switches that alternate, with crashes off. All is judged by where the cars are and how they move.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Pictures := preload("res://tests/water_pictures.gd")
const Roads := preload("res://tests/roads.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const EAST := Vector2.RIGHT
const WEST := Vector2.LEFT
## A passing loop has its switches here: the first one, and the second one at the other end.
const FIRST := 900001
const SECOND := 900002
## A bridge that is up less than this looks closed.
const SHUT := 0.2

var check := preload("res://tests/check.gd").new()
var next_id := 10
## Trains that wait for each other keep each other in memory until their table is cleared.
var tables: Array[Hands] = []

## What an eye would see while trains run.
class Watch:
	var hands: Hands
	var turns := {}
	var gone := {}
	var still := {}
	var longest_still := 0.0
	var overlaps := 0
	var moved_below := 0
	## Frames with a train on a bridge that is up or a turntable that lies across, and with a train and a car in one place.
	var on_open := 0
	var hits := 0
	## How often a boat or a car got to the other side of the upper track.
	var crossed := 0
	var _sides := {}
	var _signs := {}

	func _init(on: Hands) -> void:
		hands = on
		for train in on.trains.all:
			turns[train] = 0
			gone[train] = 0.0
			still[train] = 0.0

	func step() -> void:
		var trains := hands.trains
		var before := trains.all.map(func(train): return trains.cars(train)[0])
		var switches := hands.layout.pieces.keys().filter(func(id): return Kinds.is_switch(hands.layout.pieces[id].kind))
		var ways := switches.map(func(id): return hands.layout.pieces[id].way)
		var covered := switches.map(_is_covered)
		trains.advance(STEP)
		hands.cars.advance(STEP)
		hands.boats.advance(STEP)
		for i in switches.size():
			moved_below += int(hands.layout.pieces[switches[i]].way != ways[i] and covered[i] and _is_covered(switches[i]))
		for i in trains.all.size():
			var train := trains.all[i]
			var moved: float = (trains.cars(train)[0].origin - before[i].origin).dot(before[i].x)
			if absf(moved) > 0.00001:
				turns[train] += int(_signs.get(train, signf(moved)) != signf(moved))
				_signs[train] = signf(moved)
			gone[train] += absf(moved)
			still[train] = 0.0 if absf(moved) > 0.00001 or not train.goes else still[train] + STEP
			longest_still = maxf(longest_still, still[train])
		var cars := trains.all.map(func(train): return trains.cars(train))
		for i in cars.size():
			for j in i:
				overlaps += int(_touch(cars[i], cars[j]))
		on_open += int(trains.all.any(func(train): return train.track.any(_is_open.bind(train))))
		for car in hands.layout.cars.values():
			hits += int(cars.any(func(places): return places.any(func(place): return _outlines_meet(place, Trains.CAR_SIZE, car.place(), Lanes.CAR))))
			_note_side(car, car.place().origin.y)
		for boat in hands.layout.boats.values():
			if boat.jumps == 0:
				_note_side(boat, boat.at.y)

	func _note_side(what: RefCounted, y: float) -> void:
		var side := int(y > 0.5)
		crossed += int(_sides.get(what, side) != side)
		_sides[what] = side

	func _is_open(entry: Vector2i, train: Trains.Train) -> bool:
		var layout := hands.layout
		var piece: Dictionary = layout.pieces[entry.x]
		if piece.kind == "drawbridge":
			return piece.way == 1 or layout.moves.has(entry.x)
		if piece.kind == "turntable":
			return train.track.size() > 1 and layout.is_closed(entry)
		return layout.lifts.get(piece.cell, 0.0) > SHUT

	static func _outlines_meet(one: Transform2D, size: Vector2, other: Transform2D, other_size: Vector2) -> bool:
		if one.origin.distance_to(other.origin) > (size.length() + other_size.length()) / 2:
			return false
		var corners := func(at: Transform2D, of: Vector2): return at * PackedVector2Array([-of / 2, of * Vector2(0.5, -0.5), of / 2, of * Vector2(-0.5, 0.5)])
		return not Geometry2D.intersect_polygons(corners.call(one, size), corners.call(other, other_size)).is_empty()

	func _is_covered(id: int) -> bool:
		return hands.trains.all.any(func(train): return train.track.any(func(entry): return entry.x == id))

	static func _touch(some: Array[Transform2D], others: Array[Transform2D]) -> bool:
		for one in some:
			for other in others:
				if one.origin.distance_squared_to(other.origin) < 0.8 and Geometry2D.intersect_polygons(Trains._outline(one), Trains._outline(other)):
					return true
		return false

func _init() -> void:
	seed(5)
	_head_on_at_a_loop()
	_out_of_two_branches()
	_one_behind_the_other()
	_parked_in_the_way()
	_three_ways()
	_round_a_ring()
	_no_way_is_free()
	_nothing_else_changes()
	_many_trains()
	_trains_keep_coming()
	_beside_other_pieces()
	_waiter_thrown_away()
	_blocker_thrown_away()
	_both_wait_and_one_is_thrown_away()
	_stopped_behind_one_thrown_away()
	_track_thrown_away()
	_nothing_is_kept()
	tables.map(func(hands): hands.trains.clear())
	check.finish(self, "Passing")

func _new_table() -> Hands:
	tables.append(Hands.new())
	return tables.back()

## Lays a piece so that its end of this number joins, and returns its id.
func _lay(hands: Hands, from: Vector3i, kind: String, by := 0, id := 0) -> int:
	next_id += 1
	for turn in 4:
		var at := Kinds.ends(kind, Vector2i.ZERO, turn)[by]
		if at.z == (from.z + 2) % 4:
			return hands.layout.put(kind, Vector2i(from.x - at.x, from.y - at.y) / 2, turn, id if id else next_id)
	return 0

## Lays pieces one after the other: "s5" is five straights, "l" and "r" are curves to the left and to the right, and others have their
## names.
func _line(hands: Hands, from: Vector3i, plan: String) -> Vector3i:
	for part in plan.split(" ", false):
		if Kinds.ALL.has(part):
			from = hands.layout.ends(_lay(hands, from, part))[1]
			continue
		var is_straight := part.begins_with("s")
		for i in int(part.substr(1)) if is_straight else 1:
			var by := int(part == "l")
			from = hands.layout.ends(_lay(hands, from, "straight" if is_straight else "curve", by))[1 - by]
	return from

## Two switches with two ways between them, the lower one with `straights` straights and two curves. Returns the joint beyond.
func _loop(hands: Hands, from: Vector3i, straights: int, first := FIRST, second := SECOND) -> Vector3i:
	var ends := hands.layout.ends(_lay(hands, from, "switch_right", 0, first))
	var below := _line(hands, ends[2], "l s%d l" % straights)
	_lay(hands, _line(hands, ends[1], "s%d" % (straights + 2)), "switch_left", 1, second)
	check.same(hands.layout.next(below).x, second, "the loop is closed")
	for id in [first, second]:
		hands.layout.let_alternate(id, true)
	return hands.layout.ends(second)[0]

## A line from west to east through a loop. The first switch begins at x = `stem`.
func _table(straights: int, stem := 40) -> Hands:
	var hands := _new_table()
	hands.layout.put("straight", Vector2i.ZERO, 0, 1)
	var from := _line(hands, hands.layout.ends(1)[1], "s%d" % (stem - 1))
	_line(hands, _loop(hands, from, straights), "s%d" % stem)
	return hands

## A switch with a long line at each of its ends.
func _star(kind: String, length: int) -> Hands:
	var hands := _new_table()
	hands.layout.put(kind, Vector2i.ZERO, 0, FIRST)
	for end in hands.layout.ends(FIRST):
		_line(hands, end, "s%d" % length)
	hands.layout.let_alternate(FIRST, true)
	return hands

## A train whose nose is `away` cells from this joint, on the track beyond it, and that drives toward it.
func _send(hands: Hands, joint: Vector3i, away: float, wagons: int, step := 2, goes := true) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = wagons
	like.pace = step
	var out := Vector2(Kinds.STEPS[joint.z])
	var train := hands.trains.landing(Kinds.place_of(joint) + out * (away + like.length() / 2), like)
	train.color = hands.next_color()
	hands.trains.add(train)
	train.goes = goes
	train.way = 1 if hands.trains.cars(train)[0].x.dot(out) < 0 else -1
	return train

func _end(hands: Hands, id: int, number := 0) -> Vector3i:
	return hands.layout.ends(id)[number]

func _wests(hands: Hands, train: Trains.Train) -> Array:
	return hands.trains.cars(train).map(func(car): return car.origin.x)

func _run(watch: Watch, seconds: float, until := func(): return false) -> bool:
	for i in roundi(seconds / STEP):
		watch.step()
		if until.call():
			return true
	return false

func _is_clean(watch: Watch) -> Array:
	return [watch.overlaps, watch.moved_below]

func _head_on_at_a_loop() -> void:
	for sizes in [[4, 2, 2], [4, 0, 3], [6, 5, 1], [18, 15, 15], [4, 15, 2], [4, 2, 15]]:
		for steps in [[2, 2], [1, 3], [3, 1]]:
			for away in [[1, 1], [1, 5], [6, 1], [2, 16]]:
				var hands := _table(sizes[0])
				var east := _send(hands, _end(hands, FIRST), away[0], sizes[1], steps[0])
				var west := _send(hands, _end(hands, SECOND), away[1], sizes[2], steps[1])
				var watch := Watch.new(hands)
				var passed := _run(watch, 120, func(): return _wests(hands, east).min() > _wests(hands, west).max())
				check.same([passed, watch.turns.values(), _is_clean(watch)], [true, [0, 0], [0, 0]],
					"two trains pass each other at a loop and none goes back: straights and wagons %s, levers %s, away %s" % [sizes, steps, away])

func _out_of_two_branches() -> void:
	for wagons in [[2, 2], [15, 0], [15, 15]]:
		for steps in [[2, 2], [1, 3]]:
			var hands := _star("switch_y", 100)
			var first := _send(hands, _end(hands, FIRST, 1), 1, wagons[0], steps[0])
			var second := _send(hands, _end(hands, FIRST, 2), 1.5, wagons[1], steps[1])
			var watch := Watch.new(hands)
			var are_out := _run(watch, 60, func(): return [first, second].all(func(train): return _wests(hands, train).max() < -1))
			check.same([are_out, watch.turns.values(), _is_clean(watch)], [true, [0, 0], [0, 0]], "two trains with %s wagons and levers %s leave two branches one after the other" % [wagons, steps])

func _one_behind_the_other() -> void:
	for wagons in [[2, 2], [15, 1], [15, 15]]:
		for steps in [[2, 2], [1, 3]]:
			var hands := _star("switch_y", 60)
			var first := _send(hands, _end(hands, FIRST), 1, wagons[0], steps[0])
			var second := _send(hands, _end(hands, FIRST), 2.5 + first.length(), wagons[1], steps[1])
			var watch := Watch.new(hands)
			var are_over := _run(watch, 60, func(): return [first, second].all(func(train): return _wests(hands, train).min() > 1.4))
			var sides := [first, second].map(func(train): return signf(hands.trains.cars(train)[0].origin.y - 0.5))
			check.same([are_over, sides, watch.turns.values(), _is_clean(watch)], [true, [1.0, -1.0], [0, 0], [0, 0]], "two trains one behind the other, with %s wagons and levers %s, go two ways" % [wagons, steps])

func _parked_in_the_way() -> void:
	for straights in [6, 20]:
		for wagons in [0, 2, 15]:
			for from_second in [false, true]:
				var hands := _table(straights)
				var parked := _send(hands, _end(hands, SECOND if from_second else FIRST, 1), 0.3, 1, 2, false)
				var stood := hands.trains.cars(parked)
				var train := _send(hands, _end(hands, FIRST), 3, wagons)
				var watch := Watch.new(hands)
				var passed := _run(watch, 60, func(): return _wests(hands, train).min() > 43 + straights + 4)
				check.same([passed, watch.turns[train], hands.trains.cars(parked) == stood, _is_clean(watch)], [true, 0, true, [0, 0]],
					"a train with %d wagons goes around a parked one that is in the way at the %s end of a loop with %d straights" % [wagons, "far" if from_second else "near", straights])
	# After it, the switch goes on from the way that it took.
	var hands := _table(6)
	_send(hands, _end(hands, FIRST, 1), 0.3, 1, 2, false)
	var train := _send(hands, _end(hands, FIRST), 3, 2)
	_run(Watch.new(hands), 60, func(): return _wests(hands, train).min() > 50)
	check.same(hands.layout.pieces[FIRST].way, 0, "after a train that took the second way, the switch shows the first one again")

func _three_ways() -> void:
	for free in 3:
		for wagons in [2, 15]:
			var hands := _star("switch_three", 40)
			var others := []
			for number in 3:
				if number != free:
					others.append(_send(hands, _end(hands, FIRST, number + 1), 1, 1, 2, number == (free + 1) % 3))
			var train := _send(hands, _end(hands, FIRST), 1, wagons)
			var watch := Watch.new(hands)
			var goal := Vector2(Kinds.STEPS[_end(hands, FIRST, free + 1).z])
			var is_in := func(): return hands.trains.cars(train).all(func(car): return (car.origin - Kinds.place_of(_end(hands, FIRST, free + 1))).dot(goal) > 0)
			var went_in := _run(watch, 60, is_in)
			var came_out := _run(watch, 60, func(): return others.any(func(other): return _wests(hands, other).max() < -1))
			check.same([went_in, came_out, watch.turns.values(), _is_clean(watch)], [true, true, [0, 0, 0], [0, 0]],
				"with a parked train and one that comes in the other two ways, a train with %d wagons takes way %d, and the one that comes gets out" % [wagons, free])

## A loop whose two outer ends are joined, with `more` straights on each of two sides.
func _ring(straights: int, more: int) -> Hands:
	var hands := _new_table()
	hands.layout.put("straight", Vector2i.ZERO, 0, 1)
	var from := _loop(hands, hands.layout.ends(1)[1], straights)
	_line(hands, from, "l s%d l s%d l s%d l" % [more, straights + 7, more])
	check.yes(hands.layout.loose_ends().is_empty(), "the ring is closed")
	return hands

func _round_a_ring() -> void:
	# From one that is too short for the train to one with much room. The switch is where the front comes to its own end.
	for more in range(0, 8):
		for step in [2, 3]:
			var hands := _ring(2, more)
			var train := Trains.Train.new()
			train.wagons = 15
			train.pace = step
			train = hands.trains.landing(Vector2(5, -2.5 - more), train)
			if not train:
				continue
			hands.trains.add(train)
			train.goes = true
			var watch := Watch.new(hands)
			_run(watch, 90)
			var length: float = 2 * more + 9 + 6 + 4 * Kinds.CURVE_LENGTH + 1
			check.same([watch.longest_still < 3, watch.gone[train] > 40, _is_clean(watch)], [true, true, [0, 0]], "a train of 15.3 cells on a ring of about %.1f, lever %d, goes on: still %.1f, gone %.1f" % [length, step, watch.longest_still, watch.gone[train]])
			if length > 20:
				check.same(watch.turns[train], 0, "and never turns back there")
	var hands := _ring(4, 6)
	_send(hands, _end(hands, FIRST, 1), 0.5, 1, 2, false)
	var like := Trains.Train.new()
	like.wagons = 5
	var train := hands.trains.landing(Vector2(6, -8.5), like)
	hands.trains.add(train)
	train.goes = true
	var watch := Watch.new(hands)
	_run(watch, 180)
	check.same([watch.turns[train], watch.gone[train] > 300, _is_clean(watch)], [0, true, [0, 0]], "round and round it always goes around a parked train")

func _no_way_is_free() -> void:
	# Both are longer than the loop, so they can never pass.
	for away in [[1, 1], [1, 9], [5, 2]]:
		var hands := _table(4)
		var east := _send(hands, _end(hands, FIRST), away[0], 15)
		var west := _send(hands, _end(hands, SECOND), away[1], 15)
		var watch := Watch.new(hands)
		_run(watch, 10)
		var turns := watch.turns.values()
		turns.sort()
		check.same([turns, _is_clean(watch)], [[0, 1], [0, 0]], "of two trains that are too long for the loop, only one goes back, away %s" % [away])
		check.yes(watch.longest_still < 5, "and soon, found %.1f" % watch.longest_still)
		_run(watch, 400)
		check.yes(watch.turns.values().min() >= 1 and watch.longest_still < 40, "between dead ends each gives way in its turn, turns %s, still %.1f" % [watch.turns.values(), watch.longest_still])
	var hands := _ring(4, 20)
	var first := _on_ring(hands, Vector2(12.5, -11), 15, Vector2.UP)
	var second := _on_ring(hands, Vector2(-1.5, -11), 15, Vector2.UP)
	var watch := Watch.new(hands)
	_run(watch, 600)
	check.same([watch.overlaps, watch.gone.values().min() > 300, watch.turns[first] + watch.turns[second] <= 4], [0, true, true], "on a ring they soon go the same way round, turns %s, gone %s" % [watch.turns.values(), watch.gone.values()])
	# A parked train in one branch and one that wants out of the other.
	var star := _star("switch_y", 12)
	_send(star, _end(star, FIRST, 1), 0.3, 1, 2, false)
	var out := _send(star, _end(star, FIRST, 2), 1, 2)
	var into := _send(star, _end(star, FIRST), 1, 2)
	watch = Watch.new(star)
	_run(watch, 6)
	check.same(watch.turns[out] + watch.turns[into], 1, "where nothing can pass, one of the two goes back")
	_run(watch, 240)
	check.same([watch.turns[out] > 1, watch.turns[into] > 1, watch.longest_still < 40, _is_clean(watch)], [true, true, true, [0, 0]], "and both have their turns, %s, still %.1f" % [watch.turns.values(), watch.longest_still])

func _on_ring(hands: Hands, at: Vector2, wagons: int, heading: Vector2, step := 2) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = wagons
	like.pace = step
	var train := hands.trains.landing(at, like)
	if not train:
		return null
	train.color = hands.next_color()
	hands.trains.add(train)
	train.goes = true
	train.way = 1 if hands.trains.cars(train)[0].x.dot(heading) > 0 else -1
	return train

func _nothing_else_changes() -> void:
	var hands := _table(4)
	for id in [FIRST, SECOND]:
		hands.layout.let_alternate(id, false)
	_send(hands, _end(hands, FIRST), 1, 2)
	_send(hands, _end(hands, SECOND), 1, 2)
	var watch := Watch.new(hands)
	_run(watch, 10)
	check.same([watch.turns.values(), _is_clean(watch)], [[1, 1], [0, 0]], "at switches that do not alternate, both go back as before")
	hands = _table(4)
	hands.trains.let_crash(true)
	_send(hands, _end(hands, FIRST), 1, 2)
	_send(hands, _end(hands, SECOND), 1, 2)
	for i in 600:
		hands.trains.advance(STEP)
	check.same(hands.trains.loose.size(), 2, "with crashes on, both crash at the loop")

## Two loops, once in a ring and once between dead ends.
func _many_trains() -> void:
	var turns := 0
	var worst := 0.0
	for is_ring in [true, false]:
		for table in 3:
			var hands := _new_table()
			hands.layout.put("straight", Vector2i.ZERO, 0, 1)
			var straights: int = [5, 8, 12][table % 3]
			var from := _line(hands, hands.layout.ends(1)[1], "s8")
			from = _line(hands, _loop(hands, from, straights), "s14")
			from = _line(hands, _loop(hands, from, straights, 900003, 900004), "s8")
			if is_ring:
				_line(hands, from, "l s6 l s%d l s6 l" % (2 * (straights + 6) + 8 + 14 + 9))
				check.yes(hands.layout.loose_ends().is_empty(), "the ring with two loops is closed")
			var count := 5 if is_ring else 3
			for attempt in 400:
				if hands.trains.all.size() < count:
					var at := hands.layout.spot(hands.layout.pieces.keys().pick_random(), 0.5).origin
					_on_ring(hands, at, [0, 1, 2, 3, 5][hands.trains.all.size()], [EAST, WEST].pick_random(), randi_range(1, 3))
			check.same(hands.trains.all.size(), count, "all trains are on the table")
			var watch := Watch.new(hands)
			_run(watch, 600)
			turns += watch.turns.values().reduce(func(sum, more): return sum + more, 0)
			worst = maxf(worst, watch.longest_still)
			check.same([watch.overlaps, watch.moved_below, watch.longest_still < 60, watch.gone.values().min() > 150], [0, 0, true, true],
				"%d trains for ten minutes, ring %s, loops with %d straights: turns %s, still %.1f, gone %s" % [count, is_ring, straights, watch.turns.values(), watch.longest_still, watch.gone.values().map(roundi)])
	print("Two loops: %d turns in all, and the longest stop was %.1f s" % [turns, worst])

## A ring through a loop, with this piece right beside both switches at each of their ends. The upper track lies in row 0.
func _ring_beside(piece: String) -> Hands:
	var hands := _new_table()
	var width: int = Kinds.ALL[piece].cells.map(func(cell): return cell.x).max() + 1
	hands.layout.put("straight", Vector2i.ZERO, 0, 1)
	var ends := hands.layout.ends(_lay(hands, _line(hands, hands.layout.ends(1)[1], "s2 " + piece), "switch_right", 0, FIRST))
	var below := _line(hands, ends[2], "l %s s%d %s l" % [piece, 12 - 2 * width, piece])
	_lay(hands, _line(hands, ends[1], "%s s%d %s" % [piece, 14 - 2 * width, piece]), "switch_left", 1, SECOND)
	check.same(hands.layout.next(below).x, SECOND, "the loop with a %s is closed" % piece)
	var end := _line(hands, hands.layout.ends(SECOND)[0], "%s s2 l s6 l s%d l s6 l" % [piece, 23 + 2 * width])
	check.same(hands.layout.next(end).x, 1, "and so is its ring")
	for id in [FIRST, SECOND]:
		hands.layout.let_alternate(id, true)
	return hands

## What can stop a train or lie across its track right beside such switches, with trains that meet there for ten minutes.
func _beside_other_pieces() -> void:
	for what in ["low bridges", "drawbridges", "turntables", "level crossings"]:
		for table in 2:
			var hands := _ring_beside({"drawbridges": "drawbridge", "turntables": "turntable"}.get(what, "straight"))
			var layout := hands.layout
			# Across the track before the loop, both of its ways at each end, and the track after it.
			var across := [[3, 3], [7, 7], [18, 18], [22, 22]] if what != "drawbridges" else [[4, 4], [9, 10], [20, 19], [25, 25]]
			for x in across if what != "turntables" else []:
				var cells := [Vector2i(x[0], -4), Vector2i(x[0], 1), Vector2i(x[1], 1), Vector2i(x[1], 7)]
				if what == "level crossings":
					Roads.draw(hands, cells)
					layout.put("car", Vector2i(x[0], -3), 1)
				else:
					Pictures.flood(hands, cells)
					layout.put("boat", Vector2i(x[0], -4), 1)
			check.same(layout.cars.size() + layout.boats.size(), 0 if what == "turntables" else 4, "%s: a car or a boat is on each of its ways" % what)
			for attempt in 400:
				if hands.trains.all.size() < 4:
					_on_ring(hands, layout.spot(layout.pieces.keys().filter(func(id): return Kinds.paths[layout.pieces[id].kind]).pick_random(), 0.5).origin, hands.trains.all.size() + 1, [EAST, WEST].pick_random(), randi_range(1, 3))
			var gates := layout.pieces.keys().filter(func(id): return layout.pieces[id].kind in Kinds.MOVING)
			var watch := Watch.new(hands)
			var tapped := 0
			for second in 600:
				if gates and second % 20 == 0:
					tapped = gates.pick_random()
					layout.wishes[tapped] = true
				elif gates and second % 20 == 8:
					layout.wishes[tapped] = true
				_run(watch, 1)
			var found := [watch.overlaps, watch.moved_below, watch.on_open, watch.hits]
			check.same(found, [0, 0, 0, 0], "%s beside the switches: no train touches another or a car, is on an open bridge, or has a switch move below it" % what)
			check.yes(watch.gone.values().min() > 150 and watch.longest_still < 90, "%s: no train is stuck" % what)
			# A boat gets through a drawbridge only in the few seconds after a tap.
			var least: int = {"turntables": -1, "drawbridges": 3}.get(what, 30)
			check.yes(watch.crossed > least, "%s: boats and cars get across, found %d times" % [what, watch.crossed])

## Two fast trains go round and round past one that wants out of a branch, so near to each other that it always sees one of them.
func _trains_keep_coming() -> void:
	var still := []
	for i in 8:
		var hands := _ring_beside("straight")
		var waiting := _send(hands, _end(hands, SECOND, 1), 0.5 + i * 0.1, 1, 3)
		for x in [2, 23]:
			_on_ring(hands, Vector2(x, -8.5), 1, EAST, 3)
		var watch := Watch.new(hands)
		_run(watch, 120)
		check.same(_is_clean(watch), [0, 0], "no train touches another")
		still.append(snappedf(watch.longest_still, 0.1))
		check.yes(watch.gone[waiting] > 20, "a train that waits while others keep coming goes back after a while, found %.1f cells" % watch.gone[waiting])
	check.yes(still.max() < Feel.SWITCH_PATIENCE + 10, "and none waits much longer than its patience, found %s" % [still])

## A finger drags the train to a trash bin. Returns what is left of it in memory.
func _throw_train(hands: Hands, train: Trains.Train) -> WeakRef:
	var at := hands.trains.cars(train)[0].origin
	hands.down(1, at, at, false)
	hands.move(1, at + Vector2(0, 3))
	check.yes(hands.carried.has(1) and hands.carried[1].train == train, "a finger lifts the train")
	hands.throw_away(1)
	return weakref(train)

func _throw_piece(hands: Hands, id: int) -> void:
	var at := hands.layout.spot(id, hands.layout.length(id) / 2).origin
	hands.down(1, at, Vector2(500, 500), false)
	hands.hold(1, at)
	check.yes(hands.held.has(1) and hands.held[1].id == id, "a finger lifts the piece")
	hands.throw_away(1)

## Whether trains wait only for trains on the track, and only those have claimed any of it.
func _is_tidy(hands: Hands) -> bool:
	var trains := hands.trains
	return trains.all.all(func(train): return train.held_by == null or train.held_by in trains.all) and hands.layout.busy.values().all(func(train): return train in trains.all)

## Two trains before a Y, the second of which waits in its branch for the first.
func _one_waits() -> Array:
	var hands := _star("switch_y", 60)
	var first := _send(hands, _end(hands, FIRST, 1), 1, 15)
	var second := _send(hands, _end(hands, FIRST, 2), 4, 2)
	check.yes(_run(Watch.new(hands), 10, func(): return second.held_by == first and second.is_at_switch), "one train waits at a switch for another")
	return [hands, first, second]

func _waiter_thrown_away() -> void:
	var made := _one_waits()
	var hands: Hands = made[0]
	var first: Trains.Train = made[1]
	var gone := _throw_train(hands, made[2])
	made.clear()
	check.same([gone.get_ref(), _is_tidy(hands)], [null, true], "nothing is left of a waiting train that is thrown away")
	var watch := Watch.new(hands)
	var is_out := _run(watch, 60, func(): return _wests(hands, first).max() < -1)
	check.same([is_out, watch.turns[first], _is_clean(watch)], [true, 0, [0, 0]], "and the other one drives on")

func _blocker_thrown_away() -> void:
	var made := _one_waits()
	var hands: Hands = made[0]
	var second: Trains.Train = made[2]
	var gone := _throw_train(hands, made[1])
	made.clear()
	check.same([gone.get_ref(), _is_tidy(hands)], [null, true], "nothing is left of a train that another one waits for")
	var watch := Watch.new(hands)
	var moves := _run(watch, 0.5, func(): return second.speed > 0)
	var is_out := _run(watch, 20, func(): return _wests(hands, second).max() < -1)
	check.same([moves, is_out, watch.turns[second], _is_clean(watch)], [true, true, 0, [0, 0]], "and that one drives on at once, its own way")

	# Also where there is no switch, instead of going back.
	var line := _star("switch_y", 30)
	var parked := _send(line, _end(line, FIRST), 10, 1, 2, false)
	var behind := _send(line, _end(line, FIRST), 3, 1)
	behind.way = -behind.way
	check.yes(_run(Watch.new(line), 20, func(): return behind.held_by == parked), "a train waits behind one that is parked on a line")
	_throw_train(line, parked)
	var before: float = _wests(line, behind).min()
	_run(Watch.new(line), 5)
	var after: float = _wests(line, behind).min()
	check.yes(after < before - 5, "and drives on once that one is gone, from %.1f to %.1f" % [before, after])

func _both_wait_and_one_is_thrown_away() -> void:
	for number in 2:
		var hands := _table(4)
		var pair := [_send(hands, _end(hands, FIRST), 1, 15), _send(hands, _end(hands, SECOND), 1, 15)]
		check.yes(_run(Watch.new(hands), 10, func(): return pair[0].held_by == pair[1] and pair[1].held_by == pair[0]), "two trains wait for each other")
		var other: Trains.Train = pair[1 - number]
		var gone := _throw_train(hands, pair[number])
		pair.clear()
		check.same([gone.get_ref(), _is_tidy(hands)], [null, true], "nothing is left of train %d" % number)
		var watch := Watch.new(hands)
		var is_over := _run(watch, 60, func(): return _wests(hands, other).max() < 38 if number == 0 else _wests(hands, other).min() > 52)
		check.same([is_over, watch.turns[other], _is_clean(watch)], [true, 0, [0, 0]], "and the other one goes through the loop without going back")

## Someone taps the waiting train too.
func _stopped_behind_one_thrown_away() -> void:
	var made := _one_waits()
	var hands: Hands = made[0]
	var second: Trains.Train = made[2]
	second.goes = false
	_run(Watch.new(hands), 1)
	var gone := _throw_train(hands, made[1])
	made.clear()
	check.same([gone.get_ref(), _is_tidy(hands)], [null, true], "a train that was stopped while it waited keeps nothing of the other one")
	second.goes = true
	var watch := Watch.new(hands)
	check.same([_run(watch, 20, func(): return _wests(hands, second).max() < -1), watch.turns[second]], [true, 0], "and drives on when it is started")

func _track_thrown_away() -> void:
	# The switch before which one of two trains waits for the other.
	var hands := _table(4)
	var east := _send(hands, _end(hands, FIRST), 1, 15)
	var west := _send(hands, _end(hands, SECOND), 1, 15)
	check.yes(_run(Watch.new(hands), 10, func(): return east.held_by == west and west.held_by == east), "two trains wait for each other")
	_throw_piece(hands, FIRST)
	check.same([hands.trains.all, _is_tidy(hands)], [[east, west], true], "the switch goes and both trains stay")
	var watch := Watch.new(hands)
	_run(watch, 60)
	check.same([watch.gone.values().min() > 15, watch.longest_still < Feel.SWITCH_PATIENCE, _is_clean(watch), _is_tidy(hands)], [true, true, [0, 0], true], "and both drive again, gone %s, still %.1f" % [watch.gone.values(), watch.longest_still])
	# What lies below the train that another one waits for, and below the one that waits.
	for number in [1, 2]:
		var made := _one_waits()
		hands = made[0]
		var fallen: Trains.Train = made[number]
		var other: Trains.Train = made[3 - number]
		_throw_piece(hands, fallen.track.back().x)
		check.same([hands.trains.all, hands.trains.loose, _is_tidy(hands), fallen.held_by], [[other], [fallen], true, null], "a train without its track waits for nobody, and nobody for it")
		watch = Watch.new(hands)
		_run(watch, 40)
		check.same([watch.gone[other] > 15, _is_clean(watch), watch.longest_still < Feel.SWITCH_PATIENCE, _is_tidy(hands)], [true, [0, 0], true, true], "and the other one drives, still %.1f, gone %.1f" % [watch.longest_still, watch.gone[other]])

## Forty minutes of play, in which someone takes a train away every five seconds and puts another down.
func _nothing_is_kept() -> void:
	var hands := _ring_beside("straight")
	var counts := []
	var waits := 0
	for round in 4:
		for second in 600:
			if second % 5 == 0:
				if hands.trains.all.size() == 6:
					hands.trains.remove(hands.trains.all.pick_random())
				for attempt in 100:
					if hands.trains.all.size() < 6:
						_on_ring(hands, hands.layout.spot(hands.layout.pieces.keys().pick_random(), 0.5).origin, randi_range(0, 3), [EAST, WEST].pick_random(), randi_range(1, 3))
			for i in 60:
				hands.trains.advance(STEP)
			waits += hands.trains.all.filter(func(train): return train.held_by and train.held_by.held_by == train).size()
		while hands.trains.all:
			hands.trains.remove(hands.trains.all[0])
		counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	check.yes(waits > 20, "trains wait for each other (%d)" % waits)
	check.same(counts, [counts[0], counts[0], counts[0], counts[0]], "and no object is left of those that were taken away")

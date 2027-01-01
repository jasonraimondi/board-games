extends SceneTree

## Trains that stop at stations: where, for how long and how they go on, and what waits for them meanwhile. All is judged by where the
## cars are and how they move.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const Trains := preload("res://trains.gd")
const Watch := preload("res://tests/passing.gd").Watch
const STEP := 1 / 60.0
const FRAME := 16
## The station lies over these places along x in most tables here, in row 0.
const PLATFORM := Vector2(20, 23)
## Seconds for which a train stands there.
const LEAST := 3.8
const MOST := 4.2

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
## Trains that wait for each other keep each other in memory until their table is cleared.
var tables: Array[Hands] = []

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(11)
	_one_stop()
	_long_trains()
	_every_visit()
	_dead_ends()
	_parked()
	_taps()
	_turned_round()
	_followers()
	_follower_of_a_parked_one()
	_meets_one()
	_full_ring()
	_followers_with_crashes()
	_crashes_elsewhere()
	_alternating_switch()
	_level_crossing()
	_lamps()
	_long_play()
	_long_play_with_crashes()
	_whistle()
	tables.map(func(hands): hands.trains.clear())
	check.finish(self, "Stations")

## A line from x = 0 to 60 with a station, and others at these places.
func _line(more := [], length := 60) -> Hands:
	var hands := Hands.new()
	tables.append(hands)
	var stations := [int(PLATFORM.x)] + more
	for x in stations:
		hands.layout.put("station", Vector2i(x, 0), 0)
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

## With its middle here. It drives to the right if `way` is 1, with the engine ahead if `is_pulled`.
func _train(hands: Hands, at: Vector2, wagons := 2, pace := 2, way := 1, is_pulled := true) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = wagons
	like.pace = pace
	var train := hands.trains.landing(at, like)
	train.color = hands.next_color()
	hands.trains.add(train)
	train.goes = true
	train.way = way * int(signf(hands.trains.cars(train)[0].x.x))
	if not is_pulled:
		var other := Trains.Train.new()
		hands.trains.remove(train)
		other.wagons = wagons
		other.pace = pace
		other.color = train.color
		other.track.assign(train.track.map(func(entry): return Vector2i(entry.x, -entry.y)))
		other.track.reverse()
		other.at = hands.trains._length(other.track[0]) - (hands.trains._covered(train) - train.length())
		other.way = -train.way
		other.goes = true
		hands.trains.add(other)
		train = other
	return train

## From the end at the left to that at the right.
func _ends(hands: Hands, train: Trains.Train) -> Vector2:
	var places := hands.trains.cars(train).map(func(car): return car.origin.x)
	return Vector2(places.min() - Trains.CAR / 2, places.max() + Trains.CAR / 2)

## The stops of more than a moment in this time, each as [seconds, its ends]. A stop that has not ended is not among them.
func _stops(hands: Hands, train: Trains.Train, seconds: float) -> Array:
	var found := []
	var since := -1.0
	for i in roundi(seconds / STEP):
		var before := hands.trains.cars(train)[0].origin
		var ends := _ends(hands, train)
		hands.trains.advance(STEP)
		if hands.trains.cars(train)[0].origin.is_equal_approx(before):
			since = i * STEP if since < 0 else since
		elif since >= 0:
			found.append([i * STEP - since, ends])
			since = -1.0
	return found

func _one_stop() -> void:
	for pace in [1, 2, 3]:
		for way in [1, -1]:
			for is_pulled in [true, false]:
				for wagons in [0, 1, 2]:
					var hands := _line()
					var train := _train(hands, Vector2(10.5 if way > 0 else 33.5, 0.5), wagons, pace, way, is_pulled)
					var stops := _stops(hands, train, 5 + 21 / Feel.SPEEDS[pace])
					var what := "a train with %d wagons at step %d, way %d, engine ahead %s" % [wagons, pace, way, is_pulled]
					check.same(stops.size(), 1, what + " stops once")
					if stops.size() != 1:
						continue
					check.yes(stops[0][0] > LEAST and stops[0][0] < MOST, "%s stands about four seconds, found %.2f" % [what, stops[0][0]])
					check.yes(stops[0][1].x >= PLATFORM.x and stops[0][1].y <= PLATFORM.y, "%s stands at the platform as a whole, at %s" % [what, stops[0][1]])
					check.yes(signf(_ends(hands, train).x - PLATFORM.x) == way and absf(_ends(hands, train).x - PLATFORM.x) > 3, what + " drives on the way it was going")

func _long_trains() -> void:
	for wagons in [3, 5, 9]:
		for way in [1, -1]:
			for is_pulled in [true, false]:
				var hands := _line()
				var train := _train(hands, Vector2(10.5 if way > 0 else 33.5, 0.5), wagons, 2, way, is_pulled)
				var stops := _stops(hands, train, 16)
				check.same(stops.size(), 1, "a train with %d wagons stops once" % wagons)
				var front: float = stops[0][1].y if way > 0 else stops[0][1].x
				var away := PLATFORM.y - front if way > 0 else front - PLATFORM.x
				check.yes(away >= 0 and away < 0.5, "its front part is at the platform, %.2f before the end" % away)

func _ring_with(stations: Array, size := Vector2i(16, 9)) -> Hands:
	var hands := Hands.new()
	tables.append(hands)
	for x in stations:
		hands.layout.put("station", Vector2i(x[0], x[1]), x[2])
	for corner in [["curve", size.x - 2, 0, 0], ["curve", size.x - 1, size.y - 2, 1], ["curve", 1, size.y - 1, 2], ["curve", 0, 1, 3]]:
		hands.layout.put(corner[0], Vector2i(corner[1], corner[2]), corner[3])
	for x in range(2, size.x - 2):
		for y in [0, size.y - 1]:
			hands.layout.put("straight", Vector2i(x, y), 0)
	for y in range(2, size.y - 2):
		for x in [0, size.x - 1]:
			hands.layout.put("straight", Vector2i(x, y), 1)
	check.same(hands.layout.loose_ends(), [], "the ring is closed")
	return hands

func _every_visit() -> void:
	var hands := _ring_with([[6, 0, 0], [8, 8, 2]])
	var train := _train(hands, Vector2(3.5, 0.5), 2)
	var stops := _stops(hands, train, 130)
	check.yes(stops.size() >= 7, "a train on a ring stops at both stations in every round, found %d stops" % stops.size())
	check.yes(stops.all(func(stop): return stop[0] > LEAST and stop[0] < MOST), "each for about four seconds")
	# Its front is at the station again while its end still leaves it.
	hands = _ring_with([[3, 0, 0]], Vector2i(8, 4))
	train = _train(hands, Vector2(4.5, 0.5), 15, 2)
	check.yes(train != null, "a train as long as the ring fits on it")
	check.yes(_stops(hands, train, 60).size() >= 3, "and it stops in every round too")

func _dead_ends() -> void:
	# The station is the last piece at the left. One straight lies behind it at the right.
	for beyond in [0, 1]:
		var hands := Hands.new()
		tables.append(hands)
		hands.layout.put("station", Vector2i(10, 0), 0)
		for x in 10:
			hands.layout.put("straight", Vector2i(x, 0), 0)
		for x in beyond:
			hands.layout.put("straight", Vector2i(13 + x, 0), 0)
		var train := _train(hands, Vector2(5, 0.5), 2)
		var stops := _stops(hands, train, 60).filter(func(stop): return stop[0] > 2)
		check.yes(stops.size() >= 3 and stops.all(func(stop): return stop[0] < 2 * MOST), "a train that turns round %d cells behind a station goes on, found %s" % [beyond, stops])

func _parked() -> void:
	var hands := _line()
	var train := _train(hands, Vector2(21.5, 0.5))
	train.goes = false
	var at := _ends(hands, train)
	_stops(hands, train, 10)
	check.same([_ends(hands, train), train.goes], [at, false], "a train that is parked at a station stays there")
	train.goes = true
	_stops(hands, train, 1)
	check.yes(_ends(hands, train).x > at.x + 1, "and a tap sends it off at once")

func _tap(hands: Hands, train: Trains.Train) -> void:
	var at := hands.trains.cars(train)[0].origin
	hands.down(1, at)
	hands.up(1, at)

func _taps() -> void:
	var hands := _line()
	var train := _train(hands, Vector2(17.5, 0.5))
	_stops(hands, train, 4)
	var at := _ends(hands, train)
	_tap(hands, train)
	_stops(hands, train, 15)
	check.same([_ends(hands, train), train.goes], [at, false], "a tap during the stop parks the train")
	_tap(hands, train)
	_stops(hands, train, 1)
	check.yes(_ends(hands, train).x > at.x + 1, "and the next tap sends it off")
	hands = _line()
	train = _train(hands, Vector2(17.5, 0.5))
	while _ends(hands, train).y < 21:
		hands.trains.advance(STEP)
	_tap(hands, train)
	_stops(hands, train, 5)
	check.same([train.speed, _ends(hands, train).y < 22], [0.0, true], "a tap also stops it on its way to the platform")

func _turned_round() -> void:
	var hands := _line()
	var train := _train(hands, Vector2(17.5, 0.5))
	_stops(hands, train, 4)
	hands.trains.reverse(train)
	var stops := _stops(hands, train, 10)
	check.same([stops.size(), train.goes, _ends(hands, train).y < 20], [1, true, true], "a train that someone turns during the stop leaves the other way after it")

func _is_back(before: Vector2, now: Vector2) -> bool:
	return now.x < before.x - 0.001

func _followers() -> void:
	for paces in [[1, 3, 3], [2, 2, 2], [3, 1, 2], [1, 1, 3]]:
		for wagons in [[2, 2, 2], [6, 0, 4]]:
			var hands := _line([40], 220)
			var trains := []
			var at := 19.0
			for i in 3:
				var length: float = Trains.CARS[wagons[i]] + Trains.CAR / 2
				trains.append(_train(hands, Vector2(at - length / 2, 0.5), wagons[i], paces[i]))
				at -= length + 1.0
			var watch := Watch.new(hands)
			for i in roundi(150 / STEP):
				if _ends(hands, trains[2]).x > 44:
					break
				watch.step()
			check.same([watch.turns.values(), watch.overlaps], [[0, 0, 0], 0], "trains wait behind one at a station and none turns back: levers %s, wagons %s" % [paces, wagons])
			check.yes(trains.all(func(train): return _ends(hands, train).x > 43), "and all get past both stations, at %s" % [trains.map(func(train): return _ends(hands, train).x)])

func _follower_of_a_parked_one() -> void:
	for crashes in [false, true]:
		var hands := _line()
		hands.trains.let_crash(crashes)
		var parked := _train(hands, Vector2(21.5, 0.5))
		parked.goes = false
		var train := _train(hands, Vector2(10.5, 0.5))
		_stops(hands, train, 15)
		check.same([hands.trains.loose.size(), _ends(hands, train).x < 9], [0, true], "behind a train that is parked at a station another one turns back, with crashes %s" % crashes)

func _meets_one() -> void:
	var hands := _line([], 50)
	var east := _train(hands, Vector2(10.5, 0.5))
	var west := _train(hands, Vector2(26.5, 0.5), 2, 2, -1)
	var watch := Watch.new(hands)
	for i in roundi(90 / STEP):
		watch.step()
	check.same(watch.overlaps, 0, "two trains that meet at a station do not touch")
	check.yes(watch.longest_still < 2 * MOST and watch.gone[east] > 50 and watch.gone[west] > 50, "and go on, still %.1f" % watch.longest_still)

## So many trains that the one at the station finds the end of the last one before it.
func _full_ring() -> void:
	for crashes in [false, true]:
		var hands := _ring_with([[6, 0, 0]], Vector2i(14, 7))
		for at in [Vector2(7.5, 0.5), Vector2(13.5, 3.5), Vector2(10.5, 6.5), Vector2(4.5, 6.5), Vector2(0.5, 3.5)]:
			var like := Trains.Train.new()
			like.wagons = 4
			var train := hands.trains.landing(at, like)
			if train:
				train.color = hands.next_color()
				hands.trains.add(train)
				train.goes = true
				var around: Vector2 = (at - Vector2(7, 3.5)).orthogonal() * -1
				train.way = 1 if hands.trains.cars(train)[0].x.dot(around) > 0 else -1
		check.yes(hands.trains.all.size() >= 4, "a ring is full of trains, found %d" % hands.trains.all.size())
		hands.trains.let_crash(crashes)
		var watch := Watch.new(hands)
		for i in roundi(240 / STEP):
			if watch.hands.trains.loose:
				break
			watch.step()
		if not crashes:
			check.same(watch.overlaps, 0, "on a full ring no train touches another")
			check.yes(watch.longest_still < 30 and watch.gone.values().min() > 15, "and none is stuck, still %.1f, gone %s" % [watch.longest_still, watch.gone.values()])

func _followers_with_crashes() -> void:
	for paces in [[1, 3, 3], [2, 2, 2], [3, 1, 1], [2, 3, 3]]:
		for wagons in [[2, 2, 2], [4, 0, 4]]:
			for apart in [1.2, 1.6]:
				var hands := _line()
				hands.trains.let_crash(true)
				var trains := []
				var at := 22.0
				for i in 3:
					var length: float = Trains.CARS[wagons[i]] + Trains.CAR / 2
					trains.append(_train(hands, Vector2(at - length / 2, 0.5), wagons[i], paces[i]))
					at -= length + apart
				var first: Trains.Train = trains[0]
				var still := {}
				for i in roundi(20 / STEP):
					hands.trains.advance(STEP)
					if _ends(hands, first).x > PLATFORM.y or hands.trains.loose:
						break
					for train in trains.slice(1):
						still[train] = still.get(train, false) or train.speed == 0
				check.same([hands.trains.loose.size(), still.values()], [0, [true, true]], "with crashes on, trains wait behind one at a station until it has left it: levers %s, wagons %s, apart %s" % [paces, wagons, apart])

func _crashes_elsewhere() -> void:
	# A parked train far from any station, one that comes toward a station, and two that meet.
	for it in [[Vector2(40.5, 0.5), 1, false, Vector2(30, 0.5), "behind a parked one"], [Vector2(40.5, 0.5), -1, true, Vector2(28, 0.5), "head on"],
			[Vector2(21.5, 0.5), -1, true, Vector2(10.5, 0.5), "head on at a station"]]:
		var hands := _line()
		hands.trains.let_crash(true)
		_train(hands, it[0], 2, 2, it[1]).goes = it[2]
		_train(hands, it[3], 2, 2, 1)
		for i in roundi(20 / STEP):
			hands.trains.advance(STEP)
		check.same(hands.trains.loose.size(), 2, "with crashes on, trains still crash " + it[4])

## Lays a piece so that its first or its second end joins, and returns its id.
func _lay(hands: Hands, from: Vector3i, kind: String, by := 0) -> int:
	for turn in 4:
		var at := Kinds.ends(kind, Vector2i.ZERO, turn)[by]
		if at.z == (from.z + 2) % 4:
			return hands.layout.put(kind, Vector2i(from.x - at.x, from.y - at.y) / 2, turn)
	return 0

## Lays pieces one after the other: "s5" is five straights, "l" is a curve to the left, and others have their names.
func _plan(hands: Hands, from: Vector3i, plan: String) -> Vector3i:
	for part in plan.split(" ", false):
		if Kinds.ALL.has(part):
			from = hands.layout.ends(_lay(hands, from, part))[1]
		elif part == "l":
			from = hands.layout.ends(_lay(hands, from, "curve", 1))[0]
		else:
			for i in int(part.substr(1)):
				from = hands.layout.ends(_lay(hands, from, "straight"))[1]
	return from

## A ring through a passing loop, with a station in each of its two ways and one outside. Both switches alternate. Row 0 has the upper
## way, and x begins before the loop.
func _passing_ring() -> Hands:
	var hands := Hands.new()
	tables.append(hands)
	var start := hands.layout.put("straight", Vector2i.ZERO, 0)
	var first := _lay(hands, _plan(hands, hands.layout.ends(start)[1], "s5"), "switch_right")
	var below := _plan(hands, hands.layout.ends(first)[2], "l s4 station s4 l")
	var second := _lay(hands, _plan(hands, hands.layout.ends(first)[1], "s5 station s5"), "switch_left", 1)
	check.same(hands.layout.next(below).x, second, "the loop is closed")
	var end := _plan(hands, hands.layout.ends(second)[0], "s5 l s8 l s14 station s11 l s8 l")
	check.same([hands.layout.next(end).x, hands.layout.loose_ends()], [start, []], "and so is its ring")
	for id in [first, second]:
		hands.layout.let_alternate(id, true)
	return hands

func _alternating_switch() -> void:
	for paces in [[2, 2], [1, 3], [3, 1]]:
		var hands := _passing_ring()
		_train(hands, Vector2(2.5, 0.5), 2, paces[0])
		_train(hands, Vector2(26.5, 0.5), 2, paces[1], -1)
		var watch := Watch.new(hands)
		for i in roundi(30 / STEP):
			watch.step()
		check.same([watch.turns.values(), watch.overlaps, watch.moved_below], [[0, 0], 0, 0], "two trains at steps %s pass each other at switches that alternate, with stations between them" % [paces])

func _level_crossing() -> void:
	# The crossing is right behind the platform, or a little further.
	for away in [0, 1, 3]:
		for pace in [1, 2, 3]:
			var hands := _line()
			Roads.draw(hands, [Vector2i(23 + away, -5), Vector2i(23 + away, 5)])
			Roads.draw(hands, [Vector2i(23 + away, -5), Vector2i(30, -5), Vector2i(30, -8), Vector2i(23 + away, -8), Vector2i(23 + away, -5)])
			check.yes(hands.layout.track_across(Vector2i(23 + away, 0)) > 0, "a road crosses the track behind a station")
			for y in [-4, -2, 2, 4]:
				hands.layout.put("car", Vector2i(23 + away, y), 1 if y < 0 else 3)
			var train := _train(hands, Vector2(6.5, 0.5), 2, pace)
			var wrong := {"hit": 0, "held": 0}
			var crossed := 0
			var was_on := {}
			for i in roundi(40 / STEP):
				hands.trains.advance(STEP)
				hands.cars.advance(STEP)
				var cars := hands.trains.cars(train)
				for car in hands.layout.cars.values():
					wrong.hit += int(cars.any(func(place): return Watch._outlines_meet(place, Trains.CAR_SIZE, car.place(), preload("res://lanes.gd").CAR)))
					var is_on: bool = hands.layout.track_across(car.cell) > 0
					crossed += int(is_on and not was_on.get(car, false))
					was_on[car] = is_on
				wrong.held += int(train.is_at_gate and train.waits > 0)
			check.same(wrong, {"hit": 0, "held": 0}, "no car is on a crossing %d cells behind a station when a train at step %d leaves" % [away, pace])
			check.yes(crossed > 0, "and some go over it before and after, found %d" % crossed)

func _lamps() -> void:
	for pace in [1, 2, 3]:
		var hands := _line()
		var crossing := hands.layout.owner_of(Vector2i(24, 0))
		Roads.draw(hands, [Vector2i(24, -3), Vector2i(24, 3)])
		var train := _train(hands, Vector2(15.5, 0.5), 2, pace)
		var closes := -1.0
		var comes := -1.0
		var opened := 0
		for i in roundi(30 / STEP):
			hands.trains.advance(STEP)
			hands.motion.advance(STEP)
			var is_closed := hands.motion.closed.has(crossing)
			if is_closed and closes < 0:
				closes = i * STEP
			opened += int(not is_closed and closes >= 0 and comes < 0)
			if comes < 0 and _ends(hands, train).y > 24:
				comes = i * STEP
		check.yes(comes - closes > 1.5 and comes - closes < 4.5, "the lamps behind a station blink in time before a train at step %d, found %.1f s" % [pace, comes - closes])
		check.same(opened, 0, "and until it comes")

## What an eye sees in ten minutes on a busy table.
func _long_play() -> void:
	for table in 3:
		seed(table)
		var hands := _passing_ring()
		for x in [4, 27]:
			Roads.draw(hands, [Vector2i(x, -4), Vector2i(x, 5)])
			hands.layout.put("car", Vector2i(x, -3), 1)
			hands.layout.put("car", Vector2i(x, 3), 1)
		check.yes(hands.layout.cars.size() >= 3, "cars drive there")
		for attempt in 300:
			if hands.trains.all.size() < 4:
				var like := Trains.Train.new()
				like.wagons = hands.trains.all.size()
				like.pace = randi_range(1, 3)
				var on: int = hands.layout.pieces.keys().filter(func(id): return Kinds.paths[hands.layout.pieces[id].kind]).pick_random()
				var train := hands.trains.landing(hands.layout.spot(on, 0.5).origin, like)
				if train:
					train.color = hands.next_color()
					hands.trains.add(train)
					train.goes = true
					train.way = [1, -1].pick_random()
		check.same(hands.trains.all.size(), 4, "and four trains")
		var watch := Watch.new(hands)
		var stops := 0
		var was := {}
		for i in roundi(600 / STEP):
			watch.step()
			for train in hands.trains.all:
				stops += int(train.stops_for > 0 and not was.get(train, false))
				was[train] = train.stops_for > 0
		check.same([watch.overlaps, watch.moved_below, watch.hits], [0, 0, 0], "ten minutes with stations, crossings and switches: no train touches another or a car, and no switch moves below one")
		check.yes(watch.longest_still < 60 and watch.gone.values().min() > 150, "no train stands for good, still %.1f, gone %s" % [watch.longest_still, watch.gone.values().map(roundi)])
		check.yes(stops > 40, "and they stop at the stations, found %d" % stops)
		check.yes(watch.crossed >= 2, "cars get across, found %d" % watch.crossed)
		print("Table %d: %d stops, turns %s, longest still %.1f" % [table, stops, watch.turns.values(), watch.longest_still])

func _long_play_with_crashes() -> void:
	# All go the same way round at the same step, so that only the station could make them crash.
	for count in [2, 3, 4]:
		var hands := _ring_with([[6, 0, 0], [9, 8, 2]])
		hands.trains.let_crash(true)
		for at in [Vector2(4, 0.5), Vector2(12, 0.5), Vector2(11, 8.5), Vector2(4, 8.5)].slice(0, count):
			_train(hands, at, 1, 2, 1 if at.y < 4 else -1)
		for i in roundi(300 / STEP):
			hands.trains.advance(STEP)
		check.same([hands.trains.all.size(), hands.trains.loose.size()], [count, 0], "%d trains at the same step go round a ring with two stations for five minutes and never crash" % count)

func _whistle() -> void:
	Saved.path = "user://stations-test.json"
	Sound.path = "user://stations-test.cfg"
	board.bound = true
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)
	root.size = Vector2i(1920, 1080)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	var hands: Hands = main.hands
	hands.layout.put("station", Vector2i(8, 0), 0)
	for x in 24:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	var train := _train(hands, Vector2(4, 0.5))
	var heard := []
	var standing := []
	for i in roundi(12000.0 / FRAME):
		if i == roundi(1500.0 / FRAME):
			heard.clear()
		clock += FRAME
		var was: float = train.stops_for
		main._process(FRAME / 1000.0)
		if was == 0 and train.stops_for > 0:
			main.sound.play_signal("horn", train)
		for sound in ["whistle", "bump", "knock", "bell"]:
			if main.sound.players[sound].playing:
				heard.append([sound, train.stops_for > 0])
				main.sound.players[sound].stop()
		if train.stops_for > 0 and train.stops_for < 3 and train.stops_for > 2.5:
			standing.append(main.sound.players.horn.playing)
	check.same(heard, [["whistle", false]], "a train toots once at a station, as it leaves")
	check.yes(standing.size() > 10 and not standing.has(false), "and a horn that someone blows there sounds on")
	main.free()
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

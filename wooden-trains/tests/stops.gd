extends "res://tests/stations.gd"

## Stops that are not at a station: a train that sleeps in a shed, and one that stands below a crane. Who waits behind them, who stays
## on the train, and what a tap does.

const Shapes := preload("res://shapes.gd")
const WAYS := [1, -1]

func _run() -> void:
	seed(5)
	_sleeps()
	_sleeps_again()
	_taps_wake()
	_taps_on_the_shed()
	_stopped_by_the_lever()
	_shutters()
	_another_one()
	_one_with_crashes_leaves_last()
	_short_ones_behind()
	_parked_beside_a_sleeper()
	_turned_round_asleep()
	_shed_is_lifted()
	_sleeper_is_lifted()
	_gets_shorter()
	_gets_shorter_on_its_way()
	_nobody_gets_off()
	_below_the_hook()
	_not_wanted()
	_behind_a_crane()
	_cars_behind()
	_loop()
	tables.map(func(hands): hands.trains.clear())
	check.finish(self, "Stops")

## A line from x = 0 to 60 with this piece from x = 20 to 23.
func _line_with(kind: String, length := 60) -> Hands:
	var hands := Hands.new()
	tables.append(hands)
	hands.layout.put(kind, Vector2i(20, 0), 0)
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

func _drive_on(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		hands.trains.advance(STEP)

func _until(hands: Hands, done: Callable, most := 60.0) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		hands.trains.advance(STEP)
	return INF

func _sleeps() -> void:
	for pace in [1, 2, 3]:
		for way in WAYS:
			for is_pulled in [true, false]:
				for wagons in [0, 2, 5]:
					var hands := _line_with("shed")
					var train := _train(hands, Vector2(10.5 if way > 0 else 33.5, 0.5), wagons, pace, way, is_pulled)
					var what := "a train with %d wagons at step %d, way %d, engine ahead %s" % [wagons, pace, way, is_pulled]
					var stops := _stops(hands, train, 16 + 22 / Feel.SPEEDS[pace])
					check.same(stops.size(), 1, what + " sleeps once")
					if stops.size() != 1:
						continue
					check.yes(stops[0][0] > 14.8 and stops[0][0] < 15.2, "%s sleeps 15 seconds, found %.2f" % [what, stops[0][0]])
					check.yes(wagons > 2 or stops[0][1].x >= 20 and stops[0][1].y <= 23, "%s lies in the shed as a whole, at %s" % [what, stops[0][1]])
					check.yes(signf(_ends(hands, train).x - 20) == way, what + " leaves the way it was going")
					check.same(hands.layout.guarded, {}, what + " leaves the shed open")

func _sleeps_again() -> void:
	var hands := _line_with("shed")
	hands.layout.take(hands.layout.owner_of(Vector2i(30, 0)))
	var train := _train(hands, Vector2(10.5, 0.5))
	check.same(_stops(hands, train, 60).filter(func(stop): return stop[0] > 14).size(), 2, "a train that comes back sleeps again")

func _asleep(kind := "shed", crashes := false) -> Array:
	var hands := _line_with(kind)
	hands.trains.let_crash(crashes)
	var train := _train(hands, Vector2(12.5, 0.5))
	_until(hands, func(): return train.stops_for > 0)
	_drive_on(hands, 1)
	return [hands, train]

func _taps_wake() -> void:
	var table := _asleep()
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	hands.down(1, hands.trains.cars(train)[1].origin)
	hands.up(1, hands.trains.cars(train)[1].origin)
	check.yes(train.goes, "a tap on a train that sleeps does not park it")
	check.yes(_until(hands, func(): return _ends(hands, train).x > 23) < 4, "but it drives out at once")
	hands.down(1, hands.trains.cars(train)[1].origin)
	hands.up(1, hands.trains.cars(train)[1].origin)
	check.yes(not train.goes, "and outside a tap stops it as ever")

## Wherever a finger covers the shed, from the foot of its wall to the top of its roof, seen from the side as on the table.
func _taps_on_the_shed() -> void:
	Layout.lean = Vector2(0, 0.84)
	for along in [20.2, 21.5, 22.8]:
		for height in [0.1, 0.5, 0.9]:
			var table := _asleep()
			var hands: Hands = table[0]
			var train: Trains.Train = table[1]
			var shed := hands.layout.owner_of(Vector2i(21, 0))
			var piece: Dictionary = hands.layout.pieces[shed].duplicate()
			var at: Vector2 = Vector2(along, 0.5) - Layout.lean * height
			hands.down(1, at, at + Layout.lean * Shapes.CAR_MIDDLE)
			hands.up(1, at)
			check.yes(train.goes and train.stops_for == 0, "a tap on the shed at %s, %s up, wakes the train" % [along, height])
			check.same([hands.layout.pieces[shed], hands.layout.guarded], [piece, {}], "and neither turns nor shuts it")
			check.yes(_until(hands, func(): return _ends(hands, train).x > 23) < 4, "which drives out")
	Layout.lean = Vector2.ZERO

func _stopped_by_the_lever() -> void:
	var table := _asleep()
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	train.set_step(0)
	_drive_on(hands, 20)
	check.same([train.speed, hands.layout.guarded, _ends(hands, train).x >= 20], [0.0, {}, true], "a train that the lever stops in the shed stays there, and sleeps no more")
	train.set_step(2)
	check.yes(_until(hands, func(): return _ends(hands, train).x > 23) < 4, "until the lever starts it")

func _shutters() -> void:
	for wagons in [2, 5]:
		for way in WAYS:
			var hands := _line_with("shed")
			var shed := hands.layout.owner_of(Vector2i(20, 0))
			var train := _train(hands, Vector2(10.5 if way > 0 else 33.5, 0.5), wagons, 2, way)
			var before := Vector2.ONE
			while train.stops_for == 0:
				before = hands.motion.shutters.get(shed, Vector2.ZERO)
				hands.trains.advance(STEP)
				hands.motion.advance(STEP)
			check.same(before, Vector2.ZERO, "the shutters are up when a train comes")
			var puffs := hands.motion.puffed
			for i in roundi(5 / STEP):
				hands.trains.advance(STEP)
				hands.motion.advance(STEP)
			check.same(hands.motion.shutters[shed], Vector2.ONE if wagons == 2 else Vector2(0, 1) if way > 0 else Vector2(1, 0), "then they come down, but not onto a train with %d wagons, way %d" % [wagons, way])
			check.same(hands.motion.puffed - puffs, 3, "and the chimney smokes slowly")
			hands.trains.end_stop(train)
			for i in roundi(0.5 / STEP):
				hands.trains.advance(STEP)
				hands.motion.advance(STEP)
			check.same([hands.motion.shutters[shed], hands.motion.shines[train].size()], [Vector2.ZERO, wagons + 1], "when it wakes they are up again, and it sparkles")

func _another_one() -> void:
	for crashes in [false, true]:
		for side in [1, -1]:
			for pace in [1, 2, 3]:
				var table := _asleep("shed", crashes)
				var hands: Hands = table[0]
				var first: Trains.Train = table[1]
				var other := _train(hands, Vector2(12 if side > 0 else 31, 0.5), 2, pace, side)
				var was := other.way
				var turned := false
				var entered := false
				while first.stops_for > 0:
					hands.trains.advance(STEP)
					turned = turned or other.way != was
					entered = entered or other.track.any(func(entry): return hands.layout.pieces[entry.x].kind == "shed")
				check.same([turned, entered, hands.trains.crashes_version], [side < 0, false, 0], "nobody comes to a train that sleeps, one at step %d from %s, crashes %s" % [pace, "behind" if side > 0 else "the front", crashes])

func _one_with_crashes_leaves_last() -> void:
	var table := _asleep("shed", true)
	var hands: Hands = table[0]
	var first: Trains.Train = table[1]
	var other := _train(hands, Vector2(12, 0.5))
	_drive_on(hands, 16)
	check.same([first.stops_for > 0, _until(hands, func(): return other.stops_for > 10) < 10, hands.trains.crashes_version], [false, true, 0], "then the next one comes in and sleeps")

## Short trains that leave room for another one in the shed, which follows them from near or far.
func _short_ones_behind() -> void:
	for crashes in [false, true]:
		for wagons in [0, 1]:
			for apart in [1.2, 4.0]:
				for pace in [1, 2, 3]:
					var hands := _line_with("shed")
					hands.trains.let_crash(crashes)
					var first := _train(hands, Vector2(15.5, 0.5), wagons, pace)
					var other := _train(hands, Vector2(_ends(hands, first).x - apart - 0.41, 0.5), 0, pace)
					_until(hands, func(): return first.stops_for > 0)
					var farthest := -INF
					while first.stops_for > 0:
						hands.trains.advance(STEP)
						farthest = maxf(farthest, _ends(hands, other).y)
					var what := "an engine at step %d that began %s behind a train with %d wagons, crashes %s" % [pace, apart, wagons, crashes]
					check.yes(farthest > 19 and farthest <= 20, "%s waits right before the shed, at %.2f" % [what, farthest])
					check.yes(_until(hands, func(): return other.stops_for > 10) < 10, what + " comes in next")
					check.same([other.way * signf(hands.trains.cars(other)[0].x.x), hands.trains.crashes_version], [1.0, 0], what + " does not turn back or crash")

## An engine that is parked in the shed, nose to nose with one that sleeps there, neither opens the shed nor turns its closed end round.
func _parked_beside_a_sleeper() -> void:
	for reversals in 3:
		var hands := _line_with("shed")
		hands.trains.let_crash(true)
		var parked := _train(hands, Vector2(22.5, 0.5), 0, 2, -1)
		parked.goes = false
		var sleeper := _train(hands, Vector2(15.5, 0.5), 0)
		_until(hands, func(): return sleeper.stops_for > 0)
		_drive_on(hands, 0.5)
		for i in reversals:
			hands.trains.reverse(parked)
		var shed := hands.layout.owner_of(Vector2i(20, 0))
		_drive_on(hands, 0.5)
		check.same([hands.layout.is_closed(Vector2i(shed, 1)), hands.layout.is_closed(Vector2i(shed, -1))], [false, true], "the shed stays shut at the front beside a parked engine that was turned round %d times" % reversals)
		var third := _train(hands, Vector2(28.5, 0.5), 0, 2, -1)
		var nearest := INF
		while sleeper.stops_for > 0:
			hands.trains.advance(STEP)
			nearest = minf(nearest, _ends(hands, third).x)
		check.same([nearest >= 23, hands.trains.crashes_version], [true, 0], "and a third one stays outside, at %.2f" % nearest)

func _turned_round_asleep() -> void:
	for crashes in [false, true]:
		var table := _asleep("shed", crashes)
		var hands: Hands = table[0]
		var train: Trains.Train = table[1]
		hands.trains.reverse(train)
		var shed := hands.layout.owner_of(Vector2i(21, 0))
		check.same([hands.layout.is_closed(Vector2i(shed, 1)), hands.layout.is_closed(Vector2i(shed, -1))], [true, false], "the shed is shut at the end to which its train goes now")
		_drive_on(hands, 18)
		check.yes(_ends(hands, train).y < 20, "and that is where it drives out, at %s" % _ends(hands, train))

func _shed_is_lifted() -> void:
	for kind in ["shed", "wash", "chimes", "crane"]:
		var hands := _line_with(kind)
		var train := _train(hands, Vector2(15, 0.5))
		train.kinds.assign([Trains.Stock.BOX, Trains.Stock.FLAT])
		hands.trains.put_on(train, Vector2i(2, 0), {"kind": "sheep"})
		_until(hands, func(): return _ends(hands, train).y > 21.5)
		_drive_on(hands, 1 if kind == "shed" else 0)
		check.yes(not hands.may_erase(hands.layout.owner_of(Vector2i(20, 0))), "the eraser leaves a %s with a train in it" % kind)
		hands.trains.free_piece(hands.layout.owner_of(Vector2i(20, 0)))
		hands.layout.take(hands.layout.owner_of(Vector2i(20, 0)))
		_drive_on(hands, 20)
		check.same([hands.trains.all, hands.trains.loose, train.loads.values().map(func(load): return load.kind), _count(hands, "sheep"), hands.layout.guarded], [[], [train], ["sheep"], 0, {}], "without the %s below it a train lies loose, with its sheep" % kind)

func _count(hands: Hands, kind: String) -> int:
	return hands.layout.pieces.values().filter(func(piece): return piece.kind == kind).size()

func _sleeper_is_lifted() -> void:
	var table := _asleep()
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	var at: Vector2 = hands.trains.cars(train)[1].origin
	hands.down(1, at)
	hands.move(1, at + Vector2(0, 3))
	check.same([hands.carried.has(1), hands.layout.guarded, train.stops_for], [true, {}, 0.0], "a train that is lifted out of the shed leaves it open")
	hands.cancel(1)

## A train that loses its wagons can stand beside the piece at which it stopped, and then somebody can take that away. Meanwhile
## people get off at a station.
func _gets_shorter() -> void:
	for kind in ["crane", "shed", "station"]:
		var hands := _line_with(kind)
		for x in [40, 41, 42]:
			hands.layout.take(hands.layout.owner_of(Vector2i(x, 0)))
		hands.layout.put("station", Vector2i(40, 0), 0)
		hands.trains.wants_wagon = func(_id, train, wagon): return train.wagons == 5 and wagon == 5
		var train := _train(hands, Vector2(15.5, 0.5), 5, 2, 1, kind == "crane")
		_until(hands, func(): return train.stops_for > 0)
		train.stops_for = 16
		var other := _train(hands, Vector2(37.5, 0.5), 1)
		other.kinds.assign([Trains.Stock.COACH])
		hands.trains.put_on(other, Vector2i(1, 0), {"kind": "girl", "rides": true})
		while other.stops_for == 0 and train.stops_for > 0:
			hands.trains.advance(STEP)
		for i in 5:
			hands.trains.take_wagon(train)
		check.same([train.stops_for, hands.layout.guarded], [0.0, {}], "a train that is no longer at a %s stops there no more" % kind)
		var id := hands.layout.owner_of(Vector2i(20, 0))
		hands.trains.free_piece(id)
		hands.layout.take(id)
		for i in roundi(3.5 / STEP):
			hands.trains.advance(STEP)
			hands.riders.advance(STEP)
		check.same(_count(hands, "girl"), 1, "while people get off at a station, without the %s" % kind)

## It loses the wagon that a crane wants, when its engine is already past that crane.
func _gets_shorter_on_its_way() -> void:
	var hands := _line_with("crane")
	hands.trains.wants_wagon = func(_id, _train, wagon): return wagon == 5
	var train := _train(hands, Vector2(15.5, 0.5), 5)
	_until(hands, func(): return _ends(hands, train).y > 24.5)
	check.yes(not train.due.is_empty(), "a crane waits for the last wagon")
	for i in 5:
		hands.trains.take_wagon(train)
	hands.layout.take(hands.layout.owner_of(Vector2i(20, 0)))
	check.same(_stops(hands, train, 8), [], "an engine without that wagon drives on")

## Someone who got on at a station rides through a shed and past a crane.
func _nobody_gets_off() -> void:
	for kind in ["shed", "crane"]:
		var hands := _line_with(kind)
		for x in [40, 41, 42]:
			hands.layout.take(hands.layout.owner_of(Vector2i(x, 0)))
		check.yes(hands.layout.put("station", Vector2i(40, 0), 0) > 0, "a station lies further on")
		hands.trains.wants_wagon = func(_id, _train, wagon): return wagon == 1
		var train := _train(hands, Vector2(12.5, 0.5))
		train.kinds.assign([Trains.Stock.COACH, Trains.Stock.COACH])
		hands.trains.put_on(train, Vector2i(1, 0), {"kind": "girl", "rides": true})
		_until(hands, func(): return train.stops_for > 0)
		check.same(hands.layout.pieces[train.served].kind, kind, "the train stops at the %s" % kind)
		var least := 1
		while train.stops_for > 0:
			hands.trains.advance(STEP)
			hands.riders.advance(STEP)
			least = mini(least, train.loads.size())
		check.same([least, _count(hands, "girl")], [1, 0], "nobody gets off at a %s" % kind)
		for i in roundi(20 / STEP):
			hands.trains.advance(STEP)
			hands.riders.advance(STEP)
		check.same([train.loads.size(), _count(hands, "girl")], [0, 1], "but at the station")

## The hook is at x = 21.5. Each wagon that is wanted stops there, whichever end goes ahead.
func _below_the_hook() -> void:
	for pace in [1, 2, 3]:
		for way in WAYS:
			for is_pulled in [true, false]:
				for wagon in [1, 3, 5]:
					var hands := _line_with("crane")
					hands.trains.wants_wagon = func(_id, _train, other): return other == wagon
					var train := _train(hands, Vector2(10.5 if way > 0 else 33.5, 0.5), 5, pace, way, is_pulled)
					var what := "wagon %d of 5 at step %d, way %d, engine ahead %s" % [wagon, pace, way, is_pulled]
					check.yes(_until(hands, func(): return train.stops_for > 0) < 30, what + " stops")
					check.yes(absf(hands.trains.cars(train)[wagon].origin.x - 21.5) < 0.01, "%s stands below the hook, at %s" % [what, hands.trains.cars(train)[wagon].origin.x])
					check.same(_stops(hands, train, 8).size(), 1, what + " stops once")

func _not_wanted() -> void:
	var hands := _line_with("crane")
	var train := _train(hands, Vector2(10.5, 0.5), 5)
	check.same(_stops(hands, train, 15), [], "a train from which a crane wants nothing drives through")
	check.yes(_ends(hands, train).x > 24, "to the other side")

func _behind_a_crane() -> void:
	for crashes in [false, true]:
		for pace in [1, 2]:
			for wagon in [1, 3]:
				var hands := _line_with("crane")
				hands.trains.let_crash(crashes)
				hands.trains.wants_wagon = func(_id, train, other): return train.color == 1 and other == wagon
				var first := _train(hands, Vector2(15, 0.5), 3, 2)
				first.color = 1
				var other := _train(hands, Vector2(9.5, 0.5), 2, pace)
				other.color = 2
				var was := other.way
				var turned := false
				for i in roundi(20 / STEP):
					hands.trains.advance(STEP)
					turned = turned or other.way != was
				check.same([turned, hands.trains.crashes_version, _ends(hands, other).x > 23], [false, 0, true], "one at step %d waits behind a train that stands below a crane with wagon %d, crashes %s" % [pace, wagon, crashes])

## A road goes over the track this far behind a shed or a crane, where cars drive round and round.
func _cars_behind() -> void:
	for kind in ["shed", "crane"]:
		for stops in [true, false]:
			for away in [0, 1, 3]:
				for pace in [1, 2, 3]:
					var hands := _line_with(kind)
					hands.trains.wants_wagon = func(_id, _train, wagon): return stops and wagon == 2
					Roads.draw(hands, [Vector2i(23 + away, -5), Vector2i(23 + away, 5)])
					Roads.draw(hands, [Vector2i(23 + away, -5), Vector2i(30, -5), Vector2i(30, -8), Vector2i(23 + away, -8), Vector2i(23 + away, -5)])
					for y in [-4, -2, 2, 4]:
						hands.layout.put("car", Vector2i(23 + away, y), 1 if y < 0 else 3)
					var train := _train(hands, Vector2(6.5, 0.5), 2, pace)
					var wrong := {"hit": 0, "held": 0}
					var is_tapped := false
					for i in roundi(40 / STEP):
						hands.trains.advance(STEP)
						hands.cars.advance(STEP)
						if kind == "shed" and not stops and train.stops_for > 0 and train.stops_for < 7 and not is_tapped:
							is_tapped = true
							hands.trains.end_stop(train)
						var cars := hands.trains.cars(train)
						for car in hands.layout.cars.values():
							wrong.hit += int(cars.any(func(place): return Watch._outlines_meet(place, Trains.CAR_SIZE, car.place(), preload("res://lanes.gd").CAR)))
						wrong.held += int(train.is_at_gate and train.waits > 0 and not is_tapped)
					check.same(wrong, {"hit": 0, "held": 0}, "no car is on a crossing %d cells behind a %s when a train at step %d comes, stops %s" % [away, kind, pace, stops])

## Two trains on a loop with a shed, with crashes on: the one that follows never turns round, so it cannot meet the one that wakes.
func _loop() -> void:
	for crashes in [false, true]:
		var hands := Hands.new()
		tables.append(hands)
		for piece in [["curve", 14, 0, 0], ["curve", 15, 9, 1], ["curve", 1, 10, 2], ["curve", 0, 1, 3], ["shed", 7, 0, 0]]:
			hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
		for x in range(2, 14):
			hands.layout.put("straight", Vector2i(x, 0), 0)
			hands.layout.put("straight", Vector2i(x, 10), 0)
		for y in range(2, 9):
			hands.layout.put("straight", Vector2i(0, y), 1)
			hands.layout.put("straight", Vector2i(15, y), 1)
		hands.trains.let_crash(crashes)
		var some := [_train(hands, Vector2(4, 0.5)), _train(hands, Vector2(10, 10.5), 2, 2, -1)]
		var ways := some.map(func(train): return train.way)
		_drive_on(hands, 300)
		check.same([hands.trains.crashes_version, some.map(func(train): return train.way)], [0, ways], "two trains go round through the shed for five minutes, crashes %s" % crashes)
		check.yes(some.all(func(train): return absf(train.gone) > 150), "and both get far, %s" % [some.map(func(train): return train.gone)])

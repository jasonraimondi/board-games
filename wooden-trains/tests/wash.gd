extends "res://tests/stops.gd"

## Trains that drive through a wash: how fast, who waits behind them, what the lamps and the cars of a crossing behind it do, and that
## nothing is lost in it. It lies from x = 20 to 23.

func _run() -> void:
	seed(3)
	_speeds()
	_arrivals()
	_lamps_behind()
	_cars_behind_a_wash()
	_followers_in_a_line()
	_long_one_ahead()
	_from_the_front()
	_turned_in_the_wash()
	_stopped_in_the_wash()
	_file()
	_brushes()
	_round_and_round()
	tables.map(func(hands): hands.trains.clear())
	check.finish(self, "Wash")

func _is_in(hands: Hands, train: Trains.Train) -> bool:
	return _ends(hands, train).y > 20 and _ends(hands, train).x < 23

func _speeds() -> void:
	for wagons in [0, 2, 5, 15]:
		for pace in [1, 2, 3]:
			for is_pulled in [true, false]:
				var hands := _line_with("wash", 70)
				var train := _train(hands, Vector2(9, 0.5), wagons, pace, 1, is_pulled)
				var inside := 0.0
				var fastest := 0.0
				var slowest := INF
				while _ends(hands, train).x < 23:
					var before := hands.trains.cars(train)[0].origin.x
					hands.trains.advance(STEP)
					var speed := (hands.trains.cars(train)[0].origin.x - before) / STEP
					if _is_in(hands, train):
						inside += STEP
						slowest = minf(slowest, speed)
						if inside > 1:
							fastest = maxf(fastest, speed)
				check.yes(inside > 3 and fastest < 0.81 and slowest > 0.79, "a train with %d wagons at step %d, engine ahead %s, drives slowly through the wash and never stands: %s" % [wagons, pace, is_pulled, [inside, slowest, fastest]])
				_drive_on(hands, 2)
				check.yes(absf(train.speed - [0.0, 1.0, 2.0, 3.5][pace]) < 0.01, "and is as fast as before when it is out")

## What arrivals() says of a crossing behind the wash, from the first time to the moment in which the train is there.
func _arrivals() -> void:
	for away in range(7):
		for wagons in [0, 2, 15]:
			for pace in [1, 2, 3]:
				var hands := _line_with("wash")
				Roads.draw(hands, [Vector2i(23 + away, -3), Vector2i(23 + away, 3)])
				var crossing := hands.layout.owner_of(Vector2i(23 + away, 0))
				var train := _train(hands, Vector2(8, 0.5), wagons, pace)
				var said := []
				while _ends(hands, train).y < 23 + away:
					hands.trains.advance(STEP)
					said.append(hands.trains.arrivals().get(crossing, INF))
				var late := 0.0
				var early := 0.0
				for i in said.size():
					if said[i] < INF:
						var comes: float = (said.size() - 1 - i) * STEP
						late = maxf(late, said[i] - comes)
						early = maxf(early, comes - said[i])
				check.yes(late < 0.05 and early < 1, "a train with %d wagons at step %d comes to a crossing %d cells behind a wash when it is expected, at most %.2f s before it and %.2f after it" % [wagons, pace, away, late, early])

func _lamps_behind() -> void:
	for away in [0, 1, 3, 6]:
		for wagons in [0, 2, 15]:
			for pace in [1, 2, 3]:
				var blinks := []
				for kind in ["straight", "wash"]:
					var hands := _line_with(kind)
					Roads.draw(hands, [Vector2i(23 + away, -3), Vector2i(23 + away, 3)])
					var crossing := hands.layout.owner_of(Vector2i(23 + away, 0))
					var train := _train(hands, Vector2(8, 0.5), wagons, pace)
					var time := 0.0
					while _ends(hands, train).y < 23 + away:
						hands.trains.advance(STEP)
						hands.motion.advance(STEP)
						time += STEP if hands.motion.closed.has(crossing) else 0.0
					blinks.append(time)
				check.yes(blinks[1] > 1.5 and blinks[1] < blinks[0] + 0.5, "the lamps of a crossing %d cells behind a wash blink as long as without it before a train with %d wagons at step %d, found %s" % [away, wagons, pace, blinks])

func _cars_behind_a_wash() -> void:
	for away in [0, 1, 3]:
		for pace in [1, 2, 3]:
			var hands := _line_with("wash")
			Roads.draw(hands, [Vector2i(23 + away, -5), Vector2i(23 + away, 5)])
			Roads.draw(hands, [Vector2i(23 + away, -5), Vector2i(30, -5), Vector2i(30, -8), Vector2i(23 + away, -8), Vector2i(23 + away, -5)])
			for y in [-4, -2, 2, 4]:
				hands.layout.put("car", Vector2i(23 + away, y), 1 if y < 0 else 3)
			var train := _train(hands, Vector2(6.5, 0.5), 2, pace)
			var wrong := {"hit": 0, "held": 0}
			for i in roundi(40 / STEP):
				hands.trains.advance(STEP)
				hands.cars.advance(STEP)
				var cars := hands.trains.cars(train)
				for car in hands.layout.cars.values():
					wrong.hit += int(cars.any(func(place): return Watch._outlines_meet(place, Trains.CAR_SIZE, car.place(), preload("res://lanes.gd").CAR)))
				wrong.held += int(train.is_at_gate)
			check.same(wrong, {"hit": 0, "held": 0}, "no car is on a crossing %d cells behind a wash when a train at step %d comes" % [away, pace])

## Right behind, at every pair of steps in which the second one is not faster. A faster one runs into a slower one anyway.
func _followers_in_a_line() -> void:
	for crashes in [false, true]:
		for lead in [1, 2, 3]:
			for follow in range(1, lead + 1):
				for wagons in [0, 2, 6]:
					for gap in [1.1, 2.0, 4.0]:
						var hands := _line_with("wash", 90)
						hands.trains.let_crash(crashes)
						var first := _train(hands, Vector2(15, 0.5), wagons, lead)
						var back: float = _ends(hands, first).x - gap - 0.41
						if not hands.trains.landing(Vector2(back, 0.5), Trains.Train.new()):
							continue
						var second := _train(hands, Vector2(back, 0.5), 1, follow)
						first.speed = [0.0, 1.0, 2.0, 3.5][lead]
						second.speed = [0.0, 1.0, 2.0, 3.5][follow]
						var ways := [first.way, second.way]
						while not hands.trains.crashes_version and [first.way, second.way] == ways and _ends(hands, second).x < 24 and _ends(hands, first).y < 88:
							hands.trains.advance(STEP)
						check.same([hands.trains.crashes_version, [first.way, second.way]], [0, ways], "one at step %d crawls behind one with %d wagons at step %d through the wash, %s behind it, crashes %s" % [follow, wagons, lead, gap, crashes])

## The end of a long train takes some time to leave a long bridge while its front is in the wash.
func _long_one_ahead() -> void:
	for crashes in [false, true]:
		var hands := Hands.new()
		tables.append(hands)
		hands.layout.put("wash", Vector2i(20, 0), 0)
		hands.layout.put("long_bridge", Vector2i(13, 0), 0)
		for x in 60:
			hands.layout.put("straight", Vector2i(x, 0), 0)
		hands.trains.let_crash(crashes)
		var first := _train(hands, Vector2(15, 0.5), 4, 3)
		var second := _train(hands, Vector2(7, 0.5), 2, 3)
		var was := second.way
		var turned := false
		for i in roundi(25 / STEP):
			if hands.trains.crashes_version or _ends(hands, second).x > 23:
				break
			hands.trains.advance(STEP)
			turned = turned or second.way != was
		check.same([hands.trains.crashes_version, turned, _ends(hands, second).x > 23], [0, false, true], "one waits before a long bridge for one in the wash and does not turn back, crashes %s" % crashes)

func _from_the_front() -> void:
	for crashes in [false, true]:
		var hands := _line_with("wash")
		hands.trains.let_crash(crashes)
		var first := _train(hands, Vector2(15, 0.5), 5)
		var other := _train(hands, Vector2(32, 0.5), 2, 2, -1)
		_until(hands, func(): return hands.trains.crashes_version or first.way < 0 or other.way < 0 and _ends(hands, other).x > 33, 12)
		check.same(hands.trains.crashes_version > 0, crashes, "two that meet in a wash crash only with crashes on")

func _turned_in_the_wash() -> void:
	var hands := _line_with("wash")
	var train := _train(hands, Vector2(15, 0.5), 2, 3)
	_until(hands, func(): return _ends(hands, train).y > 22)
	hands.trains.reverse(train)
	var fastest := 0.0
	while _is_in(hands, train):
		fastest = maxf(fastest, train.speed)
		hands.trains.advance(STEP)
	check.yes(fastest < 0.81 and _ends(hands, train).y <= 20, "one that is sent back in the wash leaves it slowly where it came in, %s" % [[fastest, _ends(hands, train)]])

func _stopped_in_the_wash() -> void:
	var hands := _line_with("wash")
	var train := _train(hands, Vector2(15, 0.5))
	_until(hands, func(): return _ends(hands, train).y > 22)
	train.goes = false
	_drive_on(hands, 2)
	check.yes(train.speed == 0 and _is_in(hands, train), "one that is stopped stands in the wash")
	train.goes = true
	_drive_on(hands, 10)
	check.yes(not _is_in(hands, train) and train.speed > 1.9, "and drives on when it is started")

func _file() -> void:
	var hands := _line_with("wash")
	var train := _train(hands, Vector2(15, 0.5))
	train.kinds.assign([Trains.Stock.BOX, Trains.Stock.FLAT])
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "sheep"})
	_until(hands, func(): return _ends(hands, train).y > 22)
	var text := Saved.to_text(hands)
	var again := Saved.from_text(text)
	check.yes(again != null and again.trains.all.size() == 1, "a table with a train in a wash opens")
	if again == null:
		return
	tables.append(again)
	var same: Trains.Train = again.trains.all[0]
	check.same([same.goes, same.loads.values().map(func(load): return load.kind), _count(again, "sheep")], [false, ["sheep"], 0], "the train is parked in it, and its sheep is still on it")
	check.same(JSON.parse_string(text).pieces.filter(func(piece): return piece.kind == "wash").map(func(piece): return piece.keys()), [["id", "kind", "cell", "turn"]], "of the wash the file has the piece alone")
	same.goes = true
	_drive_on(again, 10)
	check.yes(not _is_in(again, same), "and it drives out")

func _watch(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		hands.trains.advance(STEP)
		hands.motion.advance(STEP)

func _brushes() -> void:
	for way in WAYS:
		var hands := _line_with("wash")
		var wash := hands.layout.owner_of(Vector2i(20, 0))
		var motion := hands.motion
		var train := _train(hands, Vector2(15 if way > 0 else 28, 0.5), 2, 2, way)
		_watch(hands, 0.5)
		check.same([motion.washing, motion.scrubs, motion.soapy], [{}, {}, {}], "the brushes of an empty wash stand still")
		while not _is_in(hands, train):
			_watch(hands, STEP)
		_watch(hands, 2)
		var turned: float = motion.scrubs.get(wash, 0.0)
		_watch(hands, 0.1)
		check.yes(motion.washing.has(wash) and motion.scrubs[wash] != turned, "they turn while a train drives in it")
		check.same(motion.soapy[train], {0 if way > 0 else 2: true}, "foam is on the first car, and not yet on what has not come to the brushes, way %d" % way)
		train.goes = false
		_watch(hands, 1)
		turned = motion.scrubs[wash]
		_watch(hands, 1)
		check.same([motion.washing, motion.scrubs[wash]], [{}, turned], "and stand still while the train stands")
		train.goes = true
		while _is_in(hands, train):
			_watch(hands, STEP)
		_watch(hands, 0.5)
		check.same([motion.washing, motion.soapy, motion.shines[train].has(2)], [{}, {}, true], "behind the wash the cars sparkle and have no foam")
		_watch(hands, 4)
		check.same(motion.shines, {}, "for a few seconds")

## Three trains on a loop with a wash, a shed and a station, for ten minutes.
func _round_and_round() -> void:
	for crashes in [false, true]:
		var hands := Hands.new()
		tables.append(hands)
		for piece in [["curve", 14, 0, 0], ["curve", 15, 9, 1], ["curve", 1, 10, 2], ["curve", 0, 1, 3], ["wash", 4, 0, 0], ["station", 9, 10, 0], ["shed", 4, 10, 0]]:
			hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
		for x in range(2, 14):
			hands.layout.put("straight", Vector2i(x, 0), 0)
			hands.layout.put("straight", Vector2i(x, 10), 0)
		for y in range(2, 9):
			hands.layout.put("straight", Vector2i(0, y), 1)
			hands.layout.put("straight", Vector2i(15, y), 1)
		hands.trains.let_crash(crashes)
		var some := []
		for at in [Vector2(3, 0.5), Vector2(12, 0.5), Vector2(13, 10.5)]:
			some.append(_train(hands, at, 2, 2, 1 if at.y < 5 else -1))
		var ways := some.map(func(train): return train.way)
		_drive_on(hands, 600)
		check.same([hands.trains.crashes_version, some.map(func(train): return train.way)], [0, ways], "three trains go round for ten minutes, crashes %s" % crashes)
		check.yes(some.all(func(train): return absf(train.gone) > 300), "and all get far, %s" % [some.map(func(train): return train.gone)])

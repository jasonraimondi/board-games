extends "res://tests/cranes.gd"

## The train that comes for a wreck after a crash: when it comes and when not, where it puts the wreck back, and what it leaves alone.
## All is judged by where the cars are.

const Fences := preload("res://tests/fences.gd")
const Traffic := preload("res://tests/traffic.gd")
const TABLES := ["full-table-f16b131", "table-073bded", "table-0a849a4", "table-18ff237", "table-1ec1f6d", "table-3214462", "table-3498c14", "table-4a7c467", "table-4c15113",
	"table-a3dd48c", "table-d18bcc8", "table-f16b131", "table-f541bd6", "table-fe38ab3", "everything-a7e4d87", "engines-a7e4d87", "wagons-60542fd", "water-48e76e8"]

func _run() -> void:
	seed(5)
	_comes_by_itself()
	_from_both_sides()
	_every_length()
	_crashes_off()
	_switched_off_in_the_middle()
	_finger_beside_it()
	_put_back_by_hand()
	_no_track()
	_short_track()
	_track_is_taken()
	_table_is_cleared()
	_lost_its_track()
	_waits_before_it()
	_on_a_crossing()
	_gates()
	_among_fences()
	_tapped_too_early()
	_two_wrecks()
	_eight_trains()
	_cargo()
	_cargo_beside_a_finger()
	_cargo_of_an_older_crash()
	_low_bridge()
	_saved_in_between()
	_interrupted()
	_all_tables()
	_on_the_screen()
	tables.map(func(hands): hands.trains.clear())
	check.finish(self, "Rescue")

func _tick(hands: Hands, pointers := []) -> void:
	hands.trains.advance(STEP)
	hands.rescue.advance(STEP, pointers)

func _wait(hands: Hands, seconds: float, pointers := []) -> void:
	for i in roundi(seconds / STEP):
		_tick(hands, pointers)

func _until(hands: Hands, done: Callable, most := 60.0, pointers := []) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		_tick(hands, pointers)
	return INF

static func _is_there(hands: Hands) -> bool:
	return not hands.rescue.cars.is_empty()

## With crashes on, a line of straights along row 0.
func _straight(from := 0, to := 40) -> Hands:
	var hands := Hands.new()
	tables.append(hands)
	hands.trains.let_crash(true)
	for x in range(from, to):
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

## A train that has hit another one from behind. The other one is taken away.
func _wreck(hands: Hands, at: Vector2, kinds := [BOX, FLAT]) -> Trains.Train:
	var train := _flats(hands, at, kinds)
	var other := _train(hands, at + Vector2(train.length() / 2 + 1.6, 0), 0)
	other.goes = false
	_until(hands, func(): return train in hands.trains.loose, 5)
	check.same(hands.trains.loose.size(), 2, "two trains crash")
	hands.trains.remove(other)
	return train

static func _describe(train: Trains.Train) -> Array:
	return [train.color, train.engine, train.wagons, range(1, train.wagons + 1).map(train.kind), train.goes]

func _comes_by_itself() -> void:
	var hands := _straight()
	var wreck := _wreck(hands, Vector2(15, 0.5))
	wreck.pace = 3
	var wanted := _describe(wreck)
	var comes := _until(hands, _is_there.bind(hands))
	check.yes(comes > 19.8 and comes < 20.2, "20 seconds after a crash the rescue train is there, found %.2f" % comes)
	check.yes(hands.rescue.cars[1].origin.distance_to(Vector2(wreck.fell_from[1].origin)) < 8, "near by")
	check.same([hands.trains.all, hands.trains.loose], [[] as Array[Trains.Train], [wreck] as Array[Trains.Train]], "it is none of the trains of the table")
	var from := hands.rescue.cars[1].origin
	var back := _until(hands, func(): return hands.trains.all.size() == 1)
	var train := hands.trains.all[0]
	check.same([hands.trains.loose.size(), _describe(train), train.pace], [0, wanted, 3], "the same train is back on the track and parked")
	check.yes(absf(hands.rescue.cars[1].origin.distance_to(from) - 3) < 0.05, "the rescue train has rolled three cells to it, found %.2f" % hands.rescue.cars[1].origin.distance_to(from))
	var nearest: float = hands.trains.cars(train).map(func(car): return car.origin.distance_to(hands.rescue.cars[1].origin)).min()
	check.yes(absf(nearest - 1.12) < 0.01, "and stands right beside it, with %.2f between the middles of the cars" % nearest)
	var rests := _until(hands, func(): return hands.rescue.in_air(train).is_empty())
	check.yes(comes + back + rests < 30, "after %.1f seconds all cars stand on the track" % (comes + back + rests))
	_until(hands, func(): return not _is_there(hands))
	_until(hands, func(): return not hands.rescue.is_at_work())
	check.same([hands.layout.guarded, hands.trains.held, hands.trains.all.size()], [{}, null, 1], "then it is gone, and the track is open")
	check.same(_until(hands, _is_there.bind(hands), 60), INF, "it comes only once")

## The nearest free side is where there is room.
func _from_both_sides() -> void:
	for row in [[-20, 20], [10, 50]]:
		var hands := _straight(row[0], row[1])
		_wreck(hands, Vector2(14, 0.5))
		_until(hands, _is_there.bind(hands))
		var to_right := hands.rescue.cars[0].origin.x > hands.rescue.cars[1].origin.x
		_until(hands, func(): return hands.trains.all.size() == 1)
		var is_right := hands.rescue.cars[1].origin.x > hands.trains.cars(hands.trains.all[0])[0].origin.x
		check.same(to_right, is_right, "its crane is nearer to the wreck than its engine, on a line from %d to %d" % row)

func _every_length() -> void:
	for wagons in [0, 1, 2, 7, 15]:
		for is_first in [true, false]:
			var hands := _straight(0, 60) if is_first else _straight(14 - wagons, 60)
			var kinds := range(wagons).map(func(i): return [BOX, FLAT][i % 2])
			_wreck(hands, Vector2(24, 0.5), kinds)
			var took := _until(hands, func(): return hands.trains.all.size() == 1)
			check.yes(took < 24, "a train with %d wagons is back" % wagons)
			var train := hands.trains.all[0]
			var highest := 0.0
			var jumps := 0
			var last := hands.rescue.in_air(train).map(func(car): return car[0].origin)
			while hands.rescue.in_air(train):
				_tick(hands)
				var now := hands.rescue.in_air(train)
				for car in now.size():
					highest = maxf(highest, now[car][2])
					jumps += int(now[car][0].origin.distance_to(last[car]) > 0.5)
				last = now.map(func(car): return car[0].origin) if now else last
			check.same(jumps, 0, "no car of it jumps in the picture")
			check.yes(last.size() == wagons + 1 and range(wagons + 1).all(func(car): return last[car].distance_to(hands.trains.cars(train)[car].origin) < 0.05), "and each ends on its place on the track")
			check.yes(highest > 0.25, "after it was in the air")

func _crashes_off() -> void:
	var hands := _straight()
	_wreck(hands, Vector2(15, 0.5))
	_wait(hands, 10)
	hands.trains.let_crash(false)
	check.same(_until(hands, _is_there.bind(hands)), INF, "with crashes off, no rescue train comes")
	hands.trains.let_crash(true)
	var comes := _until(hands, _is_there.bind(hands))
	check.yes(comes > 19.8 and comes < 20.2, "20 seconds after they are on again it does")

func _switched_off_in_the_middle() -> void:
	for after in [1.0, 4.0]:
		var hands := _straight()
		_wreck(hands, Vector2(15, 0.5))
		_until(hands, _is_there.bind(hands))
		_wait(hands, after)
		hands.trains.let_crash(false)
		_until(hands, func(): return not hands.rescue.is_at_work())
		check.same([hands.trains.all.size(), hands.trains.loose.size(), hands.layout.guarded], [1, 0, {}], "a rescue that began %.0f s before crashes go off is finished" % after)

func _finger_beside_it() -> void:
	var hands := _straight()
	var wreck := _wreck(hands, Vector2(15, 0.5))
	var beside := [wreck.stands[2].origin + Vector2(0.3, 0.3)]
	_wait(hands, 15)
	_wait(hands, 1, beside)
	var comes := _until(hands, _is_there.bind(hands))
	check.yes(comes > 19.8 and comes < 20.2, "a finger on the wreck begins the 20 seconds again, found %.2f" % comes)
	_wait(hands, 1)
	var stood := hands.rescue.cars.duplicate()
	_wait(hands, 30, beside)
	check.same([hands.rescue.cars, hands.trains.loose.size()], [stood, 1], "the rescue train stands still as long as a finger is there")
	_wait(hands, 1, [wreck.stands[2].origin + Vector2(0, 5)])
	check.yes(hands.rescue.cars[1].origin.distance_to(stood[1].origin) > 0.5, "but not for one elsewhere")
	_until(hands, func(): return hands.trains.all.size() == 1)
	_wait(hands, 1.5)
	var train := hands.trains.all[0]
	var hanging := hands.rescue.in_air(train)
	_wait(hands, 30, [hanging[0][0].origin])
	check.same(hands.rescue.in_air(train), hanging, "also while a car hangs on its hook")
	check.yes(_until(hands, func(): return not hands.rescue.is_at_work()) < 10, "then it finishes")

## Takes the train that has a car here, and returns whether it is in the hand.
func _take(hands: Hands, at: Vector2) -> bool:
	hands.down(1, at)
	hands.move(1, at + Vector2(0, 2))
	return hands.carried.has(1)

func _put_back_by_hand() -> void:
	for after in [5.0, 21.0, 24.0]:
		var hands := _straight()
		var wreck := _wreck(hands, Vector2(15, 0.5))
		_wait(hands, after)
		var is_lifted := hands.trains.all.size() == 1
		var where := hands.trains.cars(hands.trains.all[0])[1].origin if is_lifted else wreck.stands[1].origin
		check.same([_is_there(hands), is_lifted], [after > 20, after == 24], "%.0f s after the crash" % after)
		check.yes(_take(hands, where), "a finger takes the wreck")
		_tick(hands, [where])
		check.same([_is_there(hands), hands.layout.guarded], [false, {}], "the rescue train is gone, and its track is open")
		_wait(hands, 30)
		check.same(_is_there(hands), false, "and does not come while the finger holds the train")
		hands.up(1, Vector2(15, 0.5))
		check.same([hands.trains.all.size(), hands.trains.loose.size()], [1, 0], "the finger puts it back in the same place")
		check.same(_until(hands, _is_there.bind(hands)), INF, "and it is left alone")

func _no_track() -> void:
	var hands := _straight()
	_wreck(hands, Vector2(15, 0.5))
	for id in hands.layout.pieces.keys():
		if hands.layout.pieces[id].cell.x in range(4, 27):
			hands.layout.take(id)
	check.same(_until(hands, _is_there.bind(hands)), INF, "without track within 8 cells no rescue train comes")
	for x in range(10, 24):
		hands.layout.put("straight", Vector2i(x, 3), 0)
	check.yes(_until(hands, _is_there.bind(hands)) < 2.1, "on new track it comes soon")
	_until(hands, func(): return hands.trains.all.size() == 1)
	check.same(hands.trains.cars(hands.trains.all[0]).map(func(car): return car.origin.y), [3.5, 3.5, 3.5], "and puts the train there")

## The wreck is 2.7 cells long, and the rescue train needs 1.76, with 0.3 between them and 0.19 behind it.
func _short_track() -> void:
	for it in [[9, 3.0], [7, 2.0], [6, 1.0], [5, 0.0], [4, INF]]:
		var hands := _straight()
		_wreck(hands, Vector2(15, 0.5))
		for id in hands.layout.pieces.keys():
			if hands.layout.pieces[id].cell.x not in range(12, 12 + it[0]):
				hands.layout.take(id)
		var what := "on %d cells of track" % it[0]
		if _until(hands, _is_there.bind(hands), 40) == INF:
			check.same(INF, it[1], what + " nothing comes")
			continue
		var from := hands.rescue.cars[1].origin
		_until(hands, func(): return hands.trains.all.size() == 1)
		var rolled := hands.rescue.cars[1].origin.distance_to(from)
		check.yes(absf(rolled - it[1]) < 0.1, what + " it rolls %.2f cells" % rolled)
		var closed := _until(hands, func(): return not hands.rescue.is_at_work())
		check.yes(closed > 4.9, "the track stays closed for 5 seconds after the lift began, found %.2f" % closed)
		check.same([hands.trains.all.size(), hands.layout.guarded], [1, {}], "and the train is back")

func _track_is_taken() -> void:
	for after in [1.0, 4.0]:
		var hands := _straight()
		var wreck := _wreck(hands, Vector2(15, 0.5))
		_until(hands, _is_there.bind(hands))
		_wait(hands, after)
		var is_lifted := hands.trains.all.size() == 1
		check.same(is_lifted, after == 4, "%.0f s after it came" % after)
		hands._pick_up(1, hands.layout.owner_of(Vector2i(hands.rescue.cars[0].origin.floor())), Vector2(0, 9))
		_tick(hands)
		check.same([_is_there(hands), hands.layout.guarded, hands.trains.held], [false, {}, null], "someone takes the track below the rescue train, and it is gone")
		hands.cancel(1)
		if is_lifted:
			check.same([hands.trains.all.size(), hands.rescue.in_air(hands.trains.all[0])], [1, []], "the train that it had lifted stays on the track")
			continue
		check.same(hands.trains.loose, [wreck] as Array[Trains.Train], "the wreck still lies there")
		var comes := _until(hands, _is_there.bind(hands))
		check.yes(comes > 19.8 and comes < 20.2, "and it comes again after 20 seconds, found %.2f" % comes)

func _table_is_cleared() -> void:
	var hands := _straight()
	_wreck(hands, Vector2(15, 0.5))
	_until(hands, _is_there.bind(hands))
	hands.clear()
	check.same([_is_there(hands), hands.rescue.is_at_work()], [false, false], "with the table cleared it is gone at once")

func _lost_its_track() -> void:
	var hands := _straight()
	var train := _train(hands, Vector2(15, 0.5))
	_wait(hands, 1)
	var at := hands.trains.cars(train)[1].origin
	hands._pick_up(1, hands.layout.owner_of(Vector2i(at.floor())), at)
	hands.cancel(1)
	check.same([hands.trains.loose, _until(hands, _is_there.bind(hands))], [[train] as Array[Trains.Train], INF], "nobody comes for a train whose track was taken away")

func _waits_before_it() -> void:
	for crashes in [true, false]:
		for way in [1, -1]:
			var hands := _straight(-30, 70)
			_wreck(hands, Vector2(20, 0.5))
			_until(hands, _is_there.bind(hands))
			hands.trains.let_crash(crashes)
			var closed := hands.layout.guarded.keys().map(func(id): return float(hands.layout.pieces[id].cell.x))
			var other := _train(hands, Vector2(closed.min() - 9 if way > 0 else closed.max() + 10, 0.5), 2, 3, way)
			var stands := 0.0
			var furthest := -INF
			var version := hands.trains.crashes_version
			while hands.rescue.is_at_work():
				_tick(hands)
				stands += STEP * int(other.speed == 0)
				if hands.rescue.is_at_work():
					furthest = maxf(furthest, hands.trains.cars(other).map(func(car): return car.origin.x * way).max())
			var edge: float = closed.min() if way > 0 else -closed.max() - 1
			check.yes(furthest + 0.41 < edge + 0.01 and furthest + 0.41 > edge - 0.3 and stands > 2, "a train that comes stands before the closed track, crashes %s, way %d, found %.2f at %.2f for %.1f s" % [crashes, way, furthest + 0.41, edge, stands])
			check.same(hands.trains.crashes_version, version, "and hits nothing")

## The train on the other track of a crossing waits too, a road over the track is closed, and boats and turntables stay.
func _on_a_crossing() -> void:
	var hands := _straight()
	for y in range(-12, 13):
		for x in [17, 20]:
			if y != 0 or x == 17:
				hands.layout.put("straight", Vector2i(x, y), 1)
	for y in range(-3, 4):
		hands.layout.put("street", Vector2i(19, y), 1, hands.layout._last_id + 1, 10)
	_wreck(hands, Vector2(15, 0.5))
	_until(hands, _is_there.bind(hands))
	var closed := hands.layout.guarded.keys().map(func(id): return hands.layout.pieces[id].cell)
	var is_over := closed.filter(func(cell): return cell == Vector2i(17, 0))
	check.same(is_over.size(), 1, "the closed track goes over a crossing")
	check.yes(hands.layout.is_in_use(hands.layout.track_across(Vector2i(19, 0))), "cars wait at the road over it")
	var other := _train(hands, Vector2(17.5, -6), 2, 2)
	other.way = 1 if hands.trains.cars(other)[0].x.y > 0 else -1
	var nearest := INF
	while hands.rescue.is_at_work():
		_tick(hands)
		if hands.rescue.is_at_work():
			for car in hands.trains.cars(other):
				nearest = minf(nearest, absf(car.origin.y - 0.5))
	check.yes(nearest > 0.9 and nearest < 1.5, "a train on the crossing track waits before the crossing, found %.2f" % nearest)
	check.same([hands.trains.loose.size(), hands.trains.all.size()], [0, 2], "and the rescue is finished meanwhile")

func _gates() -> void:
	var hands := _straight(0, 20)
	hands.layout.put("turntable", Vector2i(20, 0), 0)
	var table := hands.layout.find("turntable")
	for x in range(23, 40):
		hands.layout.put("straight", Vector2i(x, 0), 0)
	_wreck(hands, Vector2(21.5, 0.5), [BOX])
	_until(hands, _is_there.bind(hands))
	check.yes(hands.layout.is_barred(table), "a wreck on a turntable is put back there")
	hands.layout.wishes[table] = true
	var turned := 0
	while hands.rescue.is_at_work():
		_tick(hands)
		turned += int(hands.layout.moves.has(table) and hands.rescue.is_at_work())
	check.same(turned, 0, "it does not turn below the rescue train")
	_wait(hands, 0.1)
	check.yes(hands.layout.moves.has(table), "but afterwards")
	var line := _straight(0, 20)
	line.layout.put("turntable", Vector2i(20, 0), 1)
	_wreck(line, Vector2(15, 0.5))
	_until(line, _is_there.bind(line))
	check.same(line.layout.is_barred(line.layout.find("turntable")), false, "one that lies across is the end of the track")

## Fences cross the track at every second cell and run beside it, with a gate that someone put there. A cow walks in a field.
func _among_fences() -> void:
	var hands := _straight()
	for x in range(1, 40, 2):
		Fences.draw(hands, [Vector2(x + 0.5, -1.5), Vector2(x + 0.5, 2.5)])
	Fences.draw(hands, [Vector2(0.5, 2.5), Vector2(39.5, 2.5)])
	Fences.bring(hands, Vector2(14.5, 2.5))
	check.same(Fences.gates(hands), [[Vector2i(14, 2), 0, 0]], "there is a gate beside the track")
	var before := Fences.lying(hands)
	var wreck := _wreck(hands, Vector2(15, 0.5))
	var wanted := _describe(wreck)
	var shut := 0
	var was_there := false
	for i in roundi(60 / STEP):
		_tick(hands)
		hands.motion.advance(STEP)
		var places := hands.rescue.cars.map(func(car): return car.origin)
		was_there = was_there or places.size() == 2
		for at in places:
			var gate := hands.layout.fence_at(Vector2i(at.floor()))
			shut += int(gate > 0 and hands.motion.gates.open[gate] < 1)
	check.same([was_there, hands.trains.loose.size(), hands.trains.all.map(_describe)], [true, 0, [wanted]], "the rescue train puts a wreck among fences back on the track")
	check.yes(shut < 0.5 / STEP * 2, "the gates on its track stand open for it, but for the half second in which they swing, found %d" % shut)
	check.same(hands.motion.gates.open.values().count(1.0) < 6, true, "and those elsewhere are shut")
	check.same([hands.layout.guarded, Fences.lying(hands)], [{}, before], "and every fence and gate is as before")

func _tapped_too_early() -> void:
	for is_turned in [false, true]:
		var hands := _straight(-20, 60)
		_wreck(hands, Vector2(15, 0.5))
		_until(hands, func(): return hands.trains.all.size() == 1)
		_wait(hands, 1)
		var train := hands.trains.all[0]
		if is_turned:
			hands.trains.reverse(train)
		var stood := hands.trains.cars(train)
		hands.down(1, stood[1].origin)
		hands.up(1, stood[1].origin)
		check.same(train.goes, true, "a tap on the train that hangs there starts it")
		_until(hands, func(): return not _is_there(hands) or hands.trains.cars(train) != stood)
		check.same([_is_there(hands), hands.trains.cars(train)], [false, stood], "but it stands still until the rescue train has gone, turned %s" % is_turned)
		_until(hands, func(): return not hands.rescue.is_at_work())
		_wait(hands, 2)
		check.yes(hands.trains.cars(train)[0].origin.distance_to(stood[0].origin) > 1, "and then it drives")
	var other := _straight()
	_wreck(other, Vector2(15, 0.5))
	_until(other, func(): return other.trains.all.size() == 1)
	check.same(other.trains.has_room_for_wagon(other.trains.all[0]), false, "it gets no more wagons before that")

func _two_wrecks() -> void:
	var hands := _straight(-20, 60)
	var left := _train(hands, Vector2(10, 0.5))
	var right := _train(hands, Vector2(25, 0.5), 2, 2, -1)
	_until(hands, func(): return hands.trains.loose.size() == 2)
	var took := _until(hands, func(): return hands.trains.all.size() == 2)
	check.yes(took > 25 and took < 40, "after a crash of two trains both are back in %.1f seconds" % took)
	check.same(hands.trains.all.map(func(train): return train.color), [left.color, right.color], "one after the other")
	var apart := INF
	for car in hands.trains.cars(hands.trains.all[0]):
		for other in hands.trains.cars(hands.trains.all[1]):
			apart = minf(apart, car.origin.distance_to(other.origin))
	check.yes(apart > 0.95, "and apart from each other, found %.2f" % apart)

func _eight_trains() -> void:
	var hands := _straight(-20, 80)
	for i in 8:
		var train := _train(hands, Vector2(i * 8, 0.5), 1, 2, 1 if i < 1 else -1)
		train.goes = i < 2
	check.same([hands.trains.all.size(), hands.next_color()], [8, -1], "eight trains are on the table")
	_until(hands, func(): return hands.trains.loose.size() == 2)
	_until(hands, _is_there.bind(hands))
	check.yes(_is_there(hands), "and the rescue train comes too")
	_until(hands, func(): return hands.trains.loose.is_empty())
	var colors := hands.trains.all.map(func(train): return train.color)
	colors.sort()
	check.same(colors, [0, 1, 2, 3, 4, 5, 6, 7], "each train has its color again")

## The places of the things that rode: a pig, a truck and a boy on flat wagons. The boy got on by himself.
func _loaded() -> Hands:
	var hands := _straight()
	var train := _flats(hands, Vector2(15, 0.5), [FLAT, FLAT, FLAT])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "pig"})
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "truck"})
	hands.trains.put_on(train, Vector2i(3, 0), {"kind": "boy", "rides": true})
	var other := _train(hands, Vector2(19, 0.5), 0)
	other.goes = false
	_until(hands, func(): return train in hands.trains.loose, 5)
	hands.trains.remove(other)
	check.same([_toys(hands), train.loads], [["boy", "pig", "truck"], {}], "all that rode fell on the floor")
	return hands

func _after_rescue(hands: Hands) -> Dictionary:
	_until(hands, func(): return hands.trains.all.size() == 1)
	_until(hands, func(): return not hands.rescue.is_at_work())
	check.same(_toys(hands), ["boy", "pig", "truck"], "each is there once")
	var found := {}
	for place in hands.trains.all[0].loads:
		found[place.x] = hands.trains.all[0].loads[place].kind
	return found

func _cargo() -> void:
	check.same(_after_rescue(_loaded()), {1: "pig", 2: "truck"}, "cargo goes back onto its wagon, and who got on by himself stays on the floor")
	var hands := _loaded()
	hands.layout.turn(_find_toy(hands, "pig"))
	check.same(_after_rescue(hands), {2: "truck"}, "a pig that someone tapped stays")
	hands = _loaded()
	var truck := _find_toy(hands, "truck")
	hands._pick_up(1, truck, _place(hands, "truck"))
	hands.held[1].at = Vector2(15.5, 6.5)
	hands.up(1, Vector2(15.5, 6.5))
	check.same(_after_rescue(hands), {1: "pig"}, "and so does a truck that someone moved")
	hands = _loaded()
	_until(hands, _is_there.bind(hands))
	hands.trains.put_on(hands.trains.loose[0], Vector2i(1, 0), {"kind": "cow"})
	hands.layout.take(_find_toy(hands, "boy"))
	_until(hands, func(): return hands.trains.all.size() == 1)
	_until(hands, func(): return not hands.rescue.is_at_work())
	check.same([_toys(hands), hands.trains.all[0].loads[Vector2i(1, 0)].kind], [["cow", "pig", "truck"], "cow"], "what someone put on the wreck stays on it")

func _cargo_beside_a_finger() -> void:
	var hands := _loaded()
	_until(hands, _is_lifted.bind(hands))
	var truck := _place(hands, "truck")
	var finger := truck + Vector2(0, 1.1 if truck.y > 0.5 else -1.1)
	_until(hands, func(): return not hands.rescue.is_at_work(), 60, [finger])
	check.same([hands.rescue.is_at_work(), hands.trains.all[0].loads.keys(), _place(hands, "truck")], [false, [Vector2i(1, 0)], truck], "the truck beside a finger stays, and the pig goes back")

static func _is_lifted(hands: Hands) -> bool:
	return hands.trains.all.size() == 1

func _cargo_of_an_older_crash() -> void:
	var hands := _loaded()
	_until(hands, _is_lifted.bind(hands))
	var train := hands.trains.all[0]
	var truck := _place(hands, "truck")
	var below := hands.layout.guarded.keys().filter(func(id): return not hands.layout.busy.has(id))
	var at := Vector2(hands.layout.pieces[below[0]].cell) + Vector2(0.5, 0.5)
	hands._pick_up(1, below[0], at)
	_tick(hands)
	hands.cancel(1)
	check.same([hands.rescue.is_at_work(), train.loads, _place(hands, "truck")], [false, {}, truck], "a rescue that loses its track leaves the cargo on the floor")
	var other := _train(hands, Vector2(32, 0.5), 0)
	other.goes = false
	train.goes = true
	_until(hands, func(): return train in hands.trains.loose)
	hands.trains.remove(other)
	check.yes(train.stands[0].origin.x > truck.x + 8, "the train crashes again far away")
	_until(hands, _is_lifted.bind(hands))
	_until(hands, func(): return not hands.rescue.is_at_work())
	check.same([hands.trains.all.size(), hands.trains.all[0].loads, _place(hands, "truck")], [1, {}, truck], "and the truck does not fly to it")

func _low_bridge() -> void:
	var hands := _straight()
	var wreck := _wreck(hands, Vector2(15, 0.5))
	_until(hands, _is_there.bind(hands))
	var under: Vector2i = hands.layout.pieces[hands.rescue._path.back().x].cell
	check.yes(wreck.stands[0].origin.distance_to(Vector2(under)) > 2, "the rescue train comes from further away")
	hands.clear()
	hands = _straight()
	for y in range(-3, 4):
		hands.layout.put("water", Vector2i(under.x, y), 0)
	_wreck(hands, Vector2(15, 0.5))
	var before := hands.boats.bridges.soonest(under)
	_until(hands, _is_there.bind(hands))
	var closed := hands.layout.guarded.has(hands.layout.over_water(under))
	check.same([before, closed, hands.boats.bridges.soonest(under)], [Vector2(INF, INF), true, Vector2.ZERO], "a low bridge on its way counts as used")
	_until(hands, _is_lifted.bind(hands))
	hands.trains.remove(hands.trains.all[0])
	_tick(hands)
	check.same(hands.boats.bridges.soonest(under), Vector2(INF, INF), "and opens again after it")

func _saved_in_between() -> void:
	for after in [0.0, 1.5, 3.0, 5.0, 6.5, 8.0]:
		var hands := _loaded()
		_until(hands, _is_there.bind(hands))
		_wait(hands, after)
		var text := Saved.to_text(hands)
		var again := Saved.from_text(text)
		check.yes(again != null, "a table that was saved %.1f s after the rescue train came opens" % after)
		if again == null:
			continue
		tables.append(again)
		again.trains.let_crash(true)
		check.same([_toys(again), again.trains.all.size() + again.trains.loose.size(), again.layout.guarded], [["boy", "pig", "truck"], 1, {}], "with one train, and all toys once")
		check.same([again.trains.loose.size(), _until(again, _is_there.bind(again), 40)], [int(after < 2.4), INF], "and nobody comes for a wreck from a file")

## Whether cars of two trains touch on the same height.
static func _hits(hands: Hands, train: Trains.Train) -> bool:
	var cars := hands.trains.cars(train)
	var below := hands.trains.heights(train)
	for i in hands.rescue.cars.size():
		for j in cars.size():
			if absf(hands.rescue.heights[i].x - below[j].x) < 0.3 and Traffic._touch([hands.rescue.cars[i]] as Array[Transform2D], [cars[j]] as Array[Transform2D]):
				return true
	return false

func _all_tables() -> void:
	var wrecks := 0
	var lifts := 0
	var waited := 0
	var slowest := 0
	var wrong := []
	for name in TABLES:
		for start in 4:
			seed(start + 1)
			var hands := Saved.from_text(FileAccess.get_file_as_string("res://tests/%s.json" % name))
			tables.append(hands)
			hands.trains.let_crash(true)
			for train in hands.trains.all:
				train.goes = true
				if randf() < 0.5:
					hands.trains.reverse(train)
			var count := hands.trains.all.size() + hands.trains.loose.size()
			var back: Trains.Train = null
			var lifted := 0.0
			for frame in 60 * 120:
				var clock := frame * STEP
				var version := hands.trains.crashes_version
				hands.trains.advance(STEP)
				if hands.trains.crashes_version != version:
					wrecks += hands.trains.loose.filter(func(train): return train.tumbles == Feel.TUMBLE_TIME).size()
					if back in hands.trains.loose and clock - lifted < 5:
						wrong.append([name, start, clock, "crashes again at once"])
				var began := Time.get_ticks_usec()
				hands.rescue.advance(STEP)
				slowest = maxi(slowest, Time.get_ticks_usec() - began)
				if hands.trains.held and hands.trains.held != back:
					back = hands.trains.held
					lifted = clock
					lifts += 1
				for train in hands.trains.all + hands.trains.loose:
					if _is_there(hands) and _hits(hands, train):
						wrong.append([name, start, clock, "touches the rescue train"])
					if train != back and train.track.any(func(entry): return hands.layout.is_barred(entry.x)):
						wrong.append([name, start, clock, "is on closed track"])
				waited += int(_is_there(hands) and hands.trains.all.any(func(train): return train.is_at_gate and train.waits > 0))
				if hands.trains.all.size() + hands.trains.loose.size() != count:
					wrong.append([name, start, clock, "a train is lost"])
					break
	print("%d wrecks and %d rescues on %d tables; for %.0f s a train waited before one; the slowest step took %d us" % [wrecks, lifts, TABLES.size(), waited * STEP, slowest])
	check.same(wrong.slice(0, 5), [], "on all tables no train touches the rescue train, comes onto its track, or crashes again within 5 seconds")
	check.yes(wrecks > 80 and lifts > wrecks * 0.9 and waited * STEP > 20, "and nearly every wreck is put back")

## Two trains crash on a loop, and while they are put back, people do what they like.
func _interrupted() -> void:
	var what := ["take train", "take track", "crashes", "fewer", "more", "turn", "tap", "save", "new train", "caboose", "take toy", "erase", "crossing", "throw away", "clear"]
	var wrong := []
	var in_time := 0
	for play in 300:
		var hands := _straight(2, 14)
		for piece in [["curve", 14, 0, 0], ["curve", 15, 9, 1], ["curve", 1, 10, 2], ["curve", 0, 1, 3]]:
			hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
		for i in range(2, 14):
			hands.layout.put("straight", Vector2i(i, 10), 0)
		for i in range(2, 9):
			hands.layout.put("straight", Vector2i(0, i), 1)
			hands.layout.put("straight", Vector2i(15, i), 1)
		var left := _flats(hands, Vector2(4, 0.5), [FLAT, BOX])
		_train(hands, Vector2(12, 0.5), 2, 2, -1)
		hands.trains.put_on(left, Vector2i(1, 0), {"kind": "pig"})
		_until(hands, func(): return hands.trains.loose.size() == 2)
		_wait(hands, 19.5)
		_until(hands, _is_there.bind(hands), 3)
		_wait(hands, randf_range(0, 14))
		var done: String = what[play % what.size()]
		var was_there := hands.rescue.is_at_work()
		in_time += int(was_there)
		var trains := 2
		var toys := ["pig"]
		var all: Array = hands.trains.all + hands.trains.loose
		var train: Trains.Train = all.pick_random()
		match done:
			"take train", "throw away":
				hands._taps[1] = [train, Vector2.ZERO, Vector2i.ZERO]
				hands.move(1, Vector2(7, 6))
				_wait(hands, randf_range(0, 3), [Vector2(7, 6)])
				if done == "throw away":
					hands.throw_away(1)
				else:
					hands.up(1, [Vector2(7, 6), Vector2(7, 0.5), Vector2(7, 10.5)].pick_random())
				trains = hands.trains.all.size() + hands.trains.loose.size()
			"take track":
				var ids: Array = hands.layout.guarded.keys() if was_there else hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind == "straight")
				hands._pick_up(1, ids.pick_random(), Vector2(7, 6))
				_wait(hands, randf_range(0, 2))
				hands.up(1, [Vector2(7, 6), Vector2(7, 20)].pick_random())
			"crashes":
				hands.trains.let_crash(false)
			"fewer":
				hands.trains.take_wagon(train) if train in hands.trains.all else null
			"more":
				hands.trains.add_wagon(train) if train in hands.trains.all else null
			"caboose":
				hands.trains.change_caboose(train) if train in hands.trains.all else null
			"turn":
				hands.trains.reverse(train) if train in hands.trains.all else null
			"tap":
				hands.down(1, hands.trains.cars(train)[1].origin)
				hands.up(1, hands.trains.cars(train)[1].origin)
			"save":
				var again := Saved.from_text(Saved.to_text(hands))
				hands.trains.clear()
				again.trains.let_crash(true)
				tables.append(again)
				hands = again
			"new train":
				hands.carry(1, Vector2(randf_range(3, 13), 0.5))
				hands.up(1, Vector2(randf_range(3, 13), 0.5))
				trains = hands.trains.all.size() + hands.trains.loose.size()
			"take toy":
				var pig := _find_toy(hands, "pig")
				if pig:
					hands._pick_up(1, pig, _place(hands, "pig"))
					_wait(hands, randf_range(0, 2))
					hands.up(1, Vector2(7, 6))
			"erase":
				for id in hands.layout.guarded.keys():
					if hands.may_erase(id):
						wrong.append([play, "closed track can be erased"])
			"crossing":
				hands.layout.put("straight", Vector2i(randi_range(3, 13), 0), 1)
			"clear":
				hands.clear()
				trains = 0
				toys = []
		for frame in roundi(12 / STEP):
			_tick(hands)
			for other in hands.trains.all + hands.trains.loose:
				if _is_there(hands) and _hits(hands, other):
					wrong.append([play, done, "touches the rescue train"])
			if not hands.rescue.is_at_work() and (hands.layout.guarded or hands.trains.held) or hands.rescue.is_at_work() and not hands.layout.guarded:
				wrong.append([play, done, "track is closed for nobody, or open below it"])
		if _toys(hands) != toys or hands.trains.all.size() + hands.trains.loose.size() != trains:
			wrong.append([play, done, _toys(hands), hands.trains.all.size(), hands.trains.loose.size()])
		if Saved.from_text(Saved.to_text(hands)) == null:
			wrong.append([play, done, "no table"])
	check.same(wrong.slice(0, 6), [], "after each of 300 interruptions all trains and toys are there once, and no track stays closed")
	check.yes(in_time > 200, "most of them came during a rescue, found %d" % in_time)

## With the real screen: what a finger does, what is heard, and that the rescue train has no button.
func _on_the_screen() -> void:
	Saved.path = "user://rescue-test.json"
	Sound.path = "user://rescue-test.cfg"
	board.bound = true
	var forget := func(): [Saved.path, Sound.path].map(DirAccess.remove_absolute)
	forget.call()
	root.size = Vector2i(1920, 1080)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	var hands: Hands = main.hands
	hands.trains.let_crash(true)
	for x in 24:
		hands.layout.put("straight", Vector2i(x, 5), 0)
	main._press("show all")
	_train(hands, Vector2(7, 5.5))
	_train(hands, Vector2(16, 5.5), 2, 2, -1)
	_frames_until(func(): return hands.trains.loose.size() == 2)
	_frames(1)
	for wreck in hands.trains.loose:
		main._down(hands.trains.loose.find(wreck), main.view.camera.ground_to_screen(wreck.stands[1].origin, Shapes.CAR_MIDDLE))
	_frames(30)
	check.same([_is_there(hands), hands.trains.loose.size()], [false, 2], "two fingers rest on two wrecks for 30 seconds, and nothing comes")
	for finger in 2:
		main._up(finger, main.places[finger])
	_frames(19.5)
	check.same(_is_there(hands), false, "nor within 20 seconds after that")
	main.sound.players.values().map(func(player): player.stop())
	var heard := []
	for i in roundi(12000.0 / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)
		for sound in ["whistle", "knock", "click", "bump"]:
			if main.sound.players[sound].playing:
				heard.append(sound)
				main.sound.players[sound].stop()
		if hands.trains.all.size() == 1 and not _is_there(hands):
			break
	check.same(heard, ["whistle", "knock", "knock", "knock"], "the rescue train toots as it comes, and each of three cars knocks on the track")
	check.same(main.follow.buttons(hands.trains.all).keys().filter(func(button): return button.begins_with("follow ")), ["follow %d" % hands.trains.all[0].color], "the train that is back has its button, and the rescue train has none")
	_frames_until(_is_there.bind(hands))
	check.yes(_is_there(hands), "it comes for the second wreck too")
	_frames(1)
	main._press("tables")
	var stood := hands.rescue.cars.duplicate()
	_frames(3)
	check.same(hands.rescue.cars, stood, "it stands still below the page of the saved tables")
	main._press("close")
	main._press("clear")
	_frames(0.5)
	check.same([_is_there(hands), hands.layout.guarded, hands.layout.pieces], [false, {}, {}], "with a cleared table it is gone too")
	main.free()
	forget.call()

func _frames_until(done: Callable) -> void:
	for i in 400:
		if done.call():
			return
		_frames(0.1)

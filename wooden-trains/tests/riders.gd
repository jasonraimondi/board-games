extends SceneTree

## People who walk to a station by themselves, ride in a train and get off again, in long games.

const Feel := preload("res://feel.gd")
const Fences := preload("res://tests/fences.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Scenery := preload("res://scenery.gd")
const Sound := preload("res://sound.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const STEP := 1 / 30.0
const FLAT := Stock.FLAT
const BOX := Stock.BOX
const COACH := Stock.COACH
## Where the two stations of a ring begin, in row 0 and in row 12.
const UPPER := Vector2i(8, 0)
const LOWER := Vector2i(10, 12)

var check := preload("res://tests/check.gd").new()

var board := Fixture.new()

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(3)
	_one_ride()
	_each_wagon()
	_same_station()
	_who_goes()
	_no_train_for_them()
	_far_away()
	_around_things()
	_over_a_road()
	_in_a_field()
	_in_a_hand()
	_touched_at_the_platform()
	_lifted_at_the_platform()
	_touched_on_a_wagon()
	_other_end_ahead()
	_visited()
	_only_at_the_platform()
	_things_stay()
	_through_the_door()
	_door_times()
	_too_late()
	_place_is_taken()
	_three_off_three_on()
	_one_too_many()
	_who_leaves()
	_in_the_middle()
	_full_platform()
	_parked()
	_restart()
	_no_new_version()
	_long_play()
	check.finish(self, "Riders")

## A ring with two stations, whose platforms lie outside.
func _ring() -> Hands:
	var hands := Hands.new()
	hands.layout.put("station", UPPER, 0)
	hands.layout.put("station", LOWER + Vector2i(2, 0), 2)
	for corner in [["curve", 18, 0, 0], ["curve", 19, 11, 1], ["curve", 1, 12, 2], ["curve", 0, 1, 3]]:
		hands.layout.put(corner[0], Vector2i(corner[1], corner[2]), corner[3])
	for x in range(2, 18):
		for y in [0, 12]:
			hands.layout.put("straight", Vector2i(x, y), 0)
	for y in range(2, 11):
		for x in [0, 19]:
			hands.layout.put("straight", Vector2i(x, y), 1)
	check.same(hands.layout.loose_ends(), [], "the ring is closed")
	return hands

func _train(hands: Hands, at: Vector2, kinds: Array, goes := true) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = kinds.size()
	like.kinds.assign(kinds)
	var train := hands.trains.landing(at, like)
	train.color = hands.next_color()
	hands.trains.add(train)
	train.goes = goes
	return train

func _put(hands: Hands, kind: String, x: int, y: int) -> Layout.Walker:
	return hands.layout.walkers[hands.layout.put(kind, Vector2i(x, y), 0)]

func _step(hands: Hands, pointers := []) -> void:
	hands.trains.advance(STEP)
	hands.walkers.advance(STEP, pointers)
	hands.visits.advance(STEP)
	hands.riders.advance(STEP, hands.waiting(), hands.touched_places())
	hands.cars.advance(STEP, hands.waiting())

func _riding(hands: Hands) -> Array:
	var found := []
	for train in hands.trains.all + hands.trains.loose:
		found.append_array(train.loads.values().map(func(load): return load.kind))
	found.sort()
	return found

func _walking(hands: Hands) -> Array:
	var found := hands.layout.walkers.keys().map(func(id): return hands.layout.pieces[id].kind)
	found.sort()
	return found

## Plays on until this is true and returns the seconds, or INF if it does not come.
func _until(hands: Hands, is_so: Callable, seconds := 90.0, pointers := []) -> float:
	for i in roundi(seconds / STEP):
		if is_so.call():
			return i * STEP
		_step(hands, pointers)
	return INF

func _one_ride() -> void:
	var hands := _ring()
	var girl := _put(hands, "girl", 13, -3)
	var train := _train(hands, Vector2(4, 12.5), [COACH, COACH])
	var id: int = hands.layout.walkers.keys()[0]
	check.yes(_until(hands, func(): return Vector2(UPPER).distance_to(girl.at) < 4 and girl.goal == girl.at and girl.rest > 0 and girl.at.distance_to(Vector2(13.5, -2.5)) > 1, 20) < 20, "a girl near a station goes to it")
	check.yes(hands.layout.walkers.get(id) == girl, "and waits there")
	check.yes(_until(hands, func(): return _riding(hands) == ["girl"]) < INF, "she gets on a train that stops")
	check.yes(train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER), "while it stands at her station")
	check.same([_walking(hands), train.loads.values()[0].rides], [[], true], "and is not on the floor any more")
	check.yes(_until(hands, func(): return train.stops_for == 0, 5) < 5 and train.goes, "the train drives on")
	check.yes(_until(hands, func(): return _walking(hands) == ["girl"]) < INF, "she gets off")
	check.yes(train.stops_for > 0 and train.served == hands.layout.owner_of(LOWER), "at the other station")
	girl = hands.layout.walkers.values()[0]
	check.yes(girl.at.distance_to(Vector2(LOWER) + Vector2(1.5, 0.5)) < 3.5 and _riding(hands).is_empty(), "and stands beside it")
	_until(hands, func(): return false, 10)
	check.yes(_walking(hands) == ["girl"], "she does not get on again at once")
	check.yes(_until(hands, func(): return _riding(hands) == ["girl"], 120) < INF, "but later she rides again")

func _each_wagon() -> void:
	var with_people := range(Stock.ENGINES, Stock.NAMES.size()).filter(func(kind): return kind not in [FLAT, Stock.OPEN_WAGON] and Stock.takes(kind, "girl"))
	check.same(with_people.filter(func(kind): return not View.RIDER_PLACES.has(kind)).map(func(kind): return Stock.NAMES[kind]), [], "every coach has a place where its rider is seen")
	for kind in [COACH, Stock.SALON, Stock.OPEN_WAGON, FLAT, Stock.BULLET_COACH, Stock.ELECTRIC_COACH]:
		var hands := _ring()
		_put(hands, "conductor", 12, -3)
		_train(hands, Vector2(4, 12.5), [BOX, kind])
		check.yes(_until(hands, func(): return _riding(hands) == ["conductor"]) < INF, "somebody rides on %s" % Stock.NAMES[kind])
	for person in ["boy", "red_haired_girl", "grandmother", "grandfather", "traveler"]:
		var hands := _ring()
		_put(hands, person, 12, -3)
		_train(hands, Vector2(4, 12.5), [COACH])
		check.yes(_until(hands, func(): return _riding(hands) == [person]) < INF, "a %s takes the train" % person)
		check.same(hands.is_out(person), person == "red_haired_girl", "and only of the girl with red hair there is no second one meanwhile")
		check.yes(_until(hands, func(): return _riding(hands) == []) < INF, "and gets off")
	for kind in [BOX, Stock.LOGS, Stock.TANKER, Stock.TENDER, Stock.COAL_CAR]:
		var hands := _ring()
		var he := _put(hands, "conductor", 12, -3)
		_train(hands, Vector2(4, 12.5), [kind, kind])
		_until(hands, func(): return _riding(hands) != [], 40)
		check.same([_riding(hands), he.at.distance_to(Vector2(12.5, -2.5)) < 3], [[], true], "nobody rides on %s, or goes to the station for it" % Stock.NAMES[kind])
	for kind in [Stock.LOOKOUT, Stock.BALCONY]:
		var hands := _ring()
		var he := _put(hands, "conductor", 12, -3)
		_train(hands, Vector2(4, 12.5), [BOX, kind])
		_until(hands, func(): return _riding(hands) != [], 40)
		check.same([_riding(hands), he.at.distance_to(Vector2(12.5, -2.5)) < 3], [[], true], "nobody rides on %s, or goes to the station for it" % Stock.NAMES[kind])

func _same_station() -> void:
	var hands := _ring()
	hands.layout.take(hands.layout.owner_of(LOWER))
	for x in 3:
		hands.layout.put("straight", LOWER + Vector2i(x, 0), 0)
	_put(hands, "girl", 12, -3)
	_train(hands, Vector2(4, 12.5), [COACH])
	check.yes(_until(hands, func(): return _riding(hands) == ["girl"]) < INF, "with only one station she rides too")
	var rode := _until(hands, func(): return _walking(hands) == ["girl"])
	check.yes(rode > 15 and rode < INF, "one round, found %.0f s" % rode)

func _who_goes() -> void:
	var hands := _ring()
	for kind in ["farmer", "shepherd", "cow", "dog", "duck"]:
		_put(hands, kind, 7 + 2 * ["farmer", "shepherd", "cow", "dog", "duck"].find(kind), -3)
	_train(hands, Vector2(4, 12.5), [COACH, FLAT, COACH])
	_until(hands, func(): return _riding(hands) != [], 150)
	check.same(_riding(hands), [], "the farmer, the shepherd and animals never get on by themselves")

func _no_train_for_them() -> void:
	for kinds in [[], null]:
		var hands := _ring()
		var girl := _put(hands, "girl", 13, -4)
		if kinds == null:
			_train(hands, Vector2(4, 12.5), [COACH], false)
		else:
			_train(hands, Vector2(4, 12.5), kinds)
		var far := 0.0
		for i in roundi(40 / STEP):
			_step(hands)
			far = maxf(far, girl.at.distance_to(Vector2(13.5, -3.5)))
		check.yes(far < 2.5, "with no train that could take her she stays where she is, %.1f" % far)

func _far_away() -> void:
	var hands := _ring()
	var girl := _put(hands, "girl", 9, -14)
	_train(hands, Vector2(4, 12.5), [COACH])
	_until(hands, func(): return _riding(hands) != [], 60)
	check.yes(girl.at.distance_to(Vector2(9.5, -13.5)) < 3, "someone far from every station stays there")

func _around_things() -> void:
	var hands := _ring()
	for x in range(4, 15):
		if x != 5:
			hands.layout.put("fence", Vector2i(x, -4), 0)
	_put(hands, "girl", 10, -6)
	_train(hands, Vector2(4, 12.5), [COACH])
	check.yes(_until(hands, func(): return _riding(hands) == ["girl"], 150) < INF, "she finds a way round a long fence")
	hands = _ring()
	for x in range(8, 13):
		for y in range(-8, -3):
			if x in [8, 12] or y in [-8, -4]:
				hands.layout.put("fence", Vector2i(x, y), 0)
	var girl := _put(hands, "girl", 10, -6)
	_train(hands, Vector2(4, 12.5), [COACH])
	_until(hands, func(): return _riding(hands) != [], 60)
	check.yes(girl.at.distance_to(Vector2(10.5, -5.5)) < 1.5, "but not out of a closed one")

func _over_a_road() -> void:
	var hands := _ring()
	Roads.draw(hands, [Vector2i(-2, -4), Vector2i(24, -4)])
	for x in [2, 20]:
		hands.layout.put("car", Vector2i(x, -4), 0)
	_put(hands, "girl", 10, -6)
	_train(hands, Vector2(4, 12.5), [COACH])
	check.yes(_until(hands, func(): return _riding(hands) == ["girl"], 150) < INF, "she crosses a road")

func _in_a_field() -> void:
	var hands := _ring()
	Fences.draw(hands, [Vector2(11.5, -6.5), Vector2(15.5, -6.5), Vector2(15.5, -2.5), Vector2(11.5, -2.5), Vector2(11.5, -5.5)])
	Fences.bring(hands, Vector2(13.5, -2.5))
	_put(hands, "girl", 13, -5)
	_train(hands, Vector2(4, 12.5), [COACH, COACH])
	check.same(_until(hands, func(): return _riding(hands) == ["girl"], 240), INF, "a girl behind a shut gate takes no train")
	Fences.tap(hands, Vector2(13.5, -2.5))
	var took := _until(hands, func(): return _riding(hands) == ["girl"], 90)
	check.yes(took < 60, "and does soon after a tap on it, found %.0f seconds" % took)

func _in_a_hand() -> void:
	# A finger lies on him, and then it holds him.
	var hands := _ring()
	var he := _put(hands, "conductor", 12, -3)
	var train := _train(hands, Vector2(4, 12.5), [COACH])
	var at := he.at
	hands.down(1, at, at, false)
	_until(hands, func(): return _riding(hands) != [], 50, [at])
	check.same([he.at, _riding(hands)], [at, []], "someone below a finger does not leave")
	hands.hold(1, at)
	check.same(hands.held.size(), 1, "the finger holds him")
	hands.move(1, Vector2(UPPER) + Vector2(1.5, -2.5))
	_until(hands, func(): return _riding(hands) != [], 50)
	check.same([hands.held.size(), _riding(hands)], [1, []], "nor does one in a hand")
	hands.up(1, Vector2(UPPER) + Vector2(1.5, -2.5))
	check.yes(_until(hands, func(): return _riding(hands) == ["conductor"]) < INF and train.goes, "once he is down he rides")

func _touched_at_the_platform() -> void:
	var hands := _ring()
	_put(hands, "conductor", 12, -3)
	var train := _train(hands, Vector2(4, 12.5), [COACH])
	_until(hands, func(): return train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER))
	var he: Layout.Walker = hands.layout.walkers.values()[0]
	hands.down(1, he.at, he.at, false)
	var got_on := _until(hands, func(): return _riding(hands) != [], 4)
	check.same(got_on, INF, "someone who waits below a finger does not get on")

## Nobody else may get on for him, since the train is full.
func _lifted_at_the_platform() -> void:
	var hands := _ring()
	_put(hands, "conductor", 12, -3)
	_put(hands, "girl", 14, -3)
	var train := _train(hands, Vector2(4, 12.5), [COACH])
	_train(hands, Vector2(12, 12.5), [COACH])
	_until(hands, func(): return train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER) and train.loads.size() == 1)
	_until(hands, func(): return train.stops_for < 3)
	var riding := _riding(hands)
	check.yes(hands.layout.walkers.size() == 1 and hands.riders._guests.size() == 1, "one more waits beside a full train")
	var at: Vector2 = hands.layout.walkers.values()[0].at
	hands.down(1, at, at, false)
	hands.hold(1, at)
	_until(hands, func(): return train.stops_for == 0)
	check.same([hands.held.size(), _riding(hands)], [1, riding], "a finger lifts someone who waits while a train stands there")

func _touched_on_a_wagon() -> void:
	Saved.path = "user://riders-test.json"
	Sound.path = "user://riders-test.cfg"
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)
	root.size = Vector2i(1920, 1080)
	board.bound = true
	var clock := [0]
	var main: Node2D = load("res://main.tscn").instantiate()
	main.now = func(): return clock[0]
	root.add_child(main)
	main.set_process(false)
	main.exit_at = 1 << 40
	var hands: Hands = main.hands
	hands.layout.put("station", Vector2i(8, 5), 0)
	for x in 20:
		hands.layout.put("straight", Vector2i(x, 5), 0)
	var train := _train(hands, Vector2(4, 5.5), [FLAT, FLAT])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "girl", "rides": true})
	var frame := func(contacts: Array) -> void:
		clock[0] += 16
		if contacts:
			board.report(contacts)
		main._process(0.016)
	for i in 600:
		if train.stops_for > 0:
			break
		frame.call([])
	var at: Vector2 = main.view.camera.ground_to_screen(hands.trains.cars(train)[1].origin, 0.33)
	frame.call([[1, 1, at.x, at.y]])
	for i in 120:
		frame.call([])
	check.yes(train.stops_for > 0 and _riding(hands) == ["girl"], "someone on a flat wagon below a finger does not get off")
	frame.call([[1, 2, at.x, at.y + 90]])
	check.same([hands.held.size(), hands.carried, train in hands.trains.all], [1, {}, true], "and the finger takes her off, not the train")
	frame.call([[1, 3, at.x, at.y + 90]])
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "conductor", "rides": true})
	_until(hands, func(): return _riding(hands).is_empty(), 30)
	check.same(_riding(hands), [], "without a finger somebody gets off there")
	main.free()
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

## The end that goes ahead is not at the platform any more, and the train still stands there.
func _other_end_ahead() -> void:
	for what in ["turn", "plus"]:
		for wagons in [3, 5]:
			var hands := _ring()
			for x in [10, 12, 14]:
				_put(hands, "girl", x, -3)
			var train := _train(hands, Vector2(4, 12.5), range(wagons).map(func(_i): return COACH))
			train.way = -train.way if what == "plus" else train.way
			_until(hands, func(): return train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER) and hands.riders._guests.values().any(func(guest): return guest.is_there))
			check.yes(train.stops_for > 3 and _riding(hands).is_empty(), "a train with %d wagons stops where somebody waits" % wagons)
			if what == "turn":
				hands.trains.reverse(train)
			else:
				hands.trains.add_wagon(train)
				check.same(train.wagons, wagons + 1, "one more wagon goes ahead")
			_step(hands)
			check.yes(hands.trains._head(train).x != hands.layout.owner_of(UPPER), "its other end is beside the platform")
			var got_on := _until(hands, func(): return not _riding(hands).is_empty(), 5)
			check.yes(got_on < 4 and train.stops_for > 0, "after a %s people still get on a train with %d wagons" % [what, wagons])
			check.yes(_until(hands, func(): return train.stops_for == 0, 5) < 5 and train.goes, "and it drives on")

func _visited() -> void:
	var hands := _ring()
	var he := _put(hands, "conductor", 11, -4)
	_put(hands, "shepherd", 13, -4)
	_train(hands, Vector2(4, 12.5), [COACH])
	var visits := 0
	var left := 0
	var was_visited := false
	for i in roundi(240 / STEP):
		var is_visited: bool = hands.visits.partner != null and hands.visits._state != hands.visits.STROLLS
		var partner: Layout.Walker = hands.visits.partner
		var at := partner.at if is_visited else Vector2.ZERO
		_step(hands)
		if is_visited and hands.visits.partner == partner:
			left += int(partner.at != at or partner not in hands.layout.walkers.values())
		visits += int(is_visited and not was_visited)
		was_visited = is_visited
		if he not in hands.layout.walkers.values() and hands.layout.walkers.size() == 2:
			he = hands.layout.walkers.values()[1]
	check.yes(visits >= 1, "the shepherd visits him, found %d" % visits)
	check.same(left, 0, "and meanwhile he never leaves")
	hands = _ring()
	_put(hands, "conductor", 12, -3)
	var train := _train(hands, Vector2(4, 12.5), [COACH])
	_until(hands, func(): return train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER))
	hands.visits.partner = hands.layout.walkers.values()[0]
	check.same(_until(hands, func(): return _riding(hands) != [], 50), INF, "nor does he get on a train while she visits him")
	hands.visits.partner = null
	check.yes(_until(hands, func(): return _riding(hands) != []) < INF, "only after it")

func _only_at_the_platform() -> void:
	var hands := _ring()
	for i in 5:
		_put(hands, "girl", 7 + i * 2, -3)
	var train := _train(hands, Vector2(4, 12.5), range(8).map(func(_i): return COACH))
	var wrong := 0
	var got_on := 0
	var before := {}
	for i in roundi(120 / STEP):
		before = train.loads.duplicate()
		var was_on_floor := hands.layout.walkers.size()
		_step(hands)
		for place in train.loads:
			if not before.has(place):
				got_on += 1
				wrong += int(not _is_at_platform(hands, train, place.x))
		for place in before:
			if not train.loads.has(place):
				wrong += int(not _is_at_platform(hands, train, place.x) or hands.layout.walkers.size() != was_on_floor + before.size() - train.loads.size())
	check.yes(got_on >= 2, "people get on a long train, found %d" % got_on)
	check.same(wrong, 0, "and off it, only at wagons at the platform")

func _is_at_platform(hands: Hands, train: Trains.Train, car: int) -> bool:
	var at := hands.trains.cars(train)[car].origin
	return [UPPER, LOWER].any(func(station): return Rect2(Vector2(station), Vector2(3, 1)).has_point(at))

func _things_stay() -> void:
	var hands := _ring()
	var train := _train(hands, Vector2(4, 12.5), [FLAT, FLAT])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "girl"})
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "cow"})
	_until(hands, func(): return _riding(hands).size() < 2, 120)
	check.same(_riding(hands), ["cow", "girl"], "what a finger puts on a wagon stays there until a finger takes it off")

## Three people who wait at the upper station, two before the track and one behind it, and a train that is on its way there. Another train
## far away has room, so that they come also when this one is full.
func _three_wait(kinds: Array, more := []) -> Array:
	var hands := _ring()
	for x in range(2, 9):
		hands.layout.put("straight", Vector2i(x, -14), 0)
	_train(hands, Vector2(5, -13.5), [COACH, COACH, COACH, COACH])
	var train := _train(hands, Vector2(4, 12.5), kinds, false)
	var who := [["girl", 7, -3], ["conductor", 10, 3], ["traveler", 11, -3]] + more
	for it in who:
		_put(hands, it[0], it[1], it[2])
	var are_there := func(): return hands.riders._guests.size() == who.size() and hands.riders._guests.values().all(func(guest): return guest.is_there)
	check.yes(_until(hands, are_there, 50) < INF, "%d people wait at the station" % who.size())
	train.goes = true
	return [hands, train]

## On which side of the track the doors are that are open at all: "up" or "down" on the table.
func _open_sides(hands: Hands, train: Trains.Train) -> Array:
	var found := []
	for door in train.doors:
		var car: Transform2D = hands.trains.cars(train)[door.x]
		found.append("down" if (car * Vector2(0, door.y)).y > car.origin.y else "up")
	found.sort()
	return found

func _through_the_door() -> void:
	for heads in [1, -1]:
		var it := _three_wait([BOX, Stock.OPEN_WAGON])
		var hands: Hands = it[0]
		var train: Trains.Train = it[1]
		if heads < 0:
			hands.trains.reverse(train)
		var wrong := []
		var sides := {}
		var went := {"on": 0, "off": 0}
		for i in roundi(110 / STEP):
			var before := train.loads.keys().map(func(place): return [place, train.loads[place].kind, train.loads[place].get("jumps", 0.0)])
			var open := train.doors.keys().filter(func(door): return train.doors[door].open > 0.99)
			_step(hands)
			if train.speed > 0 and (train.doors or train.loads.values().any(func(load): return load.get("walks", 0.0) > 0 or load.get("jumps", 0.0) > 0)):
				wrong.append("drives with an open door, or with someone who is not in a seat")
			for was in before:
				var is_on: bool = train.loads.has(was[0])
				var stood := Vector2.INF
				if is_on and was[2] > 0 and train.loads[was[0]].jumps == 0:
					stood = train.loads[was[0]].from
					went.on += 1
				elif not is_on:
					stood = hands.layout.walkers.values().filter(func(walker): return walker.jumps > 0.3)[0].at
					went.off += 1
				if stood != Vector2.INF:
					var car: Transform2D = hands.trains.cars(train)[2]
					var side := "down" if stood.y > car.origin.y else "up"
					sides[side] = true
					if not open.any(func(door): return ("down" if (car * Vector2(0, door.y)).y > car.origin.y else "up") == side):
						wrong.append("went through a door that is shut")
			if _riding(hands).size() + _walking(hands).size() != 3:
				wrong.append("lost someone")
		check.same(wrong, [], "the door is open while somebody goes through it, and shut while the train drives, heading %d" % heads)
		check.yes(went.on >= 3 and went.off >= 2 and sides.size() == 2, "people go through the doors on both sides, found %s and %s" % [went, sides.keys()])

func _door_times() -> void:
	var hands := _ring()
	_put(hands, "girl", 12, -3)
	var train := _train(hands, Vector2(4, 12.5), [Stock.OPEN_WAGON])
	check.yes(_until(hands, func(): return _riding(hands) == ["girl"]) < INF, "a girl gets on an open wagon")
	check.same([train.loads.keys(), _open_sides(hands, train)], [[Vector2i(1, 0)], ["up"]], "for the front seat, and only the door on her side opens")
	check.yes(train.loads[Vector2i(1, 0)].jumps > 0.35, "she hops first")
	_until(hands, func(): return false, 0.5)
	check.same([train.doors.values()[0].open, train.loads[Vector2i(1, 0)].jumps], [1.0, 0.0], "then she is in the door, which is open")
	check.yes(absf(train.loads[Vector2i(1, 0)].walks - 0.2) < 0.02, "on her way to the seat")
	_until(hands, func(): return false, 0.25)
	check.same([train.loads[Vector2i(1, 0)].walks, train.doors.size()], [0.0, 1], "soon she sits")
	var shut := _until(hands, func(): return train.doors.is_empty(), 3)
	check.yes(shut > 0.7 and shut < 0.95 and train.stops_for > 1, "and 0.6 s later the door shuts, found %.2f" % shut)

## To hop, to walk to the seat and to shut the door takes 0.95 s. The first one begins 0.35 s after the train has stopped.
func _too_late() -> void:
	for it in [[1.2, false], [1.5, true]]:
		var waiting := _three_wait([Stock.OPEN_WAGON])
		var hands: Hands = waiting[0]
		var train: Trains.Train = waiting[1]
		_until(hands, func(): return train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER))
		train.stops_for = it[0]
		_until(hands, func(): return train.stops_for == 0)
		check.same(train.loads.size() > 0, it[1], "whether someone gets on in a stop of %.1f s" % it[0])
		hands = _ring()
		train = _train(hands, Vector2(4, 12.5), [Stock.OPEN_WAGON])
		hands.trains.put_on(train, Vector2i(1, 0), {"kind": "girl", "rides": true})
		_until(hands, func(): return train.stops_for > 0)
		train.stops_for = it[0]
		var has_left := _until(hands, func(): return train.loads.is_empty() or train.loads[Vector2i(1, 0)].has("leaves"), it[0]) < INF
		check.same(has_left, it[1], "whether someone goes to the door in a stop of %.1f s" % it[0])

func _place_is_taken() -> void:
	var hands := _ring()
	var train := _train(hands, Vector2(4, 12.5), [Stock.OPEN_WAGON])
	var girl := {"kind": "girl", "rides": true}
	hands.trains.put_on(train, Vector2i(1, 0), girl)
	check.yes(_until(hands, func(): return girl.has("leaves") and girl.get("walks", 0.0) > 0.1) < INF, "a girl walks to the door")
	var taken := Vector2i(girl.leaves.floor())
	hands.layout.put("bush", taken, 0)
	_step(hands)
	check.same([girl.has("leaves"), _riding(hands)], [false, ["girl"]], "and turns back when a bush is put where she wanted to go")
	check.yes(_until(hands, func(): return _walking(hands) == ["girl"]) < INF, "she gets off")
	check.yes(Vector2i(hands.layout.walkers.values()[0].at.floor()) != taken, "at another place")

func _three_off_three_on() -> void:
	var it := _three_wait([Stock.OPEN_WAGON])
	var hands: Hands = it[0]
	var train: Trains.Train = it[1]
	_until(hands, func(): return train.stops_for > 0)
	_until(hands, func(): return train.speed > 0)
	for seat in 3:
		hands.trains.put_on(train, Vector2i(1, seat), {"kind": ["boy", "grandmother", "grandfather"][seat], "rides": true})
	_until(hands, func(): return train.stops_for > 0 and train.served == hands.layout.owner_of(UPPER))
	var order := []
	var flaps := 0
	while train.stops_for > 0:
		var before := _riding(hands)
		var doors := train.doors.size()
		_step(hands)
		flaps += int(train.doors.size() < doors)
		for kind in before:
			if kind not in _riding(hands):
				order.append("- " + kind)
		for kind in _riding(hands):
			if kind not in before:
				order.append("+ " + kind)
	check.same(order.slice(0, 3), ["- grandfather", "- grandmother", "- boy"], "the one next to the door gets off first")
	check.same([order.size(), _riding(hands)], [6, ["conductor", "girl", "traveler"]], "and three others get on in the same stop")
	check.yes(flaps <= 2, "without a door that opens and shuts all the time, found %d" % flaps)
	check.same([train.doors, train.loads.values().map(func(load): return load.walks)], [{}, [0.0, 0.0, 0.0]], "all sit and the doors are shut when it leaves")

func _one_too_many() -> void:
	var it := _three_wait([Stock.OPEN_WAGON], [["grandmother", 14, -3]])
	_until(it[0], func(): return it[1].loads.size() > 0)
	_until(it[0], func(): return it[1].speed > 0)
	check.same([it[1].loads.size(), _walking(it[0]).size()], [3, 1], "of four who wait, three ride on an open wagon and one stays")

## Who got on alone gets off, and whom a finger put there stays, also if the train turns and gets a wagon during the stop.
func _who_leaves() -> void:
	for turns in [false, true]:
		var hands := _ring()
		var train := _train(hands, Vector2(4, 12.5), [Stock.OPEN_WAGON, Stock.OPEN_WAGON])
		for car in [1, 2]:
			hands.trains.put_on(train, Vector2i(car, 0), {"kind": "girl", "rides": true})
			hands.trains.put_on(train, Vector2i(car, 1), {"kind": "boy"})
			hands.trains.put_on(train, Vector2i(car, 2), {"kind": "farmer"})
		_until(hands, func(): return train.stops_for > 0)
		check.same(_riding(hands).size(), 6, "six ride to the station")
		if turns:
			_until(hands, func(): return train.stops_for < 3.4)
			hands.trains.reverse(train)
			hands.trains.add_wagon(train)
		_until(hands, func(): return train.speed > 0)
		check.same([_riding(hands), _walking(hands)], [["boy", "boy", "farmer", "farmer"], ["girl", "girl"]], "only those who got on alone get off, turned %s" % turns)

## Whatever happens in the middle of a hop or of the way to the door, each is there once, and no one hangs between the floor and a seat.
func _in_the_middle() -> void:
	var at_seat := func(load): return load.get("walks", 0.0) == 0 and load.get("jumps", 0.0) == 0 and not load.has("leaves")
	for moment in ["hop", "walk", "leave"]:
		for what in ["lift", "crash", "no track", "minus", "wagon key", "tap", "file", "finger", "drive"]:
			var name := "%s during %s" % [what, moment]
			var it := _three_wait([BOX, Stock.OPEN_WAGON])
			var hands: Hands = it[0]
			var train: Trains.Train = it[1]
			hands.trains.put_on(train, Vector2i(2, 2), {"kind": "boy", "rides": true})
			var is_moment := func() -> bool: return train.loads.values().any(func(load):
				match moment:
					"hop": return load.get("jumps", 0.0) > 0.1 and load.jumps < 0.3
					"walk": return load.get("jumps", 0.0) == 0 and load.get("walks", 0.0) > 0.1 and not load.has("leaves")
				return load.has("leaves") and load.get("walks", 0.0) > 0.1)
			check.yes(_until(hands, is_moment) < INF and train.doors, "%s: a door is open" % name)
			var riding := _riding(hands)
			var all := ["boy", "conductor", "girl", "traveler"]
			match what:
				"lift":
					var at := hands.trains.cars(train)[0].origin
					hands.down(1, at, at, false)
					hands.move(1, at + Vector2(0, 5))
					var held: Trains.Train = hands.carried[1].train
					check.same([held.doors, held.loads.values().all(at_seat), held.loads.size()], [{}, true, riding.size()], "%s: in a hand the doors are shut and all sit" % name)
					hands.up(1, Vector2(9, 0.5))
					check.same(hands.trains.all.back().loads.size(), riding.size(), "%s: and they still do on the track" % name)
				"crash":
					hands.trains.call("_throw_off", [train] as Array[Trains.Train])
					check.same([train.loads, train.doors, hands.trains.loose.size()], [{}, {}, 1], "%s: all are on the floor" % name)
				"no track":
					hands.trains.free_piece(train.track[0].x)
					check.same([train.doors, train.loads.values().all(at_seat), train.loads.size()], [{}, true, riding.size()], "%s: all sit on the loose train" % name)
				"minus":
					hands.trains.take_wagon(train)
					check.same([train.loads, train.doors], [{}, {}], "%s: all are on the floor" % name)
				"wagon key":
					hands.trains.change_wagon(train)
					check.same([train.loads, train.doors], [{}, {}], "%s: all are on the floor" % name)
				"tap", "drive":
					train.goes = false
					_step(hands)
					check.same(_riding(hands), riding, "%s: nobody gets off once the train is stopped" % name)
					if what == "drive":
						train.goes = true
						_until(hands, func(): return train.speed > 0, 3)
						check.same([train.speed > 0, train.doors], [true, {}], "%s: and the doors are shut as soon as it drives" % name)
					_until(hands, func(): return false, 1.0)
					check.same([train.doors, train.loads.values().all(at_seat), _riding(hands)], [{}, true, riding], "%s: all go to their seats" % name)
				"file":
					hands = Saved.from_text(Saved.to_text(hands))
					check.same([_riding(hands), hands.trains.all.map(func(other): return other.doors)], [riding, [{}, {}]], "%s: they ride after a restart" % name)
				"finger":
					var place: Vector2i = train.places_on(2)[0]
					var kind: String = train.loads[place].kind
					var at: Vector2 = hands.trains.cars(train)[2] * Vector2([0.27, 0.1, -0.07][place.y], 0)
					hands.down(1, at, at, false)
					for i in 20:
						_step(hands)
					check.yes(train.loads.has(place) and train.loads[place].kind == kind, "%s: a %s below a finger does not get off" % [name, kind])
					hands.move(1, at + Vector2(0, 4))
					check.same([hands.held.size(), hands.held[1].piece.kind], [1, kind], "%s: and can be taken" % name)
					hands.up(1, at + Vector2(0, 4))
			var found := _riding(hands) + _walking(hands)
			found.sort()
			check.same(found, all, "%s: each is there once" % name)

func _full_platform() -> void:
	var hands := _ring()
	hands.layout.take(hands.layout.owner_of(UPPER))
	for x in 3:
		hands.layout.put("straight", UPPER + Vector2i(x, 0), 0)
	for x in range(LOWER.x - 3, LOWER.x + 6):
		for y in range(LOWER.y - 4, LOWER.y + 6):
			hands.layout.put("bush", Vector2i(x, y), 0)
	var train := _train(hands, Vector2(4, 0.5), [COACH])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "girl", "rides": true})
	_until(hands, func(): return _riding(hands).is_empty(), 90)
	check.same([_riding(hands), train.goes], [["girl"], true], "where no room is free she stays on, and the train drives on")
	hands.layout.take(hands.layout.owner_of(LOWER + Vector2i(1, -1)))
	check.yes(_until(hands, func(): return _walking(hands) == ["girl"]) < INF, "and gets off where there is some again")

func _parked() -> void:
	var hands := _ring()
	_put(hands, "girl", 12, -3)
	_train(hands, Vector2(UPPER) + Vector2(1.5, 0.5), [COACH], false)
	_train(hands, Vector2(4, 12.5), [BOX])
	_until(hands, func(): return _riding(hands) != [], 40)
	check.same(_riding(hands), [], "nobody gets on a train that is parked")

func _restart() -> void:
	var hands := _ring()
	_put(hands, "girl", 12, -3)
	_train(hands, Vector2(4, 12.5), [COACH, FLAT])
	_until(hands, func(): return _riding(hands) == ["girl"])
	hands = Saved.from_text(Saved.to_text(hands))
	check.same([_riding(hands), _walking(hands)], [["girl"], []], "who rides still does after a restart")
	hands.trains.all[0].goes = true
	check.yes(_until(hands, func(): return _walking(hands) == ["girl"]) < INF, "and gets off at a station then")

## Each new version of the table costs a frame.
func _no_new_version() -> void:
	var hands := _ring()
	_put(hands, "girl", 12, -3)
	_train(hands, Vector2(4, 12.5), [COACH])
	var version := hands.layout.version
	var changes := 0
	var was := []
	for i in roundi(150 / STEP):
		_step(hands)
		changes += int(_riding(hands) != was)
		was = _riding(hands)
	check.yes(changes >= 2, "she gets on and off")
	check.same(hands.layout.version, version, "and the track is not drawn again for her")

func _long_play() -> void:
	for table in 6:
		seed(table)
		var hands := _ring()
		hands.trains.let_crash(table % 2 == 1)
		for i in 9:
			_put(hands, ["girl", "conductor", "traveler", "farmer", "red_haired_girl", "cow", "grandfather", "duck", "boy"][i], 4 + i % 5 * 3, [-3, 4, 8, 15][i % 4])
		_put(hands, "shepherd", 9, -5)
		var wanted := _walking(hands)
		_train(hands, Vector2(4, 12.5), [COACH, FLAT, COACH])
		if table % 2 == 0:
			_train(hands, Vector2(12, 0.5), [FLAT, COACH]).pace = 3
		var rides := 0
		var was := []
		var wrong := 0
		for i in roundi(400 / STEP):
			_step(hands)
			if i % 3000 == 2999 and hands.trains.all:
				hands.trains.change_wagon(hands.trains.all.pick_random())
			if i == 9000 and table == 3 and hands.trains.all:
				hands.trains.free_piece(hands.trains.all[0].track[0].x)
			var now := _riding(hands)
			rides += int(now.size() > was.size())
			was = now
			var here := _walking(hands) + now
			here.sort()
			wrong += int(here != wanted)
			for id in hands.layout.walkers:
				var it: Layout.Walker = hands.layout.walkers[id]
				wrong += int(not hands.layout.is_open(hands.layout.pieces[id].kind, it.at))
		check.same(wrong, 0, "in long play everyone is there once and stands in nothing")
		check.yes(rides >= 4, "and people ride, found %d" % rides)

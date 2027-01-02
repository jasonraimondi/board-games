extends SceneTree

## Things that ride on flat wagons, and that nothing is ever lost there: after everything that can happen to a wagon, all things that were
## on the table are still on it, each of them once.

const Bins := preload("res://bins.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Scenery := preload("res://scenery.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const FRAME := 16
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const SMALL := ["cow", "horse", "sheep", "pig", "dog", "shepherd", "duck", "farmer", "conductor", "girl", "boy", "red_haired_girl", "grandmother", "grandfather", "traveler", "car", "truck", "fire_engine", "ambulance", "police_car", "school_bus", "garbage_truck", "tractor",
	"boat", "tugboat", "sailboat", "ferry", "fishing_boat", "tree", "round_tree", "bush"]
const LARGE := ["house", "barn", "windmill", "pond", "fence", "gate", "station", "bridge"]
const FLAT := Stock.FLAT
const BOX := Stock.BOX
const COACH := Stock.COACH

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(5)
	_new_trains()
	_change_wagons()
	_every_small_thing()
	_no_large_ones()
	_only_on_flat_wagons()
	_one_on_each()
	_seats()
	_front_person_first()
	_off_again()
	_off_while_it_drives()
	_taps()
	_back_from_the_hand()
	_fewer_and_other_wagons()
	_lifted_trains()
	_crash()
	_below_a_bridge()
	_full_floor()
	_only_one_of_these()
	_random_play()
	_random_play_at_stations()
	_files()
	_bad_files()
	_with_fingers()
	_who_is_seen("on the floor", "straight")
	_who_is_seen("on bridges", "bridge")
	check.finish(self, "Loads")

## Ten cells of track along x in row 0.
func _table(length := 14) -> Hands:
	var hands := Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

func _train(hands: Hands, at: Vector2, kinds: Array) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = kinds.size()
	like.kinds.assign(kinds)
	var train := hands.trains.landing(at, like)
	train.color = hands.next_color()
	hands.trains.add(train)
	return train

func _wagon(hands: Hands, train: Trains.Train, car: int) -> Vector2:
	return hands.trains.cars(train)[car].origin

## The finger takes a new thing from a drawer and drops it here.
func _drop(hands: Hands, kind: String, at: Vector2, finger := 1) -> void:
	hands.bring(finger, kind, Vector2(5, 20))
	hands.move(finger, at)
	hands.up(finger, at)

func _pull(hands: Hands, from: Vector2, to: Vector2, finger := 1) -> void:
	hands.down(finger, from, from, false)
	hands.move(finger, from.lerp(to, 0.5))
	hands.move(finger, to)

## All small things by kind, wherever they are.
func _all(hands: Hands) -> Array:
	var found := hands.layout.pieces.values().map(func(piece): return piece.kind)
	found.append_array(hands.held.values().map(func(it): return it.piece.kind))
	for train in hands.trains.all + hands.trains.loose + hands.carried.values().filter(func(it): return it.has("train")).map(func(it): return it.train):
		found.append_array(train.loads.values().map(func(load): return load.kind))
	found = found.filter(func(kind): return kind in SMALL)
	found.sort()
	return found

func _loads(train: Trains.Train) -> Dictionary:
	var found := {}
	for place in train.loads:
		found[place.x] = train.loads[place].kind
	return found

## The small things on the floor, each at a cell of its own where nothing else is.
func _on_floor(hands: Hands) -> Array:
	var ids := hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind in SMALL)
	var cells := ids.map(func(id): return hands.layout.pieces[id].cell)
	for id in ids:
		var cell: Vector2i = hands.layout.pieces[id].cell
		check.yes(cells.count(cell) == 1 and hands.layout.owner_of(cell) in [0, id], "a %s has its cell for itself" % hands.layout.pieces[id].kind)
	return ids

func _new_trains() -> void:
	check.same(range(Stock.ENGINES).map(func(engine):
		var train := Hands.new_train(engine)
		return range(1, train.wagons + 1).map(train.kind)),
		[[BOX, FLAT], [COACH, COACH], [Stock.LOGS, Stock.TANKER], [Stock.TENDER, Stock.SALON],
			[Stock.COAL_CAR, Stock.OPEN_WAGON, Stock.LOOKOUT], [Stock.BULLET_COACH, Stock.BULLET_COACH], [Stock.ELECTRIC_COACH, Stock.ELECTRIC_COACH]],
		"a new steam engine brings a box wagon and a flat one at its end, the one with the smoke stack a coal car, an open wagon and a caboose, and the others their usual ones")
	var hands := _table()
	hands.carry(1, Vector2(5, 0.5))
	hands.up(1, Vector2(5, 0.5))
	var train := hands.trains.all[0]
	_drop(hands, "cow", _wagon(hands, train, 2))
	check.same(_loads(train), {2: "cow"}, "a cow can go on the flat wagon of a new steam engine")
	hands.trains.add_wagon(train)
	check.same([train.kind(3), _loads(train)], [FLAT, {2: "cow"}], "one more wagon is flat too, and empty")

func _change_wagons() -> void:
	for engine in Stock.ENGINES:
		var hands := _table()
		hands.carry(1, Vector2(5, 0.5), engine)
		hands.up(1, Vector2(5, 0.5))
		var train := hands.trains.all[0]
		var seen := []
		for i in 11:
			hands.trains.change_wagon(train)
			seen.append(train.kind(2))
		seen.sort()
		check.same(seen, [BOX, COACH, Stock.LOGS, Stock.TANKER, Stock.TENDER, Stock.SALON, Stock.OPEN_WAGON, FLAT, Stock.COAL_CAR, Stock.BULLET_COACH, Stock.ELECTRIC_COACH], "the flat wagon and the open one are among those of every engine")

func _every_small_thing() -> void:
	for kind in SMALL:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
		hands.bring(1, kind, Vector2(5, 20))
		hands.move(1, _wagon(hands, train, 2) + Vector2(0.1, 0.2))
		check.same(hands.drop_of(1).get("wagon"), [train, Vector2i(2, 0)], "a %s above a flat wagon would go onto it" % kind)
		hands.up(1, _wagon(hands, train, 2) + Vector2(0.1, 0.2))
		check.same([_loads(train), _all(hands), hands.held], [{2: kind}, [kind], {}], "a %s goes onto a flat wagon" % kind)
		# From the floor too, and onto a train that drives.
		hands = _table()
		train = _train(hands, Vector2(4, 0.5), [BOX, FLAT])
		_drop(hands, kind, Vector2(3.5, 4.5))
		check.same(_on_floor(hands).size(), 1, "a %s stands on the floor" % kind)
		train.goes = true
		for i in 30:
			hands.trains.advance(STEP)
		_pull(hands, Vector2(3.5, 4.5), _wagon(hands, train, 2))
		for i in 10:
			hands.trains.advance(STEP)
		hands.up(1, _wagon(hands, train, 2))
		check.same([_loads(train), _all(hands)], [{2: kind}, [kind]], "a %s from the floor rides on a train that drives" % kind)

func _no_large_ones() -> void:
	for kind in LARGE:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
		_drop(hands, kind, _wagon(hands, train, 2))
		check.same(_loads(train), {}, "a %s is too large for a wagon" % kind)

func _only_on_flat_wagons() -> void:
	var hands := _table()
	for kind in range(Stock.ENGINES, Stock.NAMES.size()):
		if kind not in [FLAT, Stock.OPEN_WAGON]:
			hands.trains.clear()
			var train := _train(hands, Vector2(5, 0.5), [kind, kind])
			for car in 3:
				_drop(hands, ["cow", "girl", "cow"][car], _wagon(hands, train, car))
			check.same(_loads(train), {}, "a finger puts nothing on %s" % Stock.NAMES[kind])
			check.yes(not hands.trains.put_on(train, Vector2i(1, 0), {"kind": "cow"}) and not hands.trains.put_on(train, Vector2i(0, 0), {"kind": "girl"}), "nor by any other way")

func _one_on_each() -> void:
	var hands := _table()
	var train := _train(hands, Vector2(5, 0.5), [FLAT, FLAT])
	_drop(hands, "pig", _wagon(hands, train, 1))
	_drop(hands, "sheep", _wagon(hands, train, 1))
	check.same(train.loads[Vector2i(1, 0)].kind, "pig", "the first stays on a wagon")
	check.yes(not hands.trains.put_on(train, Vector2i(1, 0), {"kind": "girl"}), "which takes no other one")
	check.same(_all(hands).count("pig"), 1, "and is there once")
	hands = _table()
	train = _train(hands, Vector2(5, 0.5), [FLAT, FLAT])
	_drop(hands, "pig", _wagon(hands, train, 1))
	_drop(hands, "duck", _wagon(hands, train, 2))
	check.same(_loads(train), {1: "pig", 2: "duck"}, "each wagon takes one")

## By seat, from the front.
func _sitting(train: Trains.Train, car: int) -> Array:
	return range(3).map(func(seat): return train.loads.get(Vector2i(car, seat), {}).get("kind", ""))

func _seats() -> void:
	for kind in ["cow", "car", "truck", "tree", "duck"]:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, Stock.OPEN_WAGON])
		_drop(hands, kind, _wagon(hands, train, 2))
		check.same([train.loads, _on_floor(hands).size()], [{}, 1], "a %s does not go onto an open wagon, and lands on the floor" % kind)
	for train_goes in [false, true]:
		var hands := _table(30)
		var train := _train(hands, Vector2(5, 0.5), [BOX, Stock.OPEN_WAGON])
		train.goes = train_goes
		for kind in ["grandmother", "farmer", "traveler"]:
			for i in 10:
				hands.trains.advance(STEP)
			_drop(hands, kind, _wagon(hands, train, 2))
		check.same([_sitting(train, 2), _on_floor(hands)], [["grandmother", "farmer", "traveler"], []], "three people sit on an open wagon, the first at its front, also while it drives")
		_drop(hands, "boy", _wagon(hands, train, 2))
		check.same([_sitting(train, 2), _on_floor(hands).size(), _all(hands)], [["grandmother", "farmer", "traveler"], 1, ["boy", "farmer", "grandmother", "traveler"]], "a fourth one stands on the floor")
		for bad in [3, -1]:
			check.yes(not hands.trains.put_on(train, Vector2i(2, bad), {"kind": "girl"}), "there is no seat %d" % bad)

func _front_person_first() -> void:
	# From the middle of the wagon to each seat.
	for it in [[0.27, 0, "girl"], [0.1, 1, "farmer"], [-0.07, 2, "boy"], [-0.3, 2, "boy"]]:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, Stock.OPEN_WAGON])
		for kind in ["girl", "farmer", "boy"]:
			_drop(hands, kind, _wagon(hands, train, 2))
		var at: Vector2 = hands.trains.cars(train)[2] * Vector2(it[0], 0)
		_pull(hands, at, Vector2(6.5, 5.5))
		check.same(hands.held[1].piece.kind, it[2], "a drag at seat %d takes who sits there" % it[1])
		var left := ["girl", "farmer", "boy"]
		left[it[1]] = ""
		check.same([_sitting(train, 2), train in hands.trains.all], [left, true], "and the others and the train stay")
		hands.up(1, Vector2(6.5, 5.5))
		check.same(_all(hands), ["boy", "farmer", "girl"], "and nobody is lost")
		_drop(hands, "traveler", _wagon(hands, train, 2))
		left[it[1]] = "traveler"
		check.same(_sitting(train, 2), left, "the next one gets the free seat")

func _off_again() -> void:
	for kind in SMALL:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
		_drop(hands, kind, _wagon(hands, train, 2))
		_pull(hands, _wagon(hands, train, 2), Vector2(6.5, 5.5))
		check.same([_loads(train), hands.held.size(), hands.carried], [{}, 1, {}], "a finger takes a %s off" % kind)
		check.same([_all(hands), train in hands.trains.all], [[kind], true], "and the train stays")
		hands.up(1, Vector2(6.5, 5.5))
		var ids := _on_floor(hands)
		check.yes(ids.size() == 1 and hands.layout.pieces[ids[0]].cell.y >= 4, "and puts it down where it lifts")
	var hands := _table()
	var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
	_drop(hands, "cow", _wagon(hands, train, 2))
	_pull(hands, _wagon(hands, train, 0), Vector2(6.5, 5.5))
	check.same([hands.held, hands.carried.size()], [{}, 1], "at the engine it takes the train")

func _off_while_it_drives() -> void:
	for pace in [1, 2, 3]:
		var hands := _table(30)
		var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
		train.pace = pace
		_drop(hands, "horse", _wagon(hands, train, 2))
		train.goes = true
		for i in 60:
			hands.trains.advance(STEP)
		var at := _wagon(hands, train, 2)
		hands.down(1, at, at, false)
		for i in 4:
			hands.trains.advance(STEP)
			hands.move(1, at + Vector2(0.15 * i, 0.15 * i))
		check.same([_loads(train), hands.held.size(), train.goes], [{}, 1, true], "a finger takes a horse off at step %d, and the train drives on" % pace)
		var other := at + Vector2(0, 4)
		hands.up(1, other)
		check.same(_all(hands), ["horse"], "and it is there once")

func _taps() -> void:
	var hands := _table()
	var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
	_drop(hands, "cow", _wagon(hands, train, 2))
	for wanted in [true, false]:
		var at := _wagon(hands, train, 2)
		hands.down(1, at, at, false)
		hands.up(1, at)
		check.same([train.goes, _loads(train)], [wanted, {2: "cow"}], "a tap on a thing that rides starts and stops the train")

func _back_from_the_hand() -> void:
	# A palm, Board's menu and a drawer.
	for what in ["cancel", "drop", "put_away"]:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
		_drop(hands, "cow", _wagon(hands, train, 2))
		_pull(hands, _wagon(hands, train, 2), Vector2(8, 7))
		if what == "drop":
			hands.drop()
		else:
			hands.call(what, 1)
		var ids := _on_floor(hands)
		if what == "put_away":
			check.same(ids, [], "a thing from a wagon can go into a drawer")
		else:
			check.yes(ids.size() == 1 and Vector2(hands.layout.pieces[ids[0]].cell).distance_to(_wagon(hands, train, 2)) < 3, "after %s a thing from a wagon stands beside the train" % what)

func _near(hands: Hands, ids: Array, at: Vector2, far: float) -> bool:
	return ids.all(func(id): return (Vector2(hands.layout.pieces[id].cell) + Vector2(0.5, 0.5)).distance_to(at) < far)

func _fewer_and_other_wagons() -> void:
	for what in ["take_wagon", "change_wagon"]:
		for kind in SMALL:
			var hands := _table()
			var train := _train(hands, Vector2(5, 0.5), [FLAT, FLAT])
			_drop(hands, "pig", _wagon(hands, train, 1))
			_drop(hands, kind, _wagon(hands, train, 2))
			var at := _wagon(hands, train, 2)
			var before := _all(hands)
			hands.trains.call(what, train)
			check.same([_loads(train), _all(hands)], [{1: "pig"}, before], "after %s a %s is off the wagon and not lost" % [what, kind])
			check.yes(_near(hands, _on_floor(hands), at, 3), "but near it")

func _lifted_trains() -> void:
	for what in ["land", "no track", "put_away", "throw_away", "cancel", "drop"]:
		for is_loose in [false, true]:
			var hands := _table()
			for x in 14:
				hands.layout.put("straight", Vector2i(x, 6), 0)
			var train := _train(hands, Vector2(5, 0.5), [FLAT, FLAT])
			_drop(hands, "car", _wagon(hands, train, 1))
			_drop(hands, "girl", _wagon(hands, train, 2))
			var from := _wagon(hands, train, 1)
			if is_loose:
				hands.trains.free_piece(hands.layout.owner_of(Vector2i(5, 0)))
				check.same(_loads(train), {1: "car", 2: "girl"}, "a train that loses its track keeps its things")
			var to := Vector2(6, 6.5) if what == "land" else Vector2(6, 11)
			_pull(hands, _wagon(hands, train, 0), to)
			check.same([hands.carried.size(), _all(hands)], [1, ["car", "girl"]], "a train in a hand keeps its things")
			match what:
				"land", "no track":
					hands.up(1, to)
				"drop":
					hands.drop()
				_:
					hands.call(what, 1)
			check.same(_all(hands), ["car", "girl"], "after %s nothing of it is lost" % what)
			if what == "land":
				check.same(hands.trains.all.map(_loads), [{1: "car", 2: "girl"}], "and where it lands they still ride")
			else:
				var ids := _on_floor(hands)
				check.yes(ids.size() == 2 and _near(hands, ids, to if what == "no track" else from, 4), "but stands on the floor after %s" % what)

func _crash() -> void:
	for i in 20:
		var hands := _table(20)
		var first := _train(hands, Vector2(4, 0.5), [FLAT, FLAT, COACH])
		var second := _train(hands, Vector2(15, 0.5), [FLAT, FLAT])
		_drop(hands, SMALL[i % SMALL.size()], _wagon(hands, first, 1))
		_drop(hands, "sheep", _wagon(hands, first, 2))
		hands.trains.put_on(first, Vector2i(3, 0), {"kind": "girl", "rides": true})
		_drop(hands, "boat", _wagon(hands, second, 1))
		var before := _all(hands)
		check.same(before.size(), 4, "four things ride")
		hands.trains.let_crash(true)
		for train in [first, second]:
			train.pace = 3
			train.goes = true
		second.way = -1 if hands.trains.cars(second)[0].x.x > 0 else 1
		for frame in 600:
			hands.trains.advance(STEP)
		check.same([hands.trains.loose.size(), _loads(first), _loads(second), _all(hands)], [2, {}, {}, before], "after a crash all stand on the floor")
		check.same(_on_floor(hands).size(), 4, "each in its cell")
		for train in hands.trains.loose:
			check.yes(_on_floor(hands).all(func(id): return not train.cells.has(hands.layout.pieces[id].cell)), "and none below a wagon")

## A train that falls from a bridge onto another one goes back into its drawer.
func _below_a_bridge() -> void:
	var hands := Hands.new()
	hands.layout.put("bridge", Vector2i(0, 5), 0)
	for x in range(-12, 24):
		if not hands.layout.owner_of(Vector2i(x, 5)):
			hands.layout.put("straight", Vector2i(x, 5), 0)
	var bridge: int = hands.layout.find("bridge")
	var cells := hands.layout.deck_cells_of(bridge)
	var middle: Vector2i = cells[cells.size() / 2]
	for y in range(-1, 12):
		hands.layout.put("straight", Vector2i(middle.x, y), 1)
	var above := _train(hands, Vector2(middle) + Vector2(0.5, 0.5), [FLAT, FLAT])
	check.yes(above.track.any(func(entry): return entry.x == bridge), "a train stands on the bridge")
	hands.trains.put_on(above, Vector2i(1, 0), {"kind": "cow"})
	hands.trains.put_on(above, Vector2i(2, 0), {"kind": "tree"})
	hands.trains.free_piece(bridge)
	var piece := hands.layout.lift(bridge)
	hands.layout.release(piece, bridge)
	hands.layout.lay(piece, bridge)
	check.same(above in hands.trains.loose, true, "it stands there loose")
	var below := hands.layout.below(bridge)
	check.yes(not below.is_empty(), "and track lies below")
	var under := _train(hands, Vector2(middle) + Vector2(0.5, 3.6), [FLAT])
	hands.trains.put_on(under, Vector2i(1, 0), {"kind": "pig"})
	hands.trains.free_piece(bridge)
	hands.trains.free_piece(below[0])
	hands.trains.free_piece(bridge)
	check.same(_all(hands), ["cow", "pig", "tree"], "whatever becomes of the two trains, their things stay")

func _full_floor() -> void:
	var hands := _table()
	for x in range(-3, 18):
		for y in range(-4, 5):
			if not hands.layout.owner_of(Vector2i(x, y)):
				hands.layout.put("pond" if posmod(x, 2) == 0 and not hands.layout.owner_of(Vector2i(x + 1, y)) else "tree", Vector2i(x, y), 0)
	var train := _train(hands, Vector2(5, 0.5), [FLAT, FLAT])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "cow"})
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "car"})
	var before := _all(hands)
	hands.trains.set_down(train)
	check.same(_all(hands), before, "on a full floor things go further away")
	_on_floor(hands)

func _only_one_of_these() -> void:
	for kind in ["shepherd", "red_haired_girl"]:
		var hands := _table()
		var train := _train(hands, Vector2(5, 0.5), [BOX, FLAT])
		_drop(hands, kind, _wagon(hands, train, 2))
		check.same([_loads(train), hands.is_out(kind), hands.bring(2, kind, Vector2(3, 5))], [{2: kind}, true, false], "while a %s rides, there is no second one" % kind)
		_pull(hands, _wagon(hands, train, 0), Vector2(6, 9))
		check.yes(hands.is_out(kind), "also while the train is in a hand")
		hands.put_away(1)
		check.same([_all(hands), hands.is_out(kind)], [[kind], true], "and she stays when it goes")
		var id := hands.layout.find(kind)
		hands.down(1, hands.layout.walkers[id].at, hands.layout.walkers[id].at, false)
		hands.hold(1, hands.layout.walkers[id].at)
		hands.throw_away(1)
		check.same([_all(hands), hands.can_take_back()], [[], true], "only thrown away herself she goes")

## Fingers do all that they can with wagons and things, and nothing is ever lost or there twice.
func _random_play() -> void:
	for table in 12:
		seed(table)
		var hands := _table(18)
		for x in 18:
			hands.layout.put("straight", Vector2i(x, 4), 0)
		hands.trains.let_crash(table % 3 == 0)
		for kind in SMALL:
			_drop(hands, kind, Vector2(randi_range(0, 17), randi_range(6, 10)) + Vector2(0.5, 0.5))
		var wanted := _all(hands)
		var rode := 0
		for turn in 400:
			for i in 5:
				hands.trains.advance(STEP)
				hands.walkers.advance(STEP)
			var trains: Array = hands.trains.all + hands.trains.loose
			if trains.size() < 3 and randf() < 0.3:
				hands.cancel(3)
				hands.carry(3, Vector2(randf_range(0, 18), [0.5, 4.5].pick_random()))
				hands.carried[3].new.wagons = 4
				hands.carried[3].new.kinds.assign([FLAT, Stock.OPEN_WAGON, COACH, FLAT])
				hands.up(3, hands.carried[3].at)
			if trains.is_empty():
				continue
			var train: Trains.Train = trains.pick_random()
			var place := Vector2(randf_range(0, 18), randf_range(-3, 10))
			var finger := randi_range(1, 2)
			match randi_range(0, 9):
				0:
					if randf() < 0.3 and train in hands.trains.all:
						hands.trains.take_wagon(train)
				1:
					if randf() < 0.3 and train in hands.trains.all:
						hands.trains.change_wagon(train)
				2:
					if train in hands.trains.all:
						hands.trains.add_wagon(train)
				3:
					train.goes = train in hands.trains.all
					# Someone lifts the track below another one.
					var on: Trains.Train = trains.pick_random()
					if on in hands.trains.all and randf() < 0.2:
						hands.trains.free_piece(on.track[0].x)
				4, 5:
					_pull(hands, _wagon(hands, train, randi_range(0, train.wagons)), place, finger)
				6, 7:
					var ids := hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind in SMALL)
					if ids:
						var id: int = ids.pick_random()
						var at: Vector2 = hands.layout.walkers[id].at if hands.layout.walkers.has(id) else Vector2(hands.layout.pieces[id].cell) + Vector2(0.5, 0.5)
						hands.down(finger, at, at, false)
						hands.hold(finger, at)
						hands.up(finger, _wagon(hands, train, randi_range(0, train.wagons)))
				8:
					hands.up(finger, place)
				9:
					if hands.held.has(finger):
						hands.cancel(finger)
					else:
						hands.put_away(finger)
			rode += train.loads.size()
			if _all(hands) != wanted:
				check.same(_all(hands), wanted, "in random play %d, nothing is lost by turn %d" % [table, turn])
				break
			var text := Saved.to_text(hands)
			if turn % 20 == 0:
				var again := Saved.from_text(text)
				check.yes(again != null and _all(again) == wanted, "nor in its file at turn %d" % turn)
		check.yes(rode > 30, "and things rode, found %d" % rode)

## People get on and off open wagons by themselves, while fingers do all that can be done with a train, also in the middle of a hop.
func _random_play_at_stations() -> void:
	const PEOPLE := ["farmer", "conductor", "girl", "boy", "red_haired_girl", "grandmother", "grandfather", "traveler", "girl", "boy"]
	var midway := 0
	var rode := 0
	for table in 10:
		seed(table + 50)
		var hands := Hands.new()
		for y in [0, 6]:
			for x in 24:
				if x in [6, 14]:
					hands.layout.put("station", Vector2i(x, y), 0)
				elif x not in [7, 8, 15, 16]:
					hands.layout.put("straight", Vector2i(x, y), 0)
		for i in PEOPLE.size():
			hands.layout.put(PEOPLE[i], Vector2i(5 + i, 3), 0)
		var wanted := _all(hands)
		check.same(wanted.size(), 10, "ten people stand on the table")
		for turn in 500:
			for i in 12:
				hands.trains.advance(1 / 30.0)
				hands.walkers.advance(1 / 30.0)
				hands.riders.advance(1 / 30.0, hands.waiting(), hands.touched_places())
			var trains: Array = hands.trains.all + hands.trains.loose
			if trains.size() < 2:
				hands.carry(3, Vector2(randf_range(3, 20), [0.5, 6.5].pick_random()), Stock.WESTERN)
				hands.carried[3].new.kinds.assign([Stock.OPEN_WAGON, Stock.OPEN_WAGON, Stock.LOOKOUT])
				hands.up(3, hands.carried[3].at)
			if trains.is_empty():
				continue
			var train: Trains.Train = trains.pick_random()
			var is_midway: bool = train.loads.values().any(func(load): return load.get("walks", 0.0) > 0)
			rode += train.loads.size()
			if train in hands.trains.all and not train.goes:
				train.goes = true
			elif is_midway or randf() < 0.25:
				midway += int(is_midway)
				var is_on_track := train in hands.trains.all
				match randi_range(0, 10):
					0 when is_on_track: hands.trains.take_wagon(train)
					1 when is_on_track: hands.trains.change_wagon(train)
					2 when is_on_track: hands.trains.add_wagon(train)
					3 when is_on_track: hands.trains.change_caboose(train)
					4 when is_on_track: hands.trains.reverse(train)
					5 when is_on_track: hands.trains.free_piece(train.track[0].x)
					6 when is_on_track: hands.trains.call("_throw_off", [train] as Array[Trains.Train])
					7:
						var at := _wagon(hands, train, 0)
						_pull(hands, at, Vector2(randf_range(0, 24), [0.5, 6.5, 12].pick_random()))
						if randf() < 0.3:
							hands.throw_away(1)
						else:
							hands.up(1, hands.carried[1].at if hands.carried.has(1) else Vector2(4, 9))
					8:
						_pull(hands, _wagon(hands, train, randi_range(0, train.wagons)), Vector2(randf_range(0, 24), 9), 2)
						if hands.held.has(2):
							hands.up(2, _wagon(hands, train, randi_range(0, train.wagons)))
						hands.cancel(2)
					9:
						train.goes = false
					10:
						hands = Saved.from_text(Saved.to_text(hands))
				for other in hands.trains.loose.duplicate():
					if randf() < 0.3:
						_pull(hands, _wagon(hands, other, 0), Vector2(randf_range(4, 20), [0.5, 6.5].pick_random()))
						hands.up(1, hands.carried[1].at if hands.carried.has(1) else Vector2(4, 9))
			if _all(hands) != wanted:
				check.same(_all(hands), wanted, "in play %d at the stations, nobody is lost by turn %d" % [table, turn])
				break
	check.yes(midway > 100 and rode > 1000, "and many things happened in the middle of a hop, found %d, %d rode" % [midway, rode])

func _again(hands: Hands) -> Hands:
	var text := Saved.to_text(hands)
	var found := Saved.from_text(text)
	check.yes(found != null, "the table can be read again")
	if found:
		check.same(Saved.to_text(found), text, "and is the same")
	return found

func _files() -> void:
	var hands := _table()
	var train := _train(hands, Vector2(6, 0.5), [FLAT, COACH, FLAT])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "cow"})
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "girl", "rides": true})
	hands.trains.put_on(train, Vector2i(3, 0), {"kind": "conductor", "rides": true})
	var found := _again(hands)
	check.same(found.trains.all.map(_loads), [{1: "cow", 2: "girl", 3: "conductor"}], "things that ride are there after a restart")
	check.same(found.trains.all[0].loads.values().map(func(load): return load.get("rides", false)), [false, true, true], "and who got on by himself")
	hands.trains.free_piece(hands.layout.owner_of(Vector2i(6, 0)))
	check.same(_again(hands).trains.loose.map(_loads), [{1: "cow", 2: "girl", 3: "conductor"}], "also on a loose train")
	hands = _table()
	train = _train(hands, Vector2(6, 0.5), [Stock.OPEN_WAGON, FLAT])
	for it in [[1, 0, "girl", true], [1, 2, "farmer", false], [2, 0, "boy", true]]:
		hands.trains.put_on(train, Vector2i(it[0], it[1]), {"kind": it[2], "rides": it[3]})
	var written: Dictionary = JSON.parse_string(Saved.to_text(hands))
	check.same(written.trains[0].loads, [{"wagon": 1.0, "kind": "girl", "rides": true}, {"wagon": 1.0, "kind": "farmer", "seat": 2.0}, {"wagon": 2.0, "kind": "boy", "rides": true}], "a file has the seat of a person unless it is the first")
	found = _again(hands)
	check.same([_sitting(found.trains.all[0], 1), _sitting(found.trains.all[0], 2)], [["girl", "", "farmer"], ["boy", "", ""]], "where each is after a restart")
	# The app is killed while the train is in a hand, and another one stands in its place.
	hands = _table()
	train = _train(hands, Vector2(6, 0.5), [FLAT, FLAT])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "cow"})
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "shepherd"})
	_pull(hands, _wagon(hands, train, 0), Vector2(6, 8))
	check.same(_again(hands).trains.all.map(_loads), [{1: "cow", 2: "shepherd"}], "a train in a hand counts as standing in its place with its things")
	_train(hands, Vector2(6, 0.5), [BOX])
	found = Saved.from_text(Saved.to_text(hands))
	check.same([found.trains.all.size(), _all(found)], [1, ["cow", "shepherd"]], "if that is taken, they stand on the floor")
	_on_floor(found)
	hands.cancel(1)
	check.same(_all(hands), ["cow", "shepherd"], "as they do when the finger goes")

func _bad_files() -> void:
	var hands := _table()
	var train := _train(hands, Vector2(6, 0.5), [FLAT, COACH, BOX])
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "cow"})
	var text := Saved.to_text(hands)
	check.yes(text.contains('"loads":'), "a file has the things that ride")
	hands.trains.take_off(train, Vector2i(1, 0))
	check.yes(not Saved.to_text(hands).contains("loads"), "and no word of them if there are none")
	var table: Dictionary = JSON.parse_string(text)
	for bad in ["cow", {}, [{}], [{"wagon": 0, "kind": "cow"}], [{"wagon": 4, "kind": "cow"}], [{"wagon": 1, "kind": "barn"}], [{"wagon": 1, "kind": "dragon"}],
			[{"wagon": 2, "kind": "cow"}], [{"wagon": 3, "kind": "girl"}], [{"wagon": 1, "kind": "cow"}, {"wagon": 1, "kind": "pig"}], [{"wagon": 1.5, "kind": "cow"}], [{"wagon": 1, "kind": "girl", "rides": 3}]]:
		table.trains[0].loads = bad
		check.yes(Saved.from_text(JSON.stringify(table)) == null, "a file with loads %s is none" % [bad])
	table.trains[0].kinds = ["open_wagon", "coach", "box"]
	table.trains[0].loads = [{"wagon": 1, "kind": "girl"}, {"wagon": 1, "kind": "girl", "seat": 2}, {"wagon": 2, "kind": "boy"}]
	check.same(_all(Saved.from_text(JSON.stringify(table))), ["boy", "girl", "girl"], "a file with two people on an open wagon is good")
	for bad in [[{"wagon": 1, "kind": "girl", "seat": 3}], [{"wagon": 1, "kind": "girl", "seat": -1}], [{"wagon": 1, "kind": "girl", "seat": 0.5}], [{"wagon": 1, "kind": "girl", "seat": "front"}], [{"wagon": 1, "kind": "cow", "seat": 1}],
			[{"wagon": 1, "kind": "girl", "seat": 1}, {"wagon": 1, "kind": "boy", "seat": 1}], [{"wagon": 2, "kind": "girl", "seat": 1}]]:
		table.trains[0].loads = bad
		check.yes(Saved.from_text(JSON.stringify(table)) == null, "a file with the seats %s is none" % [bad])
	table.trains[0].kinds = ["flat", "coach", "box"]
	table.trains[0].loads = [{"wagon": 1, "kind": "shepherd"}]
	table.pieces.append({"id": 900, "kind": "shepherd", "cell": [3, 5], "turn": 0})
	check.same(_all(Saved.from_text(JSON.stringify(table))), ["shepherd"], "one with two shepherds comes up with one")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _touch(phase: int, finger: int, at: Vector2) -> void:
	_frame([[finger, phase, at.x, at.y]])

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.ground_to_screen(place, height)

func _on_wagon(car: int) -> Vector2:
	return _seen(_wagon(main.hands, main.hands.trains.all[0], car), 0.33)

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	main.exit_at = 1 << 40
	_frame()

## With Board's touches, on the tilted table and in its file.
func _with_fingers() -> void:
	root.size = Vector2i(1920, 1080)
	Saved.path = "user://loads-test.json"
	DirAccess.remove_absolute(Saved.path)
	board.bound = true
	_open()
	for x in range(3, 15):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	main.hands.layout.put("cow", Vector2i(8, 8), 0)
	var train := _train(main.hands, Vector2(8, 5.5), [BOX, FLAT, FLAT])
	_frame()
	var cow: Vector2 = main.hands.layout.walkers.values()[0].at
	_touch(BEGAN, 1, _seen(cow))
	_touch(MOVED, 1, _seen(cow + Vector2(0, -1)))
	_touch(MOVED, 1, _on_wagon(2))
	_touch(ENDED, 1, _on_wagon(2))
	check.same(_loads(train), {2: "cow"}, "a finger moves a cow from the floor onto a wagon")
	_touch(BEGAN, 2, _on_wagon(2))
	_touch(MOVED, 2, _on_wagon(2) + Vector2(60, 60))
	_touch(MOVED, 2, _on_wagon(3))
	_touch(ENDED, 2, _on_wagon(3))
	check.same(_loads(train), {3: "cow"}, "and from one wagon onto another")
	for i in 100:
		_frame()
	main.free()
	_open()
	check.same(main.hands.trains.all.map(_loads), [{3: "cow"}], "after a restart it still is there")
	train = main.hands.trains.all[0]
	# The kind of the last wagon changes by a tap in the menu of the train.
	main.hands.trains.change_wagon(train)
	_frame()
	check.same([_loads(train), _all(main.hands)], [{}, ["cow"]], "and it stands on the floor once its wagon is another one")
	var at: Vector2 = main.hands.layout.walkers.values()[0].at
	_touch(BEGAN, 3, _seen(at))
	for i in 60:
		_frame()
	_touch(MOVED, 3, _on_wagon(2))
	_touch(ENDED, 3, _on_wagon(2))
	check.same(_loads(train), {2: "cow"}, "held and dropped, it rides again")
	_touch(BEGAN, 4, _on_wagon(0))
	_touch(MOVED, 4, _on_wagon(0) + Vector2(60, 60))
	_touch(MOVED, 4, Bins.PLACES[0].get_center())
	_touch(ENDED, 4, Bins.PLACES[0].get_center())
	check.same([main.hands.trains.all, _all(main.hands)], [[], ["cow"]], "a train in a bin leaves its things on the floor")
	main.free()
	# One that exists only once shows itself also on a wagon.
	DirAccess.remove_absolute(Saved.path)
	_open()
	for x in range(3, 15):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	train = _train(main.hands, Vector2(8, 5.5), [BOX, FLAT])
	main.hands.trains.put_on(train, Vector2i(2, 0), {"kind": "shepherd"})
	_frame()
	var before: Vector2 = main.view.camera.middle
	main._seek("shepherd")
	var hopped := false
	for i in 120:
		_frame()
		hopped = hopped or train.loads[Vector2i(2, 0)].get("jumps", 0.0) > 0
	check.yes(main.view.camera.middle != before and main.view.camera.middle.distance_to(_wagon(main.hands, train, 2)) < 1, "the view goes to the shepherd on a wagon")
	check.yes(hopped, "and she hops")
	main.free()
	DirAccess.remove_absolute(Saved.path)

## The person who hides all others at this place, as the camera looks at it.
func _who_is_before(train: Trains.Train, at: Vector3) -> String:
	var eye: Vector3 = main.view.camera.basis.z
	var nearest := -INF
	var found := ""
	for place in train.loads:
		var kind: String = train.loads[place].kind
		var pose: Transform3D = main.view._load_pose(main.view._cars_shown[place.x], train, place)
		var body: TriangleMesh = main.view._seated[kind].multimesh.mesh.generate_triangle_mesh()
		var hit := body.intersect_ray(pose.affine_inverse() * (at + eye * 9), pose.basis.inverse() * -eye)
		if hit and (pose * hit.position).dot(eye) > nearest:
			nearest = (pose * hit.position).dot(eye)
			found = kind
	return found

## A train goes round a ring with four curves, past the same piece in the middle of each side. A finger on anybody takes that one, where
## the tilted camera shows that one: near the feet, in the middle and on the face.
func _who_is_seen(where: String, in_sides: String) -> void:
	root.size = Vector2i(1920, 1080)
	DirAccess.remove_absolute(Saved.path)
	board.bound = true
	_open()
	var hands: Hands = main.hands
	for corner in [["curve", 9, 0, 0], ["curve", 10, 9, 1], ["curve", 1, 10, 2], ["curve", 0, 1, 3]]:
		hands.layout.put(corner[0], Vector2i(corner[1], corner[2]), corner[3])
	for side in [0, 10]:
		hands.layout.put(in_sides, Vector2i(3, side), 0)
		hands.layout.put(in_sides, Vector2i(side, 3), 1)
		for i in range(2, 9):
			hands.layout.put("straight", Vector2i(i, side), 0)
			hands.layout.put("straight", Vector2i(side, i), 1)
	check.same(hands.layout.loose_ends(), [], "the ring is closed")
	var people := ["girl", "farmer", "boy", "conductor", "grandmother", "traveler", "grandfather", "red_haired_girl"]
	var train := _train(hands, Vector2(5, 0.5), [Stock.OPEN_WAGON, Stock.OPEN_WAGON, Stock.OPEN_WAGON])
	for i in people.size():
		hands.trains.put_on(train, Vector2i(1 + i / 3, i % 3), {"kind": people[i]})
	var loads := train.loads.duplicate()
	var tried := {}
	var wrong := []
	for stop in 60:
		train.goes = true
		while train.gone < stop * 0.62:
			hands.trains.advance(STEP)
		train.goes = false
		train.speed = 0
		for place in loads:
			var car := hands.trains.cars(train)[place.x]
			var heads := posmod(roundi(car.get_rotation() / (PI / 4)), 8)
			main.view.camera.look_at_floor(car.origin, 104)
			for part in [0.25, 0.5, 0.75]:
				_frame()
				var body: AABB = main.view._seated[loads[place].kind].multimesh.mesh.get_aabb()
				var at: Vector3 = main.view._load_pose(main.view._cars_shown[place.x], train, place) * Vector3(0, body.end.y * part, 0)
				if _who_is_before(train, at) != loads[place].kind:
					continue
				var on_screen := _seen(Vector2(at.x, at.z), at.y)
				_touch(BEGAN, 1, on_screen)
				clock += 200
				_touch(MOVED, 1, on_screen + Vector2(0, 90))
				var taken := "/".join(hands.held.values().map(func(it): return it.piece.kind) + hands.carried.keys().map(func(_finger): return "the train"))
				tried[[loads[place].kind, heads, part]] = true
				if taken != loads[place].kind:
					wrong.append("%s for %s at %s, %.2f of the height, heading %d" % [taken if taken else "nobody", loads[place].kind, place, part, roundi(rad_to_deg(car.get_rotation()))])
				for finger in hands.held.keys():
					hands.put_away(finger)
				if hands.carried:
					hands.carried.clear()
					hands.trains.add(train)
				_touch(ENDED, 1, on_screen)
				train.loads = loads.duplicate()
	check.same(tried.keys().filter(func(it): return it[2] > 0.25).size(), 128, "%s: all eight people are touched in the middle and on the face, on a train that heads to each side and round each curve" % where)
	check.yes(tried.size() > 180, "%s: and nearly all near the feet, where a taller one does not hide them, found %d" % [where, tried.size()])
	check.same([wrong.size(), wrong.slice(0, 5)], [0, []], "%s: a finger takes the person whom it touches" % where)
	main.free()
	DirAccess.remove_absolute(Saved.path)

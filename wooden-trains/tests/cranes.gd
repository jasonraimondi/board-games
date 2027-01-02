extends "res://tests/stops.gd"

## Cranes that load and unload trains, and fingers that take their hooks. Whatever happens, each toy is there once. The crane lies from
## x = 20 to 23, so its mast is at (21.5, -0.5), and a second one lies from x = 40.

const Scenery := preload("res://scenery.gd")
const Stock := preload("res://stock.gd")
const FLAT := Stock.FLAT
const BOX := Stock.BOX
const MASTS: Array[Vector2] = [Vector2(21.5, -0.5), Vector2(41.5, -0.5)]
## Two cells above the mast of the first crane, and beside it.
const ABOVE := Vector2i(21, -3)
const BESIDE := Vector2i(22, -2)

func _run() -> void:
	seed(9)
	_from_crane_to_crane()
	_every_kind()
	_what_it_leaves()
	_drives_through()
	_what_a_finger_put_down()
	_most_at_one_stop()
	_longest_first()
	_no_place_on_the_floor()
	_short_track()
	_a_finger_is_faster()
	_a_finger_on_the_load()
	_walks_away()
	_taken_away()
	_interrupted()
	_saved()
	_hook_loads()
	_hook_unloads()
	_hook_takes_over()
	_hook_is_tapped()
	_hook_lets_the_train_go()
	_hook_stays_in_reach()
	_two_hooks()
	_hook_is_cancelled()
	_hook_without_crane()
	_hook_of_a_lifted_crane()
	_fingers_on_the_screen()
	tables.map(func(hands): hands.trains.clear())
	check.finish(self, "Cranes")

func _table(kinds: Array, second := false) -> Array:
	var hands := Hands.new()
	tables.append(hands)
	hands.layout.put("crane", Vector2i(20, 0), 0)
	if second:
		hands.layout.put("crane", Vector2i(40, 0), 0)
	for x in 70:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return [hands, _flats(hands, Vector2(12.5, 0.5), kinds)]

func _flats(hands: Hands, at: Vector2, kinds: Array) -> Trains.Train:
	var train := _train(hands, at, kinds.size())
	train.kinds.assign(kinds)
	return train

## The animals stay where they are put.
func _put(hands: Hands, kind: String, cell: Vector2i) -> int:
	var id := hands.layout.put(kind, cell, 0)
	check.yes(id > 0, "a %s has room at %s" % [kind, cell])
	if hands.layout.walkers.has(id):
		hands.layout.walkers[id].rest = 1000
	return id

func _play(hands: Hands, seconds: float, each := func() -> void: pass) -> void:
	for i in roundi(seconds / STEP):
		_tick(hands)
		each.call()

func _tick(hands: Hands) -> void:
	hands.trains.advance(STEP)
	hands.walkers.advance(STEP, [])
	hands.work_cranes(STEP)

func _play_until(hands: Hands, done: Callable, most := 60.0) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		_tick(hands)
	return INF

static func _hangs(train: Trains.Train) -> bool:
	return train.loads.values().any(func(load): return load.has("hangs"))

static func _kinds_on(train: Trains.Train) -> Array:
	return train.loads.values().map(func(load): return load.kind)

## Every small toy on the floor, on a wagon and in a hand.
func _toys(hands: Hands) -> Array:
	var carried := hands.carried.values().filter(func(it): return it.has("train")).map(func(it): return it.train)
	var found := hands.layout.pieces.values().map(func(piece): return piece.kind).filter(func(kind): return Stock.LOADS.has(kind) or kind in Scenery.PEOPLE)
	for train in hands.trains.all + hands.trains.loose + carried:
		found.append_array(_kinds_on(train))
	found.append_array(hands.held.values().map(func(it): return it.piece.kind))
	found.sort()
	return found

func _find_toy(hands: Hands, kind: String) -> int:
	return hands.layout.find(kind)

func _place(hands: Hands, kind: String) -> Vector2:
	return hands.cranes._place_of(_find_toy(hands, kind))

func _from_crane_to_crane() -> void:
	for kinds in [[FLAT], [BOX, FLAT], [BOX, BOX, BOX, BOX, BOX, BOX, BOX, BOX, BOX, FLAT]]:
		var table := _table(kinds, true)
		var hands: Hands = table[0]
		var train: Trains.Train = table[1]
		_put(hands, "cow", ABOVE)
		_play_until(hands, func(): return train.stops_for > 0)
		check.yes(absf(hands.trains.cars(train)[kinds.size()].origin.x - 21.5) < 0.01, "a train stops with its flat wagon, number %d, below the hook" % kinds.size())
		var stood := _play_until(hands, func(): return train.stops_for == 0)
		check.yes(stood > 3 and stood < 5, "for one thing it stands a few seconds, found %.1f" % stood)
		check.same([_kinds_on(train), _hangs(train), _find_toy(hands, "cow")], [["cow"], false, 0], "then the cow is on the wagon and no more on the floor")
		_play_until(hands, func(): return train.stops_for > 0)
		_play_until(hands, func(): return train.stops_for == 0)
		check.same([_kinds_on(train), _toys(hands)], [[], ["cow"]], "the next crane takes it off")
		check.yes(_place(hands, "cow").distance_to(MASTS[1]) < 2.5, "and puts it down beside itself, at %s" % _place(hands, "cow"))

func _every_kind() -> void:
	for kind in ["cow", "horse", "sheep", "pig", "dog", "duck", "car", "truck", "fire_engine", "ambulance", "police_car", "school_bus", "garbage_truck", "tractor", "boat", "tugboat", "sailboat", "ferry", "fishing_boat"]:
		var table := _table([FLAT], true)
		_put(table[0], kind, ABOVE)
		_play(table[0], 12)
		check.same([_kinds_on(table[1]), _toys(table[0])], [[kind], [kind]], "a crane loads a %s" % kind)
		_play_until(table[0], func(): return table[1].stops_for > 0)
		_play_until(table[0], func(): return table[1].stops_for == 0)
		check.same([_kinds_on(table[1]), _toys(table[0])], [[], [kind]], "and the next one unloads it")

func _what_it_leaves() -> void:
	for kind in ["farmer", "conductor", "girl", "boy", "red_haired_girl", "grandmother", "grandfather", "traveler", "shepherd", "tree", "round_tree", "bush", "fence", "gate"]:
		var table := _table([FLAT])
		_put(table[0], kind, ABOVE)
		check.same([_stands(table[0], table[1], 14), _kinds_on(table[1])], [0.0, []], "a crane leaves a %s where it is" % kind)
	var table := _table([FLAT])
	Roads.draw(table[0], [Vector2i(21, -6), Vector2i(21, -2)])
	table[0].layout.put("car", Vector2i(21, -3), 1)
	check.same([table[0].layout.cars.size(), _stands(table[0], table[1], 14)], [1, 0.0], "and a car on a road")
	table = _table([FLAT])
	table[0].layout.put("water", ABOVE, 0)
	table[0].layout.put("boat", ABOVE, 0)
	check.same([table[0].layout.boats.size(), _stands(table[0], table[1], 14)], [1, 0.0], "and a boat on the water")
	table = _table([FLAT, FLAT])
	table[0].trains.put_on(table[1], Vector2i(1, 0), {"kind": "tree"})
	table[0].trains.put_on(table[1], Vector2i(2, 0), {"kind": "bush"})
	check.same([_stands(table[0], table[1], 14), _kinds_on(table[1])], [0.0, ["tree", "bush"]], "and trees that a finger put on a wagon")

func _stands(hands: Hands, train: Trains.Train, seconds: float) -> float:
	var found := [0.0]
	_play(hands, seconds, func(): found[0] += STEP if train.stops_for > 0 else 0.0)
	return found[0]

func _drives_through() -> void:
	for kinds in [[BOX, BOX], [Stock.COACH], [], [FLAT]]:
		var table := _table(kinds)
		if kinds != [FLAT]:
			_put(table[0], "cow", ABOVE)
		check.same([_stands(table[0], table[1], 12), _ends(table[0], table[1]).x > 23], [0.0, true], "a train with the wagons %s and nothing to do drives through" % [kinds])
	var table := _table([FLAT])
	_put(table[0], "cow", Vector2i(21, -5))
	check.same(_stands(table[0], table[1], 12), 0.0, "also when the cow is too far away")

func _what_a_finger_put_down() -> void:
	for waits in [7.0, 12.0]:
		var table := _table([FLAT])
		var hands: Hands = table[0]
		var train: Trains.Train = table[1]
		train.goes = false
		hands.bring(1, "cow", Vector2(0, 5))
		hands.up(1, Vector2(21.5, -2.5))
		hands.layout.walkers.values()[0].rest = 1000
		_play(hands, waits - 5)
		train.goes = true
		var since := [waits - 5]
		_play_until(hands, func():
			since[0] += STEP
			return _hangs(train) or _ends(hands, train).x > 24)
		check.same(_hangs(train), waits > 10, "a cow that a finger put down is %s, the hook has it after %.1f s" % ["taken" if waits > 10 else "left alone", since[0]])
		check.yes(waits < 10 or since[0] > 10, "and not before ten seconds are over")

func _most_at_one_stop() -> void:
	var table := _table([FLAT, FLAT, FLAT, FLAT, FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	for wagon in [1, 2, 3]:
		hands.trains.put_on(train, Vector2i(wagon, 0), {"kind": "pig"})
	for cell in [Vector2i(20, -3), Vector2i(22, -3), Vector2i(20, -2), Vector2i(23, -2)]:
		_put(hands, "cow", cell)
	var before := ["cow", "cow", "cow", "cow", "pig", "pig", "pig"]
	var was := {}
	var changes := {}
	var wrong := [0]
	_play_until(hands, func(): return train.stops_for > 0)
	for place in train.loads:
		was[place] = train.loads[place].kind
	var stood := _play_until(hands, func():
		for wagon in range(1, 6):
			var place := Vector2i(wagon, 0)
			var kind: String = train.loads[place].kind if train.loads.has(place) else ""
			if kind != was.get(place, ""):
				changes.get_or_add(wagon, []).append(kind)
				was[place] = kind
		wrong[0] += int(_toys(hands) != before)
		return train.stops_for == 0)
	check.yes(stood > 12 and stood <= 16, "a train with much to do stands at most 16 seconds, found %.1f" % stood)
	check.same(wrong[0], 0, "in every moment all seven toys are there once")
	check.yes(changes.values().all(func(kinds): return kinds in [[""], ["", "cow"], ["cow"]]), "no wagon is loaded and then unloaded again, %s" % changes)
	check.same(changes.values().map(func(kinds): return kinds.size()).reduce(func(sum, count): return sum + count), 4, "and the crane moves four things")

func _longest_first() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	table[1].goes = false
	for thing in [["sheep", Vector2(20.5, -2.5)], ["cow", Vector2(22.5, -2.5)]]:
		hands.bring(1, thing[0], Vector2(0, 5))
		hands.up(1, thing[1])
		hands.layout.walkers.values().back().rest = 1000
		_play(hands, 2)
	_play(hands, 10)
	table[1].goes = true
	_play(hands, 12)
	check.same(_kinds_on(table[1]), ["sheep"], "what has lain longest goes first")

func _no_place_on_the_floor() -> void:
	for kind in ["water", "fence"]:
		var table := _table([FLAT])
		for x in range(17, 27):
			for y in range(-5, 5):
				table[0].layout.put(kind, Vector2i(x, y), 0)
		table[0].trains.put_on(table[1], Vector2i(1, 0), {"kind": "cow"})
		check.same([_stands(table[0], table[1], 14), _kinds_on(table[1])], [0.0, ["cow"]], "where all is %s, a cow stays on its wagon" % kind)

func _short_track() -> void:
	var hands := Hands.new()
	tables.append(hands)
	hands.layout.put("crane", Vector2i(20, 0), 0)
	for x in range(0, 24):
		hands.layout.put("straight", Vector2i(x, 0), 0)
	var train := _flats(hands, Vector2(10, 0.5), [BOX, FLAT, FLAT, FLAT])
	_put(hands, "cow", ABOVE)
	_play(hands, 14)
	check.same([_kinds_on(train), _toys(hands)], [["cow"], ["cow"]], "where the track ends behind the crane, it loads a wagon that it can reach")

func _a_finger_is_faster() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	var cow := _put(hands, "cow", ABOVE)
	_put(hands, "sheep", BESIDE)
	_play_until(hands, func(): return train.stops_for > 0)
	_play(hands, 0.5)
	hands.down(1, hands.layout.walkers[cow].at, Vector2(0, 30), false)
	hands.hold(1, hands.layout.walkers[cow].at)
	hands.move(1, Vector2(30, -8))
	check.same([hands.held.has(1), _toys(hands)], [true, ["cow", "sheep"]], "a finger can lift the cow for which the hook comes down")
	_play_until(hands, func(): return train.stops_for == 0)
	check.same(_kinds_on(train), ["sheep"], "and the crane takes another toy")
	hands.up(1, Vector2(30, -8))
	check.same(_toys(hands), ["cow", "sheep"], "and both are there")

func _a_finger_on_the_load() -> void:
	var table := _table([FLAT], true)
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	_put(hands, "cow", ABOVE)
	_play_until(hands, func(): return train.stops_for > 0)
	_play_until(hands, func(): return train.stops_for == 0)
	_play_until(hands, func(): return train.stops_for > 0)
	hands._taps[1] = [train, hands.trains.cars(train)[1].origin, Vector2i(1, 0)]
	_play(hands, 3)
	check.same([_kinds_on(train), _hangs(train)], [["cow"], false], "a crane leaves alone what is below a finger on a wagon")
	hands.cancel(1)

func _walks_away() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	var cow := _put(hands, "cow", ABOVE)
	_play_until(hands, func(): return train.stops_for > 0)
	hands.walkers.send(cow, Vector2(26.5, -2.5), 0.3)
	_play_until(hands, func(): return train.stops_for == 0)
	check.same(_kinds_on(train), ["cow"], "an animal that walks stops for the hook")

## The crane, its train or the thing goes while the hook comes down and while it carries.
func _taken_away() -> void:
	for after in [0.5, 2.0]:
		for what in ["crane", "train", "stopped"]:
			var table := _table([FLAT])
			var hands: Hands = table[0]
			var train: Trains.Train = table[1]
			_put(hands, "cow", ABOVE)
			_play_until(hands, func(): return train.stops_for > 0)
			_play(hands, after)
			check.same(_hangs(train), after > 1, "after %.1f s the cow hangs on the hook: %s" % [after, after > 1])
			match what:
				"crane":
					var id := hands.layout.owner_of(Vector2i(21, 0))
					hands.trains.free_piece(id)
					hands.layout.take(id)
				"train":
					hands.trains.remove(train)
					hands.carried[1] = {"at": Vector2(5, 9), "color": train.color, "train": train, "stood": hands.trains.cars(train)}
				"stopped":
					train.goes = false
			_play(hands, 3)
			check.same([_toys(hands), _hangs(train)], [["cow"], false], "without the %s the cow is there once and hangs nowhere" % what)
			check.same(_kinds_on(train), ["cow"] if after > 1 else [], "it belongs to the wagon as soon as the hook has it")

## Three hundred plays, each with something done to the table at any moment.
func _interrupted() -> void:
	var what := ["crash", "crane", "lift", "stop", "minus", "change", "reverse", "save", "erase", "take load", "bin", "caboose"]
	var wrong := []
	var hung := 0
	for play in 300:
		var table := _table([[FLAT, FLAT], [BOX, FLAT, FLAT], [FLAT]].pick_random(), randf() < 0.3)
		var hands: Hands = table[0]
		var train: Trains.Train = table[1]
		hands.trains.put_on(train, Vector2i(1, 0), {"kind": "pig"}) if train.kind(1) == FLAT else hands.trains.put_on(train, Vector2i(2, 0), {"kind": "pig"})
		_put(hands, "cow", ABOVE)
		_put(hands, "truck", BESIDE)
		_put(hands, "boat", Vector2i(20, -2))
		_play_until(hands, func(): return train.stops_for > 0)
		_play(hands, randf_range(0, 7))
		if randf() < 0.7:
			_play_until(hands, func(): return _hangs(train) or train.stops_for == 0)
		hung += int(_hangs(train))
		var done: String = what[play % what.size()]
		match done:
			"crash":
				hands.trains._throw_off([train] as Array[Trains.Train])
			"crane":
				var at := Vector2(20.5, 0.5)
				hands._pick_up(1, hands.layout.owner_of(Vector2i(20, 0)), at)
				hands.held[1].at = Vector2(3, 8)
				hands.throw_away(1)
			"lift":
				hands._taps[1] = [train, Vector2.ZERO, Vector2i.ZERO]
				hands.move(1, Vector2(9, 9))
				_play(hands, 0.5)
				hands.up(1, [Vector2(9, 9), Vector2(8, 0.5)].pick_random())
			"stop":
				train.goes = false
			"minus":
				hands.trains.take_wagon(train)
			"change":
				hands.trains.change_wagon(train)
			"caboose":
				hands.trains.change_caboose(train)
			"reverse":
				hands.trains.reverse(train)
			"save":
				var again := Saved.from_text(Saved.to_text(hands))
				hands.trains.clear()
				tables.append(again)
				hands = again
			"erase":
				hands.fading[_find_toy(hands, "boat")] = true
			"take load":
				if train.loads:
					hands._taps[1] = [train, Vector2.ZERO, train.loads.keys()[0]]
					hands.move(1, Vector2(9, 9))
					hands.up(1, Vector2(9, 9))
			"bin":
				hands._taps[1] = [train, Vector2.ZERO, Vector2i.ZERO]
				hands.move(1, Vector2(9, 9))
				hands.throw_away(1)
		_play(hands, 4)
		if _toys(hands) != ["boat", "cow", "pig", "truck"] or hands.trains.all.any(func(other): return other.stops_for == 0 and _hangs(other)) or hands.trains.loose.any(_hangs):
			wrong.append([play, done, _toys(hands)])
	check.same(wrong, [], "after each of 300 interruptions every toy is there once, and nothing hangs without a hook")
	check.yes(hung > 150, "and in most of them something hung on the hook, found %d" % hung)

func _saved() -> void:
	for after in [0.0, 0.7, 2.0, 4.5, 6.0]:
		var table := _table([FLAT, FLAT])
		var hands: Hands = table[0]
		var train: Trains.Train = table[1]
		hands.trains.put_on(train, Vector2i(1, 0), {"kind": "pig"})
		_put(hands, "cow", ABOVE)
		_play_until(hands, func(): return train.stops_for > 0)
		_play(hands, after)
		var text := Saved.to_text(hands)
		check.yes(not "hangs" in text and not "due" in text, "the file knows nothing of a hook")
		var again := Saved.from_text(text)
		check.yes(again != null, "a table that was saved %.1f s after a train came to a crane opens" % after)
		if again == null:
			continue
		tables.append(again)
		check.same([_toys(again), again.trains.all.size(), again.trains.all[0].goes], [["cow", "pig"], 1, false], "with its toys and a parked train")
		again.trains.all[0].goes = true
		_play(again, 15)
		check.same(_toys(again), ["cow", "pig"], "and plays on")

func _hook(hands: Hands, number := 0) -> Vector2:
	return hands.cranes.all.values()[number].at

## Takes the hook with this finger and leads it there.
func _lead(hands: Hands, finger: int, to: Vector2, number := 0) -> void:
	hands.down(finger, _hook(hands, number))
	hands.move(finger, to)

func _hook_loads() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	train.goes = false
	hands.trains.remove(train)
	_put(hands, "cow", ABOVE)
	_play(hands, 0.1)
	_lead(hands, 1, Vector2(21.5, -2.5))
	check.same([hands.held.size(), hands.strokes.size()], [0, 0], "a finger on a hook draws nothing and lifts nothing at once")
	_play(hands, 0.5)
	check.same([hands.held.has(1), _toys(hands)], [true, ["cow"]], "a hook that rests over a cow takes it")
	hands.move(1, Vector2(23.2, -1.5))
	check.same(hands.held[1].at, Vector2(23.2, -1.5), "the cow follows the finger")
	check.same(hands.landing(1).cell, Vector2i(23, -2), "and glows where it would land")
	hands.up(1, Vector2(23.2, -1.5))
	check.same([_place(hands, "cow"), _toys(hands)], [Vector2(23.5, -1.5), ["cow"]], "where the finger lifts, the cow stands")
	_lead(hands, 1, Vector2(21.5, 1.5))
	_play(hands, 1)
	hands.up(1, Vector2(21.5, 1.5))
	check.same([hands.held, _place(hands, "cow").distance_to(Vector2(23.5, -1.5)) < 1], [{}, true], "an empty hook takes nothing from bare floor")

func _hook_unloads() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	hands.trains.put_on(train, Vector2i(1, 0), {"kind": "pig"})
	_play_until(hands, func(): return _ends(hands, train).x > 20.5)
	train.goes = false
	_play(hands, 1)
	var wagon: Vector2 = hands.trains.cars(train)[1].origin
	_lead(hands, 1, wagon)
	_play(hands, 0.5)
	check.same([_kinds_on(train), hands.held.has(1)], [[], true], "a hook that rests over a wagon takes its pig")
	hands.up(1, Vector2(21.5, -2.5))
	check.same([_toys(hands), _place(hands, "pig")], [["pig"], Vector2(21.5, -2.5)], "and puts it down")
	_lead(hands, 1, Vector2(21.5, -2.5))
	_play(hands, 0.5)
	hands.move(1, wagon)
	check.same(hands.drop_of(1).get("wagon", []), [train, Vector2i(1, 0)], "over the wagon that one glows")
	hands.up(1, wagon)
	check.same([_kinds_on(train), _toys(hands)], [["pig"], ["pig"]], "and the pig is back on it")

func _hook_takes_over() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	_put(hands, "cow", ABOVE)
	_put(hands, "sheep", BESIDE)
	_play_until(hands, func(): return _hangs(train))
	var first: String = _kinds_on(train)[0]
	_play(hands, 1)
	_lead(hands, 1, Vector2(20.5, -2.5))
	check.same([hands.held[1].piece.kind, _kinds_on(train), _toys(hands)], [first, [], ["cow", "sheep"]], "a finger takes the hook with what hangs on it")
	_play(hands, 3)
	check.same([train.stops_for > 0, _kinds_on(train)], [true, []], "the train waits, and the crane does nothing by itself")
	hands.up(1, Vector2(20.5, -2.5))
	_play(hands, 4.5)
	check.same(_hangs(train), false, "for five seconds after the finger has gone")
	_play(hands, 2)
	check.same([_hangs(train), train.stops_for > 0], [true, true], "then it goes on with the other one")
	check.yes(_kinds_on(train)[0] != first, "and spares what the finger put down")

func _hook_is_tapped() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	_put(hands, "cow", ABOVE)
	_play_until(hands, func(): return _hangs(train))
	_play(hands, 1)
	hands.down(1, _hook(hands))
	hands.up(1, _hook(hands))
	check.same([_hangs(train), train.goes, _toys(hands)], [true, true, ["cow"]], "a tap on the hook changes nothing")
	_play(hands, 2)
	check.same([_kinds_on(train), _hangs(train)], [["cow"], false], "and the crane goes on with its work")

func _hook_lets_the_train_go() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	var train: Trains.Train = table[1]
	_put(hands, "cow", ABOVE)
	_put(hands, "sheep", BESIDE)
	_play_until(hands, func(): return _hangs(train))
	_lead(hands, 1, Vector2(20.5, -2.5))
	var waits := _play_until(hands, func(): return train.stops_for == 0)
	check.yes(waits > 29 and waits < 32, "a train waits half a minute for a finger on the hook, found %.1f" % waits)
	check.same([hands.held.size(), _toys(hands)], [1, ["cow", "sheep"]], "then it goes, and the finger keeps what hangs there")
	hands.up(1, Vector2(20.5, -2.5))
	check.same(_toys(hands), ["cow", "sheep"], "and puts it down")

func _hook_stays_in_reach() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	hands.trains.clear()
	_put(hands, "cow", ABOVE)
	_play(hands, 0.1)
	_lead(hands, 1, Vector2(21.5, -2.5))
	_play(hands, 0.5)
	hands.move(1, Vector2(21.5, -9))
	check.same([hands.held[1].at, _hook(hands), hands.has_toy(1)], [Vector2(21.5, -3), Vector2(21.5, -3), false], "the hook goes no further than its arm, and no bin or drawer takes what hangs there")
	hands.up(1, Vector2(21.5, -9))
	check.yes(_place(hands, "cow").distance_to(MASTS[0]) < 3.1, "so the cow lands near the crane, at %s" % _place(hands, "cow"))

func _two_hooks() -> void:
	var table := _table([FLAT], true)
	var hands: Hands = table[0]
	hands.trains.clear()
	_put(hands, "cow", ABOVE)
	_put(hands, "sheep", Vector2i(41, -3))
	_play(hands, 0.1)
	hands.down(1, _hook(hands, 0))
	hands.down(3, _hook(hands, 0))
	hands.move(3, Vector2(20.5, 4.5))
	hands.cancel(3)
	check.yes(_hook(hands, 0).distance_to(Vector2(22.76, -0.18)) < 0.01, "a hook follows only the finger that came first, it is at %s" % _hook(hands, 0))
	hands.move(1, Vector2(21.5, -2.5))
	_lead(hands, 2, Vector2(41.5, -2.5), 1)
	_play(hands, 0.5)
	check.same([hands.held.keys(), hands.held[1].piece.kind, hands.held[2].piece.kind], [[1, 2], "cow", "sheep"], "two fingers lead two hooks")
	hands.up(2, Vector2(42.5, -1.5))
	hands.up(1, Vector2(22.5, -1.5))
	check.same([_place(hands, "cow"), _place(hands, "sheep"), _toys(hands)], [Vector2(22.5, -1.5), Vector2(42.5, -1.5), ["cow", "sheep"]], "and both put down what they have")

func _hook_is_cancelled() -> void:
	for from_wagon in [false, true]:
		var table := _table([FLAT])
		var hands: Hands = table[0]
		var train: Trains.Train = table[1]
		_put(hands, "cow", ABOVE)
		if from_wagon:
			_play_until(hands, func(): return _hangs(train))
		else:
			hands.trains.clear()
			_play(hands, 0.1)
		_lead(hands, 1, Vector2(21.5, -2.5))
		_play(hands, 0.5)
		check.same(hands.held.size(), 1, "the finger has the cow")
		hands.cancel(1)
		check.same([hands.held, _toys(hands)], [{}, ["cow"]], "a finger that Board takes away leaves the cow on the table, from the wagon %s" % from_wagon)
		_play(hands, 20)
		check.same(_toys(hands), ["cow"], "and the crane works again")

func _hook_without_crane() -> void:
	var table := _table([FLAT])
	var hands: Hands = table[0]
	hands.trains.clear()
	_put(hands, "cow", ABOVE)
	_play(hands, 0.1)
	_lead(hands, 1, Vector2(21.5, -2.5))
	_play(hands, 0.5)
	hands.layout.take(hands.layout.owner_of(Vector2i(20, 0)))
	_play(hands, 0.5)
	hands.move(1, Vector2(22.5, -2.5))
	hands.up(1, Vector2(22.5, -2.5))
	check.same([hands.held, _toys(hands)], [{}, ["cow"]], "a cow on the hook of a crane that someone takes away is put down like any toy")

## One finger lifts the crane while another one leads its hook, both in the same frame.
func _hook_of_a_lifted_crane() -> void:
	var hands := Hands.new()
	tables.append(hands)
	hands.layout.put("crane", Vector2i(20, 0), 0)
	_put(hands, "cow", ABOVE)
	_play(hands, 0.1)
	hands.down(2, Vector2(20.4, 0.5))
	_lead(hands, 1, Vector2(21.5, -2.5))
	_play(hands, 0.5)
	check.same(hands.held.has(1), true, "a cow hangs on the hook")
	hands.hold(2, Vector2(20.4, 0.5))
	check.same(hands.held[2].piece.kind, "crane", "another finger lifts the crane")
	hands.move(1, Vector2(22.5, -2.5))
	check.same(hands.held[1].at, Vector2(22.5, -2.5), "the cow goes on with its finger")
	_play(hands, 0.5)
	hands.up(1, Vector2(22.5, -2.5))
	hands.up(2, Vector2(20.4, 0.5))
	check.same([hands.held, _toys(hands)], [{}, ["cow"]], "and both are put down")

## Two people at the table: each leads the hook of a crane, one into a drawer and one over a bin.
func _fingers_on_the_screen() -> void:
	Saved.path = "user://cranes-test.json"
	Sound.path = "user://cranes-test.cfg"
	board.bound = true
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)
	root.size = Vector2i(1920, 1080)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	var hands: Hands = main.hands
	hands.layout.put("crane", Vector2i(3, 7), 0)
	hands.layout.put("crane", Vector2i(12, 7), 0)
	_put(hands, "cow", Vector2i(4, 4))
	_put(hands, "sheep", Vector2i(13, 4))
	main._press("show all")
	_frames(0.2)
	var camera: Node3D = main.view.camera
	for number in 2:
		main._down(number, camera.ground_to_screen(_hook(hands, number), hands.cranes.all.values()[number].up))
		_frames(0.2)
	for number in 2:
		main._move(number, camera.ground_to_screen([Vector2(4.5, 4.5), Vector2(13.5, 4.5)][number]))
	_frames(0.6)
	check.same([hands.held.size(), hands.strokes.size(), _toys(hands)], [2, 0, ["cow", "sheep"]], "two fingers on two hooks take a cow and a sheep")
	var drawer: Rect2 = main.Drawers.tool(0, "road")
	main._move(0, drawer.get_center())
	main._move(1, main.Bins.PLACES[1].get_center())
	_frames(0.3)
	check.same([hands.over_bin, main.shown_bins.size()], [{}, 2], "no bin opens for what hangs on a hook")
	main._up(0, drawer.get_center())
	main._up(1, main.Bins.PLACES[1].get_center())
	_frames(0.3)
	check.same([hands.held, hands.erased, _toys(hands)], [{}, [], ["cow", "sheep"]], "and both stay on the table, wherever the fingers lift")
	main.free()
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

func _frames(seconds: float) -> void:
	for i in roundi(seconds * 1000 / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)

extends SceneTree

## The caboose: its key, that a train has at most one and always at its end, and that nothing is lost whatever happens to the wagons.

const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const STEP := 1 / 60.0
const FRAME := 16
const SMALL := ["cow", "horse", "pig", "car", "tree", "girl", "conductor", "boy"]
const RIDERS := ["girl", "conductor", "boy"]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	_goes_round()
	_every_engine()
	_wagons_before_it()
	_same_wagons_as_without()
	_chosen_wagons()
	_loads_stay()
	_long_trains()
	_stays_last()
	_files()
	_own_colors()
	_random_play()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	_key()
	_lifted_meanwhile()
	check.finish(self, "Cabooses")

func _table(length := 24) -> Hands:
	var hands := Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

func _train(hands: Hands, engine: int, kinds := [], at := Vector2(20, 0.5)) -> Trains.Train:
	var like := Hands.new_train(engine)
	if kinds:
		like.wagons = kinds.size()
		like.kinds.assign(kinds.map(func(name): return Stock.NAMES.find(name)))
	var train := hands.trains.landing(at, like)
	train.color = hands.next_color(engine)
	hands.trains.add(train)
	return train

static func _names(train: Trains.Train) -> Array:
	return range(1, train.wagons + 1).map(func(car): return Stock.NAMES[train.kind(car)])

static func _loads(train: Trains.Train) -> Dictionary:
	var found := {}
	for place in train.loads:
		found[place.x] = train.loads[place].kind
	return found

func _goes_round() -> void:
	var hands := _table()
	var train := _train(hands, Stock.STEAM)
	var seen := []
	for i in 4:
		hands.trains.change_caboose(train)
		seen.append(_names(train))
	check.same(seen, [["box", "flat", "lookout"], ["box", "flat", "balcony"], ["box", "flat"], ["box", "flat", "lookout"]], "the caboose key gives the lookout, then the balcony, then none")

func _every_engine() -> void:
	for engine in Stock.ENGINES:
		var hands := _table()
		var train := _train(hands, engine)
		while train.wagons:
			hands.trains.take_wagon(train)
		var seen := []
		for i in 3:
			hands.trains.change_caboose(train)
			seen.append(_names(train))
		check.same(seen, [["lookout"], ["balcony"], []], "a %s alone can have only a caboose" % Stock.NAMES[engine])

func _wagons_before_it() -> void:
	var hands := _table()
	var train := _train(hands, Stock.DIESEL)
	hands.trains.change_caboose(train)
	hands.trains.add_wagon(train)
	check.same(_names(train), ["coach", "coach", "coach", "lookout"], "a new wagon comes before the caboose")
	hands.trains.change_wagon(train)
	check.same(_names(train), ["coach", "coach", "logs", "lookout"], "the wagon key changes the last wagon before it")
	var seen := []
	for i in 5:
		hands.trains.take_wagon(train)
		seen.append(_names(train))
	check.same(seen, [["coach", "coach", "lookout"], ["coach", "lookout"], ["lookout"], [], []], "the caboose is the last that goes")
	hands.trains.change_caboose(train)
	hands.trains.change_wagon(train)
	check.same(_names(train), ["lookout"], "the wagon key does nothing to a caboose")
	hands.trains.add_wagon(train)
	check.same(_names(train), ["coach", "lookout"], "the first wagon comes between the engine and the caboose")

func _same_wagons_as_without() -> void:
	for engine in Stock.ENGINES:
		var found := []
		for has_caboose in [false, true]:
			var hands := _table()
			var train := _train(hands, engine)
			for i in 2:
				if (train.ordinary() < train.wagons) != has_caboose:
					hands.trains.change_caboose(train)
			if (train.ordinary() < train.wagons) != has_caboose:
				hands.trains.change_caboose(train)
			for i in 3:
				hands.trains.add_wagon(train)
			found.append(_names(train).slice(0, 5))
		check.same(found[1], found[0], "a %s gets the same wagons with a caboose as without" % Stock.NAMES[engine])

func _chosen_wagons() -> void:
	var hands := _table()
	var train := _train(hands, Stock.DIESEL, ["coach", "logs", "balcony"])
	hands.trains.add_wagon(train)
	check.same(_names(train), ["coach", "logs", "logs", "balcony"], "a new wagon is like the last one before the caboose, if someone chose that")

func _loads_stay() -> void:
	var hands := _table()
	var train := _train(hands, Stock.STEAM, ["flat", "bullet_coach", "flat", "lookout"])
	for it in [[1, "cow"], [2, "girl"], [3, "car"]]:
		check.yes(hands.trains.put_on(train, Vector2i(it[0], 0), {"kind": it[1]}), "a %s goes on" % it[1])
	check.same([hands.trains.put_on(train, Vector2i(4, 0), {"kind": "pig"}), hands.trains.put_on(train, Vector2i(4, 0), {"kind": "boy"})], [false, false], "nothing goes on a caboose")
	hands.trains.add_wagon(train)
	hands.trains.change_caboose(train)
	hands.trains.change_caboose(train)
	hands.trains.change_caboose(train)
	check.same([_names(train), _loads(train)], [["flat", "bullet_coach", "flat", "flat", "lookout"], {1: "cow", 2: "girl", 3: "car"}], "all loads stay on their wagons when a wagon comes and the caboose changes")
	hands.trains.take_wagon(train)
	check.same([_loads(train), hands.layout.pieces.size()], [{1: "cow", 2: "girl", 3: "car"}, 24], "and when an empty wagon goes")
	hands.trains.take_wagon(train)
	check.same([_loads(train), _on_floor(hands)], [{1: "cow", 2: "girl"}, ["car"]], "a thing on the wagon that goes stands on the floor")
	hands.trains.change_wagon(train)
	check.same([_names(train), _loads(train), _on_floor(hands)], [["flat", "electric_coach", "lookout"], {1: "cow"}, ["car", "girl"]], "also one on a wagon that changes")

static func _on_floor(hands: Hands) -> Array:
	var found := hands.layout.pieces.values().map(func(piece): return piece.kind).filter(func(kind): return kind in SMALL)
	found.sort()
	return found

func _long_trains() -> void:
	var hands := _table()
	var train := _train(hands, Stock.BULLET)
	while hands.trains.has_room_for_wagon(train):
		hands.trains.add_wagon(train)
	check.same([train.wagons, train.ordinary()], [15, 15], "a train has at most 15 wagons")
	hands.trains.change_caboose(train)
	check.same(_names(train).count("bullet_coach"), 15, "and then gets no caboose")
	hands.trains.take_wagon(train)
	hands.trains.change_caboose(train)
	hands.trains.add_wagon(train)
	check.same([train.wagons, _names(train)[13], _names(train)[14]], [15, "bullet_coach", "lookout"], "the caboose is one of the 15, and no wagon pushes it off")
	hands.trains.change_caboose(train)
	check.same([train.wagons, _names(train)[14]], [15, "balcony"], "it still changes")
	hands = _table(3)
	train = _train(hands, Stock.DIESEL, [], Vector2(2, 0.5))
	hands.trains.change_caboose(train)
	check.same(_names(train), ["coach", "coach"], "a train without track for one more gets none")

func _stays_last() -> void:
	var hands := _table()
	var train := _train(hands, Stock.WESTERN)
	var wanted := ["coal_car", "open_wagon", "lookout"]
	var before: Vector2 = hands.trains.cars(train)[3].origin
	hands.trains.reverse(train)
	train.goes = true
	for i in 120:
		hands.trains.advance(STEP)
	var cars := hands.trains.cars(train)
	check.same([_names(train), cars[3].origin.x < cars[2].origin.x and cars[2].origin.x < cars[0].origin.x, cars[3].origin.x < before.x], [wanted, true, true], "a train that goes back pushes its caboose ahead")
	hands.trains.call("_throw_off", [train] as Array[Trains.Train])
	check.same(_names(hands.trains.loose[0]), wanted, "it is last after a crash")
	check.same(_names(Saved.from_text(Saved.to_text(hands)).trains.loose[0]), wanted, "also after a restart")
	var at: Vector2 = hands.trains.cars(hands.trains.loose[0])[3].origin
	hands.down(1, at, at, false)
	hands.move(1, Vector2(12, 0.5))
	check.same(_names(hands.carried[1].train), wanted, "in a hand that holds it by the caboose")
	hands.up(1, Vector2(12, 0.5))
	check.same([hands.trains.all.map(_names), hands.trains.loose.size()], [[wanted], 0], "and on the track again")

func _files() -> void:
	var hands := _table()
	_train(hands, Stock.WESTERN)
	_train(hands, Stock.ELECTRIC, ["electric_coach", "coal_car", "balcony"], Vector2(12, 0.5))
	_train(hands, Stock.BULLET, [], Vector2(6, 0.5))
	var text := Saved.to_text(hands)
	check.same(JSON.parse_string(text).trains.map(func(train): return [train.color, train.engine, train.get("kinds", [])]),
		[["turquoise", "western", ["coal_car", "open_wagon", "lookout"]], ["green", "electric", ["electric_coach", "coal_car", "balcony"]], ["purple", "bullet", []]], "a file has the names of the new engines and wagons")
	check.same(Saved.to_text(Saved.from_text(text)), text, "and is saved again as it was")
	for bad in ['"lookout","coal_car","open_wagon"', '"lookout","open_wagon","balcony"', '"lookout","lookout","lookout"']:
		check.yes(Saved.from_text(text.replace('"coal_car","open_wagon","lookout"', bad)) == null, "a file with the wagons %s is refused" % bad)

func _own_colors() -> void:
	for kind in range(Stock.NAMES.size()):
		var drawn := Stock.meshes(kind, [Shapes.TRAIN_COLORS[1], Shapes.TRAIN_COLORS[4]]).map(func(mesh): return mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR])
		check.same(drawn[0] == drawn[1], Stock.NAMES[kind] in ["tender", "open_wagon", "lookout", "balcony"], "only a caboose, the open wagon and the tender of the express look the same in every train, asked of a %s" % Stock.NAMES[kind])
	var train := Trains.Train.new()
	train.wagons = 2
	train.kinds.assign([Stock.COAL_CAR, Stock.BALCONY])
	check.same([View._car_key(train, 1, 5), View._car_key(train, 2, 5)], [Vector3i(Stock.COAL_CAR, 5, 0), Vector3i(Stock.BALCONY, 0, 0)], "the color of a train is that of its wagons, but not of its caboose")

func _all(hands: Hands) -> Array:
	var found := _on_floor(hands) + hands.held.values().map(func(it): return it.piece.kind).filter(func(kind): return kind in SMALL)
	for train in _trains(hands):
		found.append_array(_loads(train).values())
	found.sort()
	return found

static func _trains(hands: Hands) -> Array:
	return hands.trains.all + hands.trains.loose + hands.carried.values().filter(func(it): return it.has("train")).map(func(it): return it.train)

## What is wrong with the trains, or nothing.
func _faults(hands: Hands) -> Array:
	var found := []
	for train in _trains(hands):
		var names := _names(train)
		var cabooses := names.filter(func(name): return name in ["lookout", "balcony"]).size()
		if cabooses > 1 or cabooses == 1 and names[-1] not in ["lookout", "balcony"]:
			found.append(names)
		if train.kinds and train.kinds.size() != train.wagons or hands.trains.cars(train).size() != train.wagons + 1:
			found.append([train.kinds.size(), train.wagons])
		for place in train.loads:
			var on: String = names[place.x - 1] if place.x <= names.size() else "nothing"
			if on not in ["flat", "open_wagon", "coach", "salon", "bullet_coach", "electric_coach"] or on != "flat" and train.loads[place].kind not in RIDERS:
				found.append([train.loads[place].kind, on])
	return found

## Every step is one that a person can do with a train, and after each the caboose is the last and all things are still there.
func _random_play() -> void:
	var seen := {}
	for table in 32:
		seed(table)
		var hands := _table(20)
		for x in 20:
			hands.layout.put("straight", Vector2i(x, 4), 0)
		hands.trains.let_crash(table % 2 == 0)
		for i in SMALL.size():
			hands.layout.put(SMALL[i], Vector2i(i * 2, 8), 0)
		var wanted := _all(hands)
		for engine in [[Stock.WESTERN, []], [Stock.ELECTRIC, ["balcony"]]]:
			_train(hands, engine[0], engine[1], Vector2(19, [0.5, 4.5][hands.trains.all.size()]))
		for turn in 1200:
			var what := "nothing"
			if (hands.trains.all + hands.trains.loose).size() < 2:
				hands.carry(2, Vector2(19, [0.5, 4.5].pick_random()), randi() % Stock.ENGINES)
				hands.up(2, Vector2(19, hands.carried[2].at.y))
			if (hands.trains.all + hands.trains.loose).is_empty():
				continue
			var trains: Array = hands.trains.all + hands.trains.loose
			var train: Trains.Train = trains.pick_random()
			var is_on_track: bool = train in hands.trains.all
			match randi_range(0, 11) if is_on_track else randi_range(8, 11):
				0, 1:
					what = "plus"
					hands.trains.add_wagon(train)
				2:
					what = "minus"
					for i in [1, 1, 20].pick_random():
						hands.trains.take_wagon(train)
				3:
					what = "wagon key"
					hands.trains.change_wagon(train)
				4, 5:
					what = "caboose key"
					hands.trains.change_caboose(train)
				6:
					what = "many"
					for i in 15:
						hands.trains.add_wagon(train)
				7:
					what = "turn"
					hands.trains.reverse(train)
					train.goes = true
				8:
					what = "drive"
					for i in 30:
						hands.trains.advance(STEP)
				9:
					what = "lift"
					var at: Vector2 = hands.trains.cars(train)[randi_range(0, train.wagons)].origin
					hands.down(1, at, at, false)
					hands.hold(1, at)
					var to := Vector2(randf_range(0, 20), [0.5, 4.5, 7].pick_random())
					hands.move(1, to)
					check.same(_faults(hands), [], "in a hand, turn %d" % turn) if _faults(hands) else null
					hands.up(1, to)
				10:
					what = "load"
					var free: Array = hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind in SMALL)
					var car := randi_range(1, maxi(1, train.wagons))
					if free and train.wagons:
						var id: int = free.pick_random()
						var kind: String = hands.layout.pieces[id].kind
						if hands.trains.put_on(train, Vector2i(car, 0), {"kind": kind, "rides": kind in RIDERS}):
							hands.layout.take(id)
				11:
					what = "restart"
					var text := Saved.to_text(hands)
					var again := Saved.from_text(text)
					if not again:
						check.yes(false, "the table of turn %d can be read" % turn)
						return
					check.same((again.trains.all + again.trains.loose).map(_names), (hands.trains.all + hands.trains.loose).map(_names), "a restart at turn %d keeps all wagons" % turn)
					again.trains.let_crash(table % 2 == 0)
					hands = again
			for it in _trains(hands):
				var has_caboose: bool = it.ordinary() < it.wagons
				seen[[what, has_caboose]] = true
				for state in [["empty", it.wagons == 0], ["only a caboose", it.wagons == 1 and has_caboose], ["15 with a caboose", it.wagons == 15 and has_caboose], ["15 without", it.wagons == 15 and not has_caboose],
						["loose", it in hands.trains.loose and has_caboose], ["rider", has_caboose and it.loads.values().any(func(load): return load.kind in RIDERS)]]:
					if state[1]:
						seen[state[0]] = true
			if _faults(hands) or _all(hands) != wanted:
				check.same([_faults(hands), _all(hands)], [[], wanted], "table %d, after %s in turn %d" % [table, what, turn])
				break
	var missing := ["empty", "only a caboose", "15 with a caboose", "15 without", "loose", "rider"].filter(func(state): return not seen.has(state))
	for what in ["plus", "minus", "wagon key", "caboose key", "many", "turn", "drive", "lift", "load", "restart"]:
		if not seen.has([what, true]):
			missing.append(what)
	check.same(missing, [], "random play saw trains of every kind, and did everything to one with a caboose")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _key() -> void:
	Saved.path = "user://cabooses-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	for x in range(0, 16):
		main.hands.layout.put("straight", Vector2i(x, 3), 0)
	var train := _train(main.hands, Stock.STEAM, [], Vector2(12, 3.5))
	main.follow.selected = train
	_frame()
	var at: Vector2 = main.Follow.MENU_BUTTONS.caboose.get_center()
	var heard := []
	for i in 3:
		for wait in 60:
			_frame()
		main.sound._began.clear()
		_frame([[7, 1, at.x, at.y]])
		_frame([[7, 3, at.x, at.y]])
		_frame()
		heard.append([_names(train).slice(2), main.sound._began.keys(), main.shown_menu.ordinary])
	check.same(heard, [[["lookout"], ["click"], 2], [["balcony"], ["click"], 2], [[], ["knock"], 2]], "each tap on the key shows the next caboose, with a click when one comes and a knock when it goes")
	main.hands.trains.change_caboose(train)
	for wait in 400:
		_frame()
	main.free()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	check.same(main.hands.trains.all.map(_names), [["box", "flat", "lookout"]], "the caboose is there after a restart, without anything else that changed")
	main.free()
	DirAccess.remove_absolute(Saved.path)

## One finger drags the selected train off its track in the same frame in which another lifts from a key.
func _lifted_meanwhile() -> void:
	for key in ["more", "caboose"]:
		main = load("res://main.tscn").instantiate()
		main.now = func(): return clock
		root.add_child(main)
		main.set_process(false)
		for x in range(0, 16):
			main.hands.layout.put("straight", Vector2i(x, 3), 0)
		var train := _train(main.hands, Stock.DIESEL, [], Vector2(9, 3.5))
		main.follow.selected = train
		_frame()
		var at: Vector2 = main.Follow.MENU_BUTTONS[key].get_center()
		var from: Vector2 = main.view.camera.ground_to_screen(main.hands.trains.cars(train)[1].origin)
		for contact in [[1, 1, from.x, from.y], [2, 1, at.x, at.y]]:
			_frame([contact])
			for wait in 20:
				_frame()
		_frame([[1, 2, from.x, from.y + 150], [2, 3, at.x, at.y]])
		check.same([main.hands.carried.size(), main.hands.layout.busy.size()], [1, 0], "a train that is lifted during a tap on %s leaves its track free" % key)
		main.free()
		DirAccess.remove_absolute(Saved.path)

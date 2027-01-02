extends SceneTree

## The castle beside other pieces, wrecks on it, and what people do around it.

const Castle := preload("res://tests/castle.gd")
const Feel := preload("res://feel.gd")
const Fences := preload("res://tests/fences.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const EVENTS := 20000

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	for name in ["beside", "crossing", "switch", "turntable", "wrecks", "walkers", "people"]:
		if OS.get_cmdline_user_args().is_empty() or name in OS.get_cmdline_user_args():
			call("_" + name)
	check.finish(self, "Castle meets")

func _tick(hands: Hands) -> void:
	hands.trains.advance(STEP)
	hands.rescue.advance(STEP)
	hands.cranes.advance(STEP)
	hands.cars.advance(STEP)
	hands.motion.advance(STEP)

## By piece behind the climb, the longest that a train may stand there without its own stop, with crashes off and on.
const LONGEST := {"station": [9, 4], "wash": [11, 1], "shed": [17, 17], "crane": [17, 9]}

func _beside() -> void:
	for kind in LONGEST:
		for crashes in [false, true]:
			for way in [1, -1]:
				var hands := Hands.new()
				var id := Castle.loop(hands, 16, kind)
				hands.trains.let_crash(crashes)
				for cell in [Vector2i(12, 7), Vector2i(10, 7)]:
					hands.layout.put("cow", cell, 0)
				var trains := [Castle.place(hands, Vector2(6, 13.5), 2), Castle.place(hands, Vector2(12, 13.5), 2)]
				for train in trains:
					train.way = way
				var turned := 0
				var stands := [0.0, 0.0]
				var longest := 0.0
				var climbs := 0
				var was := [false, false]
				for frame in 60 * 300:
					_tick(hands)
					for i in 2:
						turned += int(trains[i].way != way)
						stands[i] = stands[i] + STEP if trains[i].speed == 0 and trains[i].stops_for <= 0 else 0.0
						longest = maxf(longest, stands[i])
						var on := Castle.is_on(trains[i], id)
						climbs += int(was[i] and not on)
						was[i] = on
				check.same([hands.trains.loose.size(), turned], [0, 0], "a %s behind the %s of the climb, crashes %s: no crash, and nobody turns back" % [kind, "end" if way > 0 else "beginning", crashes])
				check.yes(climbs >= 12 and longest < LONGEST[kind][int(crashes)], "and all drive on, found %d times over the castle and a wait of %.1f s" % [climbs, longest])

## A road that crosses the track in the first cell behind the castle.
func _crossing() -> void:
	for way in [1, -1]:
		var hands := Hands.new()
		Castle.loop(hands, 16)
		for y in range(6, 12):
			hands.layout.join_street(Vector2i(11, y), 1)
		check.yes(hands.layout.track_across(Vector2i(11, 9)) > 0, "a road crosses the track beside the castle")
		for cell in [Vector2i(11, 7), Vector2i(11, 11)]:
			check.yes(hands.layout.put("car", cell, 1) > 0, "a car fits on the road")
		var trains := [Castle.place(hands, Vector2(6, 13.5), 2), Castle.place(hands, Vector2(12, 13.5), 2)]
		for train in trains:
			train.way = way
		var hits := 0
		var late := 0
		var closed := 0
		var crossed := 0
		var side := {}
		for frame in 60 * 300:
			_tick(hands)
			var is_closed := hands.motion.closed.size() > 0
			closed += int(is_closed)
			for train in trains:
				for car in hands.trains.cars(train):
					var is_there: bool = Vector2i(car.origin.floor()) == Vector2i(11, 9)
					late += int(is_there and not is_closed)
					for id in hands.layout.cars:
						hits += int(car.origin.distance_to(hands.layout.cars[id].place().origin) < 0.4)
			for id in hands.layout.cars:
				var now: bool = hands.layout.cars[id].place().origin.y > 9.5
				crossed += int(side.has(id) and side[id] != now)
				side[id] = now
		check.same([hits, late], [0, 0], "way %d: no car drives into a train, and the crossing is closed while one is there" % way)
		check.yes(closed > 60 * 20 and closed < 60 * 280 and crossed >= 6, "it opens again, and cars cross, found %d s closed and %d times" % [closed / 60, crossed])

## A switch at each end of the castle, with a second way round it.
func _switch() -> void:
	for crashes in [false, true]:
		var hands := Hands.new()
		var id: int = hands.layout.put("castle", Vector2i(4, 9), 0)
		hands.layout.put("switch_right", Vector2i(10, 9), 0)
		hands.layout.put("switch_left", Vector2i(3, 9), 2)
		for x in range(12, 16):
			hands.layout.put("straight", Vector2i(x, 9), 0)
		hands.layout.put("end_stop", Vector2i(16, 9), 0)
		hands.layout.put("end_stop", Vector2i(1, 9), 2)
		hands.layout.put("curve", Vector2i(11, 11), 1)
		for x in range(4, 10):
			hands.layout.put("straight", Vector2i(x, 12), 0)
		hands.layout.put("curve", Vector2i(3, 12), 2)
		check.yes(hands.layout.loose_ends().size() < 3, "the track around the castle is joined, found %s" % [hands.layout.loose_ends()])
		hands.trains.let_crash(crashes)
		for switch in hands.layout.pieces:
			if Kinds.is_switch(hands.layout.pieces[switch].kind):
				hands.layout.let_alternate(switch, true)
		var train := Castle.place(hands, Vector2(7, 12.5), 2)
		var climbs := 0
		var was := false
		var still := 0.0
		var longest := 0.0
		for frame in 60 * 300:
			_tick(hands)
			var on := Castle.is_on(train, id)
			climbs += int(was and not on)
			was = on
			still = still + STEP if train.speed == 0 else 0.0
			longest = maxf(longest, still)
		check.same(hands.trains.loose, [] as Array[Trains.Train], "a switch beside the castle, crashes %s: no crash" % crashes)
		check.yes(climbs >= 8 and longest < 4, "the train goes on over the castle and round it, found %d times and a stop of %.1f s" % [climbs, longest])

func _turntable() -> void:
	var hands := Hands.new()
	var id: int = hands.layout.put("castle", Vector2i(4, 9), 0)
	var table: int = hands.layout.put("turntable", Vector2i(10, 9), 0)
	for x in range(-4, 4):
		hands.layout.put("straight", Vector2i(x, 9), 0)
	for x in range(13, 18):
		hands.layout.put("straight", Vector2i(x, 9), 0)
	for train_at in [Vector2(0, 9.5), Vector2(15, 9.5)]:
		hands.trains.clear()
		var train := Castle.place(hands, train_at, 1)
		train.way = 1 if hands.trains.cars(train)[0].x.x * (7 - train_at.x) > 0 else -1
		for frame in 60 * 12:
			_tick(hands)
		var turned := 0
		var climbs := 0
		var was := false
		for frame in 60 * 180:
			if frame in [0, 60 * 20, 60 * 60, 60 * 80]:
				hands.down(1, Vector2(11.5, 8.5))
				hands.up(1, Vector2(11.5, 8.5))
			var was_turning := hands.layout.moves.has(table)
			_tick(hands)
			turned += int(hands.layout.moves.has(table) and not was_turning)
			climbs += int(was and not Castle.is_on(train, id))
			was = Castle.is_on(train, id)
		check.same([turned, hands.trains.loose.size()], [4, 0], "a turntable beside the castle turns after each tap")
		check.yes(climbs >= 2, "and the train goes on over the castle, found %d times" % climbs)

func _wrecks() -> void:
	for meets in [3.0, 6.0, 9.0, 12.0]:
		seed(4)
		var hands := Hands.new()
		var id := Castle.loop(hands, 16)
		hands.trains.let_crash(true)
		for i in 2:
			var train := Castle.on_castle(hands, id, meets + 5 * i, 1)
			train.goes = true
			train.way = [1, -1][i]
		var fell := []
		var back := 0.0
		for frame in 60 * 120:
			_tick(hands)
			if hands.trains.loose.size() == 2 and fell.is_empty() and hands.trains.loose.all(func(train): return train.tumbles == 0):
				for train in hands.trains.loose:
					for car in hands.trains.cars(train):
						var cell := Vector2i(car.origin.floor())
						fell.append([hands.layout.is_free(cell), car.origin.distance_to(Vector2(6.5, 7.5)) < 6])
			if fell and hands.trains.all.size() == 2 and not hands.rescue.is_at_work():
				back = frame * STEP
				break
		check.same(fell, [[true, true], [true, true], [true, true], [true, true]], "after a crash near %.0f all cars lie on free floor beside the mountain" % (meets + 2.5))
		check.yes(back > 0 and back < 60, "and the rescue train puts both back, found after %.0f s" % back)

## Animals and people go round the mountain, and a fence ends at it.
func _walkers() -> void:
	seed(7)
	var hands := Hands.new()
	var id: int = hands.layout.put("castle", Vector2i(5, 9), 0)
	Fences.draw(hands, [Vector2(1.5, 12.5), Vector2(1.5, 3.5), Vector2(13.5, 3.5), Vector2(13.5, 12.5), Vector2(1.5, 12.5)])
	check.same(hands.layout.fence_arms(Vector2i(1, 7)) > 0, true, "there is a fence around it")
	for toy in [["shepherd", 3, 10], ["sheep", 4, 11], ["sheep", 11, 5], ["sheep", 11, 11], ["cow", 3, 6], ["farmer", 11, 8], ["dog", 8, 11]]:
		check.yes(hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), 0) > 0, "a %s stands beside the castle" % toy[0])
	var cells := hands.layout.cells_of(id)
	var inside := 0
	var moved := 0.0
	var before := {}
	for frame in 60 * 240:
		hands.walkers.advance(STEP)
		hands.visits.advance(STEP)
		hands.herding.advance(STEP, [])
		hands.feeding.advance(STEP, [])
		for walker in hands.layout.walkers:
			var at: Vector2 = hands.layout.walkers[walker].at
			inside += int(Vector2i(at.floor()) in cells)
			moved += at.distance_to(before.get(walker, at))
			before[walker] = at
	check.same(inside, 0, "nobody walks into the mountain")
	check.yes(moved > 20, "though all go about, found %.0f cells" % moved)

## Four people who draw, tap, lift, drop and put away pieces around and on castles, while the trains run.
func _people() -> void:
	const More := preload("res://tests/more.gd")
	for start in [5, 6]:
		seed(start)
		var wrong := [0, 0]
		var seen := {"castles": 0, "on": 0, "lifted": 0, "loose": 0}
		for crashes in [false, true]:
			var hands := Hands.new()
			hands.trains.let_crash(crashes)
			Castle.loop(hands)
			var at := {}
			for event in EVENTS / 4:
				if not hands.layout.find("castle") and hands.held.is_empty():
					hands.clear()
					at.clear()
					Castle.loop(hands)
				var castle := hands.layout.find("castle")
				var finger := randi_range(1, 4)
				if not at.has(finger):
					at[finger] = Vector2(randf_range(0, 14), randf_range(0, 15))
					if castle and randf() < 0.6:
						var along := randf_range(0, 18)
						at[finger] = hands.layout.spot(castle, along).origin - Layout.lean * Kinds.height("castle", along)
					var what := randf()
					if what < 0.25:
						hands.carry(finger, at[finger])
					elif what < 0.35 and hands.layout.pieces.size() < 60:
						hands.bring(finger, ["castle", "straight", "switch_left", "station", "sheep", "tree", "shed", "fence"].slice(0, 7).pick_random(), at[finger])
					else:
						hands.down(finger, at[finger], at[finger] + Layout.lean * 0.33, randf() < 0.5)
						if randf() < 0.3:
							hands.hold(finger, at[finger])
							seen.lifted += int(hands.held.has(finger) and hands.held[finger].piece.kind == "castle")
				elif randf() < 0.25:
					if randf() < 0.1:
						hands.cancel(finger)
					elif randf() < 0.1:
						hands.put_away(finger)
					else:
						hands.up(finger, at[finger])
					at.erase(finger)
				else:
					at[finger] += Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 2)
					hands.move(finger, at[finger])
				for train in hands.trains.all:
					train.goes = true
				hands.trains.advance(1 / 30.0)
				hands.walkers.advance(1 / 30.0, at.values())
				hands.rescue.advance(1 / 30.0, at.values())
				wrong[0] += _inside(hands)
				wrong[1] += hands.trains._touching().size() if not crashes else 0
				seen.castles += hands.layout.pieces.values().filter(func(piece): return piece.kind == "castle").size()
				seen.on += hands.trains.all.filter(func(train): return train.track.any(func(entry): return hands.layout.pieces[entry.x].kind == "castle")).size()
				seen.loose += hands.trains.loose.size()
		print("%d events by four people around castles: %s" % [EVENTS / 2, seen])
		check.same(wrong, [0, 0], "no car lies inside a mountain, and no train is in another")
		check.yes(seen.castles > 5000 and seen.on > 500 and seen.lifted > 50 and seen.loose > 100, "with castles on the table and in hands, and trains on them")

## How many cars of loose trains lie in a cell of a castle.
func _inside(hands: Hands) -> int:
	var found := 0
	for train in hands.trains.loose:
		for car in hands.trains.cars(train):
			var below := hands.layout.owner_of(Vector2i(car.origin.floor()))
			found += int(below and hands.layout.pieces.has(below) and hands.layout.pieces[below].kind == "castle")
	return found

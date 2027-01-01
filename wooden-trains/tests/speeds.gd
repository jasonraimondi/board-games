extends SceneTree

## The lever and the wagons of a train: every step and every length on every kind of track, among other trains, in the menu and in a file.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const Traffic := preload("res://tests/traffic.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const FRAME := 16
## From the slowest to the fastest, in cells for each second, and the length of a train by its number of wagons.
const PACES := [0.0, 1.0, 2.0, 3.5]
const LENGTHS := [0.82, 1.76, 2.7, 3.64, 4.58, 5.52, 6.46, 7.4, 8.34, 9.28, 10.22, 11.16, 12.1, 13.04, 13.98, 14.92]
## One line of every kind that a train rides on. "-" before a kind means that it is entered through its second end.
const LINE := ["straight", "straight", "curve", "-curve", "tight_curve", "-tight_curve", "straight", "switch_right", "switch_left", "bridge", "tunnel", "tight_curve", "-tight_curve",
	"-tight_curve", "tight_curve", "drawbridge", "short_right", "wide_curve", "-wide_curve", "turntable", "cross", "switch_three", "long_bridge", "station", "road", "straight", "straight"]
## Enough straights for the longest train.
const LONG := ["straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight"]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	seed(8)
	_each_step()
	_parked()
	_one_behind_the_other()
	_every_length_on_every_track()
	_wagons_on_and_off()
	_no_room()
	_ring_shorter_than_the_train()
	_ring_as_long_as_the_train()
	_comes_back_to_itself()
	_over_a_turntable()
	_over_a_drawbridge()
	_on_a_small_ring_with_gates()
	_fast_to_the_end()
	_in_the_hand()
	_falls_further()
	_long_trains_crash()
	_random_tables()
	_saved()
	_menu()
	check.finish(self, "Speeds")

func _row(length: int) -> Hands:
	var hands := Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

func _place(hands: Hands, at: Vector2, wagons := 2, step := 2, way := 1) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = wagons
	var train := hands.trains.landing(at, like)
	if train:
		train.color = hands.next_color()
		train.way = way
		hands.trains.add(train)
		train.set_step(step)
	return train

func _drive(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		hands.trains.advance(STEP)

func _nose(hands: Hands, train: Trains.Train) -> Vector2:
	return hands.trains.cars(train)[0].origin

## Whether two cars of one train or of two trains touch. Those that are coupled do not count.
func _touch(hands: Hands, one: Trains.Train, other: Trains.Train) -> bool:
	var some := hands.trains.cars(one)
	var others := hands.trains.cars(other)
	for i in some.size():
		for j in others.size():
			if (one != other or j > i + 1) and some[i].origin.distance_squared_to(others[j].origin) < 1 and Geometry2D.intersect_polygons(Traffic._outline(some[i]), Traffic._outline(others[j])):
				if absf(hands.trains.heights(one)[i].x - hands.trains.heights(other)[j].x) < 0.2:
					return true
	return false

func _each_step() -> void:
	for wagons in [0, 2, 5, 15]:
		for step in 4:
			var hands := _row(40)
			var train := _place(hands, Vector2(4, 0.5), wagons, step)
			_drive(hands, 2)
			var from := _nose(hands, train).x
			_drive(hands, 4)
			check.yes(absf(_nose(hands, train).x - from - 4 * PACES[step]) < 0.001, "with %d wagons, step %d gives %.1f cells in a second, found %.2f" % [wagons, step, PACES[step], (_nose(hands, train).x - from) / 4])
	var hands := _row(60)
	var train := _place(hands, Vector2(4, 0.5), 2, 1)
	_drive(hands, 1)
	for step in [3, 1, 2]:
		train.set_step(step)
		var last := train.speed
		var most := 0.0
		for i in 120:
			hands.trains.advance(STEP)
			most = maxf(most, absf(train.speed - last))
			last = train.speed
		check.yes(train.speed == PACES[step] and most < 0.07, "a driving train changes to step %d without a jerk, found %.2f" % [step, most])
	hands.trains.reverse(train)
	_drive(hands, 3)
	check.same([train.way, train.step(), train.speed], [-1, 2, 2.0], "and keeps its step when it is sent back")

func _parked() -> void:
	var hands := _row(20)
	var train := _place(hands, Vector2(10, 0.5), 2, 3)
	_drive(hands, 1)
	train.set_step(0)
	_drive(hands, 1.5)
	var stood := hands.trains.cars(train)
	_drive(hands, 30)
	check.same([hands.trains.cars(train), train.step(), train.pace, train.way], [stood, 0, 3, 1], "a train that is parked stays, and remembers its step")
	train.goes = true
	_drive(hands, 0.8)
	check.same([train.step(), train.speed > 2], [3, true], "a tap on it sends it off at that step")
	while train.waits <= 0:
		_drive(hands, STEP)
	train.set_step(0)
	stood = hands.trains.cars(train)
	_drive(hands, 30)
	check.same([hands.trains.cars(train), train.way], [stood, 1], "at the end of the track it does not turn round while it is parked")
	train.set_step(1)
	_drive(hands, 4)
	check.yes(train.way == -1 and train.speed == 1 and _nose(hands, train).x < stood[0].origin.x - 1, "but once it is sent off")
	hands = _row(30)
	var stands := _place(hands, Vector2(15, 0.5), 2, 0)
	var runs := _place(hands, Vector2(5, 0.5), 2, 3)
	while runs.way == 1:
		_drive(hands, STEP)
	var gap := (hands.trains.cars(stands)[2].origin.x - _nose(hands, runs).x) - 0.82
	check.yes(gap >= 0.1 - 0.001 and gap < 1.2, "a fast train stops behind one that is parked and goes back, found %.2f" % gap)

func _ring() -> Hands:
	var hands := Hands.new()
	for piece in [["curve", 12, 0, 0], ["curve", 13, 5, 1], ["curve", 1, 6, 2], ["curve", 0, 1, 3]]:
		hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 12):
		hands.layout.put("straight", Vector2i(x, 0), 0)
		hands.layout.put("straight", Vector2i(x, 6), 0)
	for y in [2, 3, 4]:
		hands.layout.put("straight", Vector2i(0, y), 1)
		hands.layout.put("straight", Vector2i(13, y), 1)
	check.same(hands.layout.loose_ends(), [], "the ring is closed")
	return hands

func _one_behind_the_other() -> void:
	for steps in [[1, 3], [1, 2], [2, 3], [3, 1]]:
		for wagons in [[2, 2], [5, 0], [5, 5], [0, 5], [15, 2], [15, 15]]:
			for way in [1, -1]:
				var hands := _ring()
				var one := _place(hands, Vector2(7, 0.5), wagons[0], steps[0], way)
				# On the other side of the ring, the same way round leads back.
				var other := _place(hands, Vector2(7, 6.5), wagons[1], steps[1], way)
				var is_same_way := hands.trains.cars(one)[0].x.x * hands.trains.cars(other)[0].x.x < 0
				if not is_same_way:
					hands.trains.reverse(other)
				_drive(hands, 1)
				var ways := [one.way, other.way]
				var touched := 0
				var gone := [0.0, 0.0]
				var turned := 0
				var last := [_nose(hands, one), _nose(hands, other)]
				for i in 60 * 60:
					hands.trains.advance(STEP)
					touched += int(_touch(hands, one, other))
					turned += int([one.way, other.way] != ways)
					for t in 2:
						var now := _nose(hands, [one, other][t])
						gone[t] += last[t].distance_to(now)
						last[t] = now
				var slowest: float = PACES[steps.min()]
				check.same([touched, turned], [0, 0], "steps %s with %s wagons, way %d: one train stays behind the other and never turns back" % [steps, wagons, way])
				check.yes(gone.all(func(cells): return absf(cells / 60 - slowest) < 0.25), "and both go as fast as the slower one, found %.2f and %.2f" % [gone[0] / 60, gone[1] / 60])

## Lays pieces one after the other. Returns their ids.
func _lay_line(layout: Layout, kinds: Array) -> Array:
	var joint := Vector3i(0, 1, 0)
	var found := []
	for name: String in kinds:
		var first := 1 if name.begins_with("-") else 0
		var kind := name.trim_prefix("-")
		for turn in 4:
			var end := Kinds.ends(kind, Vector2i.ZERO, turn)[first]
			if end.z == (joint.z + 2) % 4:
				var cell := Vector2i(joint.x - end.x, joint.y - end.y) / 2
				found.append(layout.put(kind, cell, turn))
				check.yes(found[-1] > 0, "there is room for a %s" % name)
				joint = Kinds.ends(kind, cell, turn)[1 - first]
				break
	return found

## From here to the middle line of the nearest track below the train.
func _off(layout: Layout, train: Trains.Train, at: Vector2) -> float:
	var nearest := INF
	for entry in train.track:
		var path := absi(entry.y) - 1
		var parts := ceili(layout.length(entry.x, path) / 0.05)
		for i in parts:
			var from := layout.spot(entry.x, layout.length(entry.x, path) * i / parts, path).origin
			var to := layout.spot(entry.x, layout.length(entry.x, path) * (i + 1) / parts, path).origin
			nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)))
	return nearest

func _every_length_on_every_track() -> void:
	for wagons in range(6) + [10, 15]:
		for step in [1, 3]:
			var hands := Hands.new()
			var ids := _lay_line(hands.layout, LINE + LONG)
			for x in range(-16, 0):
				hands.layout.put("straight", Vector2i(x, 0), 0)
			var train := _place(hands, Vector2(-2.5, 0.5), wagons, step)
			var last := hands.trains.cars(train)
			check.yes(last.size() == wagons + 1 and is_equal_approx(train.length(), LENGTHS[wagons]), "a train with %d wagons is %.2f long, found %.2f" % [wagons, LENGTHS[wagons], train.length()])
			var most := {"jump": 0.0, "off": 0.0, "apart": 0.0, "near": INF}
			var bumps := 0
			var slow := 0
			var been := {}
			var is_off := 0
			for frame in 60 * 200:
				var waited := train.waits > 0
				hands.trains.advance(STEP)
				bumps += int(train.waits > 0 and not waited)
				if bumps == 2:
					break
				var cars := hands.trains.cars(train)
				is_off += int(not hands.trains.is_on_track(train))
				for entry in train.track:
					been[entry.x] = true
				for i in cars.size():
					most.jump = maxf(most.jump, cars[i].origin.distance_to(last[i].origin))
					if frame % 7 == 0:
						for axle in [-Trains.AXLE, Trains.AXLE]:
							most.off = maxf(most.off, _off(hands.layout, train, cars[i] * Vector2(axle, 0)))
					if i:
						most.apart = maxf(most.apart, (cars[i] * Vector2(0.41, 0)).distance_to(cars[i - 1] * Vector2(-0.41, 0)))
						most.near = minf(most.near, cars[i].origin.distance_to(cars[i - 1].origin))
				# Only at the two ends of the line and at the station may it be slower.
				slow += int(train.speed < PACES[step] and not train.track.any(func(entry): return hands.layout.pieces[entry.x].kind == "station") and train.track.any(func(entry): return hands.layout.pieces[entry.x].kind in ["turntable", "drawbridge", "bridge"]))
				last = cars
			check.same([bumps, ids.filter(func(id): return not been.has(id)), is_off, slow], [2, [], 0, 0], "with %d wagons at step %d it runs over every piece to both ends, and slows down on none" % [wagons, step])
			check.yes(most.jump <= PACES[step] * STEP * 1.05 and most.off < 0.02 and most.apart < 0.5 and most.near > 0.6, "its wagons stay on the track and together, without a jump, found %s" % most)

func _wagons_on_and_off() -> void:
	for way in [1, -1]:
		var hands := Hands.new()
		_lay_line(hands.layout, LONG + LINE + LONG)
		var train := _place(hands, Vector2(1.5, 0.5), 0, 2)
		_drive(hands, 12)
		if way < 0:
			hands.trains.reverse(train)
			_drive(hands, 1)
		var wrong := 0
		var counts := {}
		var version := hands.layout.version
		for i in 200:
			var before := hands.trains.cars(train)
			var is_more := i / 15 % 2 == 0
			if is_more:
				var had_room := hands.trains.has_room_for_wagon(train)
				hands.trains.add_wagon(train)
				wrong += int(had_room != (hands.trains.cars(train).size() == before.size() + 1))
			else:
				hands.trains.take_wagon(train)
				wrong += int(hands.trains.cars(train).size() != maxi(1, before.size() - 1))
			var after := hands.trains.cars(train)
			for car in mini(before.size(), after.size()):
				wrong += int(before[car] != after[car])
			counts[train.wagons] = true
			wrong += int(not hands.trains.is_on_track(train) or _touch(hands, train, train))
			_drive(hands, 0.35)
			wrong += int(not hands.trains.is_on_track(train))
			wrong += train.track.filter(func(entry): return hands.layout.busy.get(entry.x) != train).size()
		check.same([wrong, counts.size(), hands.layout.version], [0, 16, version], "way %d: wagons come and go at the end of a driving train, none to 15, and no other car moves" % way)

func _no_room() -> void:
	var hands := _row(20)
	var train := _place(hands, Vector2(1.3, 0.5), 2, 0)
	check.same([hands.trains.has_room_for_wagon(train), snappedf(_nose(hands, train).x, 0.01)], [false, 2.29], "at the end of the track there is no room for one more wagon")
	hands.trains.add_wagon(train)
	check.same(train.wagons, 2, "and none comes")
	train.set_step(1)
	_drive(hands, 1.4)
	check.same(hands.trains.has_room_for_wagon(train), true, "until the train has gone on")
	hands = _row(20)
	var behind := _place(hands, Vector2(4.5, 0.5), 2, 0)
	train = _place(hands, Vector2(7.7, 0.5), 2, 0)
	check.same(hands.trains.has_room_for_wagon(train), false, "nor in front of another train")
	hands.trains.remove(behind)
	check.same(hands.trains.has_room_for_wagon(train), true, "until that is gone")
	hands = _row(40)
	train = _place(hands, Vector2(25, 0.5), 2, 0)
	for i in 14:
		hands.trains.add_wagon(train)
	check.same([train.wagons, hands.trains.has_room_for_wagon(train)], [15, false], "15 are the most")
	for i in 17:
		hands.trains.take_wagon(train)
	check.same([train.wagons, hands.trains.cars(train).size()], [0, 1], "and an engine alone is the least")
	_close_in_tight_curves()
	hands = _row(20)
	train = _place(hands, Vector2(4, 0.5), 2, 0)
	hands.trains.add_wagon(train)
	hands.trains.free_piece(train.track.back().x)
	check.same([train.stands.size(), hands.trains.heights(train).size()], [4, 4], "a long train that loses its track lies there with all its cars")

## Where two tight curves meet, a car in each comes nearest to the other.
func _close_in_tight_curves() -> void:
	for kinds in [["tight_curve", "tight_curve"], ["tight_curve", "-tight_curve"]]:
		var hands := Hands.new()
		var ids := _lay_line(hands.layout, ["straight", "straight", "straight", "straight", "straight"] + kinds + ["straight", "straight", "straight", "straight"])
		var ahead := Trains.Train.new()
		ahead.wagons = 0
		ahead.track = [Vector2i(ids[7], 1), Vector2i(ids[6], 1 if kinds[1] == "tight_curve" else -1)]
		ahead.at = 0.05
		ahead.color = 1
		hands.trains.add(ahead)
		var train := _place(hands, Vector2(2, 0.5), 0, 3)
		var touched := 0
		for i in 300:
			hands.trains.advance(STEP)
			touched += int(_touch(hands, train, ahead))
		check.same([touched, train.waits > 0 or train.way == -1], [0, true], "in %s a train stops before it touches the one ahead" % [kinds])
	# The last wagon of the one ahead ends right where the curves meet, and either end of the other train comes toward it.
	for way in [1, -1]:
		var both := Hands.new()
		var ids := _lay_line(both.layout, ["straight", "straight", "straight", "straight", "straight", "tight_curve", "tight_curve", "straight", "straight", "straight", "straight"])
		var stands := Trains.Train.new()
		stands.track = [Vector2i(ids[8], 1), Vector2i(ids[7], 1), Vector2i(ids[6], 1)]
		stands.at = stands.length() - both.layout.length(ids[6]) - 1
		stands.color = 1
		both.trains.add(stands)
		var comes := Trains.Train.new()
		comes.track = [Vector2i(ids[3], 1), Vector2i(ids[2], 1), Vector2i(ids[1], 1), Vector2i(ids[0], 1)]
		if way < 0:
			comes.track = [Vector2i(ids[0], -1), Vector2i(ids[1], -1), Vector2i(ids[2], -1), Vector2i(ids[3], -1)]
		comes.at = 0.5
		comes.way = way
		comes.goes = true
		both.trains.add(comes)
		var touched := 0
		for i in 300:
			both.trains.advance(STEP)
			touched += int(_touch(both, comes, stands))
		check.same([touched, comes.gone != 0], [0, true], "a train going %d stops before it touches a wagon in the next tight curve" % way)
	var hands := _row(12)
	_place(hands, Vector2(2.59, 0.5), 0, 0)
	var train := _place(hands, Vector2(6, 0.5), 2, 0)
	train.track = [Vector2i(7, 1), Vector2i(6, 1), Vector2i(5, 1)]
	train.at = 0.74
	check.same(hands.trains.has_room_for_wagon(train), false, "a new wagon keeps off the train behind it")

func _ring_shorter_than_the_train() -> void:
	for wagons in 6:
		var hands := Hands.new()
		for i in 4:
			hands.layout.put("tight_curve", [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0)][i], i)
		check.same(hands.layout.loose_ends(), [], "four tight curves are a ring")
		var train := _place(hands, Vector2(1.5, 0.5), wagons)
		check.same(train != null, wagons <= 2, "a train with %d wagons %s on it" % [wagons, "fits" if wagons <= 2 else "does not fit"])
		if train:
			_drive(hands, 5)
			check.same([hands.trains.has_room_for_wagon(train), train.speed, _touch(hands, train, train)], [wagons < 2, 2.0, false], "goes round, and gets no more wagons than fit")
	var hands := Hands.new()
	for i in 4:
		hands.layout.put("curve", [Vector2i(4, 2), Vector2i(5, 4), Vector2i(3, 5), Vector2i(2, 3)][i], i)
	var train := _place(hands, Vector2(4.5, 2.5), 5, 3)
	var touched := 0
	for i in 60 * 20:
		hands.trains.advance(STEP)
		touched += int(_touch(hands, train, train))
	check.same([touched, train.speed, train.way], [0, 3.5, 1], "the longest goes round the usual ring")

## Rings of usual curves with straights on two sides, up to one that is just longer than the longest train.
func _ring_as_long_as_the_train() -> void:
	for wagons in [13, 14, 15]:
		for straights in [2, 3]:
			var hands := _small_ring(straights)
			var train := _place(hands, Vector2(4.5, 2.5), wagons, 3)
			var fits: bool = LENGTHS[wagons] + 0.34 < 9.42 + 2 * straights
			check.same(train != null, fits, "a train with %d wagons %s on a ring %.1f long" % [wagons, "fits" if fits else "does not fit", 9.42 + 2 * straights])
			if not train:
				continue
			var touched := 0
			var slowest := INF
			_drive(hands, 2)
			for i in 60 * 20:
				hands.trains.advance(STEP)
				touched += int(_touch(hands, train, train))
				slowest = minf(slowest, train.speed)
			check.same([touched, slowest, train.way, hands.trains.has_room_for_wagon(train)], [0, 3.5, 1, [wagons, straights] in [[13, 3], [14, 3]]], "goes round behind its own last wagon, and one more wagon comes only if it fits")
	var hands := _small_ring(3)
	hands.trains.let_crash(true)
	var train := _place(hands, Vector2(4.5, 2.5), 15, 3)
	_drive(hands, 20)
	check.same([hands.trains.crashes_version, train.speed], [0, 3.5], "nor does it crash into that")

func _small_ring(straights: int) -> Hands:
	var hands := Hands.new()
	for piece in [["curve", 4 + straights, 2, 0], ["curve", 5 + straights, 4, 1], ["curve", 3, 5, 2], ["curve", 2, 3, 3]]:
		hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for i in straights:
		hands.layout.put("straight", Vector2i(4 + i, 2), 0)
		hands.layout.put("straight", Vector2i(4 + i, 5), 0)
	check.same(hands.layout.loose_ends(), [], "the small ring is closed")
	return hands

## A stem that leads over a cross or a switch into a loop, and out of it again.
func _comes_back_to_itself() -> void:
	for crashes in [false, true]:
		for wagons in 6:
			for step in [1, 2, 3]:
				var hands := Hands.new()
				hands.trains.let_crash(crashes)
				var loop := ["straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "cross", "tight_curve", "tight_curve", "tight_curve"]
				var ids := _lay_line(hands.layout, loop)
				var up := Vector2i(hands.layout.pieces[ids[8]].cell)
				for y in range(1, 9):
					hands.layout.put("straight", up + Vector2i(0, -y), 1)
				var train := _place(hands, Vector2(4, 0.5), wagons, step)
				var touched := 0
				var ends := {}
				for i in 60 * 60:
					hands.trains.advance(STEP)
					touched += int(_touch(hands, train, train))
					if train.waits > 0:
						ends[_nose(hands, train).round()] = true
				check.same([touched, hands.trains.all.size(), train.wagons], [0, 1, wagons], "crashes %s: a train with %d wagons at step %d never drives into itself" % [crashes, wagons, step])
				check.same(ends.keys().any(func(at): return at.y < -3), wagons <= 2, "it %s" % ("comes out on the other side" if wagons <= 2 else "is too long for the loop, waits and goes back"))
	for wagons in 6:
		var hands := Hands.new()
		# The branch of the switch leads round to its straight end.
		var ids := _lay_line(hands.layout, ["straight", "straight", "straight", "straight", "straight", "straight", "switch_right", "tight_curve", "straight", "tight_curve", "tight_curve"])
		check.yes(hands.layout.next(hands.layout.ends(ids[6])[2]).x == ids[-1], "the loop ends at the branch")
		var train := _place(hands, Vector2(4, 0.5), wagons, 3)
		var touched := 0
		var least := INF
		var back := false
		for i in 60 * 60:
			hands.trains.advance(STEP)
			touched += int(_touch(hands, train, train))
			back = back or train.way == 1 and hands.trains.cars(train)[0].x.x < -0.99 and _nose(hands, train).x < 3
			least = minf(least, train.speed)
		check.same([touched, back], [0, LENGTHS[wagons] < 3.36], "with %d wagons a train %s" % [wagons, "comes back round a loop with a switch" if LENGTHS[wagons] < 3.36 else "goes back before its own end"])
	for crashes in [false, true]:
		for longer in [0, 4]:
			var hands := Hands.new()
			hands.trains.let_crash(crashes)
			var side := LONG.slice(0, longer)
			# Out of the cross, round three corners and through it again.
			_lay_line(hands.layout, LONG + ["straight", "cross", "straight"] + side + ["curve", "straight"] + side + ["curve"] + side + ["curve", "straight", "straight"] + side)
			for y in range(1, 18):
				hands.layout.put("straight", Vector2i(17, -y), 1)
			check.same(hands.layout.loose_ends().size(), 2, "the loop leads through its own cross")
			var train := _place(hands, Vector2(8, 0.5), 15, 3)
			var touched := 0
			var came_out := false
			for i in 60 * 60:
				hands.trains.advance(STEP)
				touched += int(_touch(hands, train, train))
				came_out = came_out or _nose(hands, train).y < -16
			check.same([touched, came_out, hands.trains.crashes_version], [0, longer > 0, 0], "crashes %s: the longest train %s" % [crashes, "passes behind its own end" if longer else "is too long for this loop, and goes back"])

func _star() -> Hands:
	var hands := Hands.new()
	for i in range(-16, 6):
		hands.layout.put("straight", Vector2i(i, 5), 0)
		hands.layout.put("straight", Vector2i(14 - i, 5), 0)
	for y in range(-6, 4):
		hands.layout.put("straight", Vector2i(7, y), 1)
		hands.layout.put("straight", Vector2i(7, y + 13), 1)
	hands.layout.put("turntable", Vector2i(6, 5), 0, 100)
	return hands

func _over_a_turntable() -> void:
	for wagons in range(6) + [15]:
		for step in [1, 2, 3]:
			for way in [1, -1]:
				for wait in [0.0, 0.3, 0.9]:
					var hands := _star()
					# Its nose must not be on the turntable yet.
					var start := 1 if wagons < 15 else -8
					var train := _place(hands, Vector2(start if way > 0 else 15 - start, 5.5), wagons, step, way)
					while hands.layout.busy.get(100) != train:
						_drive(hands, STEP)
					_drive(hands, wait / PACES[step])
					hands._tap(100)
					var turned_below := 0
					var slowed := 0
					var is_across := false
					for i in 60 * 30:
						hands.trains.advance(STEP)
						var is_on := train.track.any(func(entry): return entry.x == 100)
						turned_below += int(hands.layout.moves.has(100) and is_on and train.track.size() > 1)
						slowed += int(is_on and train.speed < PACES[step] and hands.layout.pieces[100].way == 0)
						is_across = is_across or absf(_nose(hands, train).y - 5.5) > 1.6
						if hands.layout.pieces[100].way == 1 and not hands.layout.moves.has(100) and not is_on:
							break
					check.same([turned_below, hands.layout.pieces[100].way, is_across], [0, 1, wagons <= 2], "%d wagons, step %d, way %d, tapped %.1f cells late: the train %s" % [wagons, step, way, wait, "turns with the deck" if wagons <= 2 else "drives across, and the deck turns after it"])
					check.yes((slowed == 0) == (wagons > 2), "and %s" % ("stops for it" if wagons <= 2 else "does not even slow down"))
	var hands := _star()
	var train := _place(hands, Vector2(7.5, 5.5), 4, 0)
	var stood := hands.trains.cars(train)
	hands._tap(100)
	_drive(hands, 5)
	check.same([hands.layout.pieces[100].way, hands.layout.wishes, hands.trains.cars(train), train.way], [0, {}, stood, 1], "below a long train that is parked, a tap does nothing")
	for i in 4:
		hands.trains.take_wagon(train)
	hands._tap(100)
	_drive(hands, 5)
	check.same([hands.layout.pieces[100].way, train.track.size()], [1, 1], "without its wagons it turns with the deck")
	hands._tap(100)
	_drive(hands, 0.5)
	check.same(hands.trains.has_room_for_wagon(train), false, "no wagon comes while the deck turns")
	_drive(hands, 2)
	for i in 3:
		hands.trains.add_wagon(train)
	check.same([train.wagons, train.track.size() > 1, hands.trains.is_on_track(train)], [3, true, true], "and afterwards they reach beyond it")

func _over_a_drawbridge() -> void:
	for wagons in [0, 3, 5, 15]:
		for step in [1, 3]:
			var hands := _row(60)
			hands.layout.take(21)
			hands.layout.take(22)
			hands.layout.take(23)
			hands.layout.put("drawbridge", Vector2i(20, 0), 0, 100)
			var train := _place(hands, Vector2(12 if wagons < 15 else 8, 0.5), wagons, step)
			while not train.track.any(func(entry): return entry.x == 100):
				_drive(hands, STEP)
			hands._tap(100)
			var opened_below := 0
			var slowest := INF
			while not hands.layout.pieces[100].way:
				_drive(hands, STEP)
				opened_below += int(hands.layout.pieces[100].way and train.track.any(func(entry): return entry.x == 100))
				slowest = minf(slowest, train.speed)
			check.same([opened_below, slowest], [0, PACES[step]], "a drawbridge stays closed until the last of %d wagons is off, at step %d" % [wagons, step])
			hands.trains.reverse(train)
			var least := INF
			for i in 60 * 12:
				hands.trains.advance(STEP)
				least = minf(least, hands.trains.cars(train)[-1].origin.x - 0.41)
			check.yes(least >= 23 - 0.001, "and wagons that are pushed to the open bridge stop before it, found %.2f" % least)

## A train that is nearly as long as its ring never lets a turntable or a drawbridge in it move. In a ring that is a little longer it
## does, and then stops before it on both sides.
func _on_a_small_ring_with_gates() -> void:
	for kind in ["drawbridge", "turntable"]:
		for straights in [4, 12]:
			for step in [1, 3]:
				var hands := _small_ring(straights)
				for id in hands.layout.pieces.keys():
					if hands.layout.pieces[id].cell in [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)]:
						hands.layout.take(id)
				check.yes(hands.layout.put(kind, Vector2i(5, 5), 0, 100) > 0, "a %s lies in the ring" % kind)
				var train := _place(hands, Vector2(5.5, 2.5), 15, step)
				_drive(hands, 2)
				hands._tap(100)
				var below := 0
				var touched := 0
				var waited := false
				for i in 60 * 60:
					hands.trains.advance(STEP)
					below += int(hands.layout.pieces[100].way and train.track.any(func(entry): return entry.x == 100))
					touched += int(_touch(hands, train, train))
					waited = waited or train.is_at_gate
				check.same([below, touched, hands.layout.pieces[100].way, waited], [0, 0, 0 if straights == 4 else 1, straights == 12], "the longest train at step %d keeps a %s %s" % [step, kind, "still as long as it goes round" if straights == 4 else "waiting until it is past"])
				if straights == 4:
					train.set_step(0)
					_drive(hands, 3)
					check.same([hands.layout.wishes, hands.layout.pieces[100].way], [{}, 0], "and a tap is forgotten once it stops")
				else:
					hands._tap(100)
					_drive(hands, 12)
					check.same([hands.layout.pieces[100].way, train.speed], [0, PACES[step]], "and goes round again after the next tap")

func _fast_to_the_end() -> void:
	for wagons in [0, 5, 15]:
		for way in [1, -1]:
			var hands := _row(30)
			var train := _place(hands, Vector2(15, 0.5), wagons, 3, way)
			var last := train.speed
			var hardest := 0.0
			while train.waits <= 0:
				hands.trains.advance(STEP)
				hardest = maxf(hardest, last - train.speed if train.speed else 0.0)
				last = train.speed
			var cars := hands.trains.cars(train)
			var end: float = cars[0].origin.x + 0.41 if way > 0 else cars[-1].origin.x - 0.41
			check.yes(absf(end - (30 if way > 0 else 0)) < 0.001 and hardest < 0.2, "a fast train brakes in time and stops at the very end, found %.3f and %.2f" % [end, hardest])
	var hands := _row(40)
	var left := _place(hands, Vector2(5, 0.5), 3, 3)
	var right := _place(hands, Vector2(33, 0.5), 5, 3, -1)
	var closest := INF
	var hardest := 0.0
	for i in 60 * 6:
		var speeds := [left.speed, right.speed]
		hands.trains.advance(STEP)
		closest = minf(closest, hands.trains.cars(right)[-1].origin.x - _nose(hands, left).x - 0.82)
		if left.speed and right.speed:
			hardest = maxf(hardest, maxf(speeds[0] - left.speed, speeds[1] - right.speed))
	check.yes(closest >= 0.1 - 0.001 and closest < 1.3 and hardest < 0.2, "two fast trains that meet stop before they touch, found %.2f and %.2f" % [closest, hardest])

func _in_the_hand() -> void:
	var hands := _row(30)
	var train := _place(hands, Vector2(10, 0.5), 4, 1)
	var at := _nose(hands, train)
	hands.down(1, at)
	hands.move(1, at + Vector2(0, 3))
	check.same([hands.trains.all.size(), hands.carried.size()], [0, 1], "a long train is taken off")
	var pale := hands.train_landing(1)
	check.same(pale, null, "in the air it has no place")
	hands.up(1, Vector2(20, 0.5))
	train = hands.trains.all[0]
	check.same([train.wagons, train.pace, train.step()], [4, 1, 0], "back on the track it has its wagons and remembers its step, and stands")
	var short := Hands.new()
	for x in 4:
		short.layout.put("straight", Vector2i(x, 0), 0)
	var like := Trains.Train.new()
	for wagons in 6:
		like.wagons = wagons
		check.same(short.trains.landing(Vector2(2, 0.5), like) != null, wagons <= 3, "four cells of track are enough for %d wagons: %s" % [wagons, wagons <= 3])
	like.wagons = 15
	check.same([14, 15].map(func(cells): return _row(cells).trains.landing(Vector2(3, 0.5), like) != null), [false, true], "the longest train needs 15 cells")
	hands.down(1, _nose(hands, train))
	hands.move(1, Vector2(20, 5))
	hands.up(1, Vector2(20, 5))
	hands.carry(1, Vector2(10, 0.5))
	hands.up(1, Vector2(10, 0.5))
	check.same([hands.trains.all[0].wagons, hands.trains.all[0].pace], [2, 2], "one from the box has two wagons and the usual step")

func _falls_further() -> void:
	var far := []
	for step in [1, 2, 3]:
		var sum := 0.0
		var wrong := 0
		for i in 10:
			var hands := _row(40)
			hands.trains.let_crash(true)
			var one := _place(hands, Vector2(6, 0.5), 5, step)
			var other := _place(hands, Vector2(30, 0.5), i % 6, step, -1)
			while hands.trains.crashes_version == 0:
				hands.trains.advance(STEP)
			for train in [one, other]:
				wrong += int(train.stands.size() != train.wagons + 1 or train.cells.size() != train.wagons + 1 or train not in hands.trains.loose)
				for car in train.stands.size():
					wrong += int(not hands.layout.is_free(Vector2i(train.stands[car].origin.floor())))
					sum += absf(train.stands[car].origin.y - 0.5) / (one.wagons + other.wagons + 2) / 10
			wrong += int(_touch(hands, one, other))
		check.same(wrong, 0, "every car of two trains that crash at step %d lies on free floor" % step)
		far.append(sum)
	check.yes(absf(far[0] - far[1]) < 0.3 and far[2] > far[1] + 0.8, "a fast crash throws the cars further, found %s" % [far])

## The crash comes when two cars touch, not before and not after it, whichever of the 16 cars of a train it is.
func _long_trains_crash() -> void:
	for car in [0, 1, 7, 14, 15]:
		for step in [1, 3]:
			var hands := _row(40)
			hands.trains.let_crash(true)
			var stands := _place(hands, Vector2(20, 0.5), 15, 0)
			var x := floori(hands.trains.cars(stands)[car].origin.x)
			hands.trains.remove(stands)
			hands.layout.take(hands.layout.owner_of(Vector2i(x, 0)))
			hands.layout.put("cross", Vector2i(x, 0), 0)
			stands = _place(hands, Vector2(20, 0.5), 15, 0)
			for y in range(1, 24):
				hands.layout.put("straight", Vector2i(x, y), 1)
			var comes := _place(hands, Vector2(x + 0.5, 14), 15, step)
			if hands.trains.cars(comes)[0].x.y > 0:
				comes.way = -1
			var missed := 0
			var near := INF
			for i in 60 * 30:
				if hands.trains.crashes_version:
					break
				near = hands.trains.cars(comes).map(func(at): return at.origin.y).min() - 0.5
				hands.trains.advance(STEP)
				missed += int(hands.trains.crashes_version == 0 and _touch(hands, stands, comes))
			check.same([missed, hands.trains.loose.size()], [0, 2], "a long train that hits car %d of another at step %d makes both fall at once" % [car, step])
			check.yes(near < 0.7, "but not before it touches, found %.2f" % near)
			var cells := {}
			for train in hands.trains.loose:
				for at in train.stands:
					cells[Vector2i(at.origin.floor())] = hands.layout.is_free(Vector2i(at.origin.floor()))
			check.same([cells.size(), cells.values().all(func(is_free): return is_free)], [32, true], "each of their cars has free floor of its own")

## Rings and lines with everything on them, trains of every length and step, and people who change both all the time.
func _random_tables() -> void:
	var found := {"shared": 0, "touched": 0, "jumps": 0, "off": 0, "changed": 0, "unread": 0}
	var had := {"added": 0, "taken": 0, "turned": 0, "fast": 0, "long": 0, "longest": 0}
	for table in 30:
		var hands := Hands.new()
		for stroke in randi_range(2, 5):
			var middle := Vector2(randf_range(4, 14), randf_range(3, 10))
			var half := Vector2(randf_range(1.8, 7), randf_range(1.8, 5))
			hands.down(1, middle + half * Vector2.RIGHT)
			for i in 61:
				hands.move(1, middle + half * Vector2.from_angle(i / 60.0 * TAU * 0.97))
			hands.up(1, middle + half * Vector2.from_angle(TAU * 0.97))
		for kind in ["switch_left", "switch_right", "cross", "tight_curve", "bridge", "drawbridge", "turntable", "switch_left", "switch_right"]:
			hands.bring(1, kind, Vector2(40, 40))
			hands.up(1, hands.layout.spot(hands.layout.pieces.keys().filter(func(id): return hands.layout.ends(id).size() > 0).pick_random(), 0.5).origin)
		var movers := hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].has("way"))
		for id in movers.filter(func(id): return Kinds.is_switch(hands.layout.pieces[id].kind) and randf() < 0.5):
			hands.layout.let_alternate(id, true)
		for attempt in 100:
			if hands.next_color() >= 0:
				var id: int = hands.layout.pieces.keys().pick_random()
				_place(hands, hands.layout.spot(id, 0.5).origin, [0, 1, 2, 3, 4, 5, 9, 15].pick_random(), randi_range(1, 3), [1, -1].pick_random())
		var last := {}
		for frame in 60 * 90:
			if frame % 40 == 0:
				var train: Trains.Train = hands.trains.all.pick_random()
				var wagons := train.wagons
				match randi_range(0, 5):
					0: hands.trains.add_wagon(train)
					1: hands.trains.take_wagon(train)
					2, 3: train.set_step([0, 1, 2, 3, 3].pick_random())
					4: hands.trains.reverse(train)
					5:
						if movers:
							hands._tap(movers.pick_random())
				had.added += int(train.wagons > wagons)
				had.taken += int(train.wagons < wagons)
				last.erase(train)
			var ways := hands.trains.all.map(func(train): return train.way)
			hands.trains.advance(STEP)
			var owners := {}
			for i in hands.trains.all.size():
				var train := hands.trains.all[i]
				had.turned += int(train.way != ways[i])
				had.fast += int(train.speed > 3)
				had.long += int(train.wagons > 3)
				had.longest += int(train.wagons > 13)
				for entry in train.track:
					found.shared += int(owners.get(entry.x, train) != train)
					owners[entry.x] = train
				var at := _nose(hands, train)
				found.jumps += int(last.has(train) and at.distance_to(last[train]) > 3.5 * STEP * 1.05 and not hands.layout.moves.has(train.track[0].x))
				last[train] = at
				found.off += int(not hands.trains.is_on_track(train))
				if frame % 3 == 0:
					for other in hands.trains.all.slice(i):
						found.touched += int(_touch(hands, train, other))
			if frame % 300 == 0:
				var again := Saved.from_text(Saved.to_text(hands))
				found.unread += int(again == null)
				if again:
					found.changed += int(again.trains.all.map(func(train): return [train.wagons, train.pace, train.track]) != hands.trains.all.map(func(train): return [train.wagons, train.pace, train.track]))
	print("30 tables: %s" % had)
	check.yes(had.values().all(func(count): return count > 100), "random tables have trains of every kind")
	check.same(found, {"shared": 0, "touched": 0, "jumps": 0, "off": 0, "changed": 0, "unread": 0}, "however people pull the levers and change the wagons, no train touches another or itself, jumps or leaves its track")

func _saved() -> void:
	var hands := _row(60)
	_place(hands, Vector2(6, 0.5), 5, 3)
	_place(hands, Vector2(15, 0.5), 0, 1)
	_place(hands, Vector2(32, 0.5), 15, 2)
	var falls := _place(hands, Vector2(52, 0.5), 3, 1)
	hands.trains.free_piece(falls.track[0].x)
	var text := Saved.to_text(hands)
	var again := Saved.from_text(text)
	check.same((again.trains.all + again.trains.loose).map(func(train): return [train.color, train.wagons, train.pace, again.trains.cars(train).size()]), [[1, 5, 3, 6], [2, 0, 1, 1], [3, 15, 2, 16], [4, 3, 1, 4]], "a saved table keeps the wagons and the step of every train")
	check.same(Saved.to_text(again).length(), text.length(), "and is saved again as it was")
	for bad in [['"pace":"fast"', '"pace":"stop"'], ['"pace":"fast"', '"pace":"flying"'], ['"pace":"fast"', '"pace":3'], ['"wagons":15', '"wagons":16'], ['"wagons":5', '"wagons":-1'], ['"wagons":5', '"wagons":"many"'], ['"wagons":3', '"wagons":2']]:
		check.same([text.contains(bad[0]), Saved.from_text(text.replace(bad[0], bad[1]))], [true, null], "%s is on no table" % bad[1])
	for name in DirAccess.get_files_at("res://tests"):
		if name.begins_with("table-") and name.ends_with(".json") and name not in ["table-f16b131.json", "table-0a849a4.json", "table-1ec1f6d.json", "table-d18bcc8.json", "table-a3dd48c.json"]:
			var older := Saved.from_text(FileAccess.get_file_as_string("res://tests/" + name))
			var trains := older.trains.all + older.trains.loose
			check.yes(trains.size() > 0 and trains.all(func(train): return train.wagons == 2 and train.pace == 2 and older.trains.cars(train).size() == 3), "the trains of %s have two wagons and the usual step" % name)
	hands = Saved.from_text(FileAccess.get_file_as_string("res://tests/table-f16b131.json"))
	check.same(hands.trains.all.map(func(train): return [train.wagons, train.pace, hands.trains.cars(train).size()]), [[5, 3, 6], [0, 1, 1]], "a table of the last game with at most 5 wagons keeps its trains")
	text = FileAccess.get_file_as_string("res://tests/table-f541bd6.json")
	var last: Dictionary = JSON.parse_string(text)
	hands = Saved.from_text(text)
	var kinds := {}
	for piece in hands.layout.pieces.values():
		kinds[piece.kind] = true
	check.same([hands.layout.pieces.size(), hands.trains.all.size(), hands.trains.loose.size(), kinds.has("tight_curve") and kinds.has("wide_curve")], [67, 4, 1, true], "the table of the last game without the lever is whole")
	check.same(JSON.parse_string(Saved.to_text(hands)).trains, last.trains, "and its trains are saved as they were")

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _tap(at: Vector2) -> void:
	_frame([[7, 1, at.x, at.y]])
	_wait(100)
	_frame([[7, 3, at.x, at.y]])

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)

func _menu() -> void:
	Saved.path = "user://speeds-test.json"
	Sound.path = "user://speeds-test.cfg"
	DirAccess.remove_absolute(Saved.path)
	_open()
	for piece in _ring().layout.pieces.values():
		main.hands.layout.put(piece.kind, piece.cell, piece.turn)
	var train: Trains.Train = main.hands.trains.landing(Vector2(7, 0.5))
	main.hands.trains.add(train)
	var buttons: Dictionary = main.Follow.MENU_BUTTONS
	main._press_follow(0)
	_wait(1000)
	check.same(main.shown_menu, {"heads": 1, "step": 0, "pace": 2, "wagons": 2, "kinds": [main.hands.trains.Stock.BOX, main.hands.trains.Stock.BOX], "ordinary": 2, "has room": true}, "the menu shows a train that stands")
	for step in [3, 1, 0, 2]:
		_tap(buttons["pace %d" % step].get_center())
		_wait(1500)
		check.same([train.step(), train.speed, main.shown_menu.step, main.follow.train], [step, PACES[step], step, train], "a tap on step %d sets it" % step)
	var finger: Vector2 = buttons["pace 2"].get_center()
	_frame([[8, 1, finger.x, finger.y]])
	var steps := []
	for x in range(-100, 400, 10):
		_frame([[8, 2, finger.x + x, finger.y - 30]])
		if steps.is_empty() or steps[-1] != train.step():
			steps.append(train.step())
	check.same(steps, [1, 2, 3], "a finger that slides along the lever takes it along, and leaves it at the last step beyond it")
	_frame([[8, 3, finger.x + 400, finger.y - 30]])
	check.same([train.step(), train.wagons], [3, 2], "also when it lifts on another button")
	var player: AudioStreamPlayer2D = main.sound.rolls[train.color]
	_wait(1500)
	check.yes(player.playing and player.pitch_scale > 1.2, "a fast train rolls with a higher sound")
	_tap(buttons["pace 1"].get_center())
	_wait(1500)
	check.yes(player.playing and player.pitch_scale < 0.9, "a slow one with a lower one")
	var before: Vector2 = main.view.camera.middle
	var jump := 0.0
	for wanted in range(3, 16).map(func(wagons): return ["more", wagons, "click"]) + [["more", 15, ""]] + range(14, -1, -1).map(func(wagons): return ["fewer", wagons, "knock"]) + [["fewer", 0, ""]]:
		main.sound._began.clear()
		var at: Vector2 = buttons[wanted[0]].get_center()
		_frame([[7, 1, at.x, at.y]])
		_frame([[7, 3, at.x, at.y]])
		for i in 70:
			_frame()
			jump = maxf(jump, before.distance_to(main.view.camera.middle))
			before = main.view.camera.middle
		check.same([train.wagons, main.sound._began.keys(), main.shown_menu.wagons], [wanted[1], [wanted[2]] if wanted[2] else [], wanted[1]], "%s gives %d wagons" % [wanted[0], wanted[1]])
	check.yes(jump < 0.12, "and the screen glides to the new middle of the train, found %.2f" % jump)
	_tap(buttons["pace 3"].get_center())
	_tap(buttons.more.get_center())
	_tap(buttons.deselect.get_center())
	_wait(1500)
	check.same([main.follow.selected, train.step(), train.wagons], [null, 3, 1], "the train keeps both when the menu closes")
	main.free()
	_open()
	train = main.hands.trains.all[0]
	check.same([train.wagons, train.pace, train.step()], [1, 3, 0], "and after a restart, when it stands until someone sends it off")
	_tap(_seen(main.hands.trains.cars(train)[0].origin, 0.3))
	_wait(1500)
	check.same(train.speed, 3.5, "at its old step")
	main.free()
	DirAccess.remove_absolute(Saved.path)
	DirAccess.remove_absolute(Sound.path)

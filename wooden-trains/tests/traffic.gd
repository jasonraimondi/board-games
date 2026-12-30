extends SceneTree

## Many trains on random layouts, for minutes of game time.

const Hands := preload("res://hands.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const MINUTES := 3
const LAYOUTS := 20
const CAR_SIZE := Vector2(0.8, 0.36)

var check := preload("res://tests/check.gd").new()
var shared := 0
var overlaps := 0
var jumps := 0
var longest_still := 0.0
var turns := 0

func _init() -> void:
	_small_loop()
	_head_on()
	_standing_train()
	_random_layouts()
	check.same([shared, overlaps, jumps], [0, 0, 0], "no piece under two trains, no two trains that touch, and no jump")
	check.yes(longest_still <= 10, "no train with a free way stands still for ten seconds, found %.1f" % longest_still)
	check.finish(self, "Traffic")

func _draw(hands: Hands, points: Array) -> void:
	hands.down(1, points[0])
	for point in points:
		hands.move(1, point)
	hands.up(1, points.back())

func _place(hands: Hands, at: Vector2) -> Trains.Train:
	var before := hands.trains.all.size()
	hands.carry(1, at)
	hands.up(1, at)
	return hands.trains.all.back() if hands.trains.all.size() > before else null

func _small_loop() -> void:
	var hands := Hands.new()
	for piece in [[Vector2i(4, 2), 0], [Vector2i(5, 4), 1], [Vector2i(3, 5), 2], [Vector2i(2, 3), 3]]:
		hands.layout.put("curve", piece[0], piece[1])
	var ends := range(4).map(func(id): return hands.layout.spot(id + 1, 0).origin)
	var first := _place(hands, ends[0])
	check.yes(first != null and _place(hands, ends[0]) == null, "a train does not land on another")
	check.yes(_place(hands, ends[2]) != null, "two trains fit on the smallest loop")
	for train in hands.trains.all:
		train.goes = true
	_run(hands, 60)

func _line(length: int) -> Hands:
	var hands := Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

func _head_on() -> void:
	var hands := _line(20)
	var left := _place(hands, Vector2(3, 0.5))
	var right := _place(hands, Vector2(17, 0.5))
	left.goes = true
	right.goes = true
	right.way = -1
	var closest := INF
	var waited := 0
	while left.way == 1 and waited < 3600:
		hands.trains.advance(STEP)
		closest = minf(closest, hands.trains.cars(right)[2].origin.x - hands.trains.cars(left)[0].origin.x - 0.82)
		waited += int(left.speed == 0)
	check.yes(closest >= 0.1 - 0.001 and closest < 2.2, "two trains that meet stop just before they touch, found %.2f" % closest)
	check.yes(absi(waited - 120) <= 2, "wait two seconds and go back, found %d frames" % waited)
	_run(hands, 60)

func _standing_train() -> void:
	var hands := _line(20)
	var stands := _place(hands, Vector2(10, 0.5))
	var before := hands.trains.cars(stands)
	var runs := _place(hands, Vector2(3, 0.5))
	runs.goes = true
	var turned := turns
	_run(hands, 60)
	check.same(hands.trains.cars(stands), before, "a train that nobody tapped stays where it is")
	check.yes(turns - turned >= 6, "and the other one goes to and fro beside it, found %d turns" % (turns - turned))

func _random_layouts() -> void:
	seed(11)
	var full := 0
	var closed := 0
	var open := 0
	for i in LAYOUTS:
		var hands := Hands.new()
		for stroke in randi_range(2, 5):
			_draw(hands, _oval() if randf() < 0.75 else _wander())
		for attempt in 300:
			if hands.layout.pieces and hands.has_train_in_box():
				var train := _place(hands, hands.layout.spot(hands.layout.pieces.keys().pick_random(), 0.5).origin)
				if train:
					train.goes = randf() < 0.9
					train.way = [1, -1].pick_random()
		full += int(hands.trains.all.size() == Trains.MOST)
		closed += int(hands.layout.loose_ends().is_empty())
		open += int(not hands.layout.loose_ends().is_empty())
		_run(hands, MINUTES * 60, true)
	print("%d closed and %d open layouts, %d of them with eight trains; %d turns; the longest wait with a free way was %.1f s" % [closed, open, full, turns, longest_still])
	check.yes(full >= LAYOUTS / 2 and closed >= 3 and open >= 3, "closed and open layouts, most of them full")

func _oval() -> Array:
	var half := Vector2(randf_range(1.8, 7), randf_range(1.8, 5))
	var middle := Vector2(randf_range(4, 14), randf_range(3, 10))
	var begin := randf_range(0, TAU)
	return range(61).map(func(step): return middle + half * Vector2.from_angle(begin + step / 60.0 * TAU * 0.97))

func _wander() -> Array:
	var at := Vector2(randf_range(0, 18), randf_range(0, 13))
	var angle := randf_range(0, TAU)
	var points := []
	for step in 60:
		points.append(at)
		angle += randf_range(-0.5, 0.5)
		at += Vector2.from_angle(angle) * 0.5
	return points

func _run(hands: Hands, seconds: int, with_taps := false) -> void:
	var trains := hands.trains
	var rest_places := {}
	var rests := {}
	var last := {}
	for frame in roundi(seconds / STEP):
		if with_taps and trains.all and frame % 1200 == 1199:
			var tapped: Trains.Train = trains.all.pick_random()
			tapped.goes = not tapped.goes
		var ways := trains.all.map(func(train): return train.way)
		trains.advance(STEP)
		var owners := {}
		var all_cars := []
		for i in trains.all.size():
			var train := trains.all[i]
			turns += int(train.way != ways[i])
			for entry in train.track:
				shared += int(owners.has(entry.x) or not hands.layout.pieces.has(entry.x))
				owners[entry.x] = train
			var cars := trains.cars(train)
			all_cars.append(cars)
			if last.has(train) and cars[0].origin.distance_to(last[train]) > 2 * STEP + 0.001:
				jumps += 1
			last[train] = cars[0].origin
			if not train.goes or not rest_places.has(train) or cars[0].origin.distance_to(rest_places[train]) > 0.2 or not _has_free_way(hands, train):
				rest_places[train] = cars[0].origin
				rests[train] = 0.0
			rests[train] += STEP
			longest_still = maxf(longest_still, rests[train])
		for i in all_cars.size():
			for j in i:
				if all_cars[i][1].origin.distance_squared_to(all_cars[j][1].origin) < 9:
					overlaps += int(_touch(all_cars[i], all_cars[j]))

func _has_free_way(hands: Hands, train: Trains.Train) -> bool:
	for joint in [hands.layout.far_joint(train.track[0]), hands.trains._near(train.track.back())]:
		var id := hands.layout.next(joint).x
		if id and not hands.trains._is_taken(id, train):
			return true
	return false

static func _touch(some: Array[Transform2D], others: Array[Transform2D]) -> bool:
	for one in some:
		for other in others:
			if one.origin.distance_squared_to(other.origin) < CAR_SIZE.length_squared() and Geometry2D.intersect_polygons(_outline(one), _outline(other)):
				return true
	return false

static func _outline(car: Transform2D) -> PackedVector2Array:
	return car * PackedVector2Array([-CAR_SIZE / 2, CAR_SIZE * Vector2(0.5, -0.5), CAR_SIZE / 2, CAR_SIZE * Vector2(-0.5, 0.5)])

extends SceneTree

## Toy cars on roads: lanes, junctions, level crossings, animals, hands and a file.

const Cars := preload("res://cars.gd")
const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Layout := preload("res://layout.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 30.0
const KINDS := ["car", "truck", "fire_engine", "ambulance", "police_car", "school_bus", "garbage_truck", "tractor"]
## Right of a car that drives to each heading, as the player sees it.
const RIGHT := [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)]
const BLOCK := [[[2, 2], [12, 2], [12, 8], [2, 8], [2, 2]], [[7, 2], [7, 8]], [[2, 5], [12, 5]]]

var check := preload("res://tests/check.gd").new()
var _rooms := {}

func _init() -> void:
	seed(7)
	for kind in KINDS:
		_rooms[kind] = _room_of(kind)
		_each_stays_itself(kind)
	_size()
	_room_on_a_road()
	_lane()
	_dead_end()
	_junction()
	_drop()
	_many()
	_crowded()
	_dense()
	_hands()
	_erase()
	_road_below()
	_file()
	_trains()
	_two_tracks()
	_car_on_track()
	_parked_train()
	_everything()
	_cow_ahead()
	_cow_stays()
	_cow_waits()
	_animals()
	check.finish(self, "Cars")

func _roads(lines: Array, hands := Hands.new()) -> Hands:
	for line in lines:
		Roads.draw(hands, line.map(func(cell): return Vector2i(cell[0], cell[1])))
	return hands

func _car(hands: Hands, x: int, y: int, turn: int) -> Layout.Car:
	return hands.layout.cars.get(hands.layout.put("car", Vector2i(x, y), turn))

func _advance(hands: Hands, delta := STEP) -> void:
	hands.trains.advance(delta)
	hands.walkers.advance(delta)
	hands.cars.advance(delta, hands.waiting())

## As large as it is drawn on a road, by its model, and a car as the traffic takes it to be.
static func _room_of(kind: String) -> Vector2:
	return Lanes.CAR if kind == "car" else _drawn(kind) * 0.55

static func _drawn(kind: String) -> Vector2:
	var most := Vector2.ZERO
	for place in Shapes.piece(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		most = most.max(Vector2(absf(place.x), absf(place.z)) * 2)
	return most

func _outlines(hands: Hands) -> Array:
	return hands.layout.cars.keys().map(func(id): return outline(hands.layout.cars[id].place(), _rooms[hands.layout.pieces[id].kind]))

static func outline(at: Transform2D, size: Vector2) -> PackedVector2Array:
	return at * PackedVector2Array([-size / 2, size * Vector2(0.5, -0.5), size / 2, size * Vector2(-0.5, 0.5)])

## The numbers of the cars that touch another one.
func _touching(hands: Hands) -> int:
	var places := hands.layout.cars.values().map(func(car): return car.place())
	var outlines := _outlines(hands)
	var found := 0
	for i in places.size():
		for j in i:
			if places[i].origin.distance_to(places[j].origin) < 0.62 and Geometry2D.intersect_polygons(outlines[i], outlines[j]):
				found += 1
	return found

## How many cars touch a train, and how many stand where one would touch them although nobody holds them.
func _on_track(hands: Hands) -> Vector2i:
	var found := Vector2i.ZERO
	for id in hands.layout.cars:
		var car: Layout.Car = hands.layout.cars[id]
		var at := car.place()
		var room: Vector2 = _rooms[hands.layout.pieces[id].kind]
		var cell := Vector2i(at.origin.floor())
		for train in hands.trains.all + hands.trains.loose:
			for part in hands.trains.cars(train):
				if part.origin.distance_to(at.origin) < 0.8 and Geometry2D.intersect_polygons(outline(at, room), outline(part, Trains.CAR_SIZE)) and not hands.layout.is_bridged(cell):
					found.x += 1
		for near in Layout.ring(cell, 0) + Layout.ring(cell, 1):
			var track := hands.layout.track_across(near)
			if car.speed == 0 and track and Geometry2D.intersect_polygons(outline(at, room), outline(hands.layout.spot(track, 0.5), Vector2(1, Trains.CAR_SIZE.y))):
				found.y += 1
	return found

## A train on the ring of track, with this step of its lever and so many wagons.
func _train(hands: Hands, at: Vector2, pace: int, wagons: int, color := 0) -> Trains.Train:
	var like := Trains.Train.new()
	like.pace = pace
	like.wagons = wagons
	var train := hands.trains.landing(at, like)
	train.color = color
	train.goes = true
	hands.trains.add(train)
	return train

func _ring(hands: Hands, from: Vector2i, to: Vector2i) -> void:
	for corner in [["curve", to.x - 1, from.y, 0], ["curve", to.x, to.y - 1, 1], ["curve", from.x + 1, to.y, 2], ["curve", from.x, from.y + 1, 3]]:
		hands.layout.put(corner[0], Vector2i(corner[1], corner[2]), corner[3])
	for x in range(from.x + 2, to.x - 1):
		for y in [from.y, to.y]:
			hands.layout.put("straight", Vector2i(x, y), 0)
	for y in range(from.y + 2, to.y - 1):
		for x in [from.x, to.x]:
			hands.layout.put("straight", Vector2i(x, y), 1)

func _trains() -> void:
	for pace in [1, 2, 3]:
		for wagons in [0, 2, 5, 15]:
			var hands := Hands.new()
			_ring(hands, Vector2i(0, 0), Vector2i(12, 8))
			_roads([[[6, -3], [6, 11]], [[3, -3], [9, -3], [9, 11], [3, 11], [3, -3]]], hands)
			_fill(hands, 8)
			var train := _train(hands, Vector2(6, 0.5), pace, wagons)
			var wrong := [Vector2i.ZERO, 0, 0]
			var over := {}
			var seen := _watch(hands, 180, func():
				wrong[0] += _on_track(hands)
				wrong[1] += int(train.waits > 0)
				for car in hands.layout.cars.values():
					if hands.layout.track_across(car.cell):
						over[[car, car.cell]] = true)
			check.same([wrong[0], wrong[1], seen.touches], [Vector2i.ZERO, 0, 0], "no car touches a train at step %d with %d wagons, stops on the track, or makes the train wait" % [pace, wagons])
			check.yes(over.size() >= 8 and seen.longest < 60, "and cars still cross: %d of them, longest rest %.1f s" % [over.size(), seen.longest])

## Two trains against each other on tracks side by side, with a junction right behind them.
func _two_tracks() -> void:
	var hands := Hands.new()
	_ring(hands, Vector2i(0, 0), Vector2i(14, 9))
	_ring(hands, Vector2i(1, 1), Vector2i(13, 8))
	_roads([[[7, -2], [7, 6]], [[4, 2], [10, 2]], [[4, 2], [4, 6], [10, 6], [10, 2]]], hands)
	check.yes(hands.layout.track_across(Vector2i(7, 0)) > 0 and hands.layout.track_across(Vector2i(7, 1)) > 0 and hands.layout.arms(Vector2i(7, 2)) == 15, "a road crosses two tracks right into a junction")
	_fill(hands, 8)
	_train(hands, Vector2(4, 0.5), 3, 5)
	_train(hands, Vector2(10, 1.5), 2, 5, 1).way = -1
	var wrong := [Vector2i.ZERO, 0]
	var over := {}
	var seen := _watch(hands, 600, func():
		wrong[0] += _on_track(hands)
		wrong[1] += hands.trains.all.filter(func(train): return train.waits > 0).size()
		for car in hands.layout.cars.values():
			if car.cell == Vector2i(7, 0):
				over[car] = true)
	print("Two tracks: %s, %d cars crossed" % [seen, over.size()])
	check.same([wrong, seen.touches], [[Vector2i.ZERO, 0], 0], "nor on two tracks")
	check.yes(over.size() >= 1 and seen.longest < 60, "which some cross")

func _car_on_track() -> void:
	var hands := Hands.new()
	_ring(hands, Vector2i(0, 0), Vector2i(12, 8))
	_roads([[[6, -3], [6, 4]]], hands)
	var car := _car(hands, 6, -2, 1)
	for frame in 300:
		_advance(hands)
		if hands.layout.track_across(car.cell) and car.at > 0.4:
			break
	check.same(car.cell, Vector2i(6, 0), "a car is in the middle of a crossing")
	var at := car.place().origin
	hands.down(0, at, at, false)
	var train := _train(hands, Vector2(2.6, 0.5), 3, 2)
	var most := Vector2i.ZERO
	for frame in 90:
		_advance(hands)
		most = most.max(Vector2i(_on_track(hands).x, 0))
	check.same([most.x, train.speed, train.is_at_gate], [0, 0.0, true], "while a finger holds it there, a fast train stops before it")
	hands.move(0, at + Vector2(1, 1))
	var cars := hands.trains.cars(train)
	for frame in 30:
		_advance(hands)
	check.same([hands.has_toy(0), train.speed > 0 and hands.trains.cars(train)[0].origin.distance_to(cars[0].origin) > 0.5], [true, true], "and drives on once the car is picked up")
	hands.up(0, Vector2(6.3, 0.5))
	var dropped := hands.layout.pieces.values().filter(func(piece): return piece.kind == "car")
	check.yes(dropped.size() == 1 and dropped[0].cell != Vector2i(6, 0), "a car that is dropped on a crossing goes beside it")
	var new_track := _roads([[[2, 3], [9, 3]]])
	for y in 3:
		new_track.layout.put("straight", Vector2i(5, y), 1)
	for y in range(-6, 0):
		new_track.layout.put("straight", Vector2i(5, y), 1)
	var other := _train(new_track, Vector2(5.5, 1.4), 3, 2)
	car = _car(new_track, 5, 3, 0)
	new_track.layout.put("straight", Vector2i(5, 3), 1)
	new_track.layout.put("straight", Vector2i(5, 4), 1)
	most = Vector2i.ZERO
	for frame in 90:
		_advance(new_track)
		most = most.max(_on_track(new_track))
	check.same([most.x, car.cell.x != 5, other.speed > 0 or other.track[0].x != 0], [0, true, true], "a train waits for a car below which someone lays track, and the car drives off it")

func _parked_train() -> void:
	var hands := Hands.new()
	_ring(hands, Vector2i(0, 0), Vector2i(12, 8))
	_roads([[[6, -3], [6, 4]]], hands)
	_train(hands, Vector2(6, 0.5), 2, 2).goes = false
	_car(hands, 6, 3, 3)
	_car(hands, 6, 2, 3)
	var seen := _watch(hands, 120, func(): check.yes(_on_track(hands).x == 0, "") if _on_track(hands).x else null)
	check.yes(seen.longest < 20 and seen.driven > 20, "before a train that is parked on the crossing, cars turn round")

const REACH := {"cow": 0.48, "horse": 0.48, "sheep": 0.393, "pig": 0.424, "dog": 0.39, "shepherd": 0.471, "duck": 0.321, "farmer": 0.193, "conductor": 0.176, "girl": 0.206, "boy": 0.186, "grandmother": 0.172, "grandfather": 0.17, "traveler": 0.246, "red_haired_girl": 0.188}

## How many cars touch an animal.
func _on_animals(hands: Hands) -> int:
	var found := 0
	for id in hands.layout.walkers:
		var it: Layout.Walker = hands.layout.walkers[id]
		for car_id in hands.layout.cars:
			var place: Transform2D = hands.layout.cars[car_id].place()
			if it.at.distance_to(place.origin) < 0.8:
				var body := PackedVector2Array(range(16).map(func(corner): return it.at + Vector2.from_angle(corner * TAU / 16) * REACH[hands.layout.pieces[id].kind]))
				found += int(not Geometry2D.intersect_polygons(outline(place, _rooms[hands.layout.pieces[car_id].kind]), body).is_empty())
	return found

func _cow_ahead() -> void:
	for kind in REACH:
		var hands := _roads([[[0, 0], [14, 0]]])
		var car := _car(hands, 2, 0, 0)
		for frame in 30:
			_advance(hands)
		var id := hands.layout.put(kind, Vector2i(7, 0), 1)
		check.yes(id > 0, "a %s can be put on a road" % kind)
		var it: Layout.Walker = hands.layout.walkers[id]
		it.rest = 1
		var wrong := 0
		var stood := 0
		var after := 0
		for frame in 30 * 20:
			_advance(hands)
			wrong += _on_animals(hands)
			stood += int(car.speed == 0 and car.turned == 0)
			after += int(car.cell.x > 9)
		check.same(wrong, 0, "a car touches no %s on its road" % kind)
		check.yes(after > 0 and stood < 30 * 9, "and drives on after it has gone, having stood for %d frames" % stood)
	var hands := _roads([[[0, 0], [14, 0]]])
	var car := _car(hands, 2, 0, 0)
	for frame in 30:
		_advance(hands)
	check.same([hands.layout.put("cow", car.cell, 0), hands.layout.put("cow", car.cell + Vector2i(4, 0), 0) > 0], [0, true], "nobody can put a cow so close before a car that it cannot stop")
	check.same(hands.layout.put("car", car.cell + Vector2i(4, 0), 0), 0, "nor a car onto a cow")

## A cow that has no way off the road.
func _cow_stays() -> void:
	var hands := _roads([[[0, 0], [14, 0]]])
	for x in 15:
		for y in [-1, 1]:
			hands.layout.put("tree", Vector2i(x, y), 0)
	var car := _car(hands, 2, 0, 0)
	var it: Layout.Walker = hands.layout.walkers[hands.layout.put("cow", Vector2i(7, 0), 0)]
	var stood := 0
	var went := false
	for frame in 30 * 25:
		_advance(hands)
		stood += int(car.speed == 0 and car.turned == 0)
		went = went or car.cell.x > 9
	check.yes(stood > 30 and went, "a car waits for a cow that cannot walk off the road, and the cow jumps aside after a while")
	check.yes(not hands.layout.is_on_road("cow", it.at), "to a place beside it")

func _cow_waits() -> void:
	var hands := _roads([[[0, 0], [14, 0]]])
	var car := _car(hands, 5, 0, 0)
	for frame in 10:
		_advance(hands)
	check.same([hands.layout.is_safe("cow", Vector2(8, 1.6), Vector2(8, -0.7)), hands.layout.is_safe("cow", Vector2(6.2, 1.6), Vector2(6.2, -0.7)), hands.layout.is_safe("cow", Vector2(6.2, 1.6), Vector2(7.2, 1.6))], [true, false, true], "a cow does not cross close before a car, but walks beside the road")
	hands = _roads(BLOCK)
	car = _car(hands, 3, 2, 0)
	for frame in 300:
		_advance(hands)
		if car.route:
			break
	var corner := Vector2(car.route[0][0]) + Vector2(0.5, 0.5)
	check.yes(not hands.layout.is_safe("girl", corner + Vector2(0, 2), corner), "nor onto a junction that a car is about to pass")

## Roads all over, a dozen cars, trains, and two dozen animals.
func _animals() -> void:
	var sum := {"cars": 0, "animals": 0, "trains": 0, "stopped on track": 0, "longest": 0.0, "crossed": 0, "rested on road": 0.0, "driven": 0.0}
	for i in 6:
		var hands := Hands.new()
		_ring(hands, Vector2i(0, 0), Vector2i(16, 10))
		_roads(BLOCK + [[[5, -2], [5, 12]], [[2, 6], [18, 6]], [[-2, 4], [9, 4]]], hands)
		for place in [Vector2(5, 0.5), Vector2(12, 0.5), Vector2(8, 10.5)]:
			_train(hands, place, randi_range(1, 3), 2, hands.trains.all.size())
		_fill(hands, 12)
		for n in 400:
			if hands.layout.walkers.size() < 24:
				hands.layout.put(REACH.keys()[hands.layout.walkers.size() % 9], Vector2i(randi_range(-1, 17), randi_range(-1, 11)), randi_range(0, 3))
		check.same(hands.layout.walkers.size(), 24, "24 animals stand among them")
		var were := {}
		var on_road := {}
		var seen := _watch(hands, 300, func():
			sum.animals += _on_animals(hands)
			var wrong := _on_track(hands)
			sum.trains += wrong.x
			sum["stopped on track"] += wrong.y
			for id in hands.layout.walkers:
				var it: Layout.Walker = hands.layout.walkers[id]
				var is_on: bool = hands.layout.is_on_road(hands.layout.pieces[id].kind, it.at)
				sum.crossed += int(is_on and not were.get(id, false))
				were[id] = is_on
				on_road[id] = on_road.get(id, 0.0) + STEP if is_on else 0.0
				sum["rested on road"] = maxf(sum["rested on road"], on_road[id]))
		sum.cars += seen.touches
		sum.longest = maxf(sum.longest, seen.longest)
		sum.driven += seen.driven
	print("Six tables with animals for five minutes: %s" % sum)
	check.same([sum.cars, sum.animals, sum.trains, sum["stopped on track"]], [0, 0, 0, 0], "among animals no car touches anything or stops on track")
	check.yes(sum.crossed > 100 and sum["rested on road"] < 12 and sum.longest < 60, "while animals cross, none stays on a road, and every car goes on")

## Random track and roads, eight trains and twelve cars, with and without crashes.
func _everything() -> void:
	var sum := {"touches": 0, "with train": 0, "stopped on track": 0, "longest": 0.0, "over": 0}
	for i in 16:
		var hands := Hands.new()
		_ring(hands, Vector2i(0, 0), Vector2i(16, 10))
		_ring(hands, Vector2i(3, 3), Vector2i(12, 7))
		for line in 6:
			var from := Vector2i(randi_range(-2, 18), randi_range(-2, 12))
			Roads.draw(hands, [from, Vector2i(randi_range(-2, 18), from.y), Vector2i(randi_range(-2, 18), randi_range(-2, 12))])
		if i % 2:
			hands.trains.let_crash(true)
		for color in 8:
			var like := Trains.Train.new()
			like.pace = randi_range(1, 3)
			like.wagons = randi_range(0, 5)
			var train := hands.trains.landing(Vector2(randf_range(0, 16), [0.5, 10.5, 3.5, 7.5].pick_random()), like)
			if train:
				train.color = color
				train.goes = true
				hands.trains.add(train)
		_fill(hands, 12)
		var on_it := {}
		var seen := _watch(hands, 180, func():
			var wrong := _on_track(hands)
			sum["with train"] += wrong.x
			sum["stopped on track"] += wrong.y
			for car in hands.layout.cars.values():
				var is_over: bool = hands.layout.track_across(car.cell) > 0
				sum.over += int(is_over and not on_it.get(car, false))
				on_it[car] = is_over)
		sum.touches += seen.touches
		sum.longest = maxf(sum.longest, seen.longest)
	print("16 tables with trains for three minutes: %s" % sum)
	check.same([sum.touches, sum["with train"], sum["stopped on track"]], [0, 0, 0], "among eight trains no car touches anything or stops on track")
	check.yes(sum.over > 200 and sum.longest < 60, "and they go on")

## Lets everything run, and returns {touches, longest} with the longest time that one car stood still.
func _watch(hands: Hands, seconds: float, each := func(): pass) -> Dictionary:
	var found := {"touches": 0, "longest": 0.0, "driven": INF}
	var still := {}
	var before := {}
	var driven := {}
	for frame in int(seconds / STEP):
		each.call()
		_advance(hands)
		found.touches += _touching(hands)
		for id in hands.layout.cars:
			var at: Vector2 = hands.layout.cars[id].place().origin
			var gone: float = at.distance_to(before.get(id, at))
			driven[id] = driven.get(id, 0.0) + gone
			still[id] = 0.0 if gone > 0.0001 else still.get(id, 0.0) + STEP
			found.longest = maxf(found.longest, still[id])
			before[id] = at
	found.driven = driven.values().min() if driven else 0.0
	return found

func _size() -> void:
	for kind in KINDS:
		var drawn := _drawn(kind) * 0.55
		check.yes(drawn.x < 0.4901 and drawn.y < 0.2614 and drawn.x > (0.44 if kind == "tractor" else 0.47), "a %s on a road is as large as the traffic takes it to be, found %s" % [kind, drawn])
	var most := _drawn("car")
	check.yes((most * Lanes.SCALE).x <= Lanes.CAR.x and (most * Lanes.SCALE).y <= Lanes.CAR.y and (most * Lanes.SCALE).x > Lanes.CAR.x - 0.02, "a car on a road is as large as the traffic takes it to be")

## The kinds of all that is no road, and how many of them drive.
func _toys(hands: Hands) -> Array:
	var pieces := hands.layout.pieces.values() + hands.held.values().map(func(it): return it.piece)
	return [pieces.map(func(piece): return piece.kind).filter(func(kind): return kind not in ["street", "tree"]), hands.layout.cars.size()]

## Whatever happens to one that drives on a road, it is never turned into another kind.
func _each_stays_itself(kind: String) -> void:
	var hands := _roads([[[2, 2], [8, 2]]])
	hands.bring(0, kind, Vector2(5.5, 2.8))
	hands.up(0, Vector2(5.5, 2.8))
	check.same([_toys(hands), hands.layout.cars.values()[0].cell], [[[kind], 1], Vector2i(5, 2)], "a %s that is dropped on a road drives there" % kind)
	for frame in 20:
		_advance(hands)
	var at: Vector2 = hands.layout.cars.values()[0].place().origin
	hands.down(0, at, at, false)
	hands.hold(0, at)
	check.same([hands.held.size(), _toys(hands)], [1, [[kind], 0]], "a finger holds a %s" % kind)
	var again := Saved.from_text(Saved.to_text(hands))
	check.same(_toys(again), [[kind], 1], "and a file has the %s on its road meanwhile" % kind)
	hands.cancel(0)
	check.same(_toys(hands), [[kind], 1], "a finger that is lost puts a %s back" % kind)
	again = Saved.from_text(Saved.to_text(hands))
	check.same([_toys(again), again.layout.cars.values()[0].at], [[[kind], 1], hands.layout.cars.values()[0].at], "a %s drives on after a restart" % kind)
	hands.erase(hands.layout.cars.keys()[0])
	hands.take_back()
	check.same(_toys(hands), [[kind], 1], "an eraser takes a %s and the arrow brings it back" % kind)
	hands = Hands.new()
	hands.layout.put(kind, Vector2i(5, 2), 0)
	check.same(_toys(hands), [[kind], 0], "a %s stands on the floor" % kind)
	_roads([[[2, 2], [8, 2]]], hands)
	check.same(_toys(hands), [[kind], 1], "a %s drives once someone draws a road below it" % kind)
	hands.erase(hands.layout.street_at(hands.layout.cars.values()[0].cell))
	check.same(_toys(hands), [[kind], 0], "a %s parks when that road goes" % kind)
	check.same(_toys(Saved.from_text(Saved.to_text(hands))), [[kind], 0], "a parked %s is in a file" % kind)
	hands = _roads([[[2, 2], [4, 2]]])
	hands.layout.put(kind, Vector2i(3, 2), 0)
	hands.erase(hands.layout.cars.keys()[0])
	for turn in [0, 2]:
		for x in [2, 3, 4]:
			hands.layout.put("car" if kind != "car" else "truck", Vector2i(x, 2), turn)
	var others: int = hands.layout.cars.size()
	hands.take_back()
	check.same([_toys(hands)[0].count(kind), hands.layout.cars.size()], [1, others], "on a full road a %s stands beside the cars" % kind)
	hands = _roads([[[2, 2], [8, 2]]])
	hands.layout.put(kind, Vector2i(5, 2), 0)
	var table: Dictionary = JSON.parse_string(Saved.to_text(hands))
	var second: Dictionary = table.pieces.filter(func(piece): return piece.kind == kind)[0].duplicate()
	second.id = 500
	table.pieces.append(second)
	check.same(_toys(Saved.from_text(JSON.stringify(table))), [[kind, kind], 1], "of two in one place in a file, one %s stands beside the road" % kind)
	# In a hand it keeps no place, and its road goes meanwhile.
	for taken_by in ["", "tree"]:
		hands = _roads([[[2, 2], [8, 2]]])
		hands.layout.put(kind, Vector2i(5, 2), 0)
		at = hands.layout.cars.values()[0].place().origin
		hands.down(0, at, at, false)
		hands.hold(0, at)
		hands.erase(hands.layout.street_at(Vector2i(5, 2)))
		if taken_by:
			hands.layout.put(taken_by, Vector2i(5, 2), 0)
		check.same(_toys(Saved.from_text(Saved.to_text(hands))), [[kind], 0], "a file has a %s in a hand whose road is gone, with '%s' there" % [kind, taken_by])
		hands.cancel(0)
		check.same(_toys(hands), [[kind], 0], "and the %s lies there, with '%s' in its place" % [kind, taken_by])

## Of any mix, a road holds six for ten cells.
func _room_on_a_road() -> void:
	var hands := _roads([[[2, 2], [11, 2]]])
	for turn in [0, 2]:
		for x in range(2, 12):
			hands.layout.put(KINDS[hands.layout.cars.size() % 8], Vector2i(x, 2), turn)
	var others: int = hands.layout.pieces.size()
	check.same([hands.layout.cars.size(), _toys(hands)[0]], [6, KINDS.slice(0, 6)], "ten cells of road hold six vehicles, whichever they are")
	hands.bring(0, "tractor", Vector2(6.5, 2.8))
	hands.up(0, Vector2(6.5, 2.8))
	check.same([hands.layout.cars.size(), hands.layout.pieces.size(), _toys(hands)[0].count("tractor")], [6, others + 1, 1], "and the next one stands beside it")

func _lane() -> void:
	var hands := _roads([[[2, 2], [8, 2], [8, 6], [2, 6], [2, 2]]])
	var one := _car(hands, 4, 2, 0)
	var other := _car(hands, 6, 2, 2)
	var wrong := 0
	var cells := {}
	var most_aside := 0.0
	var jump := 0.0
	var before := one.place()
	for frame in 60 * 30:
		_advance(hands)
		for car in [one, other]:
			var place: Transform2D = car.place()
			var off: Vector2 = place.origin - Vector2(car.cell) - Vector2(0.5, 0.5)
			wrong += int(absf(off.x) > 0.501 or absf(off.y) > 0.501)
			if hands.layout.arms(car.cell) in [5, 10]:
				var heading := posmod(roundi(place.get_rotation() / (PI / 2)), 4)
				most_aside = maxf(most_aside, absf(off.dot(RIGHT[heading]) - 0.22))
				cells[[car.cell, heading]] = true
		jump = maxf(jump, one.place().origin.distance_to(before.origin))
		before = one.place()
	check.same([wrong, most_aside < 0.0001], [0, true], "two cars keep to the right of the middle")
	check.same(cells.size(), 2 * 16, "and drive round, each in its direction")
	check.yes(jump <= Feel.CAR_SPEED * STEP + 0.001, "without a jump")
	check.same([one.turned, other.turned], [0.0, 0.0], "or a turn")

func _dead_end() -> void:
	var hands := _roads([[[2, 2], [6, 2]]])
	var car := _car(hands, 4, 2, 0)
	var ends := {}
	var turns := 0
	var was := false
	for frame in 30 * 30:
		_advance(hands)
		var at := car.place().origin
		check.yes(at.x > 2.2 and at.x < 6.8, "a car stays on its road") if at.x < 2.2 or at.x > 6.8 else null
		if car.turned > 0 and not was:
			turns += 1
			ends[car.cell] = true
		was = car.turned > 0
	check.same([turns >= 4, ends.size()], [true, 2], "at both ends of a road a car turns round")
	var alone := _roads([[[2, 2], [3, 2]]])
	alone.erase(alone.layout.street_at(Vector2i(3, 2)))
	var still := _car(alone, 2, 2, 0)
	var place := still.place()
	for frame in 90:
		_advance(alone)
	check.same(still.place(), place, "on a single piece of road it stands")

func _junction() -> void:
	var hands := _roads([[[2, 5], [8, 5]], [[5, 2], [5, 8]]])
	var car := _car(hands, 3, 5, 0)
	var ways := {}
	var last := car.cell
	for frame in 300 * 30:
		_advance(hands)
		if car.cell != last:
			if last == Vector2i(5, 5):
				ways[[car.behind, car.cell]] = ways.get([car.behind, car.cell], 0) + 1
			last = car.cell
	check.same(ways.size(), 4, "at a junction a car picks each way in turn")
	check.yes(ways.values().min() >= 3, "and none of them seldom: %s" % ways)

func _drop() -> void:
	var hands := _roads([[[2, 2], [8, 2]]])
	for wanted in [[Vector2(5.5, 2.8), 0], [Vector2(5.5, 2.2), 2]]:
		hands.bring(0, "car", wanted[0])
		hands.up(0, wanted[0])
		var car: Layout.Car = hands.layout.cars.values()[0]
		check.same([car.cell, car.to], [Vector2i(5, 2), wanted[1]], "a car goes on the lane where it is dropped")
		hands.layout.take(hands.layout.cars.keys()[0])
	hands.bring(0, "car", Vector2(5.5, 3.9))
	hands.up(0, Vector2(5.5, 3.9))
	var id: int = hands.layout.owner_of(Vector2i(5, 3))
	check.same([hands.layout.cars.size(), hands.layout.pieces[id].kind], [0, "car"], "beside a road it stands as before")
	hands.up(0, Vector2(5.5, 3.9))
	for frame in 60:
		_advance(hands)
	check.same(hands.layout.pieces[id].cell, Vector2i(5, 3), "and stays there")
	hands._tap(id)
	check.same(hands.layout.pieces[id].turn, 1, "and a tap turns it")

func _many() -> void:
	var hands := _roads(BLOCK)
	for x in 6:
		_car(hands, 3 + x - int(x > 3) * 0, 2, 0) if x != 4 else _car(hands, 9, 2, 0)
		_car(hands, 3 + x, 8, 2) if x != 4 else _car(hands, 9, 8, 2)
	var number := hands.layout.cars.size()
	check.same(number, 12, "twelve cars stand on the roads")
	var seen := _watch(hands, 600)
	print("Twelve cars for ten minutes: %s" % seen)
	check.same(seen.touches, 0, "twelve cars never touch in ten minutes")
	check.yes(seen.longest < 15 and seen.driven > 150, "and none is stuck")

## As many cars as find room, on roads that children could draw.
func _crowded() -> void:
	for lines in [[[[2, 2], [5, 2], [5, 5], [2, 5], [2, 2]]], [[[2, 2], [3, 2], [3, 3], [2, 3], [2, 2]]], [[[2, 2], [4, 2]]],
			[[[2, 5], [8, 5]], [[5, 2], [5, 8]]], [[[2, 2], [6, 2], [6, 6], [2, 6], [2, 2]], [[4, 2], [4, 6]], [[2, 4], [6, 4]]]]:
		var hands := _roads(lines)
		_fill(hands)
		var number := hands.layout.cars.size()
		var seen := _watch(hands, 300)
		print("%d cars on %d cells: %s" % [number, hands.layout.pieces.size() - number, seen])
		check.same(seen.touches, 0, "%d cars on a full road never touch" % number)
		check.yes(seen.longest < 60, "and none stands for good")

func _fill(hands: Hands, most := 1000) -> void:
	var cells := hands.layout.pieces.values().filter(func(piece): return piece.kind == "street").map(func(piece): return piece.cell)
	cells.shuffle()
	for turn in 4:
		for cell in cells:
			var kind: String = KINDS[hands.layout.cars.size() % 8]
			if hands.layout.cars.size() < most and hands.layout.street_at(cell) and hands.layout.fits(kind, cell, turn):
				hands.layout.put(kind, cell, turn)

## Roads so close together that all cells but the corners are junctions, and roads that a random finger draws.
func _dense() -> void:
	var full := _roads(range(4).map(func(y): return [[2, 2 + y], [6, 2 + y]]) + range(5).map(func(x): return [[2 + x, 2], [2 + x, 5]]))
	_fill(full, 6)
	var seen := _watch(full, 300)
	print("Six cars on a floor of junctions: %s" % seen)
	check.same([seen.touches, seen.longest < 60, full.layout.cars.size()], [0, true, 6], "cars find their way through a floor of junctions")
	var touches := 0
	var longest := 0.0
	for i in 25:
		var hands := Hands.new()
		for line in 6:
			var from := Vector2i(randi_range(0, 10), randi_range(0, 7))
			Roads.draw(hands, [from, Vector2i(randi_range(0, 10), from.y), Vector2i(randi_range(0, 10), randi_range(0, 7))])
		_fill(hands, 12)
		seen = _watch(hands, 120)
		touches += seen.touches
		longest = maxf(longest, seen.longest)
	for i in 15:
		var hands := Hands.new()
		for line in 5:
			var from := Vector2i(randi_range(0, 6), randi_range(0, 5))
			Roads.draw(hands, [from, Vector2i(randi_range(0, 6), from.y), Vector2i(randi_range(0, 6), randi_range(0, 5))])
		_fill(hands)
		seen = _watch(hands, 180)
		print("  %d cars on %d cells: %s" % [hands.layout.cars.size(), hands.layout.pieces.size() - hands.layout.cars.size(), seen])
		touches += seen.touches
		longest = maxf(longest, seen.longest)
	print("On 25 random tables the longest rest was %.1f s" % longest)
	check.same([touches, longest < 60], [0, true], "and on 25 random tables")

func _hands() -> void:
	var hands := _roads(BLOCK)
	var car := _car(hands, 4, 2, 0)
	var id: int = hands.layout.cars.keys()[0]
	for frame in 30:
		_advance(hands)
	var at := car.place().origin
	hands.down(0, at, at, false)
	for frame in 15:
		_advance(hands)
	check.same(car.place().origin, at, "a car waits below a finger")
	hands.move(0, at + Vector2(0, 1))
	check.same([hands.has_toy(0), hands.layout.cars.size()], [true, 0], "which picks it up at once")
	hands.move(0, Vector2(9.5, 5.8))
	check.same(hands.landing(0).cell, Vector2i(9, 5), "and can put it on another road")
	hands.up(0, Vector2(9.5, 5.8))
	check.same([hands.layout.cars.values()[0].cell, hands.layout.cars.values()[0].to], [Vector2i(9, 5), 0], "where it drives on")
	at = hands.layout.cars.values()[0].place().origin
	hands.down(1, at, at, true, "road")
	hands.hold(1, at)
	check.yes(hands.has_toy(1), "with a road piece picked, a finger that rests picks it up")
	hands.cancel(1)
	check.same(hands.layout.cars.values()[0].cell, Vector2i(9, 5), "and it goes back when the touch is lost")
	id = hands.layout.cars.keys()[0]
	hands.down(1, at, at, false)
	hands.up(1, at)
	check.same(hands.layout.cars.has(id), true, "a tap changes nothing")
	hands.erase(id)
	check.same([hands.layout.cars.size(), hands.can_take_back()], [0, true], "an eraser takes a car")
	hands.take_back()
	check.same(hands.layout.cars.size(), 1, "and the arrow brings it back onto the road")

func _erase() -> void:
	var hands := _roads([[[2, 2], [8, 2]]])
	_car(hands, 5, 2, 0)
	_car(hands, 5, 2, 2)
	hands.erase(hands.layout.street_at(Vector2i(5, 2)))
	var parked: Array = hands.layout.pieces.values().filter(func(piece): return piece.kind == "car").map(func(piece): return piece.cell)
	check.same([hands.layout.cars.size(), parked.size(), Vector2i(5, 2) in parked, parked[0] != parked[1]], [0, 2, true, true], "when the road below two cars goes, both stand on the floor")
	check.yes(parked.all(func(cell): return hands.layout.street_at(cell) == 0 and (Vector2(cell) - Vector2(5, 2)).length() < 1.5), "beside each other")
	hands.take_back()
	check.same([hands.layout.cars.size(), hands.layout.arms(Vector2i(5, 2))], [1, 5], "and a road that comes back below one takes it along")
	for frame in 60:
		_advance(hands)
	check.yes(hands.layout.cars.values()[0].cell != Vector2i(5, 2), "so that it drives")
	var ahead := _roads([[[2, 2], [8, 2]]])
	var car := _car(ahead, 4, 2, 0)
	ahead.erase(ahead.layout.street_at(Vector2i(6, 2)))
	for frame in 240:
		_advance(ahead)
		if car.cell.x > 5:
			break
	check.same([car.cell.x <= 5, ahead.layout.cars.size()], [true, 1], "a car turns round before a gap")

func _road_below() -> void:
	var hands := Hands.new()
	_car(hands, 5, 2, 0)
	check.same(hands.layout.cars.size(), 0, "a car stands on the floor")
	_roads([[[2, 2], [8, 2]]], hands)
	for frame in 60:
		_advance(hands)
	check.same([hands.layout.cars.size(), hands.layout.arms(Vector2i(5, 2))], [1, 5], "and drives once someone draws a road below it")

func _file() -> void:
	var hands := _roads(BLOCK)
	_fill(hands, 12)
	for frame in 300:
		_advance(hands)
		if frame % 10:
			continue
		var text := Saved.to_text(hands)
		var loaded := Saved.from_text(text)
		if loaded == null or loaded.layout.cars.size() != 12:
			check.yes(false, "a table with cars can be read")
			return
		for id in hands.layout.cars:
			var one: Layout.Car = hands.layout.cars[id]
			var other: Layout.Car = loaded.layout.cars[id]
			if one.turned == 0 and [one.cell, one.from, one.to] != [other.cell, other.from, other.to] or one.turned == 0 and absf(one.at - other.at) > 0.0001:
				check.yes(false, "each car is where it was")
	check.count += 2
	var wrong := '{"format":1,"pieces":[{"cell":[2,2],"id":1,"kind":"street","turn":0,"way":1},{"cell":[3,2],"id":2,"kind":"street","turn":0,"way":4},{"cell":[2,2],"id":3,"kind":"car","turn":%s}],"trains":[]}'
	check.same([Saved.from_text(wrong % '0,"along":0.2') != null, Saved.from_text(wrong % '0,"from":0'), Saved.from_text(wrong % '0,"from":7'), Saved.from_text(wrong % '0,"along":"x"')], [true, null, null, null], "a car on no lane cannot be read")
	var held := _roads(BLOCK)
	_car(held, 4, 2, 0)
	var at: Vector2 = held.layout.cars.values()[0].place().origin
	held.down(0, at, at, false)
	held.move(0, at + Vector2(0, 1.5))
	check.same(Saved.from_text(Saved.to_text(held)).layout.cars.size(), 1, "a car in a hand is saved where it was")

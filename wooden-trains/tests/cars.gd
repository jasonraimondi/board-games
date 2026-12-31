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
## Right of a car that drives to each heading, as the player sees it.
const RIGHT := [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)]
const BLOCK := [[[2, 2], [12, 2], [12, 8], [2, 8], [2, 2]], [[7, 2], [7, 8]], [[2, 5], [12, 5]]]

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	seed(7)
	_size()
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

static func outline(at: Transform2D, size: Vector2) -> PackedVector2Array:
	return at * PackedVector2Array([-size / 2, size * Vector2(0.5, -0.5), size / 2, size * Vector2(-0.5, 0.5)])

## The numbers of the cars that touch another one.
func _touching(hands: Hands) -> int:
	var places := hands.layout.cars.values().map(func(car): return car.place())
	var found := 0
	for i in places.size():
		for j in i:
			if places[i].origin.distance_to(places[j].origin) < 0.62 and Geometry2D.intersect_polygons(outline(places[i], Lanes.CAR), outline(places[j], Lanes.CAR)):
				found += 1
	return found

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
	var most := Vector2.ZERO
	for place in Shapes.piece("car").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		most = most.max(Vector2(absf(place.x), absf(place.z)) * 2)
	check.yes((most * Lanes.SCALE).x <= Lanes.CAR.x and (most * Lanes.SCALE).y <= Lanes.CAR.y and (most * Lanes.SCALE).x > Lanes.CAR.x - 0.02, "a car on a road is as large as the traffic takes it to be")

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
			if hands.layout.cars.size() < most and hands.layout.street_at(cell) and hands.layout.fits("car", cell, turn):
				hands.layout.put("car", cell, turn)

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
	hands.down(1, at, at, true, true)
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

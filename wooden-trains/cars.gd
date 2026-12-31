extends RefCounted

## Toy cars on roads drive by themselves, each in its lane. A zone is a junction or a level crossing: a car comes into one only once
## it knows that it can leave it again, so it never stops there. One car at a time is in a junction. Cars stop before animals.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Trains := preload("res://trains.gd")
## From the middle of a car to that of the one before it.
const SPACING := Lanes.CAR.x + Feel.CAR_GAP
## A car waits with its middle this far before a zone, and has left one this far behind it. Its tail may still reach a little into a
## junction, where nobody drives.
const STOP := Lanes.CAR.x / 2 + 0.02
const GONE := Lanes.CAR.x / 2 - 0.1
## A car that turns round reaches this much further ahead than one that stands.
const SWING := 0.2
## How far a car looks ahead.
const LOOK := 1.3
const LOOK_STEP := 0.05

var layout: Layout
var trains: Trains
## By lane, as _key gives it: [car, how far it is along, whether it turns round into this lane].
var _lanes := {}
## By cell of a junction, the cars that are in it or will be.
var _zones := {}
## By lane, the car that comes out of a zone there.
var _coming := {}
## By cell, the ways of animals that are on a road there or about to come: [from, to, how far a car must stay away].
var _animals := {}
## By id of an animal, its goal and whether its way there leads over a road.
var _ways := {}
var _known := -1
## As Trains.arrivals gives it, once a car has asked in this frame.
var _arrivals := {}
var _has_asked := false

func _init(on: Layout, with: Trains) -> void:
	layout = on
	trains = with

## Must be called once in every frame, after the trains have moved. `held` has the ids of the cars that stand still below a finger.
func advance(delta: float, held := []) -> void:
	layout.crossed.clear()
	if layout.cars.is_empty():
		return
	_has_asked = false
	if _known != layout.version:
		_check_roads()
		_ways.clear()
		_known = layout.version
	_look_around()
	_look_for_animals()
	for id in layout.cars:
		var car: Layout.Car = layout.cars[id]
		if id in held:
			car.speed = 0
		else:
			_drive(car, delta)
		_keep_trains_off(car)

## After a change of the roads, cars may have to find a lane again.
func _check_roads() -> void:
	for id in layout.cars.keys():
		var car: Layout.Car = layout.cars[id]
		var cell := car.cell
		var from := car.from
		for step in [[cell, from, car.to]] + car.route:
			if step[0] != cell or step[1] != from or not _is_lane(step[0], step[1], step[2]):
				car.route = []
				break
			cell = step[0] + Kinds.STEPS[step[2]]
			from = Lanes.opposite(step[2])
		if not _is_lane(car.cell, car.from, car.to) and not _seat(id, car):
			layout.park(id)

func _is_lane(cell: Vector2i, from: int, to: int) -> bool:
	var leads := layout.leads(cell)
	var is_straight := to == Lanes.opposite(from)
	if layout.track_across(cell):
		return is_straight and from % 2 == layout.pieces[layout.street_at(cell)].turn
	if leads & 1 << to:
		return is_straight or leads & 1 << from > 0
	return is_straight and leads in [0, 1 << from]

## Puts a car on the lane that is nearest to where it is.
func _seat(id: int, car: Layout.Car) -> bool:
	var before := car.place()
	var nearest := INF
	var best := []
	for lane in layout.lanes(car.cell):
		var length := Lanes.length(lane.x, lane.y)
		for i in 9:
			var spot := Lanes.spot(car.cell, lane.x, lane.y, length * i / 8)
			var distance := spot.origin.distance_to(before.origin) + 0.3 * absf(angle_difference(spot.get_rotation(), before.get_rotation()))
			if distance < nearest and layout.has_room_on_road(spot, id):
				nearest = distance
				best = [lane, length * i / 8]
	if best:
		car.from = best[0].x
		car.to = best[0].y
		car.at = best[1]
		car.turned = 0
	return not best.is_empty()

static func _key(cell: Vector2i, from: int) -> Vector3i:
	return Vector3i(cell.x, cell.y, from)

func _is_junction(cell: Vector2i) -> bool:
	return layout.leads(cell) in [7, 11, 13, 14, 15]

func _is_zone(cell: Vector2i) -> bool:
	return _is_junction(cell) or layout.track_across(cell) > 0

func _look_around() -> void:
	_lanes.clear()
	_zones.clear()
	_coming.clear()
	for car: Layout.Car in layout.cars.values():
		_lanes.get_or_add(_key(car.cell, car.from), []).append([car, car.at, false])
		_zones.get_or_add(car.cell, []).append(car)
		if car.at < GONE:
			_zones.get_or_add(car.behind, []).append(car)
		if car.turned > 0:
			_lanes.get_or_add(_key(car.cell, car.to), []).append([car, Lanes.back(car.from, car.to, car.at), true])
			# In its turn, it reaches a little into the next cell.
			_zones.get_or_add(car.cell + Kinds.STEPS[car.to], []).append(car)
		_reserve(car)

func _look_for_animals() -> void:
	_animals.clear()
	for id in layout.walkers:
		var it: Layout.Walker = layout.walkers[id]
		var kind: String = layout.pieces[id].kind
		if not _ways.has(id) or _ways[id][0] != it.goal:
			_ways[id] = [it.goal, layout.is_on_road(kind, it.at, it.goal)]
		if _ways[id][1]:
			var away: float = Scenery.WALKERS[kind] + Lanes.CAR.length() / 2 + 0.05
			var first := Vector2i((it.at.min(it.goal) - Vector2.ONE * away).floor())
			var last := Vector2i((it.at.max(it.goal) + Vector2.ONE * away).floor())
			for x in range(first.x, last.x + 1):
				for y in range(first.y, last.y + 1):
					_animals.get_or_add(Vector2i(x, y), []).append([it.at, it.goal, away])

func _reserve(car: Layout.Car) -> void:
	for step in car.route:
		_zones.get_or_add(step[0], []).append(car)
	if car.route:
		_coming[_key(car.route.back()[0], car.route.back()[1])] = car

func _keep_trains_off(car: Layout.Car) -> void:
	var cells := car.route.map(func(step): return step[0]) + [car.cell]
	if car.at < GONE:
		cells.append(car.behind)
	for cell in cells:
		if layout.track_across(cell):
			layout.crossed[cell] = true

func _is_taken(cell: Vector2i, by: Layout.Car) -> bool:
	return _zones.get(cell, []).any(func(car): return car != by)

func _drive(car: Layout.Car, delta: float) -> void:
	if car.turned > 0:
		car.turned += Feel.CAR_SPEED * delta / (PI * Lanes.ASIDE)
		car.gone += Feel.CAR_SPEED * delta
		if car.turned >= 1:
			_come_back(car)
		return
	car.looks -= delta
	var ahead := _look_ahead(car)
	var room := maxf(0, ahead.room)
	car.speed = minf(move_toward(car.speed, Feel.CAR_SPEED, Feel.CAR_SPEED_UP * delta), sqrt(2 * Feel.CAR_BRAKE * room))
	if room < 0.005:
		car.speed = 0
		if ahead.is_end:
			_turn_round(car)
		elif ahead.is_blocked:
			car.waits += delta
			if car.waits > (Feel.PATIENCE_ON_TRACK if layout.track_across(car.cell) else car.patience):
				_turn_round(car)
		return
	car.waits = 0
	var step := minf(room, car.speed * delta)
	car.at += step
	car.gone += step
	var length := Lanes.length(car.from, car.to)
	if car.at > length:
		car.behind = car.cell
		car.at -= length
		var next: Array = car.route.pop_front() if car.route else _step_to(car.cell, car.to)
		car.cell = next[0]
		car.from = next[1]
		car.to = next[2]

func _come_back(car: Layout.Car) -> void:
	car.at = Lanes.back(car.from, car.to, car.at)
	var from := car.from
	car.from = car.to
	car.to = from
	car.turned = 0
	car.behind = car.cell

## The next cell, which is no zone, and the lane through it.
func _step_to(cell: Vector2i, to: int) -> Array:
	var next: Vector2i = cell + Kinds.STEPS[to]
	var from := Lanes.opposite(to)
	var others := layout.leads(next) & ~(1 << from)
	return [next, from, [1, 2, 4, 8].find(others) if others else to]

## How far a car can go, up to LOOK or a little more: {room, is_end, is_blocked}. It is blocked if only a way elsewhere may help.
func _look_ahead(car: Layout.Car) -> Dictionary:
	var room := INF
	var step := [car.cell, car.from, car.to]
	var start := -car.at
	var number := 0
	while true:
		var length := Lanes.length(step[1], step[2])
		room = minf(room, minf(_to_next_car(car, step[0], step[1], start), _to_animal(step[0], step[1], step[2], start)))
		if not layout.leads(step[0]) & 1 << step[2] and car.route.size() <= number:
			var to_end := start + length / 2
			return {"room": minf(room, to_end), "is_end": number == 0 and to_end < room and layout.leads(step[0]) > 0, "is_blocked": false}
		start += length
		if start > LOOK:
			break
		if number < car.route.size():
			step = car.route[number]
		else:
			var next: Vector2i = step[0] + Kinds.STEPS[step[2]]
			var to_stop := start - STOP
			room = minf(room, _to_next_car(car, next, Lanes.opposite(step[2]), start))
			if _is_zone(next) or number == 0 and _is_zone(car.cell):
				# Someone who is still far away must not keep others out.
				var is_near := number == 0 and to_stop < car.speed ** 2 / 2 / Feel.CAR_BRAKE + 0.2
				if not is_near or not _plan(car, start):
					return {"room": minf(room, to_stop), "is_end": false, "is_blocked": number == 0 and to_stop < room}
				step = car.route[0]
			elif _has_train(next):
				return {"room": minf(room, to_stop), "is_end": false, "is_blocked": to_stop < room}
			else:
				step = _step_to(step[0], step[2])
		number += 1
	return {"room": room, "is_end": false, "is_blocked": false}

## How far a car can go before it comes to one on this lane, which begins at `start` from here.
func _to_next_car(car: Layout.Car, cell: Vector2i, from: int, start: float) -> float:
	var room := INF
	for other in _lanes.get(_key(cell, from), []):
		if other[0] != car and start + other[1] > 0:
			room = minf(room, start + other[1] - SPACING - (SWING if other[2] else 0.0))
	return room

## How far a car can go before it comes to an animal on this lane, which begins at `start` from here.
func _to_animal(cell: Vector2i, from: int, to: int, start: float) -> float:
	var along := maxf(0, -start)
	while _animals.has(cell) and along < Lanes.length(from, to):
		var at := Lanes.spot(cell, from, to, along).origin
		for way in _animals[cell]:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, way[0], way[1])) < way[2]:
				return start + along - LOOK_STEP
		along += LOOK_STEP
	return INF

func _has_train(cell: Vector2i) -> bool:
	return layout.loose_trains.any(func(train): return train.cells.has(cell))

## Looks for a way through the zones ahead, and keeps it for this car.
func _plan(car: Layout.Car, distance: float) -> bool:
	if car.looks > 0:
		return false
	# At different times, or the same car would always be the first.
	car.looks = randf_range(0.5, 1.5) * Feel.CAR_LOOKS
	car.route = _find_way(car, car.cell, car.to, distance, {}, 8 if randf() < 0.8 else 40)
	_reserve(car)
	return not car.route.is_empty()

## The steps from this side of a cell to the first lane behind all zones, or nothing. Children can draw roads so close together that
## they are junctions all over.
func _find_way(car: Layout.Car, cell: Vector2i, to: int, distance: float, seen: Dictionary, most: int) -> Array:
	var next: Vector2i = cell + Kinds.STEPS[to]
	var from := Lanes.opposite(to)
	if not _is_zone(next):
		return [_step_to(cell, to)] if not _animals.has(next) and _has_room_behind(next, from, car) else []
	if most == 0 or seen.has(next) or _animals.has(next) or _has_train(next):
		return []
	seen[next] = true
	var ways := [to]
	if layout.track_across(next):
		if not _is_crossing_free(next, distance + 1):
			return []
	else:
		if _is_taken(next, car):
			return []
		ways = range(4).filter(func(side): return side != from and layout.leads(next) & 1 << side)
		ways.shuffle()
	for way in ways:
		var rest := _find_way(car, next, way, distance + Lanes.length(from, way), seen, most - 1)
		if rest:
			return [[next, from, way]] + rest
	return []

## Whether no train comes before a car has gone this far.
func _is_crossing_free(cell: Vector2i, distance: float) -> bool:
	if not _has_asked:
		_has_asked = true
		_arrivals = trains.arrivals()
	var track := layout.track_across(cell)
	return not layout.is_in_use(track) and _arrivals.get(track, INF) >= minf(distance / Feel.CAR_SPEED + Feel.CAR_AHEAD, Feel.TRAIN_IN_SIGHT)

## Whether a car that leaves a zone here can go so far that nothing of it stays there.
func _has_room_behind(cell: Vector2i, from: int, by: Layout.Car) -> bool:
	if _coming.get(_key(cell, from), by) != by:
		return false
	var start := 0.0
	var step := _step_to(cell + Kinds.STEPS[from], Lanes.opposite(from))
	while start < GONE + SPACING:
		if _has_train(step[0]):
			return start > STOP + GONE
		for other in _lanes.get(_key(step[0], step[1]), []):
			if other[0] != by and start + other[1] < GONE + SPACING + (SWING if other[2] else 0.0):
				return false
		start += Lanes.length(step[1], step[2])
		if not layout.leads(step[0]) & 1 << step[2] or _is_zone(step[0] + Kinds.STEPS[step[2]]):
			return true
		step = _step_to(step[0], step[2])
	return true

func _turn_round(car: Layout.Car) -> void:
	var next: Vector2i = car.cell + Kinds.STEPS[car.to]
	if _is_taken(next, car) and _is_zone(next) or _coming.has(_key(car.cell, car.to)):
		return
	var here := car.place()
	var around := Transform2D(here.get_rotation(), here.origin - here.y * Lanes.ASIDE).affine_inverse()
	var middle := here.origin - here.y * Lanes.ASIDE
	if layout.is_crowded(Vector2(Lanes.CAR.x / 2, Lanes.ASIDE + Lanes.CAR.y / 2).length(), middle, middle):
		return
	for other: Layout.Car in layout.cars.values():
		var place := around * other.place().origin
		if other != car and absf(place.y) < SPACING and place.x > -SPACING + 0.01 and place.x < SPACING + SWING + other.speed ** 2 / 2 / Feel.CAR_BRAKE:
			return
	car.turned = 0.001
	car.speed = 0
	car.waits = 0
	car.patience = randf_range(Feel.CAR_PATIENCE_LEAST, Feel.CAR_PATIENCE_MOST)
	car.route = []

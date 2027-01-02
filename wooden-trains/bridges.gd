extends RefCounted

## When a train or a car can be on low track or a road over water. A boat asks before such a bridge opens for it, and while it is
## below. Trains and cars do not know of it: they always go first.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Trains := preload("res://trains.gd")
## In cells. Nothing that is further away can matter.
const TRACK_FAR := 40.0
const ROAD_FAR := 12.0
static var FULL: float = Feel.SPEEDS.back()

var layout: Layout
var trains: Trains
var _known := -1
## By cell of a bridge, how far it is to it: from each joint that a train can come out of toward it, and from each side of a cell,
## as Vector3i(x, y, side), that a car can.
var _ways := {}

func _init(on: Layout, with: Trains) -> void:
	layout = on
	trains = with

## The seconds until something is on the bridge in this cell: as they drive now, and if someone starts, turns or speeds up what is
## near it.
func soonest(cell: Vector2i) -> Vector2:
	if is_used(cell):
		return Vector2.ZERO
	if _known != layout.version:
		_known = layout.version
		_ways.clear()
	if not _ways.has(cell):
		_ways[cell] = _find_cars_ways(cell) if layout.street_at(cell) else _find_train_ways(layout.over_water(cell))
	var ways: Dictionary = _ways[cell]
	var found := Vector2(INF, INF)
	if layout.street_at(cell):
		for car: Layout.Car in layout.cars.values():
			found = found.min(_of_car(car, ways))
	else:
		for train in trains.all:
			found = found.min(_of_train(train, ways))
	return found

## Whether something is on it now, or an animal is on its way there. It is in use before that, as soon as a train has claimed it.
func is_used(cell: Vector2i) -> bool:
	if trains.stands_on(layout.over_water(cell)) or layout.is_barred(layout.over_water(cell)):
		return true
	if not layout.street_at(cell):
		return false
	var place := Rect2(cell, Vector2.ONE).grow(Lanes.CAR.x / 2 + 0.05)
	if layout.cars.values().any(func(car): return place.has_point(car.place().origin)):
		return true
	return layout.walkers.keys().any(func(id):
		var it: Layout.Walker = layout.walkers[id]
		return Layout._distance_to_cell(Vector2(cell), it.at, it.goal) < Scenery.WALKERS[layout.pieces[id].kind] - 0.02)

## The time for a way from a stand at full throttle.
static func from_rest(distance: float) -> float:
	var in_start := FULL * FULL / 2 / Feel.SPEED_UP
	return sqrt(2 * distance / Feel.SPEED_UP) if distance < in_start else FULL / Feel.SPEED_UP + (distance - in_start) / FULL

func _of_train(train: Trains.Train, ways: Dictionary) -> Vector2:
	var found := Vector2(INF, INF)
	var is_on_table: bool = layout.pieces[train.track[0].x].kind == "turntable" and train.track.size() == 1
	if is_on_table:
		for end in layout.ends(train.track[0].x):
			found = found.min(Vector2.ONE * from_rest(ways.get(end, INF)))
		return found
	var front := [layout.far_joint(train.track[0]), layout.length(train.track[0].x, absi(train.track[0].y) - 1) - train.at]
	var back := [layout.far_joint(Vector2i(train.track.back().x, -train.track.back().y)), trains._covered(train) - train.length()]
	for end in 2:
		var joint: Array = [front, back][end]
		if not ways.has(joint[0]):
			continue
		var distance: float = ways[joint[0]] + maxf(0, joint[1])
		var is_ahead := (end == 0) == (train.way > 0)
		if train.speed == 0:
			found = found.min(Vector2(from_rest(distance) if train.goes else INF, from_rest(distance)))
		elif not is_ahead:
			found = found.min(Vector2(INF, train.speed / Feel.BRAKE + from_rest(distance)))
		else:
			var drives := train.goes and not train.turns
			found = found.min(Vector2(distance / maxf(train.speed, Feel.SPEEDS[train.pace]) if drives else INF, distance / FULL))
	return found

static func _of_car(car: Layout.Car, ways: Dictionary) -> Vector2:
	var half := Lanes.CAR.x / 2
	var to := Vector3i(car.cell.x, car.cell.y, car.to)
	var from := Vector3i(car.cell.x, car.cell.y, car.from)
	var ahead: float = ways.get(to, INF) + maxf(0, Lanes.length(car.from, car.to) - car.at)
	var back: float = ways.get(from, INF) + car.at
	var time := maxf(0, ahead - half) / Feel.CAR_SPEED
	var time_back := maxf(0, back - half) / Feel.CAR_SPEED
	if car.turned > 0:
		return Vector2(time_back, time_back)
	return Vector2(time, minf(time, time_back + PI * Lanes.ASIDE / Feel.CAR_SPEED))

## Over every switch, however it is set, since someone can tap it.
func _find_train_ways(id: int) -> Dictionary:
	var found := {}
	var queue := []
	for end in layout.ends(id):
		queue.append([Kinds.opposite(end), 0.0])
	while queue:
		var step: Array = queue.pop_front()
		if step[1] > TRACK_FAR or found.get(step[0], INF) <= step[1]:
			continue
		found[step[0]] = step[1]
		var on := layout.next(Kinds.opposite(step[0])).x
		if not on or on == id:
			continue
		var ends := layout.ends(on)
		var number := ends.find(step[0])
		for path in Kinds.paths[layout.pieces[on].kind]:
			if number in path.slice(0, 2):
				var other: int = path[1] if path[0] == number else path[0]
				if other < ends.size():
					queue.append([Kinds.opposite(ends[other]), step[1] + path[3]])
	return found

func _find_cars_ways(cell: Vector2i) -> Dictionary:
	var found := {}
	var queue := []
	for side in 4:
		if layout.has_arm(cell, side):
			var next: Vector2i = cell + Kinds.STEPS[side]
			queue.append([Vector3i(next.x, next.y, Lanes.opposite(side)), 0.0])
	while queue:
		var step: Array = queue.pop_front()
		if step[1] > ROAD_FAR or found.get(step[0], INF) <= step[1]:
			continue
		found[step[0]] = step[1]
		var on := Vector2i(step[0].x, step[0].y)
		for side in 4:
			if side != step[0].z and layout.has_arm(on, side):
				var next: Vector2i = on + Kinds.STEPS[side]
				if next != cell:
					queue.append([Vector3i(next.x, next.y, Lanes.opposite(side)), step[1] + Lanes.length(side, step[0].z)])
	return found

extends RefCounted

## Boats sail by themselves, from the middle of one cell of water to that of the next, on curves that never come near a shore. A boat
## goes on only into cells that no other boat has, so two never touch. It comes to rest before a bridge, and sails through only once
## the water behind it is its own too, so it never stops there.

const Bridges := preload("res://bridges.gd")
const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Trains := preload("res://trains.gd")
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
## A boat sails below at most this many bridges side by side at a time.
const MOST_BRIDGES := 6
## As far from the middle between two posts, along the bridge, a boat still touches neither.
const POST_ROOM := 0.08
## By how far it turns, in eighths, how much rather a boat goes there.
const LIKES := [6.0, 3.0, 1.0, 0.3]

var layout: Layout
var bridges: Bridges
## By cell, the ways that lead on from it, as _ways_from finds them.
var _ways := {}
var _known := []

func _init(on: Layout, trains: Trains) -> void:
	layout = on
	bridges = Bridges.new(on, trains)

## Must be called once in every frame, after the trains and the cars have moved. `held` has the ids of the boats below a finger.
func advance(delta: float, held := []) -> void:
	if layout.boats.is_empty() and layout.lifts.is_empty():
		layout.sailed.clear()
		return
	var now := [layout.version, layout.loose_trains]
	if now != _known:
		_check_water()
		_known = [layout.version, layout.loose_trains.duplicate()]
	for id in layout.boats.keys():
		var boat: Layout.Boat = layout.boats[id]
		boat.jumps = maxf(0, boat.jumps - delta)
		if boat.passes:
			_mind_traffic(id, boat)
		if boat.jumps == 0:
			_sail(boat, delta, id in held)
	_move_bridges(delta)

## After a change of the table, the way of a boat may be gone, or the water below it.
func _check_water() -> void:
	_ways.clear()
	for id in layout.boats.keys():
		var boat: Layout.Boat = layout.boats[id]
		var here := Vector2i(boat.at.floor())
		var is_on := func(cell: Vector2i) -> bool: return layout.is_sea(cell) or boat.passes and layout.passage(cell) == _axis(boat)
		var is_below_shut: bool = _is_low(here) and layout.lifts.get(here, 0.0) < 1
		if not is_on.call(here) or not is_on.call(boat.cell) or is_below_shut or _has_new_shore(boat) or _meets_post(boat):
			_jump_aside(id, boat)
		elif boat.route and not (boat.route.all(is_on) and layout.is_sea(boat.route.back()) and _clears_posts(boat.cell, boat.route.back())):
			if layout.is_sea(boat.cell):
				_stay(boat)
			else:
				_jump_aside(id, boat)
		_see_shore(boat)

## Whether a shore has come where the boat is, or could touch it on its way.
func _has_new_shore(boat: Layout.Boat) -> bool:
	var cells := boat.cells()
	return boat.rests and boat.at != layout.berth(boat.cell) or boat.shore.keys().any(func(cell):
		return not boat.rests and not layout.water_at(cell) or cell in cells and layout.water_at(cell) and layout.berth(cell) != boat.shore[cell])

## Whether a long bridge has come down with a post in the way of a boat.
func _meets_post(boat: Layout.Boat) -> bool:
	if boat.rests:
		return false
	if boat.behind != Vector2i.MAX and not _clears_posts(boat.behind, boat.cell) or boat.route and not _clears_posts(boat.cell, boat.route[0]):
		return true
	var axis := layout.between_posts(boat.cell)
	return axis >= 0 and absf(boat.at[1 - axis] - layout.berth(boat.cell)[1 - axis]) > POST_ROOM

## Whether the straight way between two cells leads past the posts of the long bridges above them.
func _clears_posts(from: Vector2i, to: Vector2i) -> bool:
	return [from, to].all(func(cell):
		var axis := layout.between_posts(cell)
		return axis < 0 or from[1 - axis] == to[1 - axis])

func _see_shore(boat: Layout.Boat) -> void:
	boat.shore.clear()
	for x in range(-1, 2):
		for y in range(-1, 2):
			var cell := boat.cell + Vector2i(x, y)
			if layout.water_at(cell):
				boat.shore[cell] = layout.berth(cell)

static func _axis(boat: Layout.Boat) -> int:
	var next: Vector2i = boat.route[0] if boat.route else boat.behind
	return 0 if next.y == boat.cell.y else 1

func _stay(boat: Layout.Boat) -> void:
	boat.route.clear()
	boat.passes = false
	boat.hurries = false
	if boat.at == layout.berth(boat.cell):
		_rest(boat)
	else:
		_steer(boat, [boat.at, boat.at.lerp(layout.berth(boat.cell), 0.5), layout.berth(boat.cell)])

func _jump_aside(id: int, boat: Layout.Boat) -> void:
	for cell in boat.cells():
		layout.lifts.erase(cell)
	var sea := layout.nearest_sea(boat.at, id) if layout.water_at(Vector2i(boat.at.floor())) else Vector2i.MAX
	if sea == Vector2i.MAX:
		layout.beach(id)
		return
	boat.from = boat.at
	boat.jumps = Feel.JUMP_TIME
	boat.cell = sea
	boat.at = layout.berth(sea)
	boat.behind = Vector2i.MAX
	boat.speed = 0
	_stay(boat)

## A train or a car that comes sooner than expected makes a boat below a bridge hurry, or jump out of its way.
func _mind_traffic(id: int, boat: Layout.Boat) -> void:
	var soonest := INF
	for cell in boat.cells():
		if _is_low(cell):
			soonest = minf(soonest, bridges.soonest(cell).x)
	if soonest == INF:
		return
	if boat.rests:
		if soonest < _time_to_pass(boat):
			_stay(boat)
		return
	var goal: Vector2i = boat.route.back() if boat.route else boat.cell
	var left := boat.at.distance_to(layout.berth(goal))
	if soonest < left / Feel.BOAT_PASSES + Feel.BRIDGE_CLOSES + Feel.BRIDGE_AHEAD:
		boat.hurries = true
	if soonest < Feel.BRIDGE_JUMP:
		_jump_aside(id, boat)

func _is_low(cell: Vector2i) -> bool:
	return layout.passage(cell) >= 0 and not _is_drawbridge(cell)

func _is_drawbridge(cell: Vector2i) -> bool:
	return layout.pieces[layout.over_water(cell)].kind == "drawbridge"

## From now until the bridges on its route are closed again behind it.
func _time_to_pass(boat: Layout.Boat) -> float:
	var goal := layout.berth(boat.route.back())
	var opens := 0.0
	for cell in boat.route:
		if _is_low(cell):
			opens = maxf(opens, (1 - layout.lifts.get(cell, 0.0)) * Feel.BRIDGE_OPENS)
	var turns := absf(angle_difference(boat.heading, (goal - boat.at).angle())) / Feel.BOAT_TURN
	return maxf(opens, turns) + Feel.BOAT_PASSES / Feel.BOAT_SPEED_UP / 2 + boat.at.distance_to(goal) / Feel.BOAT_PASSES + Feel.BRIDGE_CLOSES + Feel.BRIDGE_AHEAD

func _move_bridges(delta: float) -> void:
	var open := {}
	layout.sailed.clear()
	for boat: Layout.Boat in layout.boats.values():
		for cell in boat.cells() if boat.passes else []:
			if layout.passage(cell) < 0:
				continue
			if _is_drawbridge(cell):
				layout.sailed[layout.over_water(cell)] = true
			else:
				open[cell] = true
				layout.lifts[cell] = minf(1, layout.lifts.get(cell, 0.0) + delta / Feel.BRIDGE_OPENS)
	for cell in layout.lifts.keys():
		if not open.has(cell):
			layout.lifts[cell] -= delta / Feel.BRIDGE_CLOSES
			if layout.lifts[cell] <= 0 or layout.passage(cell) < 0 or bridges.is_used(cell):
				layout.lifts.erase(cell)

func _steer(boat: Layout.Boat, curve: Array) -> void:
	boat.curve.assign(curve)
	boat.along = 0
	boat.rests = false

func _rest(boat: Layout.Boat) -> void:
	boat.rests = true
	boat.passes = false
	boat.hurries = false
	boat.behind = Vector2i.MAX
	boat.waits = 0
	boat.looks = 0

static func _spot(curve: Array[Vector2], along: float) -> Vector2:
	return curve[0].lerp(curve[1], along).lerp(curve[1].lerp(curve[2], along), along)

static func _slope(curve: Array[Vector2], along: float) -> Vector2:
	return 2 * (curve[1] - curve[0]).lerp(curve[2] - curve[1], along)

func _sail(boat: Layout.Boat, delta: float, is_held: bool) -> void:
	if boat.rests:
		if boat.passes:
			_set_out(boat, delta)
		elif not is_held:
			_look_for_a_way(boat, delta)
		return
	var goal := Feel.BOAT_HURRIES if boat.hurries else Feel.BOAT_PASSES if boat.passes else Feel.BOAT_SPEED
	if is_held and not boat.passes:
		boat.speed = 0
		return
	var ahead := _slope(boat.curve, boat.along).angle()
	if boat.speed == 0 and absf(angle_difference(boat.heading, ahead)) > 0.01:
		boat.heading = rotate_toward(boat.heading, ahead, Feel.BOAT_TURN * delta)
		return
	boat.speed = move_toward(boat.speed, goal, delta * (Feel.BOAT_HURRY_UP if boat.hurries else Feel.BOAT_SPEED_UP))
	if boat.route.is_empty():
		var room := boat.at.distance_to(boat.curve[2])
		boat.speed = minf(boat.speed, sqrt(2 * (Feel.BOAT_HURRY_UP if boat.hurries else Feel.BOAT_BRAKE) * room) + 0.04)
	var left := boat.speed * delta
	while left > 0 and not boat.rests:
		var slope := maxf(0.05, _slope(boat.curve, boat.along).length())
		var step := minf(1 - boat.along, left / slope)
		boat.along += step
		left -= maxf(step * slope, 0.0001)
		if boat.along >= 1:
			_arrive(boat)
		elif boat.along >= 0.5 and boat.at.distance_to(layout.berth(boat.cell)) < 0.25 and boat.behind != Vector2i.MAX:
			_leave_behind(boat)
	if not boat.rests:
		boat.at = _spot(boat.curve, boat.along)
		boat.heading = _slope(boat.curve, minf(boat.along, 0.999)).angle()

func _leave_behind(boat: Layout.Boat) -> void:
	boat.behind = Vector2i.MAX
	if boat.passes and layout.is_sea(boat.cell):
		boat.passes = false
		boat.hurries = false

func _arrive(boat: Layout.Boat) -> void:
	boat.at = boat.curve[2]
	if boat.route.is_empty():
		boat.speed = 0
		_rest(boat)
		return
	boat.behind = boat.cell
	boat.cell = boat.route.pop_front()
	_see_shore(boat)
	if boat.route.is_empty():
		_choose_on_the_way(boat)
	var middle := layout.berth(boat.cell)
	if boat.route:
		_steer(boat, [boat.at, middle, (middle + layout.berth(boat.route[0])) / 2])
	else:
		_steer(boat, [boat.at, (boat.at + middle) / 2, middle])

## Leaves the middle of its cell, once all bridges on its route are open.
func _set_out(boat: Layout.Boat, delta: float) -> void:
	var middle := layout.berth(boat.cell)
	var next := layout.berth(boat.route[0])
	boat.heading = rotate_toward(boat.heading, (next - middle).angle(), Feel.BOAT_TURN * delta)
	if boat.route.any(func(cell): return _is_low(cell) and layout.lifts.get(cell, 0.0) < 1) or absf(angle_difference(boat.heading, (next - middle).angle())) > 0.01:
		return
	_steer(boat, [middle, middle.lerp(next, 0.25), (middle + next) / 2])

## The ways from the middle of a cell: by eighth, {eighth, cells, bridges, beside}. The last cell is open water, and those before it
## are bridges. Water in `beside` must be free for a way across a corner.
func _ways_from(cell: Vector2i) -> Array:
	if _ways.has(cell):
		return _ways[cell]
	var found := []
	for eighth in 8:
		var step := AROUND[eighth]
		var next := cell + step
		if eighth % 2:
			var beside: Array[Vector2i] = [cell + Vector2i(step.x, 0), cell + Vector2i(0, step.y)]
			if layout.is_sea(next) and beside.all(layout.is_sea) and _clears_posts(cell, next):
				found.append({"eighth": eighth, "cells": [next], "bridges": 0, "beside": beside})
			continue
		var cells := [next]
		while cells.size() <= MOST_BRIDGES and layout.passage(cells.back()) == eighth / 2 % 2:
			cells.append(cells.back() + step)
		if layout.is_sea(cells.back()) and _clears_posts(cell, cells.back()):
			found.append({"eighth": eighth, "cells": cells, "bridges": cells.size() - 1, "beside": []})
	_ways[cell] = found
	return found

static func _turn_to(boat: Layout.Boat, way: Dictionary) -> int:
	return roundi(absf(angle_difference(boat.heading, way.eighth * PI / 4)) / (PI / 4))

func _is_free(boat: Layout.Boat, way: Dictionary) -> bool:
	var id: int = layout.boats.find_key(boat)
	if (way.cells + way.beside).any(func(cell): return layout.is_claimed(cell, id)):
		return false
	return not layout.is_crowded(Kinds.BOAT.x / 2 + 0.05, boat.at, layout.berth(way.cells.back()))

func _is_open(boat: Layout.Boat, way: Dictionary) -> bool:
	for cell in way.cells.slice(0, -1):
		if _is_drawbridge(cell):
			var id := layout.over_water(cell)
			if Feel.DRAWBRIDGE_STOPS_BOATS and (layout.pieces[id].way == 0 or layout.moves.has(id) or layout.wishes.has(id)) or layout.is_in_use(id):
				return false
			continue
		if not Feel.LOW_BRIDGES_OPEN:
			return false
	boat.route.assign(way.cells)
	var time := _time_to_pass(boat)
	boat.route.clear()
	for cell in way.cells.slice(0, -1):
		if _is_low(cell):
			var soonest := bridges.soonest(cell)
			if layout.is_in_use(layout.over_water(cell)) or soonest.x < time or soonest.y < Feel.BRIDGE_ALARM + 0.8 * (way.cells.size() - 2) / Feel.BOAT_HURRIES:
				return false
	return true

func _pick(boat: Layout.Boat, ways: Array) -> Dictionary:
	var likes := ways.map(func(way): return LIKES[mini(_turn_to(boat, way), 3)])
	var chance: float = randf() * likes.reduce(func(sum, like): return sum + like, 0.0)
	for i in ways.size():
		chance -= likes[i]
		if chance <= 0:
			return ways[i]
	return ways.back()

func _choose_on_the_way(boat: Layout.Boat) -> void:
	var ways := _ways_from(boat.cell).filter(func(way): return _turn_to(boat, way) <= 2)
	if ways.any(func(way): return way.bridges > 0) and randf() < Feel.BOAT_BRIDGE_CHANCE:
		return
	ways = ways.filter(func(way): return way.bridges == 0 and _is_free(boat, way))
	if ways:
		boat.route.assign(_pick(boat, ways).cells)

func _look_for_a_way(boat: Layout.Boat, delta: float) -> void:
	boat.waits += delta
	boat.looks -= delta
	if boat.looks > 0:
		return
	boat.looks = randf_range(0.5, 1.5) * Feel.BOAT_LOOKS
	var all := _ways_from(boat.cell)
	var ahead := all.filter(func(way): return _turn_to(boat, way) <= 2)
	var through := ahead.filter(func(way): return way.bridges > 0)
	var past := ahead.filter(func(way): return way.bridges == 0)
	var good := through.filter(func(way): return _is_free(boat, way) and _is_open(boat, way))
	if good.is_empty() and (through.is_empty() or boat.waits > Feel.BOAT_TRIES):
		good = past.filter(func(way): return _is_free(boat, way))
	if good.is_empty() and (ahead.is_empty() or boat.waits > boat.patience or past and boat.waits > remap(boat.patience, Feel.BOAT_PATIENCE_LEAST, Feel.BOAT_PATIENCE_MOST, Feel.BOAT_MEETS_LEAST, Feel.BOAT_MEETS_MOST)):
		good = all.filter(func(way): return _is_free(boat, way) and (way.bridges == 0 or _is_open(boat, way)))
	if good.is_empty():
		return
	var way := _pick(boat, good)
	boat.route.assign(way.cells)
	boat.patience = randf_range(Feel.BOAT_PATIENCE_LEAST, Feel.BOAT_PATIENCE_MOST)
	boat.waits = 0
	if way.bridges:
		boat.passes = true
		return
	var middle := layout.berth(boat.cell)
	var next := layout.berth(boat.route[0])
	_steer(boat, [middle, middle.lerp(next, 0.25), (middle + next) / 2])

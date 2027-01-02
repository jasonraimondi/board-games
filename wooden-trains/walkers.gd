extends RefCounted

## Animals and people walk around near the place where they were put, and rest in between. They also cross roads, but not close before
## a car, and rest beside them.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const TRIES := 6
## In cells. Further away nobody would find them again.
const JUMP_FAR := 30
## One that only turns goes this far, in cells, which nobody sees.
const TURN_STEP := 0.01

var layout: Layout
## What lay on the table at the last look: {version, loose trains}. Only a change of it can get in the way of an animal.
var _known := []
## How many walked in the last frame.
var _walking := 0
## By id, those that the shepherd brings into a field, with herself, and those that are at a meal, with its farmer. Nobody else sends them
## anywhere.
var herded := {}
var fed := {}
## By id of a dog that fetches a ball, whether it has that in its mouth. Nobody else sends it anywhere, and it comes near to fingers.
var fetching := {}
## By id of a person who rides on a merry-go-round or goes to one. Nobody else sends that one anywhere, and a finger there is no reason to stop.
var rides := {}
## The ids of the sheep that go through no gate by themselves, because the shepherd looks after them.
var stays := []

func _init(on: Layout) -> void:
	layout = on

## Must be called once in every frame, after the trains have moved. `pointers` are the places on the floor below fingers.
func advance(delta: float, pointers := []) -> void:
	if layout.walkers.is_empty():
		return
	var now := [layout.version, layout.loose_trains]
	if now != _known:
		_known = now.duplicate(true)
		_make_room(pointers)
	var is_calm := _walking <= layout.walkers.size() * Feel.WALK_SHARE
	var may_choose := true
	_walking = 0
	for id in layout.walkers:
		var it: Layout.Walker = layout.walkers[id]
		it.jumps = maxf(0, it.jumps - delta)
		it.rest -= delta
		it.strays = it.strays + delta if it.is_on_road else 0.0
		if layout.pieces[id].kind == "ball":
			# It never walks, but it must not stay on a road.
			if it.at == it.goal and not it.carrier:
				it.is_on_road = layout.is_on_road("ball", it.at)
				if it.strays > Feel.ROAD_TIME:
					it.strays = 0
					_jump_aside(id, it, pointers)
			continue
		if it.carrier:
			continue
		it.up = maxf(0, it.up - delta)
		if it.rest > 0:
			continue
		if it.at == it.goal:
			it.is_on_road = layout.is_on_road(layout.pieces[id].kind, it.at)
		if it.strays > Feel.ROAD_TIME:
			it.strays = 0
			_jump_aside(id, it, pointers)
		elif not fetching.has(id) and not rides.has(id) and _is_shy(it.at, pointers):
			_stop(id, it, Feel.SHY_TIME)
		elif it.at != it.goal:
			_walking += 1
			_walk(id, it, delta)
		elif may_choose and (is_calm or it.is_new or it.is_on_road):
			# At most one in a frame, since this is the only slow step.
			may_choose = false
			_choose(id, it)
			_walking += int(it.at != it.goal)
		elif not it.is_new and not it.is_on_road:
			it.rest = randf_range(0, Feel.REST_LEAST)

static func _is_shy(at: Vector2, pointers: Array) -> bool:
	for pointer in pointers:
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, pointer, pointer + Layout.lean / 2)) < Feel.SHY:
			return true
	return false

static func halt(it: Layout.Walker, rest: float) -> void:
	it.goal = it.at
	it.gone = 0
	it.rest = rest
	it.pace = Feel.WALK

func _stop(id: int, it: Layout.Walker, rest: float) -> void:
	halt(it, rest)
	it.is_on_road = layout.is_on_road(layout.pieces[id].kind, it.at)
	if it.is_on_road:
		it.rest = minf(rest, Feel.ROAD_REST)

func _walk(id: int, it: Layout.Walker, delta: float) -> void:
	var ahead := (it.goal - it.at).angle()
	it.heading = rotate_toward(it.heading, ahead, Feel.WALK_TURN * delta)
	if absf(angle_difference(it.heading, ahead)) > 0.01:
		return
	it.at = it.at.move_toward(it.goal, it.pace * delta)
	it.gone += it.pace * delta
	if it.at == it.goal:
		_stop(id, it, randf_range(Feel.REST_LEAST, Feel.REST_MOST))

func _choose(id: int, it: Layout.Walker) -> void:
	it.is_new = false
	it.pace = Feel.WALK
	var home := Vector2(layout.pieces[id].cell) + Vector2(0.5, 0.5)
	var remains := _remains(id, it)
	var through := it.at if remains else _through_gate(id, it)
	if through != it.at:
		it.goal = through
		it.is_on_road = false
		return
	for i in TRIES:
		var way := home + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, Feel.WALK_HOME) - it.at
		# Whole steps, so that it ends upright.
		var goal := it.at + way.normalized() * floorf(way.length() / Feel.WALK_STEP) * Feel.WALK_STEP
		if it.at.distance_to(goal) >= Feel.WALK_LEAST and may_go(id, it.at, goal) and not (remains and layout.is_gate_between(it.at, goal)):
			it.goal = goal
			it.is_on_road = false
			return
	# One that went far away, or before which a gate was shut, and that finds no way back lives here from now on.
	if it.at.distance_to(home) > Feel.WALK_HOME + 1 or layout.is_fence_between(it.at, home):
		layout.pieces[id].cell = Vector2i(it.at.floor())
	var turned := it.at + Vector2.from_angle(it.heading + randf_range(1, TAU - 1)) * TURN_STEP
	if _is_way_open(id, it.at, turned):
		it.goal = turned
		return
	_stop(id, it, randf_range(Feel.REST_LEAST, Feel.REST_MOST))

## Whether it goes through no gate by itself. One that stands where the gate would shut must get out of it.
func _remains(id: int, it: Layout.Walker) -> bool:
	var cell := Vector2i(it.at.floor())
	return id in stays and not (layout.is_gate_open(cell) and it.at.distance_to(Vector2(cell) + Vector2(0.5, 0.5)) < Scenery.WALKERS.sheep)

## Where one goes that is near an open gate: to the place before it, and from there to the other side, which is its new home. Or its own
## place, if it goes elsewhere.
func _through_gate(id: int, it: Layout.Walker) -> Vector2:
	for x in range(-Feel.GATE_FINDS, Feel.GATE_FINDS + 1):
		for y in range(-Feel.GATE_FINDS, Feel.GATE_FINDS + 1):
			var cell := Vector2i(it.at.floor()) + Vector2i(x, y)
			if not layout.is_gate_open(cell):
				continue
			if randf() > 0.5:
				return it.at
			var middle := Vector2(cell) + Vector2(0.5, 0.5)
			var side := Vector2.DOWN.rotated(layout.pieces[layout.fence_at(cell)].turn * PI / 2) * Feel.GATE_BEFORE
			if (it.at - middle).dot(side) < 0:
				side = -side
			if it.at.distance_to(middle + side) < TURN_STEP:
				if may_go(id, it.at, middle - side):
					layout.pieces[id].cell = Vector2i((middle - side * 1.5).floor())
					return middle - side
			elif may_go(id, it.at, middle + side):
				return middle + side
	return it.at

## Whether a walk from one place to another is open, safe from cars, and ends beside all roads.
func may_go(id: int, from: Vector2, to: Vector2) -> bool:
	var kind: String = layout.pieces[id].kind
	return _is_way_open(id, from, to) and not layout.is_on_road(kind, to) and layout.is_safe(kind, from, to)

## Makes one walk there now, whatever it does, if it may.
func send(id: int, goal: Vector2, pace: float) -> bool:
	var it: Layout.Walker = layout.walkers[id]
	if not may_go(id, it.at, goal):
		return false
	halt(it, 0)
	it.goal = goal
	it.pace = pace
	it.is_new = false
	it.is_on_road = false
	return true

## It rests for a moment, unless it is on a road, where cars wait for it.
func hold(id: int) -> void:
	var it: Layout.Walker = layout.walkers[id]
	if not layout.is_on_road(layout.pieces[id].kind, it.at):
		halt(it, Feel.VISIT_WAITS)

## Keeps one on its way along these places, and takes out those where it has been. False when it is there or cannot go on.
func follow(id: int, route: Array[Vector2], pace: float) -> bool:
	var it: Layout.Walker = layout.walkers[id]
	var has_come := not route.is_empty() and it.at == route[0]
	if has_come:
		route.pop_front()
	if route.is_empty():
		return false
	# A finger near it has stopped it, and it goes on when that has gone. After each part of the way it rests too, which looks the same.
	var is_stopped := it.goal == it.at and it.rest > Feel.VISIT_WAITS and not has_come
	return it.goal == route[0] or is_stopped or send(id, route[0], pace)

func _is_way_open(id: int, from: Vector2, to: Vector2) -> bool:
	var kind: String = layout.pieces[id].kind
	return layout.is_open(kind, from, to) and not layout.is_crowded(Scenery.WALKERS[kind], from, to, id)

func _make_room(pointers: Array) -> void:
	for id in layout.walkers:
		var it: Layout.Walker = layout.walkers[id]
		if it.carrier:
			continue
		if it.crowds or not layout.is_open(layout.pieces[id].kind, it.at):
			_jump_aside(id, it, pointers)
		elif it.at != it.goal and not _is_way_open(id, it.at, it.goal):
			_stop(id, it, Feel.SHY_TIME)

## For one that has just come down here: it jumps aside if it has no room.
func settle(id: int) -> void:
	if not layout.is_open(layout.pieces[id].kind, layout.walkers[id].at):
		_jump_aside(id, layout.walkers[id], [])

## To the nearest free cell beside all roads, and rather not where a finger is about to lay more track. That is its new home.
func _jump_aside(id: int, it: Layout.Walker, pointers: Array) -> void:
	var kind: String = layout.pieces[id].kind
	var nearest := INF
	var found := it.at
	var ring := 0
	while ring <= JUMP_FAR and ring - 1 < nearest:
		for cell in Layout.ring(Vector2i(it.at.floor()), ring):
			var place := Vector2(cell) + Vector2(0.5, 0.5)
			var distance := it.at.distance_to(place) + (Feel.SHY if _is_shy(place, pointers) else 0.0)
			if distance < nearest and layout.is_open(kind, place) and not layout.is_on_road(kind, place) and not layout.is_crowded(Scenery.WALKERS[kind], place, place, id):
				nearest = distance
				found = place
		ring += 1
	if nearest == INF:
		return
	it.from = it.at
	it.at = found
	it.jumps = Feel.JUMP_TIME
	it.crowds = false
	layout.pieces[id].cell = Vector2i(found.floor())
	_stop(id, it, it.rest if it.is_new else randf_range(Feel.REST_LEAST, Feel.REST_MOST))

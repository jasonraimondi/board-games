extends RefCounted

## The search for a way over the floor for one animal or person, a few cells in every frame, since each costs time. Whoever stands in the
## way makes it longer and never impossible, or a cow that rests in a gate would keep everyone from the field behind it.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
## A way leads from cell to cell, or straight over a road.
const STRIDES := 3
## With more than 1 it finds a way much sooner, which is not always the shortest one.
const GREED := 1.3
## From a corner of a fence, where a duck has room, this reaches the middle of the next cell inside, and from the middle
## of a gate it does not.
const BESIDE := 0.95

var layout: Layout
var id := 0
var is_done := false
## The places on the way, without the one where it begins. Empty when there is none.
var route: Array[Vector2] = []
## Where it begins.
var from := Vector2.ZERO
var _start: Vector2i
## Whether a place is where it wants to go, and at least how far it still is from there.
var _is_goal: Callable
var _left: Callable
## By id, those that are on the move too and do not count as in the way.
var _with := {}
var _far := 0.0
## By cell: the one before it, what the way to it costs, and that with the rest of the way for those from which it goes on.
var _before := {}
var _costs := {}
var _edge := {}
var _closed := {}

static func begin(on: Layout, who: int, is_goal: Callable, left: Callable, far: float, with := {}) -> RefCounted:
	var way := new()
	way.layout = on
	way.id = who
	way.from = on.walkers[who].at
	way._is_goal = is_goal
	way._left = left
	way._far = far
	way._with = with
	way._start = Vector2i(way.from.floor())
	way._before = {way._start: way._start}
	way._costs = {way._start: 0.0}
	way._edge = {way._start: 0.0}
	return way

func step(cells: int) -> void:
	for i in cells:
		if is_done or _edge.is_empty():
			is_done = true
			return
		var cell: Vector2i = _edge.keys().reduce(func(best, other): return other if _edge[other] < _edge[best] else best)
		_edge.erase(cell)
		_closed[cell] = true
		if _is_goal.call(_place(cell)):
			_lead_to(cell)
			return
		for heading in Kinds.STEPS:
			_go_on(cell, heading)

func _go_on(cell: Vector2i, heading: Vector2i) -> void:
	var here := _place(cell)
	for stride in range(1, STRIDES + 1):
		var next := cell + heading * stride
		var there := _place(next)
		if _closed.has(next) or there.distance_to(from) > _far:
			continue
		if is_open(here, there):
			var cost: float = _costs[cell] + here.distance_to(there) + (0.0 if is_clear(here, there) else Feel.WAY_AROUND)
			if cost < _costs.get(next, INF):
				_costs[next] = cost
				_before[next] = cell
				_edge[next] = cost + GREED * _left.call(there)
			return
		if not layout.street_at(next):
			return

## At least how far it is from one place to another, for the search, which goes along x and along y. The last part makes it go across, and
## not first along one side and then along the other.
static func length(one: Vector2, other: Vector2) -> float:
	return absf(one.x - other.x) + absf(one.y - other.y) + 0.2 * one.distance_to(other)

func is_open(one: Vector2, other: Vector2) -> bool:
	var kind: String = layout.pieces[id].kind
	return layout.is_open(kind, one, other) and not layout.is_on_road(kind, other)

## Whether nobody stands in between. Those that walk will soon have gone on.
func is_clear(one: Vector2, other: Vector2) -> bool:
	var reach: float = Scenery.WALKERS[layout.pieces[id].kind]
	for who in layout.walkers:
		var at: Vector2 = layout.walkers[who].at
		if who != id and not _with.has(who) and layout.pieces[who].kind != "ball" and Geometry2D.get_closest_point_to_segment(at, one, other).distance_to(at) < reach + Scenery.WALKERS[layout.pieces[who].kind] - 0.001:
			return false
	return true

func _place(cell: Vector2i) -> Vector2:
	return from if cell == _start else Vector2(cell) + Vector2(0.5, 0.5)

## Straight to the furthest place on the way that it can reach, and so on.
func _lead_to(cell: Vector2i) -> void:
	is_done = true
	var places: Array[Vector2] = [_place(cell)]
	while cell != _start:
		cell = _before[cell]
		places.push_front(_place(cell))
	var at := 0
	while at < places.size() - 1:
		var to := places.size() - 1
		while to > at + 1 and (places[at].distance_to(places[to]) > Feel.WAY_STRAIGHT or not is_open(places[at], places[to]) or not is_clear(places[at], places[to])):
			to -= 1
		route.append(places[to])
		at = to

## The cells to which one of this kind can go from here without a gate, or through the open ones too, the nearest
## first, and no more than `most` and one.
static func room(on: Layout, kind: String, start: Vector2i, most: int, through_gates := false) -> Dictionary:
	var found := {start: true}
	var edge: Array[Vector2i] = [start]
	var at := 0
	while at < edge.size():
		for heading in Kinds.STEPS:
			var next: Vector2i = edge[at] + heading
			if not found.has(next) and (through_gates or not on.is_gate_open(next)) and on.is_open(kind, Vector2(edge[at]) + Vector2(0.5, 0.5), Vector2(next) + Vector2(0.5, 0.5)):
				found[next] = true
				edge.append(next)
				if edge.size() > most:
					return found
		at += 1
	return found

## Whether a place is in such a room. Close to a fence or in a gate, that is the case on its inner side.
static func is_in(on: Layout, cells: Dictionary, at: Vector2) -> bool:
	var cell := Vector2i(at.floor())
	if cells.has(cell):
		return true
	for x in range(-1, 2):
		for y in range(-1, 2):
			var beside := cell + Vector2i(x, y)
			var middle := Vector2(beside) + Vector2(0.5, 0.5)
			if cells.has(beside) and at.distance_to(middle) < BESIDE and not on.is_fence_between(at, middle):
				return true
	return false

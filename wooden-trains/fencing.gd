extends RefCounted

## One stroke of a finger that lays fence behind itself, cell by cell. Where something lies that no fence goes through, it stops and goes
## on behind, and both ends point there. It has what `Laying` has, so that a hand need not know which of
## the two it draws.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const STRIDE := 0.25
## A fence goes straight on over at most this many roads and tracks side by side.
const MOST_ACROSS := 8
const ALL_SIDES := 15

var layout: Layout
var from: Vector2
var finger: Vector2
var is_drawing := false
## The cells in which the stroke has laid a fence.
var laid := []
var _start: Vector2i
var _cell: Vector2i
var _heading := 0
## What each step did: the cell before it, its heading, and by cell the arms that it gave to a fence.
var _steps := []

static func begin(on: Layout, at: Vector2) -> RefCounted:
	var stroke := new()
	stroke.layout = on
	stroke.from = at
	stroke.finger = at
	stroke._start = Vector2i(at.floor())
	stroke._cell = stroke._start
	return stroke

func plan() -> Dictionary:
	return {}

func end() -> Vector3i:
	var middle := _cell * 2 + Vector2i.ONE + Kinds.STEPS[_heading]
	return Vector3i(middle.x, middle.y, _heading)

## The finger cannot go back over this piece any more.
func lose(id: int) -> void:
	var cell: Vector2i = layout.pieces[id].cell
	if layout.fence_at(cell) != id:
		return
	for i in range(_steps.size() - 1, -1, -1):
		if _steps[i].arms.has(cell):
			_steps = _steps.slice(i + 1)
			break
	laid.erase(cell)

func move(to: Vector2) -> void:
	for i in ceili(finger.distance_to(to) / STRIDE):
		finger = finger.move_toward(to, STRIDE)
		is_drawing = is_drawing or from.distance_to(finger) >= Feel.START
		while is_drawing and _step():
			pass

## Goes on to the cell beside the last one, once the finger is far enough in it. Returns whether it did.
func _step() -> bool:
	var way := finger - Vector2(_cell) - Vector2(0.5, 0.5)
	var along_x := 0 if way.x > 0 else 2
	var along_y := 1 if way.y > 0 else 3
	for heading in [along_x, along_y] if absf(way.x) > absf(way.y) else [along_y, along_x]:
		var length := way.dot(Kinds.STEPS[heading])
		if length > Feel.NEXT_CELL and (_take_back(heading) or _go(heading, length)):
			return true
	return false

func _go(heading: int, length: float) -> bool:
	var along := 5 << heading % 2
	var across: Array[Vector2i] = []
	var next: Vector2i = _cell + Kinds.STEPS[heading]
	while across.size() < MOST_ACROSS and not _may_turn(next) and layout.takes_fence(next, along):
		across.append(next)
		next += Kinds.STEPS[heading]
	if length <= across.size() + Feel.NEXT_CELL:
		return false
	var is_first := laid.is_empty() and not layout.fence_at(_cell) and _may_turn(_cell)
	_steps.append({"cell": _cell, "heading": heading, "arms": {}})
	_add(_cell, 1 << heading)
	if is_first:
		_join_near(_cell, (heading + 2) % 4)
	for cell in across:
		_add(cell, along)
	_heading = heading
	_cell = next
	_add(next, 1 << (heading + 2) % 4)
	if _has_come_round():
		for i in 4:
			_undo()
	return true

## Where a finger turns on track or a road, the fence turns one cell before it. On its way back, the finger then goes around that corner
## by the other side.
func _has_come_round() -> bool:
	var last := _steps.slice(-4)
	return last.size() == 4 and last[0].cell == _cell and last.any(func(step): return not _may_turn(step.cell))

func _may_turn(cell: Vector2i) -> bool:
	return layout.takes_fence(cell, ALL_SIDES)

func _add(cell: Vector2i, arms: int) -> void:
	var added := arms & ~layout.fence_arms(cell)
	if not added or not layout.takes_fence(cell, arms):
		return
	if not layout.fence_at(cell):
		laid.append(cell)
	layout.add_fence(cell, arms)
	_steps.back().arms[cell] = _steps.back().arms.get(cell, 0) | added

## Takes up what the last step has laid, if the finger goes back over it.
func _take_back(heading: int) -> bool:
	if _steps.is_empty() or _steps.back().heading != (heading + 2) % 4:
		return false
	_undo()
	return true

func _undo() -> void:
	var last: Dictionary = _steps.pop_back()
	for cell in last.arms:
		layout.cut_fence(cell, last.arms[cell])
		if not layout.fence_at(cell):
			laid.erase(cell)
	_cell = last.cell
	_heading = last.heading

## Joins the end of a fence to the wall or the fence that it points at, or to an end that points at it. Returns whether it did.
func _join_near(cell: Vector2i, heading: int) -> bool:
	if layout.wall_beside(cell, heading):
		_add(cell, 1 << heading)
		return true
	for way: int in [heading, (heading + 1) % 4, (heading + 3) % 4]:
		var other: Vector2i = cell + Kinds.STEPS[way]
		var back := 1 << (way + 2) % 4
		var is_end: bool = layout.fence_arms(other) in [1 << way, back]
		if layout.fence_at(other) and (way == heading or is_end) and layout.takes_fence(cell, 1 << way) and layout.takes_fence(other, back):
			_add(cell, 1 << way)
			_add(other, back)
			return true
	return false

func close() -> bool:
	var is_end := layout.fence_arms(_cell) == 1 << (_heading + 2) % 4
	if _steps and is_end and not _join_near(_cell, _heading):
		_close_ring()
	return true

## Goes on to the start of the stroke, if that is near and the way there is free. It never adds more than a half of what the finger drew,
## or a short hook would become a ring.
func _close_ring() -> void:
	var to_start := _start - _cell
	var distance := absi(to_start.x) + absi(to_start.y)
	if distance > Feel.FENCE_CLOSES or laid.size() < 2 * distance:
		return
	var along_x := range(absi(to_start.x)).map(func(_i): return 0 if to_start.x > 0 else 2)
	var along_y := range(absi(to_start.y)).map(func(_i): return 1 if to_start.y > 0 else 3)
	for way in [along_x + along_y, along_y + along_x] if _heading % 2 == 0 else [along_y + along_x, along_x + along_y]:
		if _is_free_way(way):
			var cell := _cell
			for heading in way:
				_add(cell, 1 << heading)
				cell += Kinds.STEPS[heading]
				_add(cell, 1 << (heading + 2) % 4)
			return

func _is_free_way(way: Array) -> bool:
	var cell: Vector2i = _cell
	for heading in way:
		cell += Kinds.STEPS[heading]
		if not _may_turn(cell):
			return false
	return true

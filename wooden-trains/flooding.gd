extends RefCounted

## One stroke of a finger that lays water behind itself, cell by cell. Water joins all water beside it, so a line is a river and an area
## is a lake. It has what `Laying` has, so that a hand need not know which of the two it draws.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const STRIDE := 0.25
## Behind a thing that stands in the way, water goes on once the finger is this far from its last cell.
const PAST := 1.5

var layout: Layout
var from: Vector2
var finger: Vector2
var is_drawing := false
## The cells that the finger went through, for the floor that glides on below it.
var laid := []
var _cell: Vector2i
var _heading := 0

## Returns null where no water can start.
static func begin(on: Layout, at: Vector2) -> RefCounted:
	var cell := Vector2i(at.floor())
	if not _may_flood(on, cell):
		return null
	var stroke := new()
	stroke.layout = on
	stroke.from = at
	stroke.finger = at
	stroke._cell = cell
	return stroke

static func _may_flood(on: Layout, cell: Vector2i) -> bool:
	return on.water_at(cell) > 0 or on.fits("water", cell, 0)

func plan() -> Dictionary:
	return {}

func end() -> Vector3i:
	var middle := _cell * 2 + Vector2i.ONE + Kinds.STEPS[_heading]
	return Vector3i(middle.x, middle.y, _heading)

func lose(_id: int) -> void:
	pass

func close() -> bool:
	return true

func move(to: Vector2) -> void:
	for i in ceili(finger.distance_to(to) / STRIDE):
		finger = finger.move_toward(to, STRIDE)
		if not is_drawing and from.distance_to(finger) >= Feel.START:
			is_drawing = true
			_flood(_cell)
		while is_drawing and _step():
			pass

func _flood(cell: Vector2i) -> void:
	_cell = cell
	laid.append(cell)
	if not layout.water_at(cell):
		layout.put("water", cell, 0)

func _step() -> bool:
	var way := finger - Vector2(_cell) - Vector2(0.5, 0.5)
	var along_x := 0 if way.x > 0 else 2
	var along_y := 1 if way.y > 0 else 3
	for heading in [along_x, along_y] if absf(way.x) > absf(way.y) else [along_y, along_x]:
		var next: Vector2i = _cell + Kinds.STEPS[heading]
		if way.dot(Kinds.STEPS[heading]) > Feel.NEXT_CELL and _may_flood(layout, next):
			_heading = heading
			_flood(next)
			return true
	if way.length() > PAST and _may_flood(layout, Vector2i(finger.floor())):
		_flood(Vector2i(finger.floor()))
	return false

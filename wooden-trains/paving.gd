extends RefCounted

## One stroke of a finger that lays road behind itself, cell by cell. It has what `Laying` has, so that a hand need not know which of
## the two it draws.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const STRIDE := 0.25
## A road goes straight on over at most this many tracks side by side.
const MOST_ACROSS := 8

var layout: Layout
var from: Vector2
var finger: Vector2
var is_drawing := false
## Each entry is a piece's id, the joint after it, its cell, whether the stroke laid it, whether the stroke joined it to the one
## before, and whether the road only passes there, across a track or below a bridge.
var laid := []
var _start: Vector2i

## Returns null where no road can start.
static func begin(on: Layout, at: Vector2) -> RefCounted:
	var cell := Vector2i(at.floor())
	if not on.street_at(cell) and not on.may_pave(cell):
		return null
	var stroke := new()
	stroke.layout = on
	stroke.from = at
	stroke.finger = at
	stroke._start = cell
	return stroke

## A road closes no gap, except to the cell beside its end.
func plan() -> Dictionary:
	return {}

func end() -> Vector3i:
	return laid.back()[1] if laid else _joint(_start, 0)

func lose(id: int) -> void:
	for i in laid.size():
		if laid[i][0] == id:
			laid = laid.slice(i + 1)
			if laid.is_empty():
				_start = Vector2i(finger.floor())
			return

func move(to: Vector2) -> void:
	var before := finger
	for i in ceili(before.distance_to(to) / STRIDE):
		finger = finger.move_toward(to, STRIDE)
		is_drawing = is_drawing or from.distance_to(finger) >= Feel.START
		while is_drawing and _step():
			pass

## Goes on to the cell beside the last one, once the finger is far enough in it. Returns whether it did.
func _step() -> bool:
	var cell := _cell()
	var way := finger - Vector2(cell) - Vector2(0.5, 0.5)
	var along_x := 0 if way.x > 0 else 2
	var along_y := 1 if way.y > 0 else 3
	for heading in [along_x, along_y] if absf(way.x) > absf(way.y) else [along_y, along_x]:
		var length := way.dot(Kinds.STEPS[heading])
		if length > Feel.NEXT_CELL and (_take_back(heading) or _lay(cell, heading, length)):
			return true
	return false

func _cell() -> Vector2i:
	return laid.back()[2] if laid else _start

func _lay(cell: Vector2i, heading: int, length: float) -> bool:
	if not layout.street_at(cell) and not layout.may_pave(cell):
		return false
	var step := Kinds.STEPS[heading]
	var cells := [cell + step]
	while not layout.may_turn_street(cells.back()):
		if cells.size() > MOST_ACROSS or not layout.takes_arm(cells.back(), heading) or not layout.takes_arm(cells.back(), (heading + 2) % 4):
			return false
		cells.append(cells.back() + step)
	if length <= cells.size() - 1 + Feel.NEXT_CELL or not layout.takes_arm(cell, heading) or not layout.takes_arm(cells.back(), (heading + 2) % 4):
		return false
	if laid.is_empty():
		var is_new := layout.street_at(cell) == 0
		layout.join_street(cell, heading)
		laid.append([layout.street_at(cell), _joint(cell, heading), cell, is_new, false, false])
		if is_new:
			_join_near(cell, (heading + 2) % 4)
	for next in cells:
		var is_new := layout.street_at(next) == 0
		var is_joined := layout.has_arm(next - step, heading)
		layout.join_street(next - step, heading)
		laid.append([layout.street_at(next), _joint(next, heading), next, is_new, not is_joined or is_new, next != cells.back()])
	return true

## Takes up what the stroke has laid last, if the finger goes back over it.
func _take_back(heading: int) -> bool:
	var before := laid.size() - 2
	while before >= 0 and laid[before][5]:
		before -= 1
	if before < 0 or (laid[before][2] - _cell()).sign() != Kinds.STEPS[heading]:
		return false
	while laid.size() > before + 1:
		var last: Array = laid.pop_back()
		if last[3]:
			layout.take(last[0])
		elif last[4]:
			layout.part_street(last[2], heading)
	return true

## Joins the end of a road to one that it points at, or that points at it.
func _join_near(cell: Vector2i, heading: int) -> void:
	for way: int in [heading, (heading + 1) % 4, (heading + 3) % 4]:
		var other: Vector2i = cell + Kinds.STEPS[way]
		var is_end: bool = layout.arms(other) == 1 << way
		if layout.street_at(other) and (way == heading or is_end) and layout.takes_arm(cell, way) and layout.takes_arm(other, (way + 2) % 4):
			layout.join_street(cell, way)
			return

func close() -> bool:
	if laid.size() > 1 and laid.back()[3]:
		_join_near(_cell(), end().z)
	return true

static func _joint(cell: Vector2i, heading: int) -> Vector3i:
	var middle := cell * 2 + Vector2i.ONE + Kinds.STEPS[heading]
	return Vector3i(middle.x, middle.y, heading)

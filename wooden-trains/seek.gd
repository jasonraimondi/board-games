extends RefCounted

## Moves the floor to a toy that walks, until it is in the middle of the screen. There it hops.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const TableCamera := preload("res://table_camera.gd")

## The toy, or 0.
var _id := 0
var _time := 0.0
## How far the view was from the toy at the start, and its zoom.
var _apart := Vector2.ZERO
var _cell := 0.0
## Where this left the camera. If it is elsewhere, someone else has moved it.
var _left := []

func start(id: int, layout: Layout, camera: TableCamera) -> void:
	_id = id
	_time = 0.0
	_apart = camera.middle - layout.walkers[id].at
	_cell = camera.cell
	_left = [camera.middle, camera.cell]

## Must be called once in every frame. Returns whether the floor has moved. Where it may not, the toy hops at once.
func advance(layout: Layout, camera: TableCamera, delta: float, may_move: bool) -> bool:
	if not _id:
		return false
	if not layout.walkers.has(_id) or _left != [camera.middle, camera.cell]:
		_id = 0
		return false
	var it: Layout.Walker = layout.walkers[_id]
	_time += delta
	if not may_move or _time >= Feel.SEEK_TIME:
		it.from = it.at
		it.jumps = Feel.JUMP_TIME
		_id = 0
	if may_move:
		var part := smoothstep(0, Feel.SEEK_TIME, _time)
		# From far away a small toy would hardly be seen.
		camera.look_at_floor(it.at + _apart * (1 - part), lerpf(_cell, maxf(_cell, TableCamera.CELL), part))
		_left = [camera.middle, camera.cell]
	return may_move

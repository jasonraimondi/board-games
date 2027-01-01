extends RefCounted

## Moves the floor to a toy that walks or rides, until it is in the middle of the screen. There it hops.

const Feel := preload("res://feel.gd")
const TableCamera := preload("res://table_camera.gd")

var is_on := false
## Gives the place of the toy, or Vector2.INF if it is gone.
var _place: Callable
var _hop: Callable
var _time := 0.0
## How far the view was from the toy at the start, and its zoom.
var _apart := Vector2.ZERO
var _cell := 0.0
## Where this left the camera. If it is elsewhere, someone else has moved it.
var _left := []

func start(place: Callable, hop: Callable, camera: TableCamera) -> void:
	is_on = true
	_place = place
	_hop = hop
	_time = 0.0
	_apart = camera.middle - place.call()
	_cell = camera.cell
	_left = [camera.middle, camera.cell]

## Must be called once in every frame. Returns whether the floor has moved. Where it may not, the toy hops at once.
func advance(camera: TableCamera, delta: float, may_move: bool) -> bool:
	if not is_on:
		return false
	var at: Vector2 = _place.call()
	if at == Vector2.INF or _left != [camera.middle, camera.cell]:
		is_on = false
		return false
	_time += delta
	if not may_move or _time >= Feel.SEEK_TIME:
		_hop.call()
		is_on = false
	if may_move:
		var part := smoothstep(0, Feel.SEEK_TIME, _time)
		# From far away a small toy would hardly be seen.
		camera.look_at_floor(at + _apart * (1 - part), lerpf(_cell, maxf(_cell, TableCamera.CELL), part))
		_left = [camera.middle, camera.cell]
	return may_move

extends Camera3D

## The only code that knows how the table is seen. The screen is a window on a floor without an edge. Places on the floor are
## cells, and the floor is at height 0.

const TILT := deg_to_rad(40)
const SCREEN := Vector2(1920, 1080)
## Pixels for one cell, across the screen: at the start, and the furthest out and in.
const CELL := 104.0
const CELL_FAR := 40.0
const CELL_NEAR := 156.0
const START := Vector2(8, 5.5)
## How far the camera is from the middle of the floor at the start, and how far it sees. The controls and what a finger holds above them
## lie between it and the tallest toy.
const AWAY := 19.5
const FAR := 24.5
## The part of the screen between the chests of drawers and above the shelf, in which a whole layout is shown.
const CLEAR := Rect2(140, 40, 1640, 908)

## The place on the floor in the middle of the screen.
var middle := START
var cell := CELL

func _init() -> void:
	projection = PROJECTION_ORTHOGONAL
	near = 0.1
	look_at_floor(START, CELL)

func look_at_floor(new_middle: Vector2, new_cell: float) -> void:
	middle = new_middle
	cell = clampf(new_cell, CELL_FAR, CELL_NEAR)
	size = SCREEN.y / cell
	# The towers of the castle must not come nearer than the controls.
	var away := maxf(1, zoomed_out())
	far = FAR * away
	var turn := Basis(Vector3.RIGHT, TILT - PI / 2)
	transform = Transform3D(turn, Vector3(middle.x, 0, middle.y) + turn.z * AWAY * away)

## How much more floor is seen than at the start.
func zoomed_out() -> float:
	return CELL / cell

## Moves the floor so that what was seen at one point of the screen is seen at another.
func pull(from: Vector2, to: Vector2, closer := 1.0) -> void:
	var held := screen_to_ground(from)
	look_at_floor(middle, cell * closer)
	look_at_floor(middle + held - screen_to_ground(to), cell)

## Shows all of these cells. If they are too many, it shows the place on the track that is nearest to the present view.
func show_all(cells: Array) -> void:
	if cells.is_empty():
		look_at_floor(START, CELL)
		return
	var bounds := Rect2(cells[0], Vector2.ONE)
	var nearest := Vector2.INF
	for place in cells:
		bounds = bounds.merge(Rect2(place, Vector2.ONE))
		var center := Vector2(place) + Vector2(0.5, 0.5)
		if center.distance_squared_to(middle) < nearest.distance_squared_to(middle):
			nearest = center
	var fitting := minf(CLEAR.size.x / bounds.size.x, CLEAR.size.y / bounds.size.y / cos(TILT))
	look_at_floor(bounds.get_center() if fitting >= CELL_FAR else nearest, minf(fitting, CELL))
	pull(SCREEN / 2, CLEAR.get_center())

## Where the ray through a point of the screen meets the plane at this height.
func screen_to_ground(point: Vector2, height := 0.0) -> Vector2:
	var seen := (point - SCREEN / 2) / cell
	return middle + Vector2(seen.x, seen.y / cos(TILT) + height * tan(TILT))

func ground_to_screen(place: Vector2, height := 0.0) -> Vector2:
	var seen := place - middle
	return Vector2(seen.x, (seen.y - height * tan(TILT)) * cos(TILT)) * cell + SCREEN / 2

extends Camera3D

## The only code that knows how the table is seen. Places are cells, and the ground is at height 0.

const CELL := 104.0
const TILT := deg_to_rad(40)
const SCREEN := Vector2(1920, 1080)
const MIDDLE := Vector3(8, 0, 5.5)
const AWAY := 9.0

func _init() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = SCREEN.y / CELL
	near = 0.1
	far = 18.0
	transform = _pose()

static func _pose() -> Transform3D:
	var turn := Basis(Vector3.RIGHT, TILT - PI / 2)
	return Transform3D(turn, MIDDLE + turn.z * AWAY)

## Where the ray through a point of the screen meets the plane at this height.
static func screen_to_ground(point: Vector2, height := 0.0) -> Vector2:
	var pose := _pose()
	var seen := (point - SCREEN / 2) / CELL
	var from := pose * Vector3(seen.x, -seen.y, 0)
	var ray := -pose.basis.z
	var at := from + ray * ((height - from.y) / ray.y)
	return Vector2(at.x, at.z)

static func ground_to_screen(place: Vector2, height := 0.0) -> Vector2:
	var seen := _pose().affine_inverse() * Vector3(place.x, height, place.y)
	return Vector2(seen.x, -seen.y) * CELL + SCREEN / 2

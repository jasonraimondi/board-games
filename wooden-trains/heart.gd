extends MeshInstance3D

## The heart of painted wood that pops up over the shepherd. It is as large in every scale of the toys, and faces the people at the table.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Layout := preload("res://layout.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Visits := preload("res://visits.gd")
const RED := Color("d8232f")
const WIDTH := 0.6
const THICK := 0.11
const CORNERS := 48
## From the middle to the edge, as parts of the way, with how thick it is there.
const PROFILE := [Vector2(0, 1), Vector2(0.45, 0.97), Vector2(0.72, 0.85), Vector2(0.88, 0.62), Vector2(0.97, 0.3), Vector2(1, 0)]
## Its middle above the ears of the shepherd, and how far it rises, in cells.
const ABOVE := 0.42
const RISE := 0.22
const POP := 0.3
const FADE := 0.3

func _init() -> void:
	mesh = _heart()
	material_override = Shapes.wood()
	visible = false

func present(hands: Hands, eye: Basis) -> void:
	var her: Layout.Walker = hands.layout.walkers.get(Visits.shepherd(hands.layout))
	var age := hands.visits.heart
	visible = her != null and age < Feel.HEART_TIME
	if visible:
		var height := 0.78 * Sizes.of("shepherd").y + ABOVE + RISE * age / Feel.HEART_TIME
		var turn := eye * Basis(Vector3.BACK, 0.16 * sin(age * 5))
		transform = Transform3D(turn.scaled_local(Vector3.ONE * maxf(0.01, size_at(age, Feel.HEART_TIME))), Vector3(her.at.x, height, her.at.y))

## Pops up a little too large, and shrinks at the end.
static func size_at(age: float, time: float) -> float:
	var part := minf(1, age / POP) - 1
	return (1 + 2.7 * part ** 3 + 1.7 * part ** 2) * clampf((time - age) / FADE, 0, 1)

static func _edge(part: float) -> Vector2:
	var angle := part * TAU
	return Vector2(16 * sin(angle) ** 3, 13 * cos(angle) - 5 * cos(2 * angle) - 2 * cos(3 * angle) - cos(4 * angle) + 2) / 32 * WIDTH

static func _heart() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	for side in [-1, 1]:
		var rings := []
		for i in PROFILE.size():
			var slope: Vector2 = (PROFILE[mini(i + 1, PROFILE.size() - 1)] - PROFILE[maxi(i - 1, 0)]) * Vector2(WIDTH / 2, THICK)
			var ring := []
			for corner in CORNERS:
				var edge := _edge((corner + 0.5) / CORNERS)
				var out := (_edge((corner + 0.4) / CORNERS) - _edge((corner + 0.6) / CORNERS)).orthogonal().normalized()
				out *= signf(out.dot(edge))
				var place: Vector2 = edge * PROFILE[i].x
				var normal := Vector3(out.x * -slope.y, out.y * -slope.y, side * slope.x) if i else Vector3(0, 0, side)
				ring.append(shape._point(Vector3(place.x, place.y, side * THICK * PROFILE[i].y), normal.normalized(), RED, place))
			rings.append(ring)
		for i in PROFILE.size() - 1:
			for corner in CORNERS:
				var next: int = (corner + 1) % CORNERS
				shape._four([rings[i][corner], rings[i][next], rings[i + 1][next], rings[i + 1][corner]])
	return shape._finish()

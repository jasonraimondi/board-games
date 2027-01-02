extends RefCounted

## The merry-go-round: a wooden ring, a painted deck with a roof over its middle, and six ponies on poles.
## `Scenery` loads this file, so it loads neither that nor `Shapes`: `shape` is a `Shapes` that collects one mesh.

const SEATS := 6
## In cells from the middle: the ponies, the deck and the roof.
const SEAT_OUT := 0.63
const DECK_RADIUS := 0.92
const ROOF_RADIUS := 0.37
const DECK := 0.1
## Up to the heads of the ponies and of those who ride.
const RIDER_TOP := 0.55
## Where the feet of a rider are above the deck, inside the saddle.
const SADDLE := 0.21
const WEDGES := 12
const RED := Color("c8322c")
const BLUE := Color("2f66b0")
const YELLOW := Color("f0b31f")
const CREAM := Color("f3ead8")
const ROSE := Color("d9576a")
const TEAL := Color("2c8a86")
const GOLD := Color("e0a51e")
## Of the ponies that go up and down together.
const PONIES: Array[Color] = [RED, BLUE, YELLOW]

static func add(shape: RefCounted, name: String) -> void:
	if name in ["carousel", "carousel_base"]:
		_base(shape)
	if name in ["carousel", "carousel_deck"]:
		_deck(shape)
	match name:
		"carousel":
			for i in SEATS:
				_pony(shape, PONIES[i / 2], seat(i, 0.0, 0.0))
		"carousel_ponies":
			for i in PONIES.size():
				_pony(shape, PONIES[i], seat(i * 2, 0.0, 0.0))

## The pose of a pony from the middle of the floor below it, when the deck has turned by `angle` and the pony is `up` from its lowest place.
## Its nose points to where it goes at a speed above 0.
static func seat(i: int, angle: float, up: float) -> Transform3D:
	var at := i * TAU / SEATS + angle
	return Transform3D(Basis(Vector3.UP, -at - PI / 2), Vector3(cos(at) * SEAT_OUT, DECK + up, sin(at) * SEAT_OUT))

static func _base(shape: RefCounted) -> void:
	shape._coat = shape.BARE
	shape._turned([Vector2(0.89, 0.055), Vector2(0.965, 0.055), Vector2(0.985, 0.035), Vector2(0.985, 0)] as Array[Vector2], Transform3D.IDENTITY, shape.WOOD, 32)

static func _deck(shape: RefCounted) -> void:
	shape._coat = shape.PAINT
	for i in WEDGES:
		_wedge(shape, i, [Vector2(0.001, DECK), Vector2(DECK_RADIUS - 0.02, DECK)], ROSE if i % 2 else CREAM, 3)
	shape._turned([Vector2(DECK_RADIUS - 0.02, DECK), Vector2(DECK_RADIUS, DECK - 0.015), Vector2(DECK_RADIUS, 0.04)] as Array[Vector2], Transform3D.IDENTITY, TEAL, 32)
	for i in WEDGES:
		var out := Vector2.from_angle((i + 0.5) * TAU / WEDGES) * (DECK_RADIUS - 0.07)
		shape._turned([Vector2(0, 0.03), Vector2(0.03, 0)] as Array[Vector2], Transform3D(Basis.IDENTITY, Vector3(out.x, DECK, out.y)), GOLD, 6)
	shape._turned([Vector2(0.1, 0.55), Vector2(0.1, 0.2), Vector2(0.18, DECK)] as Array[Vector2], Transform3D.IDENTITY, CREAM, 12)
	for i in WEDGES:
		_wedge(shape, i, [Vector2(0.001, 0.79), Vector2(ROOF_RADIUS, 0.57), Vector2(ROOF_RADIUS, 0.5)], CREAM if i % 2 else TEAL, 2)
	shape._turned([Vector2(0, 0.86), Vector2(0.045, 0.825), Vector2(0.05, 0.79), Vector2(0.03, 0.75)] as Array[Vector2], Transform3D.IDENTITY, GOLD, 8)

## One of the painted parts of a turned shape. The line is as in `Shapes._turned`.
static func _wedge(shape: RefCounted, number: int, line: Array, color: Color, fine: int) -> void:
	for part in line.size() - 1:
		var normal: Vector2 = -(line[part + 1] - line[part]).orthogonal().normalized()
		for i in fine:
			var corners := []
			for place in [[line[part], i], [line[part], i + 1], [line[part + 1], i + 1], [line[part + 1], i]]:
				var out := Vector2.from_angle((number + float(place[1]) / fine) * TAU / WEDGES)
				corners.append(shape._point(Vector3(out.x * place[0].x, place[0].y, out.y * place[0].x), Vector3(out.x * normal.x, normal.y, out.y * normal.x), color, out * place[0].x))
			shape._four(corners)

## Its nose is at +x, and its pole goes down through the deck.
static func _pony(shape: RefCounted, color: Color, on: Transform3D) -> void:
	shape._coat = shape.PAINT
	_stick(shape, on, Vector3(0, -0.06, 0), Vector3(0, 0.16, 0), 0.014, 0.014, GOLD, 4)
	_lump(shape, on, Vector3(0, 0.23, 0), Vector3(0.19, 0.08, 0.075), color, 8)
	_stick(shape, on, Vector3(0.11, 0.24, 0), Vector3(0.2, 0.42, 0), 0.06, 0.042, color, 6)
	_lump(shape, on, Vector3(0.245, 0.42, 0), Vector3(0.085, 0.05, 0.045), CREAM, 6)
	_stick(shape, on, Vector3(0.07, 0.31, 0), Vector3(0.165, 0.48, 0), 0.03, 0.022, GOLD, 4)
	_stick(shape, on, Vector3(-0.16, 0.27, 0), Vector3(-0.26, 0.11, 0), 0.02, 0.034, GOLD, 4)
	for side in [-1, 1]:
		_stick(shape, on, Vector3(0.1, 0.2, side * 0.045), Vector3(0.19, 0.07, side * 0.05), 0.026, 0.02, color, 4)
		_stick(shape, on, Vector3(-0.1, 0.2, side * 0.045), Vector3(-0.17, 0.06, side * 0.05), 0.026, 0.02, color, 4)

## A round stick between two places, with its radius at each.
static func _stick(shape: RefCounted, on: Transform3D, from: Vector3, to: Vector3, wide: float, wide_end: float, color: Color, parts: int) -> void:
	var up := (from - to).normalized()
	var place := Transform3D(Basis(Quaternion(Vector3.UP, up)), to)
	shape._turned([Vector2(wide, from.distance_to(to)), Vector2(wide_end, 0), Vector2(0, 0)] as Array[Vector2], on * place, color, parts)

static func _lump(shape: RefCounted, on: Transform3D, middle: Vector3, half: Vector3, color: Color, parts: int) -> void:
	var line: Array[Vector2] = []
	for i in 5:
		line.append(Vector2.from_angle(PI / 2 - PI * i / 4))
	var first: int = shape._vertices.size()
	shape._turned(line, Transform3D.IDENTITY, color, parts)
	for i in range(first, shape._vertices.size()):
		shape._vertices[i] = on * (middle + shape._vertices[i] * half)
		shape._normals[i] = on.basis * (shape._normals[i] / half).normalized()

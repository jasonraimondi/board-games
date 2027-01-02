extends RefCounted

## A castle on a round green hill. The middle of the first cell is at the origin, as with all track.

const Shapes := preload("res://shapes.gd")
const Climb := preload("res://climb.gd")
const SECTORS := 72
const MIDDLE := Vector3(2, 0, -2)
## The ledge of the track, from the middle of the mountain.
const LEDGE_IN := Climb.FOOT_OF_SLOPE
const LEDGE_OUT := 2.3
const FOOT := 2.42
## From here on round, the track is a bridge over its own way in.
const BRIDGE_FROM := (Climb.BRIDGE_FROM - Climb.IN) / Climb.RADIUS
const TOP := Climb.HILL
const TOP_RADIUS := Climb.HILL_RADIUS
## The track has its own gate here, at the highest place.
const GATE := 11.9
const GRASS := Color("6f9f45")
const ROCK := Color("a08a6a")
const PLASTER := Color("f1e6cf")
const ROOF := Color("2f6fb5")

static func piece() -> ArrayMesh:
	var shape := Shapes.new()
	_track(shape)
	_mountain(shape)
	_bridge(shape)
	shape._coat = Shapes.PAINT
	_trees(shape)
	_castle(shape)
	_gate(shape)
	return shape._finish()

static func _track(shape: Shapes) -> void:
	var count := 96
	var along := range(count + 1).map(func(i): return lerpf(Shapes.JOINT_GAP, Climb.LENGTH - Shapes.JOINT_GAP, float(i) / count))
	var spots := along.map(func(at): return Transform2D(Climb.spot(at).get_rotation(), Climb.spot(at).origin + Vector2(0.5, 0.5)))
	var ups := along.map(Climb.height)
	var slopes := along.map(func(at): return (Climb.height(at + 0.02) - Climb.height(at - 0.02)) / 0.04)
	shape._sweep(spots)
	var block := 2 * (count + 1) + 8
	for i in shape._vertices.size():
		var k := i % block
		var number: int = k / 2 if k < 2 * (count + 1) else 0 if k < block - 4 else count
		shape._vertices[i].y += ups[number]
		if k < 2 * (count + 1):
			var ahead: Vector2 = spots[number].x
			var normal := shape._normals[i]
			shape._normals[i] = (normal - Vector3(ahead.x, 0, ahead.y) * slopes[number] * normal.y).normalized()
	shape._peg(spots.back())

static func _around(angle: float, out: float, up: float) -> Vector3:
	return MIDDLE + Vector3(sin(angle) * out, up, cos(angle) * out)

static func _ledge(angle: float) -> float:
	return 0.0 if angle >= BRIDGE_FROM else Climb.height(Climb.IN + angle * Climb.RADIUS)

static func _mountain(shape: Shapes) -> void:
	shape._coat = Shapes.PAINT
	var rows := []
	for i in SECTORS + 2:
		# Two at the same place make the wall where the bridge begins.
		var angle := i * TAU / SECTORS
		var ledge := _ledge(angle)
		var cut := int(ceilf(BRIDGE_FROM / TAU * SECTORS))
		if i == cut:
			ledge = Climb.height(Climb.IN + BRIDGE_FROM * Climb.RADIUS)
		if i > cut:
			angle = maxf((i - 1) * TAU / SECTORS, BRIDGE_FROM)
			ledge = 0.0
		if i == cut:
			angle = BRIDGE_FROM
		rows.append(_slope(angle, ledge, i))
	for i in rows.size() - 1:
		for j in rows[i].size() - 1:
			var corners: Array = [rows[i][j][0], rows[i + 1][j][0], rows[i + 1][j + 1][0], rows[i][j + 1][0]]
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[3] - corners[1])
			if normal.length_squared() < 1e-9:
				continue
			normal = normal.normalized()
			var middle: Vector3 = (corners[0] + corners[2]) / 2 - MIDDLE
			# A steep one looks out, or in where the track lies higher than the top.
			var out: float = signf(corners[0].y + corners[1].y - corners[2].y - corners[3].y)
			if normal.y < -0.05 or absf(normal.y) <= 0.05 and normal.dot(Vector3(middle.x, 0, middle.z)) * out < 0:
				normal = -normal
			shape._quad(corners, normal, rows[i][j][1])

## From the top of the mountain down to the floor, as [place, color of what is below it].
static func _slope(angle: float, ledge: float, number: int) -> Array:
	var wave := 0.05 * sin(angle * 5) + 0.03 * sin(angle * 11 + 1)
	return [
		[0.0, TOP, GRASS.lightened(0.12)],
		[TOP_RADIUS + wave, TOP, GRASS.lightened(0.04)],
		[lerpf(TOP_RADIUS, LEDGE_IN, 0.35) + wave, lerpf(TOP - 0.02, ledge, 0.3), ROCK if number % 9 < 3 else GRASS],
		[lerpf(TOP_RADIUS, LEDGE_IN, 0.72) + wave * 0.5, lerpf(TOP, ledge, 0.72), GRASS.darkened(0.06)],
		[LEDGE_IN, ledge, GRASS.lightened(0.05)],
		[LEDGE_OUT, ledge, GRASS.darkened(0.05) if number % 7 < 4 else ROCK],
		[LEDGE_OUT + 0.05, ledge * 0.6, GRASS.darkened(0.12)],
		[FOOT, 0.0, GRASS],
	].map(func(row): return [_around(angle, row[0], row[1]), row[2]])

static func _bridge(shape: Shapes) -> void:
	shape._coat = Shapes.BARE
	# Two frames, through which the track goes in.
	for x in [1.0, 2.15]:
		var angle: float = asin((x - 2) / Climb.RADIUS)
		var along: float = Climb.IN + Climb.ROUND + (angle * Climb.RADIUS if x < 2 else x - 2)
		var up := Climb.height(along)
		var z: float = 0.0 if x > 2 else cos(angle) * Climb.RADIUS - 2
		for side in [-0.33 + z, 0.33]:
			shape._box(Vector3(x, up / 2, side), Vector3(0.1, up, 0.08), Shapes.WOOD.darkened(0.15), 0.015)
		shape._box(Vector3(x, up - 0.035, z / 2), Vector3(0.1, 0.07, 0.74 - z), Shapes.WOOD.darkened(0.2), 0.015)
	# The ramp is solid.
	var half: float = Shapes.PROFILE.back().x
	var parts := 16
	for i in parts:
		var places := [i, i + 1].map(func(k): return lerpf(Climb.BRIDGE_TO, Climb.LENGTH - Shapes.JOINT_GAP, float(k) / parts))
		var xs := places.map(func(at): return Climb.spot(at).origin.x)
		for side in [-half, half]:
			shape._quad([Vector3(xs[0], Climb.height(places[0]), side), Vector3(xs[1], Climb.height(places[1]), side), Vector3(xs[1], 0, side), Vector3(xs[0], 0, side)],
				Vector3(0, 0, signf(side)), Shapes.WOOD)
	var x: float = Climb.spot(Climb.BRIDGE_TO).origin.x
	var high := Climb.height(Climb.BRIDGE_TO)
	shape._quad([Vector3(x, 0, -half), Vector3(x, high, -half), Vector3(x, high, half), Vector3(x, 0, half)], Vector3.LEFT, Shapes.WOOD.darkened(0.25))

static func _tower(shape: Shapes, at: Vector3, out: float, high: float, roof_high: float, lights: Array) -> void:
	shape._turned([Vector2(out * 1.16, high), Vector2(out * 1.16, high - 0.09), Vector2(out, high - 0.16), Vector2(out, 0)] as Array[Vector2], Transform3D(Basis.IDENTITY, at), PLASTER, 16)
	shape._turned([Vector2(0, high + roof_high), Vector2(out * 0.55, high + roof_high * 0.5), Vector2(out * 1.34, high), Vector2(out * 1.1, high - 0.01)] as Array[Vector2], Transform3D(Basis.IDENTITY, at), ROOF, 16)
	shape._ball(at + Vector3(0, high + roof_high + 0.02, 0), 0.04, Shapes.GOLD, Shapes.STILL, 8)
	for angle in lights:
		_light(shape, at + Basis(Vector3.UP, angle) * Vector3(0, high * 0.62, out), angle, Vector2(0.13, 0.2))

static func _light(shape: Shapes, at: Vector3, angle: float, size: Vector2) -> void:
	var turn := Basis(Vector3.UP, angle)
	shape._box(at, Vector3(size.x + 0.05, size.y + 0.05, 0.02), Shapes.DARK, 0, turn)
	shape._box(at + turn * Vector3(0, 0, 0.012), Vector3(size.x, size.y, 0.012), Shapes.GLASS, 0, turn)

static func _wall(shape: Shapes, from: Vector3, to: Vector3) -> void:
	const HIGH := 0.35
	const THICK := 0.14
	var long := from.distance_to(to)
	var turn := Basis(Vector3.UP, -atan2(to.z - from.z, to.x - from.x))
	var middle := (from + to) / 2
	shape._box(middle + Vector3(0, HIGH / 2, 0), Vector3(long, HIGH, THICK), PLASTER, 0.015, turn)
	var count := maxi(2, roundi(long / 0.23))
	for i in count:
		shape._box(middle + turn * Vector3((i + 0.5) / count * long - long / 2, 0, 0) + Vector3(0, HIGH + 0.05, 0), Vector3(0.12, 0.12, THICK), PLASTER, 0, turn)

## An arch over the track at its highest place.
static func _gate(shape: Shapes) -> void:
	var angle := (GATE - Climb.IN) / Climb.RADIUS
	var turn := Basis(Vector3.UP, angle)
	var up := Climb.height(GATE)
	var at := _around(angle, Climb.RADIUS, 0)
	for side in [-1, 1]:
		var foot := at + turn * Vector3(0, 0, side * 0.37)
		var from := up - 0.1 if side < 0 else up - 0.45
		shape._turned([Vector2(0, up + 1.0), Vector2(0.13, up + 0.99), Vector2(0.13, from)] as Array[Vector2], Transform3D(Basis.IDENTITY, foot), PLASTER, 12)
		shape._turned([Vector2(0, up + 1.42), Vector2(0.19, up + 1.0), Vector2(0.13, up + 0.99)] as Array[Vector2], Transform3D(Basis.IDENTITY, foot), ROOF, 12)
	shape._box(at + Vector3(0, up + 0.9, 0), Vector3(0.18, 0.16, 0.6), PLASTER, 0.015, turn)
	for end in [-1, 1]:
		_light(shape, at + turn * Vector3(end * 0.095, 0, 0) + Vector3(0, up + 0.9, 0), angle + end * PI / 2, Vector2(0.16, 0.07))

static func _castle(shape: Shapes) -> void:
	var base := MIDDLE + Vector3(0, TOP, 0)
	var corners := [Vector3(-0.84, 0, 0.72), Vector3(0.84, 0, 0.72), Vector3(0.84, 0, -0.7), Vector3(-0.84, 0, -0.7)].map(func(at): return base + at)
	for i in 4:
		_wall(shape, corners[i], corners[(i + 1) % 4])
	_light(shape, base + Vector3(0, 0.15, 0.795), 0, Vector2(0.23, 0.25))
	_light(shape, base + Vector3(0, 0.15, -0.775), PI, Vector2(0.23, 0.25))
	for i in 4:
		_tower(shape, corners[i], 0.24, [0.72, 0.9, 0.81, 1.0][i], 0.58, [0.0, PI, [-1, 1, 1, -1][i] * PI / 2])
	_tower(shape, base + Vector3(-0.02, 0, -0.14), 0.39, 1.16, 0.72, [-0.5, 0.5, PI / 2, -PI / 2, PI - 0.5, PI + 0.5])
	shape._pennant(base + Vector3(-0.02, 1.86, -0.14), 0.4, 0.4, 1, Shapes.RED)

static func _trees(shape: Shapes) -> void:
	for tree in [[0.35, 1.45], [1.5, 1.42], [2.5, 1.4], [3.35, 1.42]]:
		var angle: float = tree[0]
		var foot := _around(angle, tree[1], lerpf(TOP, _ledge(angle), 0.5) - 0.05)
		shape._turned([Vector2(0, 0.36), Vector2(0.11, 0.1), Vector2(0.06, 0.06), Vector2(0.03, 0)] as Array[Vector2], Transform3D(Basis.IDENTITY, foot), Shapes.GREEN, 10)

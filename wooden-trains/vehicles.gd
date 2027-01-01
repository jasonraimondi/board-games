extends "res://bodies.gd"

## The drawings of the newer vehicles for roads and water, in the style of the truck: wooden blocks that stand for real ones, with their
## front at +x. Those for roads are drawn at the size of a toy, and boats at the size that they have on water, in the room of `Kinds.BOAT`.

const GREEN := Color("3f9350")
const TEAL := Color("1f8a8c")
const ORANGE := Color("ee7d23")
const STOP_RED := Color("cf2f2a")
const NAVY := Color("2b4f9e")
const ROSE := Color("e0788a")
const SILVER := Color("b9c6cf")
const NET := Color("c98a3c")
const MAHOGANY := Color("8a4a26")
## How far the lugs on the wheels of the tractor stick out.
const LUG := 0.006
## Of the tractor. The shader turns these five times for eight turns of the front ones, which are smaller by as much, so that both roll.
const REAR_WHEEL_RADIUS := 0.2

static func add(s: Shapes, kind: String) -> void:
	match kind:
		"fire_engine":
			_fire_engine(s)
		"ambulance":
			_ambulance(s)
		"police_car":
			_police_car(s)
		"school_bus":
			_school_bus(s)
		"garbage_truck":
			_garbage_truck(s)
		"tractor":
			_tractor(s)
		"tugboat":
			_tugboat(s)
		"sailboat":
			_sailboat(s)
		"ferry":
			_ferry(s)
		"fishing_boat":
			_fishing_boat(s)

## A flat shape whose face looks along the y axis of its place.
static func _plate(s: Shapes, points: Array, place: Transform3D, color: Color) -> void:
	var middle := s._point(place.origin, place.basis.y, color, Vector2.ZERO)
	var ring := points.map(func(at): return s._point(place * Vector3(at.x, 0, at.y), place.basis.y, color, at))
	for i in ring.size():
		s._three(middle, ring[i], ring[(i + 1) % ring.size()])

static func _star(s: Shapes, place: Transform3D, radius: float, color: Color) -> void:
	_plate(s, range(10).map(func(i): return Vector2.from_angle(i * PI / 5 - PI / 2) * radius * (1.0 if i % 2 == 0 else 0.45)), place, color)

## Its y axis looks out of the side of a vehicle, and up is up.
static func _on_side(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI / 2) if z > 0 else Basis(Vector3.RIGHT, PI / 2).rotated(Vector3.UP, PI), Vector3(x, y, z))

static func _cross_on_top(s: Shapes, x: float, y: float, long: float, thick: float, color: Color) -> void:
	_box(s, x, y, 0, long, 0.006, thick, color, 0)
	_box(s, x, y, 0, thick, 0.0061, long, color, 0)

static func _front(s: Shapes, x: float, y: float, wide: float) -> void:
	_box(s, x - 0.004, y, 0, 0.012, 0.09, wide, STEEL, 0.004)
	for i in 3:
		_box(s, x + 0.002, y, (i - 1) * wide * 0.27, 0.01, 0.07, 0.014, SLATE, 0)

static func _lamp(s: Shapes, x: float, y: float, z: float, color: Color) -> void:
	_box(s, x, y, z, 0.05, 0.05, 0.07, color, 0.014)

static func _wheels(s: Shapes, xs: Array, radius: float, z: float, wide: float, hub: Color, hub_size := 0.45, motion := Shapes.WHEEL, lift := 0.0) -> void:
	for x in xs:
		for side in [-1, 1]:
			var place := Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(x, radius + lift, side * z))
			s._moves(motion, place.origin)
			_lathe(s, [Vector2(radius * 0.4, wide / 2), Vector2(radius * 0.86, wide / 2), Vector2(radius, wide * 0.25), Vector2(radius, -wide / 2)], place, DARK, 18)
			_lathe(s, [Vector2(0, wide / 2 + 0.01), Vector2(radius * hub_size * 0.8, wide / 2 + 0.008), Vector2(radius * hub_size, wide / 2 - 0.004)], place, hub, 14)

static func _fire_engine(s: Shapes) -> void:
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	_box(s, 0, 0.145, 0, 0.84, 0.07, 0.28, SLATE, 0.015)
	_worn(s, 0.29, 0.33, 0, 0.27, 0.33, 0.42, RED, 0.03)
	_box(s, 0.425, 0.4, 0, 0.008, 0.13, 0.35, GLASS, 0.002)
	_both(s, 0.315, 0.4, 0.21, 0.15, 0.12, 0.006, GLASS)
	_front(s, 0.429, 0.255, 0.2)
	_box(s, 0.43, 0.15, 0, 0.03, 0.055, 0.42, STEEL, 0.012)
	Scenery._pair(s, Vector3(0.424, 0.265, 0.16), Vector3(0.02, 0.034, 0.034), WARM, 10)
	_worn(s, -0.14, 0.295, 0, 0.59, 0.27, 0.42, RED, 0.02)
	_box(s, -0.14, 0.43, 0, 0.53, 0.012, 0.35, SLATE, 0.003)
	_both(s, 0, 0.205, 0.21, 0.82, 0.032, 0.006, CREAM)
	for x in [-0.355, -0.225]:
		_both(s, x, 0.325, 0.21, 0.108, 0.13, 0.006, STEEL)
		for i in 3:
			_both(s, x, 0.29 + i * 0.033, 0.212, 0.108, 0.006, 0.006, SLATE)
	_both(s, -0.045, 0.325, 0.21, 0.17, 0.13, 0.006, SLATE)
	for x in [-0.088, -0.002]:
		_discs(s, x, 0.325, 0.212, 0.032, GOLD)
		_discs(s, x, 0.325, 0.216, 0.018, WHITE)
	# The ladder on its turntable
	_box(s, -0.33, 0.47, 0, 0.1, 0.08, 0.13, STEEL, 0.01)
	var foot := Vector3(-0.415, 0.525, 0)
	var tip := Vector3(0.42, 0.575, 0)
	for z in [-0.085, 0.085]:
		_bar(s, foot + Vector3(0, 0, z), tip + Vector3(0, 0, z), 0.032, WHITE)
	for i in 9:
		var at := foot.lerp(tip, (i + 0.5) / 9)
		_bar(s, at - Vector3(0, 0, 0.085), at + Vector3(0, 0, 0.085), 0.022, WHITE)
	for z in [-0.155, 0.155]:
		_box(s, 0.27, 0.505, z, 0.07, 0.025, 0.08, STEEL, 0.005)
		_lamp(s, 0.27, 0.535, z, NAVY.lightened(0.15))
	_wheels(s, [-0.27, 0.285], Scenery.ROAD_WHEELS.fire_engine, 0.18, 0.08, WHITE)

static func _ambulance(s: Shapes) -> void:
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	_box(s, 0, 0.145, 0, 0.84, 0.07, 0.28, SLATE, 0.015)
	_worn(s, -0.125, 0.36, 0, 0.6, 0.38, 0.43, WHITE, 0.025)
	_worn(s, 0.25, 0.32, 0, 0.19, 0.28, 0.39, WHITE, 0.03)
	_worn(s, 0.35, 0.245, 0, 0.17, 0.16, 0.37, WHITE, 0.03)
	_box(s, 0.344, 0.385, 0, 0.008, 0.11, 0.32, GLASS, 0.002)
	_both(s, 0.265, 0.385, 0.195, 0.11, 0.1, 0.006, GLASS)
	_front(s, 0.434, 0.235, 0.17)
	_box(s, 0.43, 0.145, 0, 0.03, 0.05, 0.42, STEEL, 0.012)
	Scenery._pair(s, Vector3(0.426, 0.245, 0.14), Vector3(0.018, 0.032, 0.032), WARM, 10)
	_both(s, -0.125, 0.235, 0.215, 0.56, 0.05, 0.006, ORANGE)
	_both(s, 0.3, 0.235, 0.186, 0.22, 0.05, 0.006, ORANGE)
	_both(s, -0.245, 0.39, 0.215, 0.17, 0.17, 0.006, NAVY)
	_both(s, -0.245, 0.39, 0.218, 0.13, 0.044, 0.006, WHITE)
	_both(s, -0.245, 0.39, 0.2181, 0.044, 0.13, 0.006, WHITE)
	_both(s, 0.015, 0.42, 0.215, 0.18, 0.11, 0.006, GLASS)
	_box(s, -0.18, 0.551, 0, 0.3, 0.008, 0.3, NAVY, 0.002)
	_cross_on_top(s, -0.18, 0.557, 0.23, 0.08, WHITE)
	for z in [-0.14, 0.14]:
		_lamp(s, 0.1, 0.565, z, NAVY.lightened(0.15))
	_lamp(s, 0.1, 0.565, 0, ORANGE)
	_wheels(s, [-0.27, 0.285], Scenery.ROAD_WHEELS.ambulance, 0.18, 0.08, WHITE)

static func _police_car(s: Shapes) -> void:
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	_worn(s, 0, 0.205, 0, 0.84, 0.17, 0.42, DARK, 0.045)
	_both(s, -0.06, 0.205, 0.21, 0.36, 0.14, 0.008, WHITE)
	_box(s, -0.06, 0.34, 0, 0.44, 0.18, 0.37, GLASS, 0.04)
	_worn(s, -0.06, 0.432, 0, 0.37, 0.06, 0.37, WHITE, 0.025)
	for x in [-0.215, -0.06, 0.1]:
		_both(s, x, 0.36, 0.182, 0.022, 0.11, 0.012, WHITE)
	_box(s, -0.06, 0.469, 0, 0.1, 0.022, 0.35, STEEL, 0.006)
	_box(s, -0.06, 0.505, -0.09, 0.08, 0.055, 0.15, NAVY.lightened(0.2), 0.016)
	_box(s, -0.06, 0.505, 0.09, 0.08, 0.055, 0.15, STOP_RED.lightened(0.1), 0.016)
	_star(s, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.275, 0.293, 0)), 0.1, GOLD)
	for side in [-1, 1]:
		_star(s, _on_side(-0.06, 0.205, side * 0.216), 0.062, GOLD)
	_front(s, 0.425, 0.205, 0.17)
	Scenery._pair(s, Vector3(0.415, 0.225, 0.14), Vector3(0.025, 0.036, 0.036), WARM, 10)
	Scenery._pair(s, Vector3(-0.415, 0.225, 0.14), Vector3(0.02, 0.03, 0.03), STOP_RED, 8)
	_wheels(s, [-0.26, 0.26], Scenery.ROAD_WHEELS.police_car, 0.185, 0.07, WHITE)

static func _school_bus(s: Shapes) -> void:
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	_box(s, 0, 0.145, 0, 0.84, 0.07, 0.28, SLATE, 0.015)
	_worn(s, -0.07, 0.355, 0, 0.72, 0.39, 0.42, YELLOW, 0.035)
	_worn(s, 0.35, 0.25, 0, 0.17, 0.17, 0.34, YELLOW, 0.03)
	_box(s, 0.291, 0.425, 0, 0.008, 0.14, 0.34, GLASS, 0.002)
	_front(s, 0.434, 0.24, 0.17)
	_box(s, 0.43, 0.15, 0, 0.03, 0.05, 0.42, DARK, 0.012)
	Scenery._pair(s, Vector3(0.43, 0.25, 0.13), Vector3(0.016, 0.03, 0.03), WARM, 10)
	for y in [0.215, 0.315]:
		_both(s, -0.07, y, 0.21, 0.68, 0.02, 0.006, DARK)
	var xs := [-0.345, -0.195, -0.045]
	for x in xs:
		_both(s, x, 0.415, 0.21, 0.125, 0.13, 0.006, GLASS)
	passengers(s, 0.41, 0.203, xs, 0.031)
	# The door is at the right, the sign that stops all others at the left
	_box(s, 0.175, 0.355, 0.21, 0.14, 0.27, 0.008, DARK, 0)
	for x in [0.143, 0.207]:
		_box(s, x, 0.355, 0.213, 0.05, 0.24, 0.008, SKY, 0)
	_box(s, 0.175, 0.415, -0.21, 0.13, 0.13, 0.006, GLASS, 0)
	var sign_at := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0.1, 0.285, -0.219))
	for it in [[0.085, WHITE, 0.0], [0.07, STOP_RED, 0.005]]:
		_lathe(s, [Vector2(0, 0.008 + it[2]), Vector2(it[0], 0.008 + it[2]), Vector2(it[0], -0.008)], sign_at * Transform3D(Basis(Vector3.UP, PI / 8), Vector3.ZERO), it[1], 8)
	for x in [-0.27, 0.07]:
		_box(s, x, 0.553, 0, 0.13, 0.016, 0.17, DARK, 0.004)
		_box(s, x, 0.563, 0, 0.1, 0.014, 0.14, YELLOW.lightened(0.25), 0.004)
	for x in [-0.4, 0.26]:
		for z in [-0.14, 0.14]:
			_box(s, x, 0.556, z, 0.045, 0.035, 0.06, STOP_RED.lightened(0.1), 0.01)
	_wheels(s, [-0.27, 0.27], Scenery.ROAD_WHEELS.school_bus, 0.18, 0.08, WHITE)

static func _garbage_truck(s: Shapes) -> void:
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	_box(s, 0.02, 0.145, 0, 0.8, 0.07, 0.28, SLATE, 0.015)
	_worn(s, 0.315, 0.315, 0, 0.22, 0.32, 0.4, WHITE, 0.03)
	_box(s, 0.426, 0.385, 0, 0.006, 0.12, 0.33, GLASS, 0.002)
	_both(s, 0.33, 0.385, 0.2, 0.12, 0.11, 0.006, GLASS)
	_both(s, 0.315, 0.235, 0.2, 0.2, 0.05, 0.006, GREEN)
	_front(s, 0.429, 0.245, 0.2)
	_box(s, 0.43, 0.15, 0, 0.03, 0.05, 0.42, STEEL, 0.012)
	Scenery._pair(s, Vector3(0.424, 0.255, 0.15), Vector3(0.02, 0.032, 0.032), WARM, 10)
	_box(s, 0.3, 0.49, 0, 0.06, 0.04, 0.16, ORANGE, 0.012)
	# The closed body, with ribs
	_worn(s, 0.015, 0.365, 0, 0.35, 0.37, 0.41, GREEN, 0.02)
	for x in [-0.13, -0.035, 0.06, 0.155]:
		_box(s, x, 0.365, 0, 0.026, 0.39, 0.43, GREEN.darkened(0.25), 0.008)
	# The open mouth at the back, full of rubbish
	for side in [-1, 1]:
		_worn(s, -0.245, 0.31, side * 0.195, 0.2, 0.26, 0.03, GREEN, 0.01)
		for i in 4:
			_box(s, -0.2675 + (i - 1) * 0.045, 0.215, side * 0.211, 0.0451, 0.045, 0.006, YELLOW if i % 2 == 0 else DARK, 0)
	_worn(s, -0.335, 0.255, 0, 0.03, 0.15, 0.41, GREEN, 0.01)
	_box(s, -0.24, 0.3, 0, 0.18, 0.03, 0.37, COAL, 0)
	s._box(Vector3(-0.23, 0.37, -0.1), Vector3(0.13, 0.12, 0.13), WOOD.darkened(0.15), 0.008, Basis(Vector3(0.3, 1, 0.2).normalized(), 0.5))
	s._box(Vector3(-0.25, 0.355, 0.02), Vector3(0.1, 0.1, 0.1), ROSE, 0.01, Basis(Vector3(0.5, 1, 0.1).normalized(), 1.1))
	_upright(s, [[0, 0.45], [0.02, 0.45], [0.012, 0.425], [0.05, 0.4], [0.068, 0.36], [0.055, 0.31]], -0.24, SLATE, 0.115, 12)
	# A bin that is being tipped in
	var tipped := Basis(Vector3.BACK, -0.5)
	var bin := Vector3(-0.363, 0.435, 0)
	s._box(bin, Vector3(0.1, 0.17, 0.17), BLUE, 0.012, tipped)
	s._box(bin + tipped * Vector3(0, 0.09, 0), Vector3(0.12, 0.022, 0.19), BLUE.darkened(0.3), 0.006, tipped)
	for z in [-0.12, 0.12]:
		_bar(s, Vector3(-0.335, 0.31, z), bin + Vector3(0, -0.01, z), 0.024, STEEL)
	_bar(s, bin + Vector3(0, -0.01, -0.125), bin + Vector3(0, -0.01, 0.125), 0.024, STEEL)
	_wheels(s, [-0.24, 0.29], Scenery.ROAD_WHEELS.garbage_truck, 0.18, 0.08, WHITE)

## A pair of wheels with lugs, which turn with them.
static func _treaded(s: Shapes, x: float, radius: float, z: float, wide: float, lugs: int, hub_size: float, motion: int) -> void:
	_wheels(s, [x], radius, z, wide, CREAM, hub_size, motion, LUG)
	for side in [-1, 1]:
		var middle := Vector3(x, radius + LUG, side * z)
		s._moves(motion, middle)
		for i in lugs:
			for half in [-1, 1]:
				var turn := Basis(Vector3.BACK, (i + half * 0.25) * TAU / lugs)
				s._box(middle + turn * Vector3(radius - LUG, 0, half * wide * 0.22), Vector3(0.024, 0.024, wide * 0.42), DARK.lightened(0.06), 0, turn)

## It stands on the lugs of its wheels.
static func _tractor(s: Shapes) -> void:
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	_box(s, 0.05, 0.24, 0, 0.62, 0.08, 0.14, SLATE, 0.015)
	_worn(s, 0.17, 0.335, 0, 0.42, 0.18, 0.22, ORANGE, 0.03)
	_both(s, 0.17, 0.345, 0.11, 0.3, 0.03, 0.006, CREAM)
	_box(s, 0.38, 0.335, 0, 0.012, 0.13, 0.15, CREAM, 0.004)
	for i in 4:
		_box(s, 0.386, 0.29 + i * 0.03, 0, 0.008, 0.012, 0.13, SLATE, 0)
	Scenery._pair(s, Vector3(0.35, 0.39, 0.115), Vector3(0.028, 0.03, 0.03), WARM, 10)
	_upright(s, [[0, 0.62], [0.022, 0.62], [0.022, 0.56]], 0.24, DARK, 0.05, 12)
	_upright(s, [[0.022, 0.57], [0.032, 0.56], [0.032, 0.47], [0.018, 0.455], [0.018, 0.42]], 0.24, STEEL, 0.05, 12)
	# The seat between the rear wheels
	_worn(s, -0.17, 0.33, 0, 0.27, 0.12, 0.22, ORANGE, 0.02)
	_box(s, -0.17, 0.4, 0, 0.16, 0.03, 0.18, DARK, 0.01)
	_box(s, -0.26, 0.45, 0, 0.03, 0.13, 0.18, DARK, 0.01)
	_bar(s, Vector3(-0.01, 0.4, 0), Vector3(-0.055, 0.495, 0), 0.02, SLATE)
	_lathe(s, [Vector2(0.03, 0.008), Vector2(0.055, 0.008), Vector2(0.06, 0), Vector2(0.055, -0.008)], Transform3D(Basis(Vector3.BACK, 0.45), Vector3(-0.055, 0.5, 0)), DARK, 16)
	_someone(s, "farmer", Vector3(-0.165, 0.405, 0), 0.52, -0.5, true)
	for side in [-1, 1]:
		_worn(s, -0.19, 0.445, side * 0.16, 0.27, 0.03, 0.12, ORANGE, 0.012)
		for end in [-1, 1]:
			s._box(Vector3(-0.19 + end * 0.165, 0.405, side * 0.16), Vector3(0.12, 0.03, 0.12), ORANGE, 0.012, Basis(Vector3.BACK, -end * 0.85))
	_box(s, -0.34, 0.2, 0, 0.14, 0.03, 0.05, SLATE, 0.006)
	_bar(s, Vector3(0.27, 0.125, -0.15), Vector3(0.27, 0.125, 0.15), 0.035, SLATE)
	_bar(s, Vector3(0.27, 0.125, 0), Vector3(0.27, 0.25, 0), 0.06, SLATE)
	for i in s._vertices.size():
		s._vertices[i].y += LUG
	_treaded(s, -0.19, REAR_WHEEL_RADIUS, 0.172, 0.1, 15, 0.58, Shapes.REAR_WHEEL)
	_treaded(s, 0.27, Scenery.ROAD_WHEELS.tractor, 0.155, 0.075, 11, 0.55, Shapes.WHEEL)

## A hull around an outline of one side, from the bow to the stern. Each band is [size, height, size, height, color] from below. The
## bow is this much higher, and the deck lies flat below the edge.
static func _ship(s: Shapes, corners: Array, bands: Array, bow: float, edge_color: Color, deck: float, deck_color: Color, wall := 0.9, stern := 0.0) -> void:
	var side := []
	for i in corners.size() - 1:
		var before: Vector2 = corners[i - 1] if i > 0 else corners[1] * Vector2(1, -1)
		var after: Vector2 = corners[i + 2] if i + 2 < corners.size() else corners[i + 1]
		for j in 5:
			side.append((corners[i] as Vector2).cubic_interpolate(corners[i + 1], before, after, j / 5.0))
	side.append(corners.back())
	var around := side.duplicate()
	for i in range(side.size() - 1, 0, -1):
		if side[i].y > 0.001:
			around.append(side[i] * Vector2(1, -1))
	var count := around.size()
	var longest: float = corners[0].x
	var outs := range(count).map(func(i): return _out(around[i], around[(i + 1) % count]))
	var top: float = bands.back()[3]
	var at := func(i: int, size: float, y: float) -> Vector3:
		var on: Vector2 = around[i % count]
		var lift := bow * pow(maxf(0, on.x / longest), 2.2) + stern * pow(maxf(0, -on.x / longest), 3)
		return Vector3(on.x * size, y + lift * pow(y / top, 2), on.y * size)
	var ring := func(size0: float, y0: float, size1: float, y1: float, color: Color, up: float, inward: float) -> void:
		for i in count:
			var found := []
			for end in 2:
				var beside: Vector2 = outs[posmod(i - 1, count)] if end == 0 else outs[(i + 1) % count]
				var out: Vector2 = outs[i]
				if out.dot(beside) > 0.8:
					out = (out + beside).normalized()
				found.append(Vector3(out.x * inward, up, out.y * inward).normalized())
			var places := [at.call(i, size0, y0), at.call(i, size1, y1), at.call(i + 1, size1, y1), at.call(i + 1, size0, y0)]
			s._four(range(4).map(func(n): return s._point(places[n], found[0 if n < 2 else 1], color, s._on_wood(places[n], Vector3.BACK))))
	for band in bands:
		ring.call(band[0], band[1], band[2], band[3], band[4], 0.15, 1.0)
	ring.call(bands.back()[2], top, wall, top, edge_color, 1.0, 0.0)
	ring.call(wall, top, wall, deck, edge_color.darkened(0.12), 0.1, -1.0)
	s._coat = Shapes.BARE if deck_color == WOOD else Shapes.PAINT
	s._level(PackedVector2Array(around.map(func(on): return on * (wall + 0.005) + Vector2.ONE / 2)), deck, deck_color)
	s._coat = Shapes.PAINT

static func _out(from: Vector2, to: Vector2) -> Vector2:
	var out := (to - from).orthogonal().normalized()
	return out if out.dot(from + to) > 0 else -out

static func _ring_buoy(s: Shapes, place: Transform3D, radius: float) -> void:
	for i in 8:
		var turn := Basis(Vector3.UP, i * TAU / 8)
		s._box(place * (turn * Vector3(radius, 0, 0)), Vector3(radius * 0.5, radius * 0.4, radius * 0.84), STOP_RED if i % 2 == 0 else WHITE, 0.003, place.basis * turn)

static func _tugboat(s: Shapes) -> void:
	_ship(s, [Vector2(0.325, 0), Vector2(0.285, 0.09), Vector2(0.17, 0.155), Vector2(0, 0.175), Vector2(-0.19, 0.165), Vector2(-0.29, 0.1), Vector2(-0.32, 0)],
		[[0.84, 0, 0.9, 0.045, STOP_RED], [0.9, 0.045, 0.97, 0.115, DARK], [0.97, 0.115, 1.0, 0.14, YELLOW]], 0.055, YELLOW, 0.11, WOOD, 0.9, 0.01)
	for side in [-1, 1]:
		for x in [-0.17, -0.03, 0.11]:
			var tyre := _on_side(x, 0.082, side * (0.165 if x < 0.1 else 0.157))
			_lathe(s, [Vector2(0.014, 0.004), Vector2(0.022, 0.014), Vector2(0.034, 0.014), Vector2(0.041, 0.004), Vector2(0.041, -0.01)], tyre, SLATE, 14)
	_worn(s, 0.045, 0.165, 0, 0.29, 0.12, 0.2, CREAM, 0.015)
	for x in [-0.02, 0.05, 0.12]:
		_discs(s, x, 0.17, 0.1, 0.022, GOLD, 0.004)
		_discs(s, x, 0.17, 0.102, 0.015, GLASS, 0.005)
	_box(s, 0.045, 0.23, 0, 0.31, 0.016, 0.22, RED, 0.006)
	_worn(s, 0.11, 0.285, 0, 0.13, 0.11, 0.165, CREAM, 0.012)
	_box(s, 0.176, 0.3, 0, 0.004, 0.055, 0.135, GLASS, 0)
	for x in [0.082, 0.138]:
		_both(s, x, 0.3, 0.083, 0.042, 0.055, 0.004, GLASS)
	_worn(s, 0.11, 0.35, 0, 0.17, 0.028, 0.2, RED, 0.01)
	_box(s, 0.165, 0.372, 0, 0.03, 0.03, 0.03, WARM, 0.008)
	# The funnel is what makes it a tug
	_upright(s, [[0.058, 0.4], [0.06, 0.385], [0.062, 0.23]], -0.035, RED, 0, 24)
	_upright(s, [[0.0625, 0.37], [0.064, 0.367], [0.065, 0.327], [0.0635, 0.324]], -0.035, WHITE, 0, 24)
	_upright(s, [[0.044, 0.452], [0.062, 0.452], [0.067, 0.445], [0.067, 0.405], [0.06, 0.4]], -0.035, DARK, 0, 24)
	_upright(s, [[0, 0.435], [0.044, 0.435], [0.044, 0.452]], -0.035, SOOT, 0, 24)
	_someone(s, "conductor", Vector3(-0.155, 0.112, 0.045), 0.36, LOOKING)
	for z in [-0.03, 0.03]:
		_upright(s, [[0, 0.165], [0.016, 0.165], [0.018, 0.155], [0.012, 0.15], [0.012, 0.11]], -0.245, DARK, z, 10)
	_bar(s, Vector3(-0.245, 0.14, -0.05), Vector3(-0.245, 0.14, 0.05), 0.014, DARK)
	_ring_buoy(s, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.106, 0.17, -0.05)), 0.03)

## A sail cut into stripes from the foot to the head, as a thin board.
static func _sail(s: Shapes, tack: Vector3, clew: Vector3, head: Vector3, place: Transform3D, colors: Array) -> void:
	for i in colors.size():
		var from := float(i) / colors.size()
		var to := float(i + 1) / colors.size()
		var corners := [tack.lerp(head, from), clew.lerp(head, from), clew.lerp(head, to), tack.lerp(head, to)]
		for side in [-1, 1]:
			var facing := place.basis * Vector3(0, 0, side)
			var first := s._normals.size()
			s._quad(corners.map(func(at): return place * (at + Vector3(0, 0, side * 0.008))), facing, colors[i])
			for n in range(first, s._normals.size()):
				s._normals[n] = Scenery.SAIL_LIGHT
		var out := (clew - head).cross(Vector3.BACK).normalized()
		if out.dot(clew - tack) < 0:
			out = -out
		s._quad([[1, -1], [2, -1], [2, 1], [1, 1]].map(func(at): return place * (corners[at[0]] + Vector3(0, 0, at[1] * 0.008))), place.basis * out, colors[i].darkened(0.15))

static func _sailboat(s: Shapes) -> void:
	_ship(s, [Vector2(0.33, 0), Vector2(0.23, 0.066), Vector2(0.09, 0.118), Vector2(-0.08, 0.135), Vector2(-0.23, 0.12), Vector2(-0.32, 0.085)],
		[[0.74, 0, 0.86, 0.045, NAVY], [0.86, 0.045, 0.97, 0.095, WHITE], [0.97, 0.095, 1.0, 0.115, NAVY]], 0.03, NAVY, 0.1, WOOD, 0.9, 0.01)
	_worn(s, 0.1, 0.12, 0, 0.17, 0.05, 0.12, WHITE, 0.012)
	for x in [0.07, 0.13]:
		_discs(s, x, 0.122, 0.06, 0.014, GLASS, 0.004)
	_bare(s, -0.27, 0.125, 0, 0.05, 0.05, 0.17, WOOD.darkened(0.25), 0.008)
	_bar(s, Vector3(-0.27, 0.15, 0), Vector3(-0.19, 0.175, 0), 0.014, MAHOGANY)
	var mast := Vector3(0.04, 0, 0)
	s._coat = Shapes.BARE
	_upright(s, [[0, 0.68], [0.01, 0.678], [0.014, 0.1]], 0.04, WOOD.darkened(0.2), 0, 10)
	s._coat = Shapes.PAINT
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(-30)), mast)
	_bar(s, place * Vector3(-0.01, 0.185, 0), place * Vector3(-0.315, 0.195, 0), 0.02, WOOD.darkened(0.3))
	_sail(s, Vector3(-0.018, 0.2, 0), Vector3(-0.31, 0.21, 0), Vector3(-0.018, 0.655, 0), place, [STOP_RED, WHITE, STOP_RED, WHITE, STOP_RED])
	_sail(s, Vector3(0.02, 0.17, 0), Vector3(0.235, 0.165, 0), Vector3(0.02, 0.56, 0), place, [YELLOW])
	_someone(s, "girl", Vector3(-0.2, 0.1, 0.045), 0.34, LOOKING, true)

static func _tiny_car(s: Shapes, x: float, z: float, y: float, color: Color) -> void:
	_box(s, x, y + 0.03, z, 0.12, 0.036, 0.07, color, 0.01)
	_box(s, x - 0.008, y + 0.058, z, 0.064, 0.026, 0.06, GLASS, 0.006)
	_box(s, x - 0.008, y + 0.073, z, 0.054, 0.01, 0.06, color.lightened(0.35), 0.004)
	for end in [-1, 1]:
		_box(s, x + end * 0.035, y + 0.011, z, 0.026, 0.022, 0.076, DARK, 0.006)

static func _ferry(s: Shapes) -> void:
	_ship(s, [Vector2(0.325, 0), Vector2(0.318, 0.07), Vector2(0.285, 0.13), Vector2(0.2, 0.165), Vector2(0, 0.175), Vector2(-0.2, 0.165), Vector2(-0.285, 0.13), Vector2(-0.318, 0.07), Vector2(-0.325, 0)],
		[[0.88, 0, 0.93, 0.045, STOP_RED], [0.93, 0.045, 0.98, 0.105, GREEN], [0.98, 0.105, 1.0, 0.14, WHITE]], 0.0, WHITE, 0.1, SLATE, 0.93)
	for end in [-1, 1]:
		for i in 2:
			_box(s, end * (0.1 + i * 0.1), 0.102, 0, 0.05, 0.004, 0.012, CREAM, 0)
		s._box(Vector3(end * 0.298, 0.135, 0), Vector3(0.05, 0.014, 0.15), YELLOW, 0.004, Basis(Vector3.BACK, end * 0.75))
	for it in [[0.205, 0.063, RED], [0.19, -0.063, YELLOW], [-0.205, 0.063, SKY], [-0.19, -0.063, ORANGE]]:
		_tiny_car(s, it[0], it[1], 0.102, it[2])
	# The bridge stands across the deck, and the cars drive through below it
	for side in [-1, 1]:
		_worn(s, 0, 0.175, side * 0.145, 0.19, 0.15, 0.03, WHITE, 0.008)
	_worn(s, 0, 0.285, 0, 0.21, 0.09, 0.33, WHITE, 0.014)
	for end in [-1, 1]:
		_box(s, end * 0.106, 0.293, 0, 0.004, 0.045, 0.29, GLASS, 0)
	for x in [-0.066, -0.022, 0.022, 0.066]:
		_both(s, x, 0.293, 0.166, 0.034, 0.045, 0.004, GLASS)
	_worn(s, 0, 0.342, 0, 0.245, 0.026, 0.35, WHITE, 0.01)
	_box(s, 0, 0.358, 0, 0.2, 0.01, 0.1, GREEN, 0.003)
	for z in [-0.115, 0.115]:
		_upright(s, [[0.022, 0.43], [0.028, 0.426], [0.028, 0.35]], 0, GREEN, z, 18)
		_upright(s, [[0, 0.424], [0.022, 0.424], [0.022, 0.43]], 0, DARK, z, 18)
		_upright(s, [[0.0285, 0.41], [0.03, 0.407], [0.03, 0.385], [0.0285, 0.382]], 0, YELLOW, z, 18)

static func _fish(s: Shapes, at: Vector3, turn: float, long: float) -> void:
	var place := Transform3D(Basis(Vector3.UP, turn), at)
	var first := s._vertices.size()
	_egg(s, Vector3.ZERO, Vector3(long * 0.38, 0.014, long * 0.17), SILVER, 10)
	s._box(Vector3(-long * 0.42, 0, 0), Vector3(long * 0.2, 0.012, long * 0.2), SILVER.darkened(0.2), 0, Basis(Vector3.UP, PI / 4))
	_egg(s, Vector3(long * 0.22, 0.012, 0.0), Vector3.ONE * 0.005, DARK, 6)
	for i in range(first, s._vertices.size()):
		s._vertices[i] = place * s._vertices[i]
		s._normals[i] = place.basis * s._normals[i]

static func _fishing_boat(s: Shapes) -> void:
	_ship(s, [Vector2(0.33, 0), Vector2(0.27, 0.085), Vector2(0.15, 0.145), Vector2(-0.02, 0.165), Vector2(-0.2, 0.155), Vector2(-0.31, 0.13)],
		[[0.8, 0, 0.88, 0.045, CREAM], [0.88, 0.045, 0.97, 0.115, TEAL], [0.97, 0.115, 1.0, 0.14, ORANGE]], 0.05, ORANGE, 0.1, WOOD, 0.9, 0.0)
	_worn(s, 0.11, 0.195, 0, 0.15, 0.19, 0.18, WHITE, 0.012)
	_box(s, 0.186, 0.23, 0, 0.004, 0.065, 0.145, GLASS, 0)
	for x in [0.076, 0.144]:
		_both(s, x, 0.23, 0.09, 0.05, 0.065, 0.004, GLASS)
	_both(s, 0.11, 0.155, 0.09, 0.13, 0.02, 0.004, ORANGE)
	_worn(s, 0.11, 0.302, 0, 0.19, 0.028, 0.22, ORANGE, 0.01)
	_box(s, 0.17, 0.325, 0, 0.028, 0.028, 0.028, WARM, 0.008)
	# The boom over the stern, with a full net
	for z in [-0.09, 0.09]:
		_bar(s, Vector3(-0.07, 0.1, z), Vector3(-0.07, 0.44, z * 0.35), 0.018, CREAM)
	_bar(s, Vector3(-0.07, 0.44, -0.04), Vector3(-0.07, 0.44, 0.04), 0.022, CREAM)
	_bar(s, Vector3(-0.07, 0.43, 0), Vector3(-0.235, 0.47, 0), 0.018, CREAM)
	_bar(s, Vector3(-0.07, 0.44, 0), Vector3(0.11, 0.315, 0), 0.008, DARK)
	_bar(s, Vector3(-0.225, 0.465, 0), Vector3(-0.225, 0.39, 0), 0.008, DARK)
	_upright(s, [[0, 0.395], [0.014, 0.39], [0.03, 0.35], [0.058, 0.3], [0.064, 0.265], [0.05, 0.225], [0, 0.205]], -0.225, NET, 0, 8)
	for i in 8:
		var around := Vector3(cos(i * TAU / 8), 0, sin(i * TAU / 8))
		var next := Vector3(cos((i + 1) * TAU / 8), 0, sin((i + 1) * TAU / 8))
		var middle := Vector3(-0.225, 0, 0)
		for way in [[around, next], [next, around]]:
			_bar(s, middle + way[0] * 0.018 + Vector3(0, 0.388, 0), middle + way[1] * 0.06 + Vector3(0, 0.3, 0), 0.007, MAHOGANY, 0)
			_bar(s, middle + way[0] * 0.061 + Vector3(0, 0.3, 0), middle + way[1] * 0.052 + Vector3(0, 0.225, 0), 0.007, MAHOGANY, 0)
	# The catch
	_box(s, -0.15, 0.125, 0.085, 0.13, 0.05, 0.085, SKY, 0.006)
	_box(s, -0.15, 0.148, 0.085, 0.11, 0.008, 0.066, DARK, 0)
	for i in 3:
		_fish(s, Vector3(-0.185 + i * 0.035, 0.16, 0.085), 1.25 + i * 0.25, 0.085)
	_someone(s, "farmer", Vector3(-0.015, 0.1, 0.06), 0.34, LOOKING)

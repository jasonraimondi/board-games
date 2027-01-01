extends RefCounted

## The drawings of the newer engines and wagons: wooden blocks that stand for real trains. Each adds its body to a shape that has its
## wheels and couplings. `color` is that of the train. It knows no rules of trains.

const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")

const RED := Color("bf332d")
const BLUE := Color("2f66b0")
const YELLOW := Color("f5bd1f")
const CREAM := Color("f3e6c6")
const WHITE := Color("f3ead8")
const DARK := Color("2b2624")
const SLATE := Color("4a4d55")
const GLASS := Color("33485a")
const GOLD := Color("e0a51e")
const WARM := Color("ffd774")
const STEEL := Color("c9c3b8")
const WOOD := Color("d6ab7e")
const LINING := Color("f2d27a")
const COAL := Color("2a272b")
const SOOT := Color("15120f")
const SKIN := Color("e8c197")
const LAMP := Color("ff5a3c")
const SKY := Color("58a9d6")
const SEAT := Color("f0b73a")
const SHIRTS := [Color("e0a51e"), Color("cf6f78"), Color("b8302a"), Color("f3ead8"), Color("58a9d6"), Color("5d9434")]
const HAIRS := [Color("6a3a1e"), Color("2b2624"), Color("c98b3a")]
## The windows of a coach, along it.
const WINDOWS := [-0.255, -0.085, 0.085, 0.255]
## Turned a little to the side from which the players look.
const LOOKING := -0.55
## Of the open wagon, from its front back, where the seats are along it.
const SEATS := [0.27, 0.1, -0.07]
## How high its floor is, and the top of a seat.
const DECK := 0.279
const CUSHION := 0.344
## The size of its people.
const SITTER := 0.48
## How high the face of someone in a seat is.
const SITTER_FACE := 0.505
## The middle of its doors along it, and how wide they are.
const DOOR := -0.245
const DOOR_WIDE := 0.16
const SIDE_WALL := 0.15
## How far a door turns to the outside.
const DOOR_ANGLE := deg_to_rad(128)

## The color of a train on its vents.
static func shaded(color: Color) -> Color:
	return color.darkened(0.35)

## A full block as wide as the train, with a high cab and a short, round bulldog nose.
static func diesel(s: Shapes, color: Color) -> void:
	_box(s, -0.01, 0.2, 0, 0.79, 0.09, 0.27, SLATE, 0.015)
	_box(s, 0, 0.135, 0, 0.2, 0.07, 0.25, SLATE.darkened(0.2), 0.02)
	_worn(s, -0.15, 0.385, 0, 0.51, 0.31, 0.33, color, 0.035)
	var front := {"square": 5.5, "rows": [[-0.385, 0.23, 0.5415, 0.1665], [0.06, 0.23, 0.5415, 0.1665], [0.16, 0.23, 0.5415, 0.1665], [0.18, 0.23, 0.533, 0.166], [0.245, 0.23, 0.44, 0.163],
		[0.265, 0.23, 0.428, 0.161], [0.3, 0.23, 0.42, 0.155], [0.335, 0.23, 0.405, 0.143], [0.365, 0.23, 0.382, 0.126], [0.388, 0.232, 0.352, 0.104], [0.402, 0.238, 0.318, 0.078]]}
	_skin(s, front, color, 0, TAU, 0.06)
	_over(s, front, -0.3, 0.262, 0.4015, YELLOW, 0.004)
	_sides(s, front, 0.12, 0.72, 0.085, 0.17, GLASS, 0.004)
	_over(s, front, 0.93, 0.183, 0.242, GLASS, 0.005)
	_bar(s, Vector3(0.181, 0.54, 0), Vector3(0.248, 0.445, 0), 0.016, color)
	_sides(s, front, -0.71, -0.39, -0.385, 0.4, CREAM, 0.005)
	_sides(s, front, -0.84, -0.75, -0.385, 0.39, YELLOW, 0.005)
	for x in [-0.33, 0.015]:
		_discs(s, x, 0.425, 0.166, 0.046, STEEL)
		_discs(s, x, 0.425, 0.169, 0.034, GLASS)
	_both(s, -0.1575, 0.43, 0.166, 0.23, 0.1, 0.006, SLATE)
	for i in 5:
		_both(s, -0.2475 + i * 0.045, 0.43, 0.169, 0.014, 0.09, 0.006, STEEL)
	_along(s, [[0, 0.418], [0.03, 0.416], [0.036, 0.4], [0.036, 0.37]], 0.345, STEEL)
	_along(s, [[0, 0.424], [0.02, 0.422], [0.026, 0.412]], 0.345, WARM)
	_box(s, 0.385, 0.2, 0, 0.05, 0.09, 0.3, DARK, 0.015)
	for x in [-0.3, -0.16]:
		_upright(s, [[0.04, 0.556], [0.054, 0.56], [0.06, 0.552], [0.06, 0.53]], x, STEEL)
		_upright(s, [[0, 0.55], [0.045, 0.55]], x, DARK)
		for turn in 2:
			s._box(Vector3(x, 0.552, 0), Vector3(0.085, 0.008, 0.014), STEEL, 0, Basis(Vector3.UP, PI / 4 + turn * PI / 2))
	_box(s, -0.03, 0.56, 0, 0.07, 0.05, 0.12, SLATE, 0.01)
	_box(s, -0.03, 0.586, 0, 0.045, 0.004, 0.095, DARK, 0)
	for z in [-0.045, 0.045]:
		_along(s, [[0.0, 0.172], [0.018, 0.17], [0.008, 0.14], [0.008, 0.08], [0, 0.08]], 0.556, GOLD, z, 10)

## The steam engine of the Wild West, with a large smoke stack. It has wheels of its own.
static func western(s: Shapes, color: Color) -> void:
	_rail_wheel(s, -0.235, Shapes.BIG_WHEEL_RADIUS, Shapes.BIG_WHEEL)
	_rail_wheel(s, 0.155, Shapes.SMALL_WHEEL_RADIUS, Shapes.SMALL_WHEEL)
	_rail_wheel(s, 0.31, Shapes.SMALL_WHEEL_RADIUS, Shapes.SMALL_WHEEL)
	_box(s, -0.02, 0.215, 0, 0.74, 0.07, 0.24, DARK, 0.012)
	_box(s, 0.1, 0.262, 0, 0.5, 0.022, 0.3, RED, 0.008)
	_along(s, [[0.108, 0.2], [0.108, -0.14]], 0.375, color, 0, 24)
	_along(s, [[0, 0.345], [0.085, 0.342], [0.112, 0.325], [0.112, 0.12], [0.1, 0.12]], 0.375, SLATE.darkened(0.3), 0, 24)
	_along(s, [[0, 0.354], [0.05, 0.352], [0.06, 0.34]], 0.375, GOLD)
	_hoops(s, [0.12, -0.07], 0.375, 0.108, GOLD)
	# The smoke stack
	_upright(s, [[0.045, 0.565], [0.045, 0.5], [0.06, 0.465]], 0.19, DARK, 0, 24)
	_upright(s, [[0.072, 0.692], [0.08, 0.69], [0.118, 0.64], [0.12, 0.625], [0.045, 0.545]], 0.19, DARK, 0, 24)
	_upright(s, [[0.056, 0.7], [0.078, 0.7], [0.084, 0.692], [0.084, 0.68]], 0.19, RED, 0, 24)
	_upright(s, [[0.117, 0.645], [0.124, 0.638], [0.124, 0.624], [0.117, 0.617]], 0.19, GOLD, 0, 24)
	_upright(s, [[0, 0.68], [0.058, 0.68], [0.06, 0.7]], 0.19, SOOT, 0, 24)
	# The bell
	_upright(s, [[0, 0.575], [0.014, 0.572], [0.026, 0.55], [0.03, 0.52], [0.042, 0.505]], 0.02, GOLD)
	for side in [-1, 1]:
		_bar(s, Vector3(0.02, 0.46, side * 0.052), Vector3(0.02, 0.565, side * 0.052), 0.014, RED)
	_bar(s, Vector3(0.02, 0.567, -0.056), Vector3(0.02, 0.567, 0.056), 0.014, RED)
	# The lamp
	_box(s, 0.345, 0.475, 0, 0.05, 0.02, 0.08, RED, 0.005)
	_box(s, 0.35, 0.525, 0, 0.07, 0.085, 0.085, RED, 0.01)
	_along(s, [[0, 0.394], [0.026, 0.392], [0.036, 0.384]], 0.525, WARM)
	_box(s, 0.35, 0.573, 0, 0.08, 0.014, 0.095, GOLD, 0.005)
	# The cab
	_worn(s, -0.265, 0.375, 0, 0.23, 0.27, 0.3, color, 0.015)
	_both(s, -0.265, 0.435, 0.151, 0.15, 0.115, 0.004, LINING)
	for x in [-0.299, -0.231]:
		_both(s, x, 0.435, 0.153, 0.052, 0.09, 0.004, DARK)
	_both(s, -0.265, 0.315, 0.151, 0.18, 0.05, 0.004, LINING)
	_both(s, -0.265, 0.315, 0.153, 0.16, 0.03, 0.004, color)
	_box(s, -0.25, 0.522, 0, 0.31, 0.024, 0.34, LINING, 0.01)
	_worn(s, -0.25, 0.548, 0, 0.29, 0.04, 0.32, RED, 0.018)
	_worn(s, -0.25, 0.58, 0, 0.25, 0.035, 0.19, RED, 0.015)
	# The cowcatcher
	_box(s, 0.35, 0.235, 0, 0.04, 0.05, 0.3, RED, 0.01)
	for i in 7:
		var across := (i - 3) / 3.0
		_bar(s, Vector3(0.36, 0.235, across * 0.13), Vector3(0.455 - absf(across) * 0.075, 0.122, across * 0.14), 0.024, RED)
	for side in [-1, 1]:
		_bar(s, Vector3(0.462, 0.122, 0), Vector3(0.385, 0.122, side * 0.15), 0.022, RED.darkened(0.15))

static func _rail_wheel(s: Shapes, x: float, radius: float, motion: int) -> void:
	for side in [-1, 1]:
		var place := Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(x, Shapes.RAIL_HEIGHT + radius, side * 0.15))
		s._moves(motion, place.origin)
		_lathe(s, [Vector2(radius * 0.74, 0.014), Vector2(radius * 0.8, 0.02), Vector2(radius * 0.93, 0.017), Vector2(radius, 0.006), Vector2(radius, -0.018)], place, DARK, 24)
		_lathe(s, [Vector2(0, 0.01), Vector2(radius * 0.76, 0.01)], place, RED, 24)
		for i in 3:
			s._box(place * Vector3(0, 0.013, 0), Vector3(radius * 1.5, 0.008, 0.016), LINING, 0, place.basis * Basis(Vector3.UP, i * PI / 3))
		_lathe(s, [Vector2(0, 0.032), Vector2(0.022, 0.028), Vector2(0.032, 0.012)], place, GOLD, 12)
	s._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)

## A low wagon with three seats in a row, and a door on each side at the back.
static func open_wagon(s: Shapes, has_doors := true) -> void:
	_worn(s, 0, 0.215, 0, 0.74, 0.09, 0.32, RED, 0.02)
	_bare(s, 0, 0.262, 0, 0.7, 0.034, 0.3)
	for side in [-1, 1]:
		_side_wall(s, -0.35, DOOR - DOOR_WIDE / 2, side * SIDE_WALL)
		_side_wall(s, DOOR + DOOR_WIDE / 2, 0.35, side * SIDE_WALL)
		_bare(s, DOOR, 0.222, side * 0.178, 0.16, 0.022, 0.03)
		if has_doors:
			door(s, hinge(side))
	for x in [-0.352, 0.352]:
		_worn(s, x, 0.345, 0, 0.028, 0.15, 0.315, RED, 0.01)
		_box(s, x, 0.425, 0, 0.036, 0.018, 0.322, CREAM, 0.007)
	for x in SEATS:
		_box(s, x, DECK + 0.032, 0, 0.14, 0.065, 0.25, SEAT, 0.014)
		_box(s, x - 0.077, DECK + 0.1, 0, 0.026, 0.2, 0.25, SEAT, 0.011)

static func _side_wall(s: Shapes, from: float, to: float, z: float) -> void:
	_worn(s, (from + to) / 2, 0.345, z, to - from, 0.13, 0.024, RED, 0.008)
	_box(s, (from + to) / 2, 0.417, z, to - from, 0.018, 0.034, CREAM, 0.007)

static func hinge(side: int) -> Vector3:
	return Vector3(DOOR - DOOR_WIDE / 2, 0, side * SIDE_WALL)

## From its hinge forward.
static func door(s: Shapes, hinge := Vector3.ZERO) -> void:
	_box(s, hinge.x + DOOR_WIDE / 2, 0.345, hinge.z, DOOR_WIDE - 0.012, 0.15, 0.024, CREAM, 0.008)
	_box(s, hinge.x + DOOR_WIDE / 2, 0.345, hinge.z, DOOR_WIDE - 0.05, 0.1, 0.03, SKY, 0.004)
	for out in [-1, 1]:
		_egg(s, hinge + Vector3(DOOR_WIDE - 0.035, 0.36, out * 0.02), Vector3.ONE * 0.014, GOLD)

static func coal_car(s: Shapes, color: Color) -> void:
	_box(s, 0, 0.2, 0, 0.76, 0.07, 0.25, DARK, 0.015)
	_worn(s, 0, 0.33, 0, 0.72, 0.2, 0.31, color, 0.02)
	_both(s, 0, 0.33, 0.156, 0.62, 0.12, 0.004, LINING)
	_both(s, 0, 0.33, 0.158, 0.59, 0.09, 0.004, color)
	for side in [-1, 1]:
		_worn(s, 0, 0.445, side * 0.147, 0.72, 0.05, 0.03, color, 0.01)
	for x in [-0.35, 0.35]:
		_worn(s, x, 0.445, 0, 0.03, 0.05, 0.32, color, 0.01)
	_box(s, 0, 0.44, 0, 0.69, 0.03, 0.28, COAL, 0.01)
	for i in 27:
		var along := i % 9 - 4
		var row := i / 9 - 1
		var heap := 0.1 * (1 - pow(absf(along) / 4.6, 2)) * (1.0 if row == 0 else 0.5)
		var place := Vector3(along * 0.065 + 0.012 * row, 0.455 + heap, row * 0.073 + 0.01 * (i % 3 - 1))
		s._box(place, Vector3(0.095, 0.085, 0.09), COAL.lightened(0.05 + 0.06 * (i * 5 % 3)), 0.008, Basis(Vector3(0.3, 1, 0.25).normalized(), i * 1.3))

## The long flat bill of a fast Japanese train. The cockpit is a hump behind it.
static func bullet(s: Shapes, color: Color) -> void:
	_box(s, -0.05, 0.19, 0, 0.64, 0.08, 0.26, SLATE, 0.015)
	var rows: Array = _body(-0.39, 0.3, 0.19, 0.52, 0.165, 0.03, 4.5).rows.filter(func(row): return row[0] < -0.1)
	var tops := [[-0.1, 0.52], [-0.04, 0.518], [0.02, 0.505], [0.08, 0.478], [0.14, 0.44], [0.2, 0.402], [0.26, 0.37], [0.32, 0.342], [0.38, 0.312], [0.42, 0.286], [0.445, 0.262], [0.458, 0.24]]
	for it in tops:
		var on := clampf(inverse_lerp(0.02, 0.462, it[0]), 0, 1)
		rows.append([it[0], lerpf(0.19, 0.215, on * on), it[1], 0.165 * sqrt(maxf(0.02, 1 - pow(on, 2.6)))])
	var body := {"rows": rows, "square": 4.5}
	_skin(s, body, WHITE)
	_sides(s, body, -0.62, -0.2, -0.36, 0.44, color)
	_over(s, body, 0.9, -0.36, -0.06, color)
	_over(s, body, 0.62, 0.02, 0.13, GLASS, 0.004)
	_over(s, body, 0.97, 0.16, 0.42, color, 0.003)
	for x in [-0.3, -0.19, -0.08]:
		_sides(s, body, 0.16, 0.66, x - 0.036, x + 0.036, GLASS, 0.004)
	_sides(s, body, 0.12, 0.7, 0.27, 0.35, YELLOW, 0.005)

static func bullet_coach(s: Shapes, color: Color) -> void:
	var body := _body(-0.38, 0.38, 0.19, 0.52, 0.165, 0.03, 4.5)
	_skin(s, body, WHITE)
	_sides(s, body, -0.55, -0.12, -0.36, 0.36, color)
	_over(s, body, 0.93, -0.36, 0.36, color)
	for x in WINDOWS:
		_sides(s, body, 0.16, 0.7, x - 0.06, x + 0.06, GLASS, 0.004)
	passengers(s, 0.42, 0.158)

## Someone at each window of a coach or a bus, other people on each side.
static func passengers(s: Shapes, y: float, z: float, windows := WINDOWS, size := 0.036) -> void:
	for side in [-1, 1]:
		for i in windows.size():
			var who: int = i * 2 + (1 if side == 1 else 0)
			s._coat = Shapes.PAINT
			_egg(s, Vector3(windows[i], y - size * 1.25, z * side), Vector3(size * 1.15, size * 0.75, size * 0.8), SHIRTS[who % SHIRTS.size()], 10)
			_egg(s, Vector3(windows[i], y + size * 0.22, (z - size * 0.18) * side), Vector3(size * 1.08, size * 0.98, size * 1.02), HAIRS[who % HAIRS.size()], 12)
			s._coat = Shapes.BARE
			_egg(s, Vector3(windows[i], y, z * side + size * 0.1 * side), Vector3.ONE * size, SKIN, 12)

## The Swiss "crocodile": a cab in the middle between two long, low snouts.
static func electric(s: Shapes, color: Color) -> void:
	_box(s, 0, 0.2, 0, 0.8, 0.07, 0.27, DARK, 0.015)
	_box(s, 0, 0.245, 0, 0.8, 0.025, 0.32, RED, 0.008)
	for end in [-1, 1]:
		var rows := [[0.13, 0.25, 0.415, 0.115], [0.2, 0.25, 0.41, 0.115], [0.3, 0.25, 0.385, 0.112], [0.36, 0.25, 0.365, 0.108], [0.385, 0.25, 0.35, 0.1], [0.398, 0.255, 0.33, 0.088]]
		var snout := {"square": 7.0, "rows": rows if end == 1 else _mirrored(rows)}
		_skin(s, snout, color)
		for i in 4:
			var x: float = end * (0.19 + i * 0.045)
			_sides(s, snout, -0.3, 0.6, x - 0.011, x + 0.011, LINING, 0.004)
		for x in [0.2, 0.3]:
			_over(s, snout, 0.9, end * x - 0.03, end * x + 0.03, shaded(color), 0.003)
			for z in [-0.045, 0.045]:
				_bar(s, Vector3(end * x - 0.026, 0.416 if x < 0.25 else 0.392, z), Vector3(end * x + 0.026, 0.41 if x < 0.25 else 0.38, z), 0.012, LINING)
		_box(s, end * 0.405, 0.225, 0, 0.02, 0.07, 0.32, RED, 0.008)
		for z in [-0.11, 0.11]:
			_along(s, [[0, 0.435], [0.028, 0.435], [0.028, 0.422], [0.012, 0.42], [0.012, 0.41]] if end == 1 else [[0.012, -0.41], [0.012, -0.42], [0.028, -0.422], [0.028, -0.435], [0, -0.435]], 0.225, STEEL, z, 12)
		_along(s, [[0, 0.166], [0.02, 0.164], [0.026, 0.145]] if end == 1 else [[0.026, -0.145], [0.02, -0.164], [0, -0.166]], 0.49, WARM, 0, 12)
		for z in [-0.06, 0.06]:
			_along(s, [[0, 0.41], [0.02, 0.408], [0.026, 0.39]] if end == 1 else [[0.026, -0.39], [0.02, -0.408], [0, -0.41]], 0.3, WARM, z, 12)
		for z in [-0.085, 0.085]:
			_box(s, end * 0.136, 0.455, z, 0.006, 0.065, 0.085, GLASS, 0)
	_worn(s, 0, 0.38, 0, 0.27, 0.26, 0.32, color, 0.018)
	for x in [-0.085, 0.085]:
		_both(s, x, 0.44, 0.161, 0.07, 0.085, 0.004, LINING)
		_both(s, x, 0.44, 0.163, 0.052, 0.067, 0.004, GLASS)
	_both(s, 0, 0.285, 0.161, 0.24, 0.016, 0.004, LINING)
	for side in [-1, 1]:
		var z: float = side * 0.163
		_bar(s, Vector3(0.022, 0.47, z), Vector3(-0.022, 0.395, z), 0.024, YELLOW)
		_bar(s, Vector3(-0.024, 0.395, z), Vector3(0.024, 0.4, z), 0.022, YELLOW)
		_bar(s, Vector3(0.022, 0.4, z), Vector3(-0.018, 0.325, z), 0.022, YELLOW)
	_box(s, 0, 0.52, 0, 0.33, 0.034, 0.35, CREAM, 0.014)
	_diamond(s, 0, 0.55, 0.69, RED)

static func _diamond(s: Shapes, x: float, foot: float, top: float, color: Color) -> void:
	var middle := (foot + top) / 2
	for z in [-0.065, 0.065]:
		for end in [-1, 1]:
			_bar(s, Vector3(x + end * 0.03, foot, z), Vector3(x + end * 0.12, middle, z * 0.8), 0.016, color)
			_bar(s, Vector3(x + end * 0.12, middle, z * 0.8), Vector3(x, top, z * 0.6), 0.016, color)
	for end in [-1, 1]:
		_bar(s, Vector3(x + end * 0.12, middle, -0.055), Vector3(x + end * 0.12, middle, 0.055), 0.016, color)
		_bar(s, Vector3(x + end * 0.035, foot - 0.005, -0.085), Vector3(x + end * 0.035, foot - 0.005, 0.085), 0.022, SLATE)
	_bar(s, Vector3(x, top, -0.13), Vector3(x, top, 0.13), 0.022, DARK)

static func _mirrored(rows: Array) -> Array:
	var found := rows.map(func(row): return [-row[0], row[1], row[2], row[3]])
	found.reverse()
	return found

## The classic one: red, with a glass lookout on the roof and a conductor on the platform behind.
static func lookout(s: Shapes) -> void:
	_box(s, 0, 0.2, 0, 0.75, 0.07, 0.27, DARK, 0.015)
	_bare(s, 0, 0.247, 0, 0.745, 0.03, 0.31)
	_worn(s, 0.055, 0.365, 0, 0.53, 0.22, 0.3, RED, 0.018)
	for x in [-0.11, 0.055, 0.22]:
		_both(s, x, 0.39, 0.151, 0.1, 0.1, 0.004, CREAM)
		_both(s, x, 0.39, 0.153, 0.074, 0.074, 0.004, GLASS)
	_both(s, 0.055, 0.29, 0.151, 0.5, 0.018, 0.004, CREAM)
	_box(s, 0.08, 0.484, 0, 0.59, 0.03, 0.35, SLATE, 0.012)
	_worn(s, 0.03, 0.555, 0, 0.24, 0.13, 0.24, RED, 0.015)
	for x in [-0.025, 0.085]:
		_both(s, x, 0.562, 0.121, 0.085, 0.07, 0.004, WARM)
	for end in [-1, 1]:
		_box(s, 0.03 + end * 0.121, 0.562, 0, 0.004, 0.07, 0.17, WARM, 0)
	_box(s, 0.03, 0.632, 0, 0.3, 0.03, 0.29, CREAM, 0.012)
	_upright(s, [[0, 0.625], [0.04, 0.615], [0.042, 0.6], [0.024, 0.595], [0.024, 0.48]], 0.285, DARK)
	_railing(s, -0.358, -0.225, 0.26, 0.12, 0.145, YELLOW)
	_tail_lamps(s, -0.358, 0.405, 0.145)
	_someone(s, "conductor", Vector3(-0.283, 0.262, 0), 0.42, LOOKING - 0.9)

## For outings: half a cabin with a striped roof, half a balcony with a girl and her dog.
static func balcony(s: Shapes) -> void:
	_box(s, 0, 0.2, 0, 0.75, 0.07, 0.27, SLATE, 0.015)
	_bare(s, 0, 0.247, 0, 0.745, 0.03, 0.31)
	_worn(s, 0.175, 0.37, 0, 0.37, 0.23, 0.3, YELLOW, 0.02)
	for x in [0.085, 0.265]:
		_discs(s, x, 0.385, 0.151, 0.06, WHITE)
		_discs(s, x, 0.385, 0.154, 0.045, GLASS)
	_box(s, -0.012, 0.35, 0, 0.006, 0.18, 0.12, BLUE, 0.002)
	for i in 8:
		var stripe := RED if i % 2 == 0 else WHITE
		_box(s, -0.01 + i * 0.05, 0.515, 0, 0.0501, 0.05, 0.3, stripe, 0)
		for side in [-1, 1]:
			s._box(Vector3(-0.01 + i * 0.05, 0.508, side * 0.158), Vector3(0.0501, 0.07, 0.03), stripe, 0.006, Basis(Vector3.RIGHT, side * -0.45))
	_railing(s, -0.358, -0.04, 0.26, 0.12, 0.145, WHITE)
	for side in [-1, 1]:
		_bar(s, Vector3(-0.21, 0.26, side * 0.145), Vector3(-0.21, 0.38, side * 0.145), 0.018, WHITE)
	_tail_lamps(s, -0.358, 0.405, 0.145)
	_someone(s, "girl", Vector3(-0.125, 0.262, 0), 0.48, LOOKING - 0.7)
	_someone(s, "dog", Vector3(-0.285, 0.262, -0.01), 0.3, -PI / 2 - 0.5)

## The railing of a platform at the back, open toward the cabin.
static func _railing(s: Shapes, back: float, front: float, foot: float, high: float, half: float, color: Color) -> void:
	for side in [-1, 1]:
		for x in [back, front]:
			_bar(s, Vector3(x, foot, side * half), Vector3(x, foot + high, side * half), 0.02, color)
		_bar(s, Vector3(back, foot + high, side * half), Vector3(front, foot + high, side * half), 0.022, color)
	_bar(s, Vector3(back, foot + high, -half), Vector3(back, foot + high, half), 0.022, color)
	_bar(s, Vector3(back, foot, 0), Vector3(back, foot + high, 0), 0.018, color)

static func _tail_lamps(s: Shapes, x: float, y: float, half: float) -> void:
	for side in [-1, 1]:
		_egg(s, Vector3(x, y, side * half), Vector3(0.022, 0.026, 0.022), LAMP, 10)

## A figure of the game that is part of the vehicle.
static func _someone(s: Shapes, kind: String, at: Vector3, size: float, turn: float, sits := false) -> void:
	var toy := Shapes.seated_shape(kind) if sits else Shapes.new()
	if not sits:
		Scenery.add(toy, kind)
	var turned := Basis(Vector3.UP, turn)
	var first := s._vertices.size()
	for i in toy._vertices.size():
		s._coat = toy._coats[i]
		s._point(at + turned * toy._vertices[i] * size, turned * toy._normals[i], toy._colors[i], toy._places_on_wood[i])
	for index in toy._indices:
		s._indices.append(first + index)
	s._coat = Shapes.PAINT

## Worn paint for the large blocks, as on the first engine, and plain paint for the trim.
static func _worn(s: Shapes, x: float, y: float, z: float, long: float, high: float, wide: float, color: Color, rounding := 0.02) -> void:
	s._coat = Shapes.WORN
	_box(s, x, y, z, long, high, wide, color, rounding)
	s._coat = Shapes.PAINT

static func _bare(s: Shapes, x: float, y: float, z: float, long: float, high: float, wide: float, color := WOOD, rounding := 0.008) -> void:
	s._coat = Shapes.BARE
	_box(s, x, y, z, long, high, wide, color, rounding)
	s._coat = Shapes.PAINT

## Hoops around a boiler.
static func _hoops(s: Shapes, xs: Array, y: float, radius: float, color: Color) -> void:
	for x in xs:
		_along(s, [[radius - 0.006, x + 0.012], [radius + 0.006, x + 0.009], [radius + 0.006, x - 0.009], [radius - 0.006, x - 0.012]], y, color)

static func _lathe(s: Shapes, line: Array, place: Transform3D, color: Color, parts := 20) -> void:
	s._turned(Array(line, TYPE_VECTOR2, "", null), place, color, parts)

## Each of the line is [radius, x], from the front back.
static func _along(s: Shapes, line: Array, y: float, color: Color, z := 0.0, parts := 20) -> void:
	_lathe(s, line.map(func(at): return Vector2(at[0], at[1])), Transform3D(Shapes.ALONG, Vector3(0, y, z)), color, parts)

## Each of the line is [radius, height], from the top down.
static func _upright(s: Shapes, line: Array, x: float, color: Color, z := 0.0, parts := 20) -> void:
	_lathe(s, line.map(func(at): return Vector2(at[0], at[1])), Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), color, parts)

static func _box(s: Shapes, x: float, y: float, z: float, long: float, high: float, wide: float, color: Color, rounding := 0.01) -> void:
	s._box(Vector3(x, y, z), Vector3(long, high, wide), color, rounding)

static func _both(s: Shapes, x: float, y: float, z: float, long: float, high: float, thick: float, color: Color, rounding := 0.0) -> void:
	for side in [-1, 1]:
		_box(s, x, y, z * side, long, high, thick, color, rounding)

static func _bar(s: Shapes, from: Vector3, to: Vector3, thick: float, color: Color, rounding := 0.3) -> void:
	var ahead := (to - from).normalized()
	var aside := Vector3.BACK if absf(ahead.z) < 0.9 else Vector3.RIGHT
	var up := aside.cross(ahead).normalized()
	s._box((from + to) / 2, Vector3(from.distance_to(to), thick, thick), color, thick * rounding, Basis(ahead, up, ahead.cross(up)))

static func _egg(s: Shapes, at: Vector3, half: Vector3, color: Color, parts := 12) -> void:
	Scenery._egg(s, at, half, color, parts)

## A round plate on both sides, its face at this z.
static func _discs(s: Shapes, x: float, y: float, z: float, radius: float, color: Color, thick := 0.006) -> void:
	for side in [-1, 1]:
		_lathe(s, [Vector2(0, thick), Vector2(radius * 0.94, thick), Vector2(radius, 0), Vector2(radius, -0.01)], Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(x, y, z * side)), color, 18)

## A body whose cross section is a rounded rectangle that may change along x. Rows are [x, bottom, top, half width] from the back to
## the front, `square` is 2 for an ellipse and more for flatter sides.
static func _body(x0: float, x1: float, y0: float, y1: float, half: float, round_end := 0.03, square := 5.0) -> Dictionary:
	var rows := range(5).map(func(i): return [x0 + round_end * (1 - cos(i * PI / 8)), round_end * (1 - sin(i * PI / 8))])
	var all := rows.map(func(row): return [row[0], y0 + row[1], y1 - row[1], half - row[1]])
	for i in range(4, -1, -1):
		all.append([x0 + x1 - rows[i][0], y0 + rows[i][1], y1 - rows[i][1], half - rows[i][1]])
	return {"rows": all, "square": square}

static func _row_at(body: Dictionary, x: float) -> Array:
	var rows: Array = body.rows
	for i in rows.size() - 1:
		if x <= rows[i + 1][0]:
			var part: float = clampf(inverse_lerp(rows[i][0], rows[i + 1][0], x), 0, 1)
			return range(4).map(func(j): return lerpf(rows[i][j], rows[i + 1][j], part))
	return rows.back()

static func _ring(body: Dictionary, x: float, angle: float) -> Vector3:
	var row := _row_at(body, x)
	var power: float = 2 / body.square
	var across := signf(cos(angle)) * pow(absf(cos(angle)), power)
	var up := signf(sin(angle)) * pow(absf(sin(angle)), power)
	return Vector3(x, (row[1] + row[2]) / 2 + up * (row[2] - row[1]) / 2, across * row[3])

static func _skin(s: Shapes, body: Dictionary, color: Color, a0 := 0.0, a1 := TAU, x0 := -INF, x1 := INF, lift := 0.0, parts := 40) -> void:
	var rows: Array = body.rows
	x0 = maxf(x0, rows[0][0])
	x1 = minf(x1, rows.back()[0])
	var xs := [x0]
	for row in rows:
		if row[0] > x0 + 0.0005 and row[0] < x1 - 0.0005:
			xs.append(row[0])
	xs.append(x1)
	var first := s._vertices.size()
	for x in xs:
		for i in parts + 1:
			var angle := lerpf(a0, a1, float(i) / parts)
			var at := _ring(body, x, angle)
			var along := _ring(body, minf(x + 0.004, rows.back()[0]), angle) - _ring(body, maxf(x - 0.004, rows[0][0]), angle)
			var around := _ring(body, x, angle + 0.03) - _ring(body, x, angle - 0.03)
			var normal := around.cross(along).normalized()
			var middle := (_ring(body, x, PI / 2) + _ring(body, x, -PI / 2)) / 2
			if normal.dot(at - middle) < 0:
				normal = -normal
			s._point(at + normal * lift, normal, color, Shapes._on_wood(at, normal))
	for i in xs.size() - 1:
		for part in parts:
			var at := first + i * (parts + 1) + part
			s._four([at, at + 1, at + parts + 2, at + parts + 1])
	if lift == 0:
		for end in [0, xs.size() - 1]:
			var facing := Vector3.RIGHT if end else Vector3.LEFT
			var corners := range(parts).map(func(i): return s._point(s._vertices[first + end * (parts + 1) + i], facing, color, Vector2(s._vertices[first + end * (parts + 1) + i].y, s._vertices[first + end * (parts + 1) + i].z)))
			for i in range(1, parts - 1):
				s._three(corners[0], corners[i], corners[i + 1])

## The angle at which the section is this far up, from -1 at the bottom to 1 at the top.
static func _angle(body: Dictionary, up: float) -> float:
	return asin(signf(up) * pow(absf(up), body.square / 2))

## Paint on both sides, between two heights from -1 to 1 and two places along the body.
static func _sides(s: Shapes, body: Dictionary, up0: float, up1: float, x0: float, x1: float, color: Color, lift := 0.003) -> void:
	var a0 := _angle(body, up0)
	var a1 := _angle(body, up1)
	_skin(s, body, color, a0, a1, x0, x1, lift, 8)
	_skin(s, body, color, PI - a1, PI - a0, x0, x1, lift, 8)

## Paint over the top, down to this height on both sides.
static func _over(s: Shapes, body: Dictionary, up: float, x0: float, x1: float, color: Color, lift := 0.003) -> void:
	_skin(s, body, color, _angle(body, up), PI - _angle(body, up), x0, x1, lift, 24)

extends RefCounted

## The shapes of the crane, the engine shed, the train wash and the musical track, of what moves in them, and of the rescue train. One unit
## is one cell. The four pieces lie along +x from the middle of their first cell.

const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const NIGHT := Color("2d4468")
const MOON := Color("ffd95a")
const TEAL := Color("3d8580")
const WASH_BLUE := Color("3f9fd6")
const WASH_PALE := Color("8fd3ea")
const PINK := Color("e0467f")
const SUNNY := Color("f0b31f")
const SUDS := Color("f4fafc")
const ORANGE := Color("e2691c")
const BLUE_LIGHT := Color("4aa3ff")
## The foot of the mast, and the height of the arm on which the hook runs.
const MAST := Vector3(1, 0, -1)
const ARM_HEIGHT := 1.42
## The moon on the roof of the shed, and the top of its chimney.
const MOON_PLACE := Vector3(1, 0.985, 0.2)
const MOON_SIZE := 0.19
const MOON_TURN := 0.45
const CHIMNEY := Vector3(2.08, 1.3, -0.1)
## The left and the right end of the shed, where its shutters come down from this height.
const SHUTTERS: Array[float] = [-0.47, 2.47]
const SHUTTER_TOP := 0.84
## The brushes: the pink pair and the yellow one.
const BRUSHES: Array[Vector3] = [Vector3(0.35, 0, -0.37), Vector3(0.35, 0, 0.37), Vector3(1.65, 0, -0.37), Vector3(1.65, 0, 0.37)]
## Where the boards of the tray end.
const WASH_ENDS := Vector2(-0.48, 2.48)
## The bars of the musical track, from the lowest note to the highest. They are as far apart from one piece to the next.
const BARS: Array[Color] = [Color("c8322c"), Color("e2691c"), Color("f0b31f"), Color("5fa03a"), Color("2c8a86"), Color("2f66b0"), Color("7148a8"), Color("d9578f")]
const BAR_APART := 0.375
const FIRST_BAR := -0.3125
## The foot and the tip of the crane on the rescue train, along it and up. It is stretched along to where its hook is.
const JIB_FOOT := Vector2(0.06, 0.45)
const JIB_TIP := Vector2(1.3, 1.25)

static func piece(name: String) -> ArrayMesh:
	match name.get_slice(" ", 0):
		"crane":
			return _whole_crane()
		"crane_base":
			return _crane_base()._finish()
		"crane_arm":
			return _crane_arm()._finish()
		"crane_trolley":
			return _trolley()._finish()
		"crane_rope":
			return _rope()._finish()
		"crane_hook":
			return _hook()._finish()
		"shed":
			return _shed()
		"shed_shutter":
			return _shutter()
		"shed_moon":
			return _shining_moon()
		"wash":
			return _whole_wash()
		"wash_frame":
			return _wash_frame()._finish()
		"wash_brush_pink":
			return _brush(PINK)._finish()
		"wash_brush_yellow":
			return _brush(SUNNY)._finish()
		"wash_drop":
			return _drop()
		"wash_bubble":
			return _bubble()
		"wash_foam_high":
			return _foam(0.56)
		"wash_foam_low":
			return _foam(0.3)
		"chimes":
			return _whole_chimes()
		"chimes_frame":
			return _chimes_frame()._finish()
		"chimes_bar":
			return _bar(int(name.get_slice(" ", 1)))._finish()
		"chimes_note":
			return _note(BARS[int(name.get_slice(" ", 1))])
		"rescue_engine":
			return _rescue_engine()
		"rescue_wagon":
			return _rescue_wagon()
		"rescue_cab":
			return _rescue_cab()
		"rescue_jib":
			return _rescue_jib()
	return _sparkle()

static func _with_track(kind: String) -> Shapes:
	var shape := Shapes.new()
	var spots: Array = Shapes._all_spots(kind)[0]
	shape._sweep(spots)
	shape._peg(spots.back())
	return shape

static func _add(shape: Shapes, other: Shapes, pose: Transform3D) -> void:
	var first := shape._vertices.size()
	for i in other._vertices.size():
		shape._vertices.append(pose * other._vertices[i])
		shape._normals.append(pose.basis * other._normals[i])
	shape._colors.append_array(other._colors)
	shape._places_on_wood.append_array(other._places_on_wood)
	shape._coats.append_array(other._coats)
	for i in range(0, other._motions.size(), 4):
		var about := pose * Vector3(other._motions[i + 1], other._motions[i + 2], other._motions[i + 3])
		shape._motions.append_array([other._motions[i], about.x, about.y, about.z])
	for i in other._indices:
		shape._indices.append(first + i)

static func _crane_base() -> Shapes:
	var shape := _with_track("crane")
	shape._box(MAST + Vector3(0, 0.05, 0), Vector3(0.9, 0.1, 0.9), Shapes.WALL.darkened(0.12), 0.03)
	shape._turned([Vector2(0, 0.17), Vector2(0.34, 0.17), Vector2(0.37, 0.15), Vector2(0.37, 0.08)], Transform3D(Basis.IDENTITY, MAST), Shapes.WOOD)
	shape._coat = Shapes.PAINT
	for i in 4:
		var wide := 0.2 - i * 0.012
		shape._turned([Vector2(wide - 0.012, 0.17 + (i + 1) * 0.19), Vector2(wide, 0.17 + i * 0.19)], Transform3D(Basis.IDENTITY, MAST), [Shapes.RED, Shapes.CREAM][i % 2])
	return shape

## What turns on the mast, with its arm along +x.
static func _crane_arm() -> Shapes:
	var shape := Shapes.new()
	shape._coat = Shapes.WORN
	shape._box(Vector3(-0.06, 1.1, 0), Vector3(0.42, 0.34, 0.36), Shapes.GOLD, 0.03)
	shape._box(Vector3(-0.06, 1.29, 0), Vector3(0.5, 0.05, 0.44), Shapes.RED, 0.02)
	shape._coat = Shapes.PAINT
	shape._box(Vector3(0.155, 1.13, 0), Vector3(0.004, 0.16, 0.24), Shapes.GLASS, 0)
	for side in [-1, 1]:
		shape._box(Vector3(0, 1.13, side * 0.182), Vector3(0.2, 0.16, 0.004), Shapes.GLASS, 0)
		shape._box(Vector3(0.95, ARM_HEIGHT, side * 0.075), Vector3(3.1, 0.05, 0.035), Shapes.GOLD, 0.008)
	for i in 14:
		shape._box(Vector3(-0.5 + i * 0.22, ARM_HEIGHT, 0), Vector3(0.03, 0.035, 0.15), Shapes.GOLD, 0, Basis(Vector3.UP, 0.55 if i % 2 else -0.55))
	shape._box(Vector3(-0.06, 1.55, 0), Vector3(0.06, 0.5, 0.06), Shapes.GOLD, 0.01)
	for end in [Vector2(-0.52, 1.43), Vector2(1.7, 1.43)]:
		var from := Vector2(-0.06, 1.79)
		var middle: Vector2 = (from + end) / 2
		shape._box(Vector3(middle.x, middle.y, 0), Vector3(from.distance_to(end), 0.014, 0.014), Shapes.DARK, 0, Basis(Vector3.BACK, (end - from).angle()))
	shape._box(Vector3(-0.5, 1.36, 0), Vector3(0.22, 0.2, 0.26), Shapes.DARK, 0.02)
	shape._ball(Vector3(-0.06, 1.83, 0), 0.05, Shapes.SIGNAL_STOP, Shapes.LAMP)
	return shape

## Runs along the arm.
static func _trolley() -> Shapes:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	shape._box(Vector3(0, ARM_HEIGHT - 0.05, 0), Vector3(0.18, 0.07, 0.24), Shapes.DARK, 0.015)
	return shape

## One unit long, up from the origin.
static func _rope() -> Shapes:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	shape._box(Vector3(0, 0.5, 0), Vector3(0.022, 1, 0.022), Shapes.DARK, 0)
	return shape

## The origin is the point where a thing hangs.
static func _hook() -> Shapes:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	shape._ball(Vector3(0, 0.15, 0), 0.085, Shapes.RED)
	shape._turned([Vector2(0, 0.05), Vector2(0.1, 0.05), Vector2(0.12, 0.035), Vector2(0.12, 0), Vector2(0, 0)], Transform3D.IDENTITY, Shapes.STEEL)
	return shape

static func _whole_crane() -> ArrayMesh:
	var shape := _crane_base()
	var turn := Basis(Vector3.UP, -0.25)
	var hangs := MAST + turn * Vector3(1.3, 0.75, 0)
	_add(shape, _crane_arm(), Transform3D(turn, MAST))
	_add(shape, _trolley(), Transform3D(turn, MAST + turn * Vector3(1.3, 0, 0)))
	_add(shape, _rope(), Transform3D(Basis.from_scale(Vector3(1, ARM_HEIGHT - hangs.y, 1)), hangs))
	_add(shape, _hook(), Transform3D(turn, hangs))
	return shape._finish()

## Across the track, the line of a wall that is round at the top.
static func _arch(half: float, up: float) -> Array:
	var line := [Vector2(-half, 0)]
	for i in 13:
		line.append(Vector2(0, up) + Vector2.from_angle(PI - PI * i / 12) * half)
	return line + [Vector2(half, 0)]

## A wall between two lines with as many corners, and between two places along x. `low` is the color of its straight sides.
static func _shell(shape: Shapes, from: float, to: float, outer: Array, inner: Array, color: Color, low := color) -> void:
	for i in outer.size() - 1:
		for part in [[outer, 1, low if i in [0, outer.size() - 2] else color], [inner, -1, Shapes.DARK]]:
			var a: Vector2 = part[0][i]
			var b: Vector2 = part[0][i + 1]
			var normal := (b - a).orthogonal().normalized()
			if normal.dot((a + b) / 2 - Vector2(0, 0.4)) * part[1] < 0:
				normal = -normal
			shape._quad([Vector3(from, a.y, a.x), Vector3(to, a.y, a.x), Vector3(to, b.y, b.x), Vector3(from, b.y, b.x)], Vector3(0, normal.y, normal.x), part[2])
	for x in [from, to]:
		for i in outer.size() - 1:
			shape._quad([outer[i], outer[i + 1], inner[i + 1], inner[i]].map(func(at): return Vector3(x, at.y, at.x)), Vector3.LEFT if x == from else Vector3.RIGHT, color.darkened(0.1))

static func _add_moon(shape: Shapes, size: float, moon: Color, star: Color) -> void:
	shape._coat = Shapes.PAINT
	shape._turned([Vector2(0, 0.03), Vector2(size * 1.35, 0.03), Vector2(size * 1.45, 0.02), Vector2(size * 1.45, -0.02)], Transform3D.IDENTITY, NIGHT)
	shape._turned([Vector2(0, 0.036), Vector2(size, 0.036), Vector2(size, 0.02)], Transform3D(Basis.IDENTITY, Vector3(-size * 0.12, 0, 0)), moon)
	shape._turned([Vector2(0, 0.042), Vector2(size * 0.82, 0.042), Vector2(size * 0.82, 0.03)], Transform3D(Basis.IDENTITY, Vector3(size * 0.3, 0, 0)), NIGHT)
	for at in [Vector2(0.45, -0.3), Vector2(0.75, 0.25)]:
		shape._box(Vector3(at.x, 0, at.y) * size + Vector3(0, 0.046, 0), Vector3(size / 4, 0.006, size / 4), star, 0, Basis(Vector3.UP, PI / 4))

static func moon_pose() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, MOON_TURN), MOON_PLACE)

static func _shed() -> ArrayMesh:
	var shape := _with_track("shed")
	shape._coat = Shapes.PAINT
	_shell(shape, -0.42, 2.42, _arch(0.45, 0.6), _arch(0.3, 0.55), TEAL, Shapes.WALL)
	for x in [-0.45, 2.33]:
		_shell(shape, x, x + 0.12, _arch(0.485, 0.615), _arch(0.28, 0.54), Shapes.CREAM)
	for x in [0.15, 1.85]:
		_shell(shape, x, x + 0.06, _arch(0.47, 0.61), _arch(0.44, 0.6), Shapes.CREAM.darkened(0.1))
	for side in [-1, 1]:
		for x in [0.5, 1.0, 1.5]:
			shape._window(Vector3(x, 0.38, side * 0.45), Basis(Vector3.UP, 0.0 if side == 1 else PI))
	shape._coat = Shapes.PAINT
	shape._turned([Vector2(0, CHIMNEY.y), Vector2(0.09, CHIMNEY.y), Vector2(0.09, 1.24), Vector2(0.065, 1.23), Vector2(0.065, 0.9)], Transform3D(Basis.IDENTITY, Vector3(CHIMNEY.x, 0, CHIMNEY.z)), Shapes.RED)
	var moon := Shapes.new()
	_add_moon(moon, MOON_SIZE, MOON.darkened(0.25), SUDS.darkened(0.3))
	_add(shape, moon, moon_pose())
	return shape._finish()

## Hangs down from the origin.
static func _shutter() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	for i in 6:
		shape._box(Vector3(0, -0.06 - i * 0.123, 0), Vector3(0.05, 0.115, 0.6), Shapes.GREEN if i % 2 else Shapes.GREEN.lightened(0.15), 0.008)
	return shape._finish()

## The moon of a shed in which a train sleeps. It lies on the other one, is larger, has a bright rim, and needs no light.
static func _shining_moon() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	shape._turned([Vector2(0, 0.01), Vector2(MOON_SIZE * 1.95, 0.01), Vector2(MOON_SIZE * 1.95, 0)], Transform3D.IDENTITY, Color("ffe98c"))
	_add_moon(shape, MOON_SIZE * 1.2, Color("fff08a"), Color.WHITE)
	return shape._finish()

static func _drop_sign(shape: Shapes, at: Vector3, size: float) -> void:
	shape._coat = Shapes.PAINT
	shape._turned([Vector2(0, 0.03), Vector2(size * 1.4, 0.03), Vector2(size * 1.5, 0.02), Vector2(size * 1.5, -0.03)], Transform3D(Basis.IDENTITY, at), SUDS)
	var middle := at + Vector3(0, 0, size * 0.28)
	shape._turned([Vector2(0, 0.037), Vector2(size * 0.68, 0.037), Vector2(size * 0.68, 0.02)], Transform3D(Basis.IDENTITY, middle), WASH_BLUE)
	var corners := [Vector2(-0.655, -0.2), Vector2(0, -1.5), Vector2(0.655, -0.2)].map(func(corner): return shape._point(middle + Vector3(corner.x * size, 0.037, corner.y * size), Vector3.UP, WASH_BLUE, Vector2.ZERO))
	shape._three(corners[0], corners[1], corners[2])

## What of a wash does not move: a tray with water and foam on both sides of the track, and a beam with a water drop at each end.
static func _wash_frame() -> Shapes:
	var shape := _with_track("wash")
	for side in [-1, 1]:
		shape._coat = Shapes.PAINT
		shape._box(Vector3(1, 0.02, side * 0.345), Vector3(2.84, 0.04, 0.25), WASH_PALE, 0)
		for i in 9:
			shape._ball(Vector3(-0.1 + i * 0.275, 0.05, side * (0.3 + 0.09 * (i * 2 % 3) / 2)), 0.035 + 0.012 * (i % 3), SUDS, Shapes.STILL, 6)
		shape._coat = Shapes.WORN
		shape._box(Vector3(1, 0.06, side * 0.5), Vector3(2.96, 0.12, 0.07), SUDS, 0.025)
		for x in [-0.445, 2.445]:
			shape._box(Vector3(x, 0.06, side * 0.36), Vector3(0.07, 0.12, 0.25), SUDS, 0.025)
	for x in [-0.36, 2.36]:
		shape._coat = Shapes.WORN
		for side in [-1, 1]:
			shape._box(Vector3(x, 0.43, side * 0.45), Vector3(0.13, 0.86, 0.12), SUDS, 0.02)
		shape._box(Vector3(x, 0.86, 0), Vector3(0.16, 0.13, 1.06), WASH_BLUE, 0.03)
		_drop_sign(shape, Vector3(x, 0.96, 0), 0.13)
	return shape

## An upright brush around the origin, whose bristles lie in rings that are turned a little against each other.
static func _brush(color: Color) -> Shapes:
	const TIPS := 12
	const RINGS := 4
	const RADIUS := 0.23
	const FROM := 0.07
	const HEIGHT := 0.52
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	for ring in RINGS:
		var low := FROM + HEIGHT * ring / RINGS
		var high := FROM + HEIGHT * (ring + 1) / RINGS - 0.012
		var wide := RADIUS * (1.0 if ring in [1, 2] else 0.93)
		for i in TIPS:
			var turn := TAU * (i + ring * 0.35) / TIPS
			var tip := Vector2.from_angle(turn) * wide
			var left := Vector2.from_angle(turn - PI / TIPS) * RADIUS * 0.7
			var right := Vector2.from_angle(turn + PI / TIPS) * RADIUS * 0.7
			var paint := color.lightened(0.45) if i % 2 else color
			for side in [[left, tip, -1], [tip, right, 1]]:
				var out := Vector2.from_angle(turn + side[2] * 0.9)
				shape._quad([[side[0], low], [side[1], low], [side[1], high], [side[0], high]].map(func(at): return Vector3(at[0].x, at[1], at[0].y)), Vector3(out.x, 0.25, out.y).normalized(), paint)
			var top := [Vector2.ZERO, left, tip, right].map(func(at): return shape._point(Vector3(at.x, high, at.y), Vector3.UP, paint, Vector2.ZERO))
			shape._four(top)
	shape._coat = Shapes.BARE
	var end := FROM + HEIGHT
	shape._turned([Vector2(0, end + 0.05), Vector2(0.06, end + 0.05), Vector2(0.075, end + 0.035), Vector2(0.075, end - 0.03)], Transform3D.IDENTITY, Shapes.WOOD, 12)
	return shape

static func _whole_wash() -> ArrayMesh:
	var shape := _wash_frame()
	for i in BRUSHES.size():
		_add(shape, _brush(PINK if i < 2 else SUNNY), Transform3D(Basis.IDENTITY, BRUSHES[i]))
	return shape._finish()

static func bar_place(bar: int) -> Vector3:
	return Vector3(FIRST_BAR + bar * BAR_APART, 0, 0)

static func _chimes_frame() -> Shapes:
	var shape := _with_track("chimes")
	for side in [-1, 1]:
		shape._box(Vector3(1, 0.025, side * 0.345), Vector3(2.92, 0.05, 0.1), Shapes.WOOD.darkened(0.25), 0.012)
	return shape

## The track lies over its middle, so both ends are seen beside it, and a strip between the rails.
static func _bar(bar: int) -> Shapes:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	var end := 0.485 - 0.014 * bar
	var long := end - 0.235
	for side in [-1, 1]:
		shape._box(Vector3(0, 0.082, side * (0.235 + long / 2)), Vector3(0.27, 0.06, long), BARS[bar], 0.022)
		shape._turned([Vector2(0, 0.124), Vector2(0.018, 0.12), Vector2(0.024, 0.11)], Transform3D(Basis.IDENTITY, Vector3(0, 0, side * 0.345)), Shapes.CREAM, 8)
	shape._box(Vector3(0, 0.1, 0), Vector3(0.27, 0.016, 0.17), BARS[bar], 0)
	return shape

static func _whole_chimes() -> ArrayMesh:
	var shape := _chimes_frame()
	for bar in BARS.size():
		_add(shape, _bar(bar), Transform3D(Basis.IDENTITY, bar_place(bar)))
	return shape._finish()

## A note as in a music book, which faces +z.
static func _note(color: Color) -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	Shapes.Scenery._egg(shape, Vector3(-0.05, 0, 0), Vector3(0.085, 0.066, 0.04), color, 12)
	shape._box(Vector3(0.022, 0.15, 0), Vector3(0.026, 0.3, 0.03), color, 0.008)
	shape._box(Vector3(0.07, 0.262, 0), Vector3(0.12, 0.045, 0.03), color, 0.012, Basis(Vector3.BACK, -0.55))
	return shape._finish()

static func _drop() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	shape._turned([Vector2(0, 0.085), Vector2(0.03, 0), Vector2(0, -0.03)], Transform3D.IDENTITY, Color("3aa0ea"), 6)
	return shape._finish()

static func _bubble() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	shape._ball(Vector3.ZERO, 0.1, Color("a9dcff"), Shapes.STILL, 12)
	shape._ball(Vector3(-0.035, 0.07, -0.02), 0.028, Color.WHITE, Shapes.STILL, 6)
	return shape._finish()

static func soap() -> StandardMaterial3D:
	var material := Shapes.painted()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.1, 1.1, 1.1, 0.6)
	material.roughness = 0.1
	return material

## Lumps of foam on both sides of a car that is this high.
static func _foam(height: float) -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	for i in 22:
		var along := -0.37 + 0.74 * fposmod(i * 0.618, 1)
		var side := -1 if i % 2 else 1
		shape._ball(Vector3(along, height + 0.06 * sin(i * 2.3), side * (0.1 + 0.07 * fposmod(i * 0.37, 1))), 0.026 + 0.024 * fposmod(i * 0.73, 1), SUDS, Shapes.STILL, 7)
	return shape._finish()

static func _rescue_engine() -> ArrayMesh:
	var shape := Stock._shape(Stock.TANK_ENGINE, ORANGE)
	shape._coat = Shapes.PAINT
	for side in [-1, 1]:
		for i in 3:
			shape._box(Vector3(-0.03 + i * 0.08, 0.36, side * 0.177), Vector3(0.035, 0.2, 0.004), Shapes.CREAM, 0, Basis(Vector3.BACK, -0.5))
	shape._ball(Vector3(-0.2, 0.71, 0), 0.06, BLUE_LIGHT, Shapes.LAMP)
	return shape._finish()

static func _rescue_wagon() -> ArrayMesh:
	var shape := Stock._shape(Stock.FLAT, ORANGE)
	shape._coat = Shapes.BARE
	shape._turned([Vector2(0, 0.35), Vector2(0.15, 0.35), Vector2(0.16, 0.33), Vector2(0.16, 0.28)], Transform3D.IDENTITY, Shapes.WOOD)
	return shape._finish()

## What turns on that wagon, with its crane along +x.
static func _rescue_cab() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.WORN
	shape._box(Vector3(-0.08, 0.47, 0), Vector3(0.34, 0.24, 0.28), ORANGE, 0.03)
	shape._coat = Shapes.PAINT
	shape._box(Vector3(-0.08, 0.61, 0), Vector3(0.38, 0.04, 0.32), Shapes.CREAM, 0.015)
	for side in [-1, 1]:
		shape._box(Vector3(-0.06, 0.5, side * 0.142), Vector3(0.18, 0.1, 0.004), Shapes.GLASS, 0)
	return shape._finish()

static func _rescue_jib() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	var turn := Basis(Vector3.BACK, (JIB_TIP - JIB_FOOT).angle())
	var middle := (JIB_FOOT + JIB_TIP) / 2
	for side in [-1, 1]:
		shape._box(Vector3(middle.x, middle.y, side * 0.05), Vector3(JIB_TIP.distance_to(JIB_FOOT) + 0.08, 0.06, 0.035), Shapes.CREAM, 0.01, turn)
	for part in [0.2, 0.5, 0.8]:
		var at := JIB_FOOT.lerp(JIB_TIP, part)
		shape._box(Vector3(at.x, at.y, 0), Vector3(0.09, 0.062, 0.137), Shapes.RED, 0, turn)
	shape._turned([Vector2(0, 0.045), Vector2(0.05, 0.045), Vector2(0.05, -0.045), Vector2(0, -0.045)], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(JIB_TIP.x, JIB_TIP.y, 0)), Shapes.DARK)
	return shape._finish()

## A small star that lies toward the eye.
static func _sparkle() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2)
		var corners := [Vector3(0, 0, 0.025), Vector3(0.13, 0, 0), Vector3(0, 0, -0.025)].map(func(at): return shape._point(turn * at, Vector3.UP, Color("fff2b0"), Vector2.ZERO))
		shape._three(corners[0], corners[1], corners[2])
	return shape._finish()

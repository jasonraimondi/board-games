extends RefCounted

## The toys as meshes. One unit is one cell, y is up, and a car's front is at +x.

const Kinds := preload("res://kinds.gd")
const Scenery := preload("res://scenery.gd")
const Castle := preload("res://castle.gd")

const SUN := Vector3(0.55, -1, -0.4)
## Of the sun while it casts shadows.
const LIGHT := 0.5
## What is seen where no floor is drawn.
const ROOM := Color("8c5530")
const WOOD := Color("d6ab7e")
const ERASER := Color("ee7f8b")
const GROOVE := Color("966c43")
const SEAM := Color("7d5a35")
const DARK := Color("2b2624")
const FLOOR_PALE := Color("a96c40")
const FLOOR_DARK := Color("734426")
const STEEL := Color("c9c3b8")
const GOLD := Color("e0a51e")
const RED := Color("b8302a")
const BLUE := Color("2c5f9e")
const GREEN := Color("4c7a34")
const CREAM := Color("efe0bf")
const WALL := Color("dcb283")
const GLASS := Color("4f7390")
const DARK_GLASS := Color("33485a")
## Of a window at night.
const LAMPLIGHT := Color("ffd36b")
const ROAD := Color("5d5a58")
## Half the width of a street with its wooden sides, and of the paint on it.
const STREET_SIDE := 0.46
const STREET_HALF := 0.39
const STREET_HEIGHT := 0.036
## By name of a street's shape, the sides on which it goes on.
const STREETS := {"street": 5, "street_corner": 3, "street_tee": 7, "street_four": 15, "street_end": 1, "street_alone": 0}
## The same for a fence. The straight one is the toy "fence".
const FENCES := {"fence": 5, "fence_corner": 3, "fence_tee": 7, "fence_four": 15, "fence_end": 1}
## Half the width of a river, and across its bank half the width and height from the water to the floor.
const RIVER_HALF := 0.4
const RIVER_HEIGHT := 0.018
const BANK: Array[Vector2] = [Vector2(0.4, 0.018), Vector2(0.418, 0.03), Vector2(0.455, 0.03), Vector2(0.485, 0)]
const SHALLOW := 0.33
const TRAIN_COLORS := [Color("bf332d"), Color("2f66b0"), Color("3f9350"), Color("7148a8"),
	Color("ffc800"), Color("e68fb4"), Color("2fb0ae"), Color("4b4c55")]
## Across the track: distance from the middle and height.
const PROFILE: Array[Vector2] = [Vector2(-0.22, 0), Vector2(-0.22, 0.072), Vector2(-0.214, 0.09), Vector2(-0.2, 0.1),
	Vector2(-0.178, 0.1), Vector2(-0.17, 0.092), Vector2(-0.17, 0.06), Vector2(-0.13, 0.06), Vector2(-0.13, 0.092), Vector2(-0.122, 0.1),
	Vector2(0.122, 0.1), Vector2(0.13, 0.092), Vector2(0.13, 0.06), Vector2(0.17, 0.06), Vector2(0.17, 0.092), Vector2(0.178, 0.1),
	Vector2(0.2, 0.1), Vector2(0.214, 0.09), Vector2(0.22, 0.072), Vector2(0.22, 0)]
const RAIL_HEIGHT := 0.06
## The inner and outer distance of an outline from the middle of the track. It lies just above the track beside it.
const OUTLINE := Vector2(0.36, 0.46)
const OUTLINE_HEIGHT := 0.11
## A ring around an open end that is about to be joined.
const MARK := Color("ffd23f")
const JOINT_GAP := 0.012
const CURVE_PARTS := 14
## For each cell of a bridge.
const BRIDGE_PARTS := 8
## The deck of a turntable turns in a round tray.
const TRAY_RADIUS := 1.47
const DECK_HALF := 1.42
const TRAY := Color("6f8f86")
const WATER := Color("3f8fc4")
const FOAM := Color("a5d3e6")
const SHORE := Color("6d9a3e")
const SIGNAL_GO := Color("3fb34f")
const SIGNAL_STOP := Color("e0332b")
## How far the two halves of a drawbridge rise.
const LEAF_ANGLE := deg_to_rad(66)
## Where two tracks share wood, the wood of one fills the grooves of the other, so there the grooves are painted on top.
const GROOVE_ON_TOP := 0.103
const PAINT_ON_TOP := 0.106
## The second of two such tracks lies this much lower, or both would flicker.
const BELOW_OTHER := 0.002
## The painted line along the whole way that a switch is set to: half its width, and how far from both ends it stops.
const WAY := Color("2e8b4a")
const WAY_WIDTH := 0.085
const WAY_GAP := 0.08
## What the wood shader reads from UV2: paint, and how much of it is worn off.
const BARE := Vector2(0, 0)
const PAINT := Vector2(1, 0)
const WORN := Vector2(1, 1)
## How a part moves, which the wood shader reads from CUSTOM0 with the place about which it does. The numbers are those of the shader.
enum {STILL, SWAY, HEAD, NOD, TAIL, WAG, LEG, OTHER_LEG, WHEEL, ROCK, RIPPLE, DRIFT, FLAG, VANE, HAND, LAMP, ALARM, OTHER_ALARM, SEA, BIG_WHEEL, SMALL_WHEEL, REAR_WHEEL}
const ROUND := 0.035
## Of a trash bin.
const BIN_RIM := 0.45
const BIN_HEIGHT := 0.52
const BIN_STAVES := 14
const BIN_LID := Vector3(0.62, 0.16, 0.28)
const TURNED_PARTS := 20
const SMOOTH_ANGLE := 1.0
const COUPLING_HEIGHT := 0.2
## Turns the axis of a turned part from up to forward.
const ALONG := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
## The middle of a car's height, where a tap on it is judged.
const CAR_MIDDLE := 0.33
const WHEEL_RADIUS := 0.095
## Of the engine with wheels of its own. Their motions turn by 6/8 and 11/8 of the angle of the others. That angle begins anew after eight
## turns, so only eighths do not jump there.
const BIG_WHEEL_RADIUS := 0.125
const SMALL_WHEEL_RADIUS := 0.07
const ROCKS_ABOUT := Vector3(0, 0.1, 0)
## Where smoke comes out of an engine and of a house.
const FUNNEL := Vector3(0.23, 0.71, 0)
const CHIMNEY := Vector3(0.42, 1.1, -0.12)

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _places_on_wood := PackedVector2Array()
var _coats := PackedVector2Array()
## The coat of what is added next.
var _coat := BARE
var _motions := PackedFloat32Array()
## The motion of what is added next.
var _motion := [0.0, 0.0, 0.0, 0.0]

## The material of all toys. `is_varied` is for pieces that lie still: each gets its own part of the grain.
static func wood(is_varied := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://wood.gdshader")
	material.set_shader_parameter("grain", preload("res://grain.png"))
	material.set_shader_parameter("bare", WOOD)
	material.set_shader_parameter("is_varied", 1.0 if is_varied else 0.0)
	material.set_shader_parameter("water", Vector3(WATER.r, WATER.g, WATER.b))
	return material

## The light in the room, for what stands below a node. Returns the sun.
static func light(onto: Node) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3.ZERO, SUN)
	sun.light_color = Color("fff1dc")
	sun.light_energy = LIGHT
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_opacity = 0.75
	onto.add_child(sun)
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = ROOM
	around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.environment.ambient_light_color = Color("cfd8e6")
	around.environment.ambient_light_energy = 0.45
	onto.add_child(around)
	return sun

static func floorboards() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://floor.gdshader")
	material.set_shader_parameter("grain", preload("res://grain.png"))
	material.set_shader_parameter("pale", FLOOR_PALE)
	material.set_shader_parameter("dark", FLOOR_DARK)
	return material

## How a color looks on top of a toy, where the sun makes it brighter.
static func in_light(color: Color) -> Color:
	return Color(color.srgb_to_linear() * 1.5, 1).clamp().linear_to_srgb()

static func painted() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.75
	return material

static func pale() -> StandardMaterial3D:
	var material := painted()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.15, 1.15, 1.15, 0.6)
	return material

## The profile, swept along the path that the trains use.
static func track(kind: String) -> ArrayMesh:
	var shape := new()
	var length: float = Kinds.ALL[kind].length
	var parts := 1 if kind == "straight" else CURVE_PARTS
	var spots := range(parts + 1).map(func(i): return Kinds.spot(kind, Vector2i.ZERO, 0, lerpf(JOINT_GAP, length - JOINT_GAP, float(i) / parts)))
	shape._sweep(spots)
	shape._peg(spots.back())
	return shape._finish()

## Track through these spots, with the grain along it and closed ends.
func _sweep(spots: Array) -> void:
	var slopes := _slopes(PROFILE)
	var around := 0.0
	for side in PROFILE.size() - 1:
		var left := PROFILE[side]
		var right := PROFILE[side + 1]
		var is_groove := is_equal_approx(minf(left.y, right.y), RAIL_HEIGHT)
		var along := 0.0
		var first := _vertices.size()
		for i in spots.size():
			var spot: Transform2D = spots[i]
			if i > 0:
				along += spot.origin.distance_to(spots[i - 1].origin)
			for edge in 2:
				var corner: Vector2 = [left, right][edge]
				var slope: Vector2 = slopes[side][edge]
				var out := spot.y * slope.x
				var color := GROOVE if is_groove else WOOD.darkened(0.3) if corner.y == 0 else WOOD
				_point(_on(spot, corner), Vector3(out.x, slope.y, out.y), color, Vector2(along, around + edge * left.distance_to(right)))
		around += left.distance_to(right)
		for i in spots.size() - 1:
			var at := first + i * 2
			_four([at, at + 2, at + 3, at + 1])
		for end in [[spots[0], -1], [spots.back(), 1]]:
			var facing: Vector2 = end[0].x * end[1]
			_quad([_on(end[0], Vector2(left.x, 0)), _on(end[0], left), _on(end[0], right), _on(end[0], Vector2(right.x, 0))],
				Vector3(facing.x, 0, facing.y), WOOD.darkened(0.1))

## The outline of the peg that holds two pieces together, drawn on top of the piece at this end.
func _peg(end: Transform2D, height := 0.101) -> void:
	var line: Array[Vector2] = [Vector2(0, -0.03)]
	for i in 13:
		line.append(Vector2(-0.092, 0) + Vector2.from_angle(lerpf(-0.64, 0.64 - TAU, i / 12.0)) * 0.05)
	line.append(Vector2(0, 0.03))
	for i in line.size() - 1:
		var aside := (line[i + 1] - line[i]).normalized().orthogonal() * 0.006
		_quad([line[i] - aside, line[i + 1] - aside, line[i + 1] + aside, line[i] + aside].map(func(corner):
			return _on(Transform2D(end.x, end.y, end * Vector2(corner.x, 0)), Vector2(corner.y, height))), Vector3.UP, SEAM)

## A flat frame around a piece of track, wide enough to be seen around a finger.
static func outline(kind: String) -> ArrayMesh:
	var shape := new()
	var length: float = Kinds.ALL[kind].length
	var inner := OUTLINE.x
	var outer := OUTLINE.y
	var thick := outer - inner
	var parts := CURVE_PARTS + 2
	var spots := [0.0, thick]
	for i in range(1, CURVE_PARTS):
		spots.append(lerpf(thick, length - thick, float(i) / CURVE_PARTS))
	spots.append_array([length - thick, length])
	spots = spots.map(func(along): return Kinds.spot(kind, Vector2i.ZERO, 0, along))
	for part in parts:
		var bands := [[-outer, outer]] if part in [0, parts - 1] else [[-outer, -inner], [inner, outer]]
		for band in bands:
			var corners := [_on(spots[part], Vector2(band[0], OUTLINE_HEIGHT)), _on(spots[part + 1], Vector2(band[0], OUTLINE_HEIGHT)),
				_on(spots[part + 1], Vector2(band[1], OUTLINE_HEIGHT)), _on(spots[part], Vector2(band[1], OUTLINE_HEIGHT))]
			shape._quad(corners, Vector3.UP, Color.WHITE)
	return shape._finish()

## The mesh of a piece by its name: a kind, a switch that is set to another way than its first, as in "switch_left 1", an open gate as
## "gate 1", or "crossing".
static func piece(name: String) -> ArrayMesh:
	var kind := name.get_slice(" ", 0)
	if name == "gate 1":
		var open := new()
		Scenery.gate(open, Scenery.GATE_ANGLE)
		return open._finish()
	if Scenery.ALL.has(kind) or kind in Scenery.PARTS:
		var toy := new()
		Scenery.add(toy, kind)
		return toy._finish()
	match kind:
		"fence_corner", "fence_tee", "fence_four", "fence_end":
			var shape := new()
			Scenery.fence_around(shape, FENCES[kind])
			return shape._finish()
		"fence_link":
			var shape := new()
			Scenery.fence_link(shape)
			return shape._finish()
		"gate_posts":
			var shape := new()
			Scenery.gate_posts(shape)
			return shape._finish()
		"gate_leaf":
			var shape := new()
			Scenery.gate_leaf(shape)
			return shape._finish()
		"castle":
			return Castle.piece()
		"tree":
			return tree()
		"house":
			return house()
		"bridge", "long_bridge":
			return bridge(kind)
		"turntable", "drawbridge":
			var shape := new()
			for part in parts(kind, int(name.get_slice(" ", 1)) if " " in name else 0, 0):
				shape._add_part(part[0], part[1])
			return shape._finish()
		"tray", "deck", "banks", "leaf", "arm":
			var shape := new()
			shape._add_part(name, Transform3D.IDENTITY)
			return shape._finish()
		"crossing":
			var shape := new()
			var ways := [0, 1].map(func(turn): return [JOINT_GAP, 1 - JOINT_GAP].map(func(along): return Kinds.spot("straight", Vector2i.ZERO, turn, along)))
			shape._sweep_all(ways)
			return shape._finish()
		"cross":
			return cross()
		"end_stop":
			return end_stop()
		"tunnel":
			return tunnel()
		"road":
			return road()
		"level":
			return road(STREET_HALF, STREET_HEIGHT)
		"street", "street_corner", "street_tee", "street_four", "street_end", "street_alone":
			return street(STREETS[kind])
		"water":
			return water(int(name.get_slice(" ", 1)), int(name.get_slice(" ", 2))) if " " in name else harbor()
		"waves":
			var shape := new()
			shape._add_waves()
			return shape._finish()
		"planks":
			return planks(name.get_slice(" ", 1))
		"railing":
			return railing()
		"station":
			return station()
		"crane", "shed", "wash", "chimes":
			return load("res://rails.gd").piece(name)
		"switch_right", "switch_left", "switch_y", "switch_three":
			return _switch(kind, int(name.get_slice(" ", 1)) if " " in name else 0)
	return track(kind)

static func _switch(kind: String, way: int) -> ArrayMesh:
	var shape := new()
	shape._sweep_all(_all_spots(kind))
	shape._coat = PAINT
	shape._level(_band(_spots(kind, way, WAY_GAP, Kinds.paths[kind][way][3] - WAY_GAP), -WAY_WIDTH, WAY_WIDTH), PAINT_ON_TOP, WAY)
	return shape._finish()

## Along each path of a piece, with the gap at both ends.
static func _all_spots(kind: String) -> Array:
	return range(Kinds.paths[kind].size()).map(func(path): return _spots(kind, path, JOINT_GAP, Kinds.paths[kind][path][3] - JOINT_GAP))

static func _spots(kind: String, path: int, from: float, to: float) -> Array:
	var parts := 1 if Kinds.paths[kind][path][2] in ["straight", "across"] else CURVE_PARTS
	return range(parts + 1).map(func(i): return Kinds.spot(kind, Vector2i.ZERO, 0, lerpf(from, to, float(i) / parts), path))

## Tracks cut from one block of wood, whose grain runs along x.
func _sweep_all(tracks: Array) -> void:
	for i in tracks.size():
		var first := _vertices.size()
		_sweep(tracks[i])
		for vertex in range(first, _vertices.size()):
			_vertices[vertex].y -= BELOW_OTHER * i
	for i in _vertices.size():
		_places_on_wood[i] = _on_wood(_vertices[i], _normals[i])
	var half: float = PROFILE.back().x
	for i in tracks.size():
		for j in i:
			for shared in Geometry2D.intersect_polygons(_band(tracks[j], -half, half), _band(tracks[i], -half, half)):
				for spots in [tracks[j], tracks[i]]:
					for groove in [-0.15, 0.15]:
						for area in Geometry2D.intersect_polygons(_band(spots, groove - 0.02, groove + 0.02), shared):
							_level(area, GROOVE_ON_TOP, GROOVE)
	for spots in tracks:
		_peg(spots.back())

## The area along a path between two distances from its middle.
static func _band(spots: Array, left: float, right: float) -> PackedVector2Array:
	var back := spots.duplicate()
	back.reverse()
	return PackedVector2Array(spots.map(func(spot): return spot * Vector2(0, left)) + back.map(func(spot): return spot * Vector2(0, right)))

func _level(area: PackedVector2Array, height: float, color: Color) -> void:
	var first := _vertices.size()
	for place in area:
		var corner := Vector3(place.x - 0.5, height, place.y - 0.5)
		_point(corner, Vector3.UP, color, _on_wood(corner, Vector3.UP))
	var corners := Geometry2D.triangulate_polygon(area)
	for i in range(0, corners.size(), 3):
		_three(first + corners[i], first + corners[i + 1], first + corners[i + 2])

## Painted blocks fill its corners, so that it is seen to be one piece, unlike two straights that cross.
static func cross() -> ArrayMesh:
	var shape := new()
	shape._sweep_all(_all_spots("cross"))
	shape._coat = WORN
	for x in [-1, 1]:
		for z in [-1, 1]:
			shape._box(Vector3(x * 0.345, 0.04, z * 0.345), Vector3(0.25, 0.08, 0.25), RED, 0.02)
	return shape._finish()

## A train stops at the end of its path, just before the beam.
static func end_stop() -> ArrayMesh:
	var shape := new()
	shape._sweep(_spots("end_stop", 0, JOINT_GAP, 0.9))
	for side in [-1, 1]:
		shape._box(Vector3(0.26, 0.24, side * 0.14), Vector3(0.07, 0.34, 0.07), WOOD.darkened(0.2), 0.015)
		shape._box(Vector3(0.32, 0.2, side * 0.14), Vector3(0.05, 0.3, 0.05), WOOD.darkened(0.2), 0.01, Basis(Vector3.BACK, 0.6))
	shape._coat = PAINT
	shape._box(Vector3(0.235, 0.34, 0), Vector3(0.07, 0.15, 0.62), RED, 0.02)
	for z in [-0.18, 0.18]:
		shape._box(Vector3(0.235, 0.34, z), Vector3(0.076, 0.156, 0.1), CREAM, 0.02)
	shape._ball(Vector3(0.235, 0.45, 0), 0.05, SIGNAL_STOP, LAMP)
	return shape._finish()

## Two cells of a green hill with a rim at both openings.
static func tunnel() -> ArrayMesh:
	var shape := new()
	shape._sweep(_all_spots("tunnel")[0])
	shape._peg(_all_spots("tunnel")[0].back())
	shape._coat = PAINT
	shape._vault(-0.38, 1.38, 0.43, 0.49, GREEN)
	for x in [-0.49, 1.36]:
		shape._vault(x, x + 0.13, 0.46, 0.5, CREAM.darkened(0.12))
	for side in [-1, 1]:
		var foot := Vector3(0.5 + side * 0.4, 0.88, side * 0.1)
		shape._moves(SWAY, foot)
		for tier in [[0.04, 0.13, 0.17], [0.15, 0.1, 0.17]]:
			shape._turned([Vector2(0, tier[0] + tier[2]), Vector2(0.02, tier[0] + tier[2] - 0.01), Vector2(tier[1], tier[0] + 0.02), Vector2(tier[1] - 0.02, tier[0]), Vector2(0, tier[0])] as Array[Vector2],
				Transform3D(Basis.IDENTITY, foot), GREEN.darkened(0.25), 12)
	return shape._finish()

## A solid arch over the track, as wide as twice `half`. `up` is where it begins to bend.
func _vault(from: float, to: float, half: float, up: float, color: Color) -> void:
	var lines := []
	for size in [Vector2(half, up), Vector2(0.27, 0.51)]:
		var line: Array[Vector2] = [Vector2(-size.x, 0)]
		for i in 13:
			line.append(Vector2(0, size.y) + Vector2.from_angle(PI - PI * i / 12) * size.x)
		line.append(Vector2(size.x, 0))
		lines.append(line)
	for i in 2:
		var line: Array[Vector2] = lines[i]
		var slopes := _slopes(line)
		var paint := color if i == 0 else color.darkened(0.55)
		var facing := 1 if i == 0 else -1
		for part in line.size() - 1:
			var corners := []
			for corner in [[from, 0], [to, 0], [to, 1], [from, 1]]:
				var at := line[part + corner[1]]
				var slope: Vector2 = slopes[part][corner[1]] * facing
				corners.append(_point(Vector3(corner[0], at.y, at.x), Vector3(0, slope.y, slope.x), paint, Vector2(corner[0], (part + corner[1]) * 0.1)))
			_four(corners)
	for x in [from, to]:
		for part in lines[0].size() - 1:
			_quad([lines[0][part], lines[0][part + 1], lines[1][part + 1], lines[1][part]].map(func(at): return Vector3(x, at.y, at.x)),
				Vector3.LEFT if x == from else Vector3.RIGHT, color.darkened(0.1))

## The shape and the turn of a street that goes on at these sides.
static func street_of(arms: int) -> Array:
	return _shape_with(arms, STREETS)

static func fence_of(arms: int) -> Array:
	return _shape_with(arms, FENCES)

static func _shape_with(arms: int, shapes: Dictionary) -> Array:
	for name in shapes:
		for turn in 4:
			if (shapes[name] << turn | shapes[name] << turn >> 4) & 15 == arms:
				return [name, turn]
	return []

## Around the middle of a cell, the edge of a road that is this wide, rounded wherever it turns or ends. It is a little shorter than
## the cell, so that the pieces are seen.
static func _street_edge(arms: int, half: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	var sides := range(4).filter(func(heading): return arms & 1 << heading)
	if sides.is_empty():
		return PackedVector2Array(range(24).map(func(i): return Vector2.from_angle(i * TAU / 24) * half))
	for i in sides.size():
		var out := Vector2(Kinds.STEPS[sides[i]])
		var aside := out.rotated(PI / 2)
		var next: int = posmod(sides[(i + 1) % sides.size()] - sides[i] - 1, 4) + 1
		found.append_array([out * (0.5 - JOINT_GAP / 2) - aside * half, out * (0.5 - JOINT_GAP / 2) + aside * half])
		for part in range(1, 12) if next != 2 else []:
			var on := Vector2.from_angle(part / 12.0 * (PI if next == 4 else PI / 2))
			if next == 1:
				found.append((out + aside) / 2 - (aside * on.x + out * on.y) * (0.5 - half))
			elif next == 3:
				found.append((out - aside) / 2 + (aside * on.x - out * on.y) * (0.5 + half))
			else:
				found.append((aside * on.x - out * on.y) * half)
	return found

## A flat board with gray paint and a broken line in the middle.
static func street(arms: int) -> ArrayMesh:
	var shape := new()
	var place := func(at: Vector2, height: float) -> Vector3: return Vector3(at.x, height, at.y)
	var edge := _street_edge(arms, STREET_SIDE)
	for i in edge.size():
		var next := edge[(i + 1) % edge.size()]
		var out := (next - edge[i]).orthogonal().normalized()
		shape._quad([place.call(edge[i], 0), place.call(edge[i], STREET_HEIGHT), place.call(next, STREET_HEIGHT), place.call(next, 0)], Vector3(out.x, 0, out.y), WOOD.darkened(0.15))
	shape._level(Transform2D(0, Vector2.ONE / 2) * edge, STREET_HEIGHT, WOOD)
	shape._coat = PAINT
	shape._level(Transform2D(0, Vector2.ONE / 2) * _street_edge(arms, STREET_HALF), STREET_HEIGHT + 0.004, ROAD)
	for part in 2:
		var from := part * 0.5 + 0.125
		var line := []
		for i in 5:
			var along := from + i / 16.0
			if arms == STREETS.street:
				line.append(Transform2D(0, Vector2(along, 0.5)))
			elif arms == STREETS.street_corner:
				line.append(Transform2D((along - 1) * PI / 2, Vector2.ONE - Vector2.from_angle(along * PI / 2) * 0.5))
		if arms == STREETS.street_end and part == 1:
			line = [Transform2D(0, Vector2(0.625, 0.5)), Transform2D(0, Vector2(0.875, 0.5))]
		if line:
			shape._level(_band(line, -0.02, 0.02), STREET_HEIGHT + 0.008, CREAM)
	return shape._finish()

## The shape and the turn of water that goes on at these sides and around these corners, as Layout.shores() gives them.
static var _waters := {}

static func water_of(shores: Vector2i) -> Array:
	if not _waters.has(shores):
		var all := range(4).map(func(turn): return [_turned_back(shores.x, turn) * 16 + _turned_back(shores.y, turn), turn])
		var least: Array = all.min()
		_waters[shores] = ["water %d %d" % [least[0] / 16, least[0] % 16], least[1]]
	return _waters[shores]

static func _turned_back(bits: int, turn: int) -> int:
	return (bits >> turn | bits << (4 - turn)) & 15

static func water_shapes() -> Array:
	var found := {}
	for arms in 16:
		for corners in 16:
			if range(4).all(func(i): return not corners & 1 << i or arms & 1 << i and arms & 1 << (i + 1) % 4):
				found[water_of(Vector2i(arms, corners))[0]] = true
	return found.keys()

## The lines of the shore in a cell of water, this far from the middle of a river, or for a corner in the open its one point.
static func _shore_lines(arms: int, corners: int, half: float) -> Array:
	var sides := range(4).filter(func(heading): return arms & 1 << heading)
	if sides.is_empty():
		return [range(25).map(func(i): return Vector2.from_angle(i * TAU / 24) * half)]
	var found := []
	for i in sides.size():
		var out := Vector2(Kinds.STEPS[sides[i]])
		var aside := out.rotated(PI / 2)
		var next: int = posmod(sides[(i + 1) % sides.size()] - sides[i] - 1, 4) + 1
		if next == 1 and corners & 1 << sides[i]:
			found.append([(out + aside) / 2])
		elif next == 2:
			found.append([out / 2 + aside * half, -out / 2 + aside * half])
		else:
			var line := range(13).map(func(part):
				var on := Vector2.from_angle(part / 12.0 * (PI if next == 4 else PI / 2))
				if next == 1:
					return (out + aside) / 2 - (aside * on.x + out * on.y) * (0.5 - half)
				return (out - aside) / 2 + (aside * on.x - out * on.y) * (0.5 + half) if next == 3 else (aside * on.x - out * on.y) * half)
			found.append([out / 2 + aside * half] + line + [out / 2 - aside * half] if next == 4 else line)
	return found

## Blue paint between green banks. Where water goes on, the cell has no edge.
static func water(arms: int, corners: int) -> ArrayMesh:
	var shape := new()
	shape._add_water(arms, corners)
	return shape._finish()

func _add_water(arms: int, corners: int) -> void:
	_coat = PAINT
	_moves(SEA)
	var area := PackedVector2Array()
	for line in _shore_lines(arms, corners, RIVER_HALF):
		area.append_array(PackedVector2Array(line))
	if arms == 0:
		area.remove_at(area.size() - 1)
	_level(Transform2D(0, Vector2.ONE / 2) * area, RIVER_HEIGHT, WATER)
	_add_shore(arms, corners, Vector2(SHALLOW, RIVER_HEIGHT + 0.003), Vector2(RIVER_HALF, RIVER_HEIGHT + 0.003), WATER.lerp(FOAM, 0.35))
	for i in BANK.size() - 1:
		_add_shore(arms, corners, BANK[i], BANK[i + 1], SHORE)
	_moves(STILL)

func _add_shore(arms: int, corners: int, from: Vector2, to: Vector2, color: Color) -> void:
	var inner := _shore_lines(arms, corners, from.x)
	var outer := _shore_lines(arms, corners, to.x)
	for line in inner.size():
		for i in inner[line].size() - 1:
			var ends := [inner[line][i], inner[line][i + 1], outer[line][i + 1], outer[line][i]]
			var away: Vector2 = (ends[3] + ends[2] - ends[0] - ends[1]).normalized() * (from.y - to.y)
			_quad([Vector3(ends[0].x, from.y, ends[0].y), Vector3(ends[1].x, from.y, ends[1].y), Vector3(ends[2].x, to.y, ends[2].y), Vector3(ends[3].x, to.y, ends[3].y)],
				Vector3(away.x, to.x - from.x, away.y).normalized(), color)

func _add_waves() -> void:
	_coat = PAINT
	_moves(DRIFT)
	for wave in [Vector3(-0.1, -0.15, 0.2), Vector3(0.12, 0.13, 0.14)]:
		_box(Vector3(wave.x, RIVER_HEIGHT + 0.006, wave.y), Vector3(wave.z, 0.004, 0.026), FOAM, 0)
	_moves(STILL)

## A small pool with a boat, the picture of the tool for water.
static func harbor() -> ArrayMesh:
	var shape := new()
	shape._add_water(0, 0)
	shape._add_waves()
	var first := shape._vertices.size()
	Scenery.add(shape, "boat")
	for i in range(first, shape._vertices.size()):
		shape._vertices[i] *= 0.75
	return shape._finish()

## Below track that lies over water, with a post at both ends of each second one.
static func planks(kind: String) -> ArrayMesh:
	var shape := new()
	shape._coat = BARE
	for path in Kinds.paths[kind].size():
		var length: float = Kinds.paths[kind][path][3]
		var count := roundi(length * 4)
		for i in count:
			var spot := Kinds.spot(kind, Vector2i.ZERO, 0, (i + 0.5) * length / count, path)
			var turn := Basis(Vector3.UP, -spot.get_rotation())
			var middle := Vector3(spot.origin.x - 0.5, 0.045, spot.origin.y - 0.5)
			shape._box(middle, Vector3(0.13, 0.05, 0.7), WALL.darkened(0.2), 0.01, turn)
			for side in [-1, 1] if i % 2 == 0 else []:
				shape._box(middle + turn * Vector3(0, 0.03, side * 0.32), Vector3(0.09, 0.12, 0.09), GROOVE, 0.015, turn)
	return shape._finish()

## Foam behind a boat that sails.
static func wake() -> ArrayMesh:
	var shape := new()
	shape._coat = PAINT
	for side in [-1, 1]:
		shape._box(Vector3(-0.4, RIVER_HEIGHT + 0.008, side * 0.13), Vector3(0.24, 0.004, 0.03), FOAM, 0, Basis(Vector3.UP, side * 0.3))
		shape._box(Vector3(0.24, RIVER_HEIGHT + 0.008, side * 0.15), Vector3(0.2, 0.004, 0.022), FOAM, 0, Basis(Vector3.UP, side * 0.45))
	return shape._finish()

## At both sides of a straight road that goes over water.
static func railing() -> ArrayMesh:
	var shape := new()
	for side in [-1, 1]:
		shape._box(Vector3(0, 0.15, side * 0.43), Vector3(1, 0.035, 0.05), CREAM, 0.01)
		for x in [-0.33, 0, 0.33]:
			shape._box(Vector3(x, 0.08, side * 0.43), Vector3(0.05, 0.16, 0.05), WOOD.darkened(0.15), 0.01)
	return shape._finish()

## A road climbs to the track on both sides. The grooves stay open for the wheels. `wide` is half its width, and `low` the height at
## which it begins.
static func road(wide := 0.34, low := 0.015) -> ArrayMesh:
	var shape := new()
	shape._sweep(_all_spots("road")[0])
	shape._peg(_all_spots("road")[0].back())
	shape._coat = PAINT
	for band in [[-0.22, -0.172], [-0.122, 0.122], [0.172, 0.22]]:
		shape._level(PackedVector2Array([Vector2(0.5 - wide, 0.5 + band[0]), Vector2(0.5 + wide, 0.5 + band[0]), Vector2(0.5 + wide, 0.5 + band[1]), Vector2(0.5 - wide, 0.5 + band[1])]), PAINT_ON_TOP, ROAD)
	for side in [-1, 1]:
		var top: float = side * 0.22
		var foot: float = side * 0.49
		var facing := Vector3(0, 0.27, side * 0.09).normalized()
		shape._quad([Vector3(-wide, PAINT_ON_TOP, top), Vector3(wide, PAINT_ON_TOP, top), Vector3(wide, low, foot), Vector3(-wide, low, foot)], facing, ROAD)
		shape._quad([Vector3(-0.03, 0.09, side * 0.28), Vector3(0.03, 0.09, side * 0.28), Vector3(0.03, 0.053, side * 0.4), Vector3(-0.03, 0.053, side * 0.4)], facing, CREAM)
		for x in [-wide, wide]:
			shape._quad([Vector3(x, PAINT_ON_TOP, top), Vector3(x, low, foot), Vector3(x, 0, foot), Vector3(x, 0, top)], Vector3(signf(x), 0, 0), ROAD)
		var sign_at := Vector3(side * (wide + 0.07), 0, side * 0.38)
		shape._box(sign_at + Vector3(0, 0.27, 0), Vector3(0.045, 0.54, 0.045), CREAM, 0.01)
		for lean in [-1, 1]:
			shape._box(sign_at + Vector3(0, 0.5, side * 0.03), Vector3(0.25, 0.055, 0.03), RED, 0.01, Basis(Vector3.BACK, lean * PI / 4))
		shape._ball(sign_at + Vector3(-0.065, 0.34, 0.03), 0.045, SIGNAL_STOP.darkened(0.4), ALARM)
		shape._ball(sign_at + Vector3(0.065, 0.34, 0.03), 0.045, SIGNAL_STOP.darkened(0.4), OTHER_ALARM)
	shape._level(PackedVector2Array([Vector2(0.47, 0.42), Vector2(0.53, 0.42), Vector2(0.53, 0.58), Vector2(0.47, 0.58)]), PAINT_ON_TOP + 0.002, CREAM)
	return shape._finish()

## Three cells of track, as long as a train, with a platform and a small building beside them.
static func station() -> ArrayMesh:
	var shape := new()
	shape._sweep(_all_spots("station")[0])
	shape._peg(_all_spots("station")[0].back())
	shape._box(Vector3(1, 0.09, -0.88), Vector3(2.92, 0.18, 1.1), WALL.darkened(0.12))
	shape._coat = PAINT
	shape._box(Vector3(1, 0.183, -0.4), Vector3(2.8, 0.012, 0.07), CREAM, 0)
	shape._coat = BARE
	shape._box(Vector3(1, 0.41, -1.15), Vector3(1.5, 0.46, 0.44), WALL)
	for x in [0.52, 1.48]:
		shape._window(Vector3(x, 0.44, -0.93), Basis.IDENTITY)
	shape._coat = PAINT
	shape._box(Vector3(1, 0.36, -0.93), Vector3(0.24, 0.36, 0.02), BLUE, 0)
	for x in [0.3, 1.7]:
		shape._box(Vector3(x, 0.4, -0.66), Vector3(0.05, 0.46, 0.05), CREAM, 0.01)
	for x in [-0.15, 2.15]:
		shape._box(Vector3(x, 0.25, -0.95), Vector3(0.4, 0.05, 0.18), GREEN, 0.015)
		shape._box(Vector3(x, 0.21, -0.95), Vector3(0.3, 0.07, 0.1), DARK, 0.01)
	shape._coat = WORN
	shape._box(Vector3(1, 0.67, -1.0), Vector3(1.74, 0.07, 0.86), BLUE, 0.025)
	shape._coat = PAINT
	shape._box(Vector3(1, 0.8, -0.95), Vector3(0.34, 0.26, 0.14), CREAM, 0.03)
	var clock := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(1, 0.81, -0.88))
	shape._turned([Vector2(0, 0.02), Vector2(0.1, 0.02), Vector2(0.1, 0)], clock, DARK)
	shape._turned([Vector2(0, 0.026), Vector2(0.08, 0.026), Vector2(0.08, 0.02)], clock, Color.WHITE)
	shape._box(Vector3(1.022, 0.81, -0.85), Vector3(0.05, 0.018, 0.006), DARK, 0)
	shape._moves(HAND, Vector3(1, 0.81, -0.85))
	shape._box(Vector3(1, 0.838, -0.848), Vector3(0.018, 0.06, 0.006), DARK, 0)
	shape._moves(STILL)
	for x in [-0.36, 2.36]:
		shape._box(Vector3(x, 0.34, -0.52), Vector3(0.04, 0.34, 0.04), DARK, 0.01)
		shape._ball(Vector3(x, 0.55, -0.52), 0.06, GOLD, LAMP)
	return shape._finish()

## The parts of a turntable or a drawbridge, each with its place on the piece. `left` is the part of its way that it still has to go.
static func parts(kind: String, way: int, left: float) -> Array:
	if kind == "turntable":
		var middle := Vector3(1, 0, 0)
		return [["tray", Transform3D(Basis.IDENTITY, middle)], ["deck", Transform3D(Basis(Vector3.UP, (left - way) * PI / 2), middle)]]
	var open := 1 - left if way else left
	# The arms come down first, and go up last.
	var arm := Basis(Vector3.RIGHT, minf(1, open * 2.5) * PI / 2)
	var leaf := Basis(Vector3.BACK, maxf(0, (open - 0.3) / 0.7) * LEAF_ANGLE)
	var found := [["banks 1" if way else "banks", Transform3D.IDENTITY]]
	for half in [Transform3D.IDENTITY, Transform3D(Basis(Vector3.UP, PI), Vector3(2, 0, 0))]:
		found.append(["leaf", half * Transform3D(leaf, Vector3.ZERO)])
		found.append(["arm", half * Transform3D(arm, Vector3(-0.2, 0.3, -0.36))])
	return found

func _add_part(name: String, place: Transform3D) -> void:
	var first := _vertices.size()
	match name.get_slice(" ", 0):
		"tray":
			_add_tray()
		"deck":
			_add_deck()
		"banks":
			_add_banks(SIGNAL_STOP if " " in name else SIGNAL_GO)
		"leaf":
			_add_leaf()
		"arm":
			_add_arm()
	_coat = BARE
	for i in range(first, _vertices.size()):
		_vertices[i] = place * _vertices[i]
		_normals[i] = place.basis * _normals[i]

## Lower than the grooves, so that the wheels roll over its rim.
func _add_tray() -> void:
	_coat = PAINT
	_level(PackedVector2Array(range(48).map(func(i): return Vector2(0.5, 0.5) + Vector2.from_angle(i * TAU / 48) * 1.44)), 0.02, TRAY)
	_coat = BARE
	_turned([Vector2(TRAY_RADIUS - 0.05, 0.02), Vector2(TRAY_RADIUS - 0.05, 0.05), Vector2(TRAY_RADIUS, 0.05), Vector2(TRAY_RADIUS, 0)], Transform3D.IDENTITY, WOOD, 48)

func _add_deck() -> void:
	_sweep([-DECK_HALF, DECK_HALF].map(func(x): return Transform2D(0, Vector2(x + 0.5, 0.5))))
	_coat = PAINT
	for side in [-1, 1]:
		_box(Vector3(0, 0.055, side * 0.33), Vector3(2.66, 0.09, 0.22), RED, 0.02)
		for end in [-1, 1]:
			_level_arrow(Vector2(end * 1.0, side * 0.33), end)
		_ball(Vector3(side * 0.6, 0.12, side * 0.36), 0.05, GOLD, LAMP)

func _level_arrow(at: Vector2, facing: int) -> void:
	_level(PackedVector2Array([Vector2(0.16, 0), Vector2(-0.12, 0.085), Vector2(-0.12, -0.085)].map(func(corner): return at + corner * facing + Vector2(0.5, 0.5))), GROOVE_ON_TOP, CREAM)

## Both ends of a drawbridge with the water between them. The lamps are green while it is closed.
func _add_banks(lamp: Color) -> void:
	_coat = PAINT
	_box(Vector3(1, 0.012, 0), Vector3(1.96, 0.024, 0.96), WATER, 0)
	_moves(DRIFT)
	for wave in [Vector2(0.3, 0.36), Vector2(0.75, -0.38), Vector2(1.2, 0.4), Vector2(1.65, -0.36), Vector2(0.5, 0.05), Vector2(1.4, -0.05), Vector2(0.95, 0.12)]:
		_box(Vector3(wave.x, 0.026, wave.y), Vector3(0.22, 0.004, 0.03), FOAM, 0)
	_moves(STILL)
	for side in [-1, 1]:
		var x: float = 1 + side * 1.24
		_coat = BARE
		var ends := [1 + side * (1.5 - JOINT_GAP), 1 + side * 1.01]
		ends.sort()
		_sweep(ends.map(func(end): return Transform2D(0, Vector2(end + 0.5, 0.5))))
		_box(Vector3(x, 0.03, 0), Vector3(0.48, 0.06, 0.94), WALL.darkened(0.12), 0.015)
		_coat = PAINT
		for post in [[-0.36, 0.34], [0.36, 0.3]]:
			_box(Vector3(1 + side * 1.2, post[1] / 2, -side * -post[0]), Vector3(0.1, post[1], 0.1), CREAM, 0.015)
		_ball(Vector3(1 + side * 1.2, 0.38, -side * 0.36), 0.1, lamp, LAMP if lamp == SIGNAL_STOP else STILL, TURNED_PARTS)
	_coat = BARE
	_peg(Transform2D(0, Vector2(3 - JOINT_GAP, 0.5)))

## Its hinge is at the origin.
func _add_leaf() -> void:
	_sweep([0.0, 1 - JOINT_GAP / 2].map(func(x): return Transform2D(0, Vector2(x + 0.5, 0.5))))
	_quad([Vector3(0, 0.001, -0.22), Vector3(1, 0.001, -0.22), Vector3(1, 0.001, 0.22), Vector3(0, 0.001, 0.22)], Vector3.DOWN, WOOD.darkened(0.2))
	_coat = PAINT
	for side in [-1, 1]:
		_box(Vector3(0.5, 0.075, side * 0.255), Vector3(0.97, 0.12, 0.06), RED, 0.015)

## Points up from its hinge at the origin, with red and white stripes.
func _add_arm() -> void:
	_coat = PAINT
	for i in 5:
		_box(Vector3(0, 0.08 + i * 0.13, 0), Vector3(0.055, 0.13, 0.055), CREAM if i % 2 else RED, 0)

## Track that climbs on two solid ramps to a deck, which a train can pass below. Pillars hold a long deck between two tracks.
static func bridge(kind: String) -> ArrayMesh:
	var shape := new()
	var length: float = Kinds.ALL[kind].length
	var parts := roundi(length) * BRIDGE_PARTS
	var spots := range(parts + 1).map(func(i):
		return Kinds.spot(kind, Vector2i.ZERO, 0, clampf(length * i / parts, JOINT_GAP, length - JOINT_GAP)))
	shape._sweep(spots)
	shape._peg(spots.back(), PAINT_ON_TOP)
	shape._climb(kind)
	for number in Kinds.DECKS[kind].slice(1):
		shape._box(Vector3(number - 0.5, Kinds.BRIDGE_HEIGHT / 2, 0), Vector3(0.16, Kinds.BRIDGE_HEIGHT, 0.4), WOOD.darkened(0.1), 0.015)
	var half: float = PROFILE.back().x
	for i in parts:
		var from: float = spots[i].origin.x
		var to: float = spots[i + 1].origin.x
		if to <= Kinds.RAMP or from >= length - Kinds.RAMP:
			for side in [-half, half]:
				shape._quad([Vector3(from - 0.5, Kinds.height(kind, from), side), Vector3(to - 0.5, Kinds.height(kind, to), side),
					Vector3(to - 0.5, 0, side), Vector3(from - 0.5, 0, side)], Vector3(0, 0, signf(side)), WOOD)
	for wall in [[Kinds.RAMP, Vector3.RIGHT], [length - Kinds.RAMP, Vector3.LEFT]]:
		var x: float = wall[0] - 0.5
		shape._quad([Vector3(x, 0, -half), Vector3(x, Kinds.BRIDGE_HEIGHT, -half), Vector3(x, Kinds.BRIDGE_HEIGHT, half), Vector3(x, 0, half)], wall[1], WOOD.darkened(0.25))
	for end in [-1, 1]:
		shape._pennant(Vector3((length - 1) / 2 + end * (length / 2 - Kinds.RAMP), Kinds.BRIDGE_HEIGHT, end * 0.24), 0.42, 0.26, end, RED)
	return shape._finish()

## A pennant on a pole. `out` is the way along x that it points.
func _pennant(foot: Vector3, high: float, long: float, out: int, color: Color) -> void:
	_coat = PAINT
	_box(foot + Vector3(0, high / 2, 0), Vector3(0.03, high, 0.03), CREAM, 0)
	_moves(FLAG, foot)
	for i in 4:
		_box(foot + Vector3(out * long * (i + 0.5) / 4, high - 0.07, 0), Vector3(long / 4, 0.13 * (1 - i / 5.0), 0.012), color, 0)
	_moves(STILL)

func _ball(middle: Vector3, radius: float, color: Color, motion := STILL, parts := 10) -> void:
	_moves(motion, middle)
	var line: Array[Vector2] = []
	for i in 7:
		line.append(Vector2.from_angle(PI / 2 - PI * i / 6) * radius)
	_turned(line, Transform3D(Basis.IDENTITY, middle), color, parts)
	_moves(STILL)

## Bends level track up to the heights of a bridge.
func _climb(kind: String) -> void:
	for i in _vertices.size():
		var along := _vertices[i].x + 0.5
		var slope := (Kinds.height(kind, along + 0.01) - Kinds.height(kind, along - 0.01)) / 0.02
		_vertices[i].y += Kinds.height(kind, along)
		_normals[i] = Vector3(_normals[i].x - _normals[i].y * slope, _normals[i].y, _normals[i].z).normalized()

## A flat frame around the cells of a piece.
static func frame(kind: String) -> ArrayMesh:
	var shape := new()
	var cells: Array = Kinds.ALL[kind].cells
	for cell in cells:
		var middle: Vector2 = Vector2(cell) - (Kinds.ALL[kind].middle if Kinds.ALL[kind].ends.is_empty() else Vector2.ZERO)
		for step in Kinds.STEPS:
			if cell + step not in cells:
				var out := Vector2(step)
				var side := out.orthogonal() * 0.5
				var corners := [out * OUTLINE.x - side, out * OUTLINE.x + side, out * OUTLINE.y + side, out * OUTLINE.y - side]
				shape._quad(corners.map(func(corner): return Vector3(middle.x + corner.x, OUTLINE_HEIGHT, middle.y + corner.y)), Vector3.UP, Color.WHITE)
	return shape._finish()

## Only what shines at night, or null: windows in the color of lamps, and lamps in their own.
static func glow(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var motions: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0] if arrays[Mesh.ARRAY_CUSTOM0] else PackedFloat32Array()
	var has_glass := colors.has(GLASS) or colors.has(DARK_GLASS)
	if not has_glass and not motions.has(float(LAMP)):
		return null
	var shape := new()
	var numbers := {}
	for corner in arrays[Mesh.ARRAY_INDEX]:
		var is_lamp: bool = motions and motions[corner * 4] == LAMP
		if not is_lamp and colors[corner] != GLASS and colors[corner] != DARK_GLASS:
			continue
		if not numbers.has(corner):
			numbers[corner] = shape._point(arrays[Mesh.ARRAY_VERTEX][corner], arrays[Mesh.ARRAY_NORMAL][corner], colors[corner] if is_lamp else LAMPLIGHT, Vector2.ZERO)
		shape._indices.append(numbers[corner])
	return shape._finish() if shape._indices else null

## The head of a person with all that is on it, about its middle.
static func head(kind: String) -> ArrayMesh:
	var whole := new()
	Scenery.add(whole, kind)
	var shape := new()
	var numbers := {}
	for corner in whole._indices:
		if whole._motions[corner * 4] != float(HEAD):
			continue
		if not numbers.has(corner):
			var middle := Vector3(whole._motions[corner * 4 + 1], whole._motions[corner * 4 + 2], whole._motions[corner * 4 + 3])
			shape._coat = whole._coats[corner]
			shape._moves(HEAD)
			numbers[corner] = shape._point(whole._vertices[corner] - middle, whole._normals[corner], whole._colors[corner], whole._places_on_wood[corner])
		shape._indices.append(numbers[corner])
	return shape._finish()

## A person with a short body, who sits. Under the head, all is pressed together.
static func seated(kind: String) -> ArrayMesh:
	return seated_shape(kind)._finish()

static func seated_shape(kind: String) -> RefCounted:
	const BODY := 0.25
	const NECK_TO_HEAD := 0.085
	var shape := new()
	Scenery.add(shape, kind)
	var neck: float = range(0, shape._motions.size(), 4).filter(func(i): return shape._motions[i] == float(HEAD)).map(func(i): return shape._motions[i + 2])[0] - NECK_TO_HEAD
	var pressed := func(height: float) -> float: return height * BODY / neck if height < neck else height - neck + BODY
	for i in shape._vertices.size():
		shape._vertices[i].y = pressed.call(shape._vertices[i].y)
		shape._motions[i * 4 + 2] = pressed.call(shape._motions[i * 4 + 2])
	return shape

static func mark() -> ArrayMesh:
	var shape := new()
	for part in 32:
		var angles := [part, part + 1].map(func(i): return Vector2.from_angle(i * TAU / 32))
		var corners := [angles[0] * 0.3, angles[1] * 0.3, angles[1] * 0.46, angles[0] * 0.46]
		shape._quad(corners.map(func(corner): return Vector3(corner.x, 0, corner.y)), Vector3.UP, MARK)
	return shape._finish()

static func _on(spot: Transform2D, corner: Vector2) -> Vector3:
	var place := spot.origin + spot.y * corner.x - Vector2(0.5, 0.5)
	return Vector3(place.x, corner.y, place.y)

## The color of an engine under its boiler.
static func below(color: Color) -> Color:
	return color.darkened(0.2)

static func engine(color: Color) -> ArrayMesh:
	return engine_shape(color)._finish()

static func engine_shape(color: Color) -> RefCounted:
	var shape := new()
	shape._wheels()
	shape._moves(ROCK, Vector3(0, 0.1, 0))
	shape._holder(-0.415)
	shape._coat = WORN
	shape._box(Vector3(-0.02, 0.2, 0), Vector3(0.76, 0.1, 0.25), below(color))
	shape._box(Vector3(-0.23, 0.41, 0), Vector3(0.28, 0.36, 0.28), color)
	shape._box(Vector3(-0.23, 0.61, 0), Vector3(0.38, 0.07, 0.38), color, 0.03)
	shape._coat = PAINT
	shape._turned([Vector2(0, 0.35), Vector2(0.09, 0.35), Vector2(0.118, 0.338), Vector2(0.13, 0.31), Vector2(0.13, -0.1)], Transform3D(ALONG, Vector3(0, 0.37, 0)), color)
	shape._turned([Vector2(0, 0.71), Vector2(0.03, 0.71), Vector2(0.065, 0.7), Vector2(0.07, 0.68), Vector2(0.07, 0.655), Vector2(0.045, 0.63), Vector2(0.045, 0.45)],
		Transform3D(Basis.IDENTITY, Vector3(0.23, 0, 0)), DARK)
	shape._turned([Vector2(0, 0.555), Vector2(0.03, 0.548), Vector2(0.05, 0.525), Vector2(0.055, 0.48)], Transform3D(Basis.IDENTITY, Vector3(0.04, 0, 0)), GOLD)
	for side in [-1, 1]:
		for x in [-0.285, -0.175]:
			shape._box(Vector3(x, 0.46, side * 0.141), Vector3(0.085, 0.13, 0.004), DARK, 0)
	shape._box(Vector3(-0.371, 0.46, 0), Vector3(0.004, 0.13, 0.16), DARK, 0)
	shape._coat = BARE
	shape._turned([Vector2(0, 0.41), Vector2(0.045, 0.405), Vector2(0.075, 0.385), Vector2(0.08, 0.35)], Transform3D(ALONG, Vector3(0, 0.37, 0)), WOOD)
	return shape

static func wagon(color: Color) -> ArrayMesh:
	return wagon_shape(color)._finish()

static func wagon_shape(color: Color) -> RefCounted:
	var shape := new()
	shape._wheels()
	shape._moves(ROCK, Vector3(0, 0.1, 0))
	shape._holder(-0.395)
	shape._holder(0.395)
	shape._turned([Vector2(0.016, 0.47), Vector2(0.016, 0.4)], Transform3D(ALONG, Vector3(0, COUPLING_HEIGHT, 0)), DARK)
	var ball: Array[Vector2] = []
	for i in 7:
		ball.append(Vector2.from_angle(PI / 2 - PI * i / 6) * 0.042)
	shape._turned(ball, Transform3D(Basis.IDENTITY, Vector3(0.47, COUPLING_HEIGHT, 0)), STEEL)
	shape._coat = BARE
	shape._box(Vector3(0, 0.2, 0), Vector3(0.76, 0.08, 0.26), WOOD)
	shape._coat = WORN
	shape._box(Vector3(0, 0.38, 0), Vector3(0.72, 0.28, 0.3), color)
	shape._box(Vector3(0, 0.53, 0), Vector3(0.75, 0.06, 0.34), color)
	return shape

static func tree() -> ArrayMesh:
	var shape := new()
	shape._moves(SWAY)
	shape._turned([Vector2(0.07, 0.32), Vector2(0.055, 0.2), Vector2(0.075, 0.12), Vector2(0.11, 0.07), Vector2(0.12, 0.03), Vector2(0.11, 0)],
		Transform3D.IDENTITY, WOOD.darkened(0.2))
	shape._coat = PAINT
	for tier in [[0.3, 0.29, 0.4], [0.56, 0.235, 0.36], [0.8, 0.175, 0.38]]:
		var low: float = tier[0]
		var wide: float = tier[1]
		var high: float = tier[2]
		var line: Array[Vector2] = []
		for part in [[0, 1], [0.12, 0.98], [0.24, 0.86], [0.5, 0.55], [0.82, 0.29], [0.96, 0.18], [1, 0.1], [0.94, 0.03], [0.8, 0]]:
			line.append(Vector2(part[0] * wide, low + part[1] * high))
		shape._turned(line, Transform3D.IDENTITY, GREEN)
	return shape._finish()

## Two cells long, with a door and windows at the front and the back.
static func house() -> ArrayMesh:
	var shape := new()
	var half := Vector3(0.78, 0.66, 0.33)
	var pitch := deg_to_rad(38)
	var peak := half.y + half.z * tan(pitch)
	shape._box(Vector3(0, half.y / 2, 0), Vector3(half.x * 2, half.y, half.z * 2), WALL)
	for end in [-1, 1]:
		var corners := [Vector3(end * half.x, half.y - 0.03, -half.z), Vector3(end * half.x, peak, 0), Vector3(end * half.x, half.y - 0.03, half.z)]
		var first: int = shape._vertices.size()
		for corner in corners:
			shape._point(corner, Vector3(end, 0, 0), WALL, _on_wood(corner, Vector3.RIGHT))
		shape._three(first, first + 1, first + 2)
		shape._window(Vector3(end * half.x, 0.44, 0), Basis(Vector3.UP, end * PI / 2))
	var long := half.z / cos(pitch) + 0.09
	shape._coat = WORN
	for side in [-1, 1]:
		var turn := Basis(Vector3.RIGHT, side * pitch)
		shape._box(Vector3(0, peak + 0.05, 0) + turn * Vector3(0, 0, side * long / 2), Vector3(half.x * 2 + 0.2, 0.07, long), RED, 0.025, turn)
	shape._box(Vector3(0.42, peak + 0.04, -0.12), Vector3(0.16, 0.3, 0.16), RED.darkened(0.25))
	for side in [-1, 1]:
		var facing := Basis(Vector3.UP, 0.0 if side == 1 else PI)
		for x in [-0.46, 0.46]:
			shape._window(Vector3(x, 0.37, side * half.z), facing)
		shape._coat = PAINT
		shape._box(Vector3(0, 0.17, side * half.z), Vector3(0.24, 0.34, 0.02), BLUE, 0)
		shape._turned([Vector2(0, 0.01), Vector2(0.12, 0.01), Vector2(0.12, 0)], Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(0, 0.34, side * half.z)), BLUE)
		shape._box(Vector3(side * 0.07, 0.2, side * (half.z + 0.015)), Vector3(0.03, 0.03, 0.02), GOLD, 0)
	return shape._finish()

func _window(middle: Vector3, facing: Basis) -> void:
	_coat = PAINT
	_box(middle, Vector3(0.26, 0.26, 0.03), CREAM, 0, facing)
	for x in [-0.055, 0.055]:
		for y in [-0.055, 0.055]:
			_box(middle + facing * Vector3(x, y, 0.015), Vector3(0.09, 0.09, 0.006), GLASS, 0, facing)

## Its middle is at the origin, and its pink end points along +x.
static func eraser() -> ArrayMesh:
	var shape := new()
	shape._coat = PAINT
	shape._box(Vector3(0.34, -0.01, 0), Vector3(0.34, 0.22, 0.34), ERASER, 0.07)
	shape._box(Vector3(0.15, 0, 0), Vector3(0.1, 0.27, 0.4), WAY, 0.02)
	shape._coat = BARE
	shape._box(Vector3(-0.19, 0, 0), Vector3(0.64, 0.25, 0.37), WOOD, 0.05)
	return shape._finish()

## An open bucket of staves with two hoops, and its lid beside it. The middle of the floor of the bucket is at the origin.
static func bin() -> ArrayMesh:
	var shape := new()
	shape._turned([Vector2(0, 0.02), Vector2(BIN_RIM - 0.13, 0.02), Vector2(BIN_RIM - 0.1, BIN_HEIGHT - 0.12)], Transform3D.IDENTITY, DARK)
	for i in BIN_STAVES:
		var around := Basis(Vector3.UP, i * TAU / BIN_STAVES)
		var lean := Basis(Vector3.BACK, -0.17)
		shape._box(around * Vector3(BIN_RIM - 0.06, BIN_HEIGHT / 2, 0), Vector3(0.06, BIN_HEIGHT, 0.2), WOOD if i % 2 else WALL, 0.02, around * lean)
	shape._coat = PAINT
	for height in [0.14, 0.4]:
		var out: float = BIN_RIM - 0.06 + (height - BIN_HEIGHT / 2) * 0.17
		shape._turned([Vector2(out + 0.03, height + 0.035), Vector2(out + 0.055, height + 0.03), Vector2(out + 0.045, height - 0.03), Vector2(out + 0.02, height - 0.035)], Transform3D.IDENTITY, RED)
	var lid := Transform3D(Basis(Vector3.BACK, -0.5), BIN_LID)
	shape._coat = BARE
	shape._turned([Vector2(0, 0.05), Vector2(0.24, 0.05), Vector2(0.27, 0.03), Vector2(0.27, -0.02)], lid, WOOD)
	shape._coat = PAINT
	shape._ball(lid * Vector3(0, 0.1, 0), 0.07, RED)
	return shape._finish()

## Of a drawer. It stands on the origin.
static func knob() -> ArrayMesh:
	var shape := new()
	shape._ball(Vector3(0, 0.07, 0), 0.085, WOOD.lightened(0.3))
	return shape._finish()

static func box(size: Vector3, color: Color) -> ArrayMesh:
	var shape := new()
	shape._box(Vector3(0, size.y / 2, 0), size, color)
	return shape._finish()

func _wheels() -> void:
	_coat = PAINT
	for x in [-0.25, 0.25]:
		for side in [-1, 1]:
			var place := Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(x, RAIL_HEIGHT + WHEEL_RADIUS, side * 0.15))
			_moves(WHEEL, place.origin)
			_turned([Vector2(0.03, 0.014), Vector2(0.06, 0.014), Vector2(0.068, 0.02), Vector2(0.086, 0.017), Vector2(0.095, 0.006), Vector2(0.095, -0.018)], place, DARK, 14)
			_turned([Vector2(0, 0.032), Vector2(0.022, 0.028), Vector2(0.034, 0.014)], place, STEEL, 10)
			_box(place * Vector3(0, 0.018, 0), Vector3(0.15, 0.01, 0.026), STEEL, 0, place.basis)
	_moves(STILL)

## Holds the magnet of a coupling.
func _holder(x: float) -> void:
	_coat = PAINT
	_box(Vector3(x, COUPLING_HEIGHT, 0), Vector3(0.05, 0.08, 0.1), DARK, 0.015)

## A block with rounded edges, on which paint wears off if the coat says so.
func _box(middle: Vector3, size: Vector3, color: Color, rounding := ROUND, turn := Basis.IDENTITY) -> void:
	var half := size / 2
	rounding = minf(rounding, half[half.min_axis_index()] * 0.9)
	var coat := _coat
	var found := {}
	for signs in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1)]:
		for toward in [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 0, 1), Vector3.ONE]:
			if rounding == 0 and toward.length_squared() > 1:
				continue
			var normal: Vector3 = (toward * signs).normalized()
			var place: Vector3 = signs * (half - Vector3.ONE * rounding) + normal * rounding
			_coat = coat if toward.length_squared() > 1 else Vector2(coat.x, 0)
			found[[signs, toward]] = _point(middle + turn * place, turn * normal, color, _on_wood(middle + place, normal))
	_coat = coat
	for axis in 3:
		var one := Vector3.ZERO
		one[axis] = 1
		var next := Vector3.ZERO
		next[(axis + 1) % 3] = 1
		var last := Vector3.ZERO
		last[(axis + 2) % 3] = 1
		for side in [-1, 1]:
			_four([next + last, last - next, -next - last, next - last].map(func(corner): return found[[corner + one * side, one]]))
			for other in [-1, 1]:
				if rounding > 0:
					var edge: Vector3 = next * side + last * other
					for toward in [next, last]:
						_four([found[[edge + one, toward]], found[[edge - one, toward]], found[[edge - one, next + last]], found[[edge + one, next + last]]])
	if rounding > 0:
		for key in found:
			if key[1] == Vector3.ONE:
				var ring := [Vector3.RIGHT, Vector3(1, 1, 0), Vector3.UP, Vector3(0, 1, 1), Vector3.BACK, Vector3(1, 0, 1)]
				for i in 6:
					_three(found[key], found[[key[0], ring[i]]], found[[key[0], ring[(i + 1) % 6]]])

## Turned on a lathe: the line gives radius and height from the top down, and `place` puts its axis, up, where it belongs.
func _turned(line: Array[Vector2], place: Transform3D, color: Color, parts := TURNED_PARTS) -> void:
	var slopes := _slopes(line)
	for part in line.size() - 1:
		var first := _vertices.size()
		for i in parts + 1:
			var out := Vector2.from_angle(i * TAU / parts)
			for edge in 2:
				var corner := line[part + edge]
				var slope: Vector2 = slopes[part][edge]
				_point(place * Vector3(out.x * corner.x, corner.y, out.y * corner.x), place.basis * Vector3(out.x * slope.x, slope.y, out.y * slope.x), color,
					Vector2(corner.y, i * 0.6 / parts) + Vector2(place.origin.x, place.origin.z))
		for i in parts:
			var at := first + i * 2
			_four([at, at + 1, at + 3, at + 2])

## The normals at both ends of each part of a line. Parts that meet at a small angle look like one curve, in which the longer part
## keeps its own direction.
static func _slopes(line: Array[Vector2]) -> Array:
	var own := range(line.size() - 1).map(func(i): return -(line[i + 1] - line[i]).orthogonal())
	var found := []
	for i in own.size():
		var ends := []
		for beside in [i - 1, i + 1]:
			var normal: Vector2 = own[i] * own[i].length()
			if beside >= 0 and beside < own.size() and absf(own[i].angle_to(own[beside])) < SMOOTH_ANGLE:
				normal += own[beside] * own[beside].length()
			ends.append(normal.normalized())
		found.append(ends)
	return found

## Where a point of a block lies on the wood that it was cut from.
static func _on_wood(place: Vector3, normal: Vector3) -> Vector2:
	return Vector2(place.y, place.z) if absf(normal.x) > 0.8 else Vector2(place.x, place.z + place.y * 0.7)

func _moves(motion: int, about := Vector3.ZERO) -> void:
	_motion = [float(motion), about.x, about.y, about.z]

func _point(place: Vector3, normal: Vector3, color: Color, on_wood: Vector2) -> int:
	_vertices.append(place)
	_normals.append(normal)
	_colors.append(color)
	_places_on_wood.append(on_wood)
	_coats.append(_coat)
	_motions.append_array(_motion)
	return _vertices.size() - 1

func _four(at: Array) -> void:
	_three(at[0], at[1], at[2])
	_three(at[0], at[2], at[3])

## The front of a triangle is the side on which its corners run clockwise.
func _three(a: int, b: int, c: int) -> void:
	var facing := (_vertices[b] - _vertices[a]).cross(_vertices[c] - _vertices[a])
	if facing.length_squared() < 1e-14:
		return
	var is_clockwise := facing.dot(_normals[a] + _normals[b] + _normals[c]) < 0
	_indices.append_array([a, b, c] if is_clockwise else [a, c, b])

func _quad(corners: Array, normal: Vector3, color: Color) -> void:
	_four(corners.map(func(corner): return _point(corner, normal, color, _on_wood(corner, normal))))

## The same shape in other colors, by the old color. It costs much less than a new shape.
func painted_anew(colors: Dictionary) -> ArrayMesh:
	var before := _colors.duplicate()
	for i in _colors.size():
		if colors.has(before[i]):
			_colors[i] = colors[before[i]]
	var mesh := _finish()
	_colors = before
	return mesh

func _finish() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _places_on_wood
	arrays[Mesh.ARRAY_TEX_UV2] = _coats
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	# Without it, the shader reads a 0, which is a part that stays still.
	var has_motion := range(0, _motions.size(), 4).any(func(i): return _motions[i])
	if has_motion:
		arrays[Mesh.ARRAY_CUSTOM0] = _motions
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if has_motion else 0)
	return mesh

extends RefCounted

## The toys as meshes. One unit is one cell, y is up, and a car's front is at +x.

const Kinds := preload("res://kinds.gd")

const WOOD := Color("dcb074")
const GROOVE := Color("a5743c")
const DARK := Color("3b3330")
const STEEL := Color("c9c3b8")
const GOLD := Color("e0a51e")
const TRAIN_COLORS := [Color("c8322b"), Color("2f6db5"), Color("3f8f5a"), Color("6a4aa0"),
	Color("e8792b"), Color("e58fb0"), Color("2fb3b0"), Color("55565e")]
## Across the track: distance from the middle and height.
const PROFILE: Array[Vector2] = [Vector2(-0.22, 0), Vector2(-0.22, 0.08), Vector2(-0.205, 0.1), Vector2(-0.175, 0.1), Vector2(-0.17, 0.06),
	Vector2(-0.13, 0.06), Vector2(-0.125, 0.1), Vector2(0.125, 0.1), Vector2(0.13, 0.06), Vector2(0.17, 0.06), Vector2(0.175, 0.1),
	Vector2(0.205, 0.1), Vector2(0.22, 0.08), Vector2(0.22, 0)]
const RAIL_HEIGHT := 0.06
## The inner and outer distance of an outline from the middle of the track. It lies just above the track beside it.
const OUTLINE := Vector2(0.36, 0.46)
const OUTLINE_HEIGHT := 0.11
## A ring around an open end that is about to be joined.
const MARK := Color("ffd23f")
const JOINT_GAP := 0.012
const CURVE_PARTS := 14
## The middle of a car's height, where a tap on it is judged.
const CAR_MIDDLE := 0.33

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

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
	for side in PROFILE.size() - 1:
		var left := PROFILE[side]
		var right := PROFILE[side + 1]
		var color := GROOVE if minf(left.y, right.y) == RAIL_HEIGHT else WOOD
		var across := (right - left).normalized()
		for part in parts:
			var from: Transform2D = spots[part]
			var to: Transform2D = spots[part + 1]
			var out: Vector2 = -(from.y + to.y).normalized() * across.y
			shape._quad([_on(from, left), _on(to, left), _on(to, right), _on(from, right)], Vector3(out.x, across.x, out.y), color)
		for end in [[spots[0], -1], [spots[parts], 1]]:
			var facing: Vector2 = end[0].x * end[1]
			shape._quad([_on(end[0], Vector2(left.x, 0)), _on(end[0], left), _on(end[0], right), _on(end[0], Vector2(right.x, 0))],
				Vector3(facing.x, 0, facing.y), WOOD)
	return shape._finish()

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

static func engine(color: Color) -> ArrayMesh:
	var shape := new()
	shape._wheels()
	shape._box(Vector3(0, 0.2, 0), Vector3(0.8, 0.1, 0.26), color.darkened(0.25))
	shape._lying(Vector3(0.13, 0.36, 0), 0.13, 0.46, color)
	shape._lying(Vector3(0.38, 0.36, 0), 0.09, 0.05, WOOD)
	shape._rod(Vector3(0.24, 0.53, 0), 0.055, 0.16, DARK)
	shape._rod(Vector3(0.05, 0.5, 0), 0.05, 0.08, GOLD)
	shape._box(Vector3(-0.23, 0.42, 0), Vector3(0.28, 0.34, 0.28), color)
	shape._box(Vector3(-0.23, 0.43, 0.141), Vector3(0.16, 0.13, 0.005), DARK)
	shape._box(Vector3(-0.23, 0.43, -0.141), Vector3(0.16, 0.13, 0.005), DARK)
	shape._box(Vector3(-0.23, 0.61, 0), Vector3(0.36, 0.05, 0.36), color.lightened(0.12))
	return shape._finish()

static func wagon(color: Color) -> ArrayMesh:
	var shape := new()
	shape._wheels()
	shape._box(Vector3(0, 0.2, 0), Vector3(0.76, 0.1, 0.26), WOOD)
	shape._box(Vector3(0, 0.38, 0), Vector3(0.7, 0.26, 0.3), color)
	shape._box(Vector3(0, 0.525, 0), Vector3(0.64, 0.03, 0.24), color.lightened(0.15))
	shape._lying(Vector3(0.43, 0.2, 0), 0.035, 0.14, STEEL)
	return shape._finish()

static func tree() -> ArrayMesh:
	var shape := new()
	shape._rod(Vector3(0, 0.1, 0), 0.06, 0.2, GROOVE)
	for part in 3:
		shape._cone(Vector3(0, 0.32 + part * 0.2, 0), 0.25 - part * 0.06, 0.3, Color("3f7d46").lightened(part * 0.08))
	return shape._finish()

static func box(size: Vector3, color: Color) -> ArrayMesh:
	var shape := new()
	shape._box(Vector3(0, size.y / 2, 0), size, color)
	return shape._finish()

func _wheels() -> void:
	for x in [-0.25, 0.25]:
		for side in [-1, 1]:
			_add(_cylinder(0.09, 0.09, 0.036), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, RAIL_HEIGHT + 0.09, side * 0.15)), DARK)
			_add(_cylinder(0.03, 0.03, 0.05), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, RAIL_HEIGHT + 0.09, side * 0.15)), STEEL)

func _box(middle: Vector3, size: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, Transform3D(Basis.IDENTITY, middle), color)

func _rod(middle: Vector3, radius: float, length: float, color: Color) -> void:
	_add(_cylinder(radius, radius, length), Transform3D(Basis.IDENTITY, middle), color)

func _lying(middle: Vector3, radius: float, length: float, color: Color) -> void:
	_add(_cylinder(radius, radius, length), Transform3D(Basis(Vector3.BACK, PI / 2), middle), color)

func _cone(middle: Vector3, radius: float, length: float, color: Color) -> void:
	_add(_cylinder(0, radius, length), Transform3D(Basis.IDENTITY, middle), color)

static func _cylinder(top: float, bottom: float, length: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = length
	mesh.radial_segments = 16
	mesh.rings = 0
	return mesh

func _add(mesh: PrimitiveMesh, place: Transform3D, color: Color) -> void:
	var arrays := mesh.get_mesh_arrays()
	var first := _vertices.size()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		_vertices.append(place * arrays[Mesh.ARRAY_VERTEX][i])
		_normals.append(place.basis * arrays[Mesh.ARRAY_NORMAL][i])
		_colors.append(color)
	for index in arrays[Mesh.ARRAY_INDEX]:
		_indices.append(first + index)

func _quad(corners: Array, normal: Vector3, color: Color) -> void:
	var first := _vertices.size()
	for corner in corners:
		_vertices.append(corner)
		_normals.append(normal)
		_colors.append(color)
	# The front of a triangle is the side on which its corners run clockwise.
	var is_clockwise: bool = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) < 0
	for i in [0, 1, 2, 0, 2, 3] if is_clockwise else [0, 2, 1, 0, 3, 2]:
		_indices.append(first + i)

func _finish() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

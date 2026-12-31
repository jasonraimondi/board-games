extends SceneTree

## The meshes and colors of the toys. How they look is for tests/wood_pictures.gd.

const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")

## A difference in OKLab. 0.02 can just be seen side by side.
const CLEAR := 0.1

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	var toys := {"engine": Shapes.engine(Color.RED), "wagon": Shapes.wagon(Color.RED), "tree": Shapes.tree(), "house": Shapes.house(),
		"straight": Shapes.track("straight"), "curve": Shapes.track("curve"), "bend_left": Shapes.track("bend_left")}
	for piece in ["switch_right", "switch_left 1", "switch_y 1", "switch_three 2", "crossing", "cross", "end_stop", "tunnel", "road", "station", "bridge", "long_bridge", "turntable", "turntable 1", "drawbridge", "drawbridge 1"]:
		toys[piece] = Shapes.piece(piece)
	for kind in Stock.NAMES.size():
		toys[Stock.NAMES[kind]] = Stock.mesh(kind, Color.BLUE)
	for toy in toys:
		_check_mesh(toys[toy], toy)
	_check_place(toys.tree, Vector2(0.5, 0.5), "a tree")
	_check_place(toys.house, Vector2(1, 0.5), "a house")
	for piece in ["straight", "switch_right", "crossing"]:
		_check_groove(toys[piece], piece)
	_check_colors()
	check.finish(self, "Wood")

func _check_mesh(mesh: ArrayMesh, title: String) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var is_unit := true
	for normal in normals:
		is_unit = is_unit and absf(normal.length() - 1) < 0.01
	check.yes(is_unit, "%s: every normal has length 1" % title)
	var outward := 0.0
	for i in range(0, indices.size(), 3):
		outward -= places[indices[i]].dot(places[indices[i + 1]].cross(places[indices[i + 2]])) / 6
	check.yes(outward > 0, "%s: its faces look outward" % title)

func _check_place(mesh: ArrayMesh, half: Vector2, title: String) -> void:
	var bounds := mesh.get_aabb()
	check.yes(absf(bounds.position.y) < 0.001, "%s stands on the floor" % title)
	check.yes(bounds.position.x >= -half.x and bounds.end.x <= half.x and bounds.position.z >= -half.y and bounds.end.z <= half.y, "%s stays in its cells" % title)

func _check_groove(mesh: ArrayMesh, title: String) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for wanted in [["the grooves", Shapes.RAIL_HEIGHT, Shapes.GROOVE], ["the top", 0.1, Shapes.WOOD]]:
		var found := range(places.size()).filter(func(i): return absf(places[i].y - wanted[1]) < 0.0001 and normals[i].y > 0.99)
		check.yes(found.size() >= 8 and found.all(func(i): return _distance(colors[i], wanted[2]) < 0.01), "%s of the %s have their own color" % [wanted[0], title])

func _check_colors() -> void:
	var others := {"the floor": Shapes.FLOOR_PALE.lerp(Shapes.FLOOR_DARK, 0.4), "the track": Shapes.WOOD}
	for i in Shapes.TRAIN_COLORS.size():
		others["train %d" % i] = Shapes.TRAIN_COLORS[i]
	var titles := others.keys()
	for i in titles.size():
		for j in i:
			var distance := _distance(others[titles[i]], others[titles[j]])
			check.yes(distance > CLEAR, "%s and %s differ clearly: %.3f" % [titles[i], titles[j], distance])

static func _distance(one: Color, other: Color) -> float:
	return _oklab(one).distance_to(_oklab(other))

static func _oklab(color: Color) -> Vector3:
	var c := color.srgb_to_linear()
	var l := pow(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b, 1 / 3.0)
	var m := pow(0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b, 1 / 3.0)
	var s := pow(0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b, 1 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.0782717662 * m - 0.8086757660 * s)

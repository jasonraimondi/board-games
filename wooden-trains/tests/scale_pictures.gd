extends SceneTree

## A study, which changes nothing in the game: opens a window and saves pictures of one table with the toys in other sizes to a folder.

const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")

const PEOPLE := ["farmer", "conductor", "girl"]
## The length of each toy in cells, and the height of a person. One cell is 10 m if a train car of 0.82 cells is 8.2 m long. The rest
## keeps its size.
const SIZES := {
	"now": {},
	"strict": {"horse": 0.24, "cow": 0.25, "pig": 0.15, "sheep": 0.13, "dog": 0.1, "duck": 0.06, "farmer": 0.18, "conductor": 0.18, "girl": 0.13,
		"car": 0.43, "house": 1.1, "bush": 0.25},
	"toy-small": {"horse": 0.37, "cow": 0.36, "pig": 0.27, "sheep": 0.26, "dog": 0.22, "duck": 0.17, "farmer": 0.31, "conductor": 0.32, "girl": 0.24,
		"car": 0.48, "house": 1.4, "bush": 0.45},
	"toy-large": {"horse": 0.44, "cow": 0.43, "pig": 0.35, "sheep": 0.34, "dog": 0.3, "duck": 0.25, "farmer": 0.42, "conductor": 0.43, "girl": 0.34,
		"car": 0.48, "bush": 0.6},
}
## Fences stay as long as their cell, so that they still join.
const FENCES := {"now": Vector3.ONE, "strict": Vector3(1, 0.26, 0.5), "toy-small": Vector3(1, 0.45, 0.7), "toy-large": Vector3(1, 0.65, 0.85)}

var folder := ""
var main: Node2D
var usual := {}

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://scale-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return 1000
	root.add_child(main)
	main.set_process(false)
	for kind in SIZES.strict.keys() + ["fence"]:
		usual[kind] = main.view._track[kind].multimesh.mesh
	_table()
	for title in SIZES:
		_resize(title)
		main.view.camera.look_at_floor(Vector2(7, 5), 80)
		await _picture("whole-" + title)
		main.view.camera.look_at_floor(Vector2(4.55, 4.4), 156)
		await _picture("close-" + title)
		main.view.camera.look_at_floor(Vector2(7, 6), 40)
		await _picture("far-" + title)
	main._press("clear")
	_row()
	for title in SIZES:
		_resize(title)
		main.view.camera.look_at_floor(Vector2(7.6, 5), 104)
		await _picture("row-" + title)
	DirAccess.remove_absolute(Saved.path)
	print("Scale pictures saved")
	quit()

func _resize(title: String) -> void:
	var sizes: Dictionary = SIZES[title]
	for kind in usual:
		var bounds: AABB = usual[kind].get_aabb()
		var size: Vector3 = Vector3.ONE * (sizes[kind] / (bounds.end.y if kind in PEOPLE else bounds.size.x) if sizes.has(kind) else 1.0)
		if kind == "fence":
			size = FENCES[title]
		main.view._track[kind].multimesh.mesh = _scaled(usual[kind], size)
		if kind == "car":
			# The game draws a car on a road smaller by itself.
			main.view._drivers.multimesh.mesh = _scaled(usual[kind], size / Lanes.SCALE if sizes.has(kind) else size)

static func _scaled(mesh: Mesh, size: Vector3) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] *= size
	arrays[Mesh.ARRAY_VERTEX] = points
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

func _put(kind: String, x: int, y: int, turn := 0) -> void:
	if not main.hands.layout.put(kind, Vector2i(x, y), turn):
		push_error("No room for %s at %d, %d" % [kind, x, y])

## A car that drives this way, this far along its cell.
func _drive(x: int, y: int, to: int, along := 0.5) -> void:
	main.hands.layout.lay_on_road(main.hands.layout._last_id + 1, Vector2i(x, y), Vector2i(Lanes.opposite(to), to), along)

func _train(at: Vector2) -> void:
	var train: RefCounted = main.hands.trains.landing(at)
	train.color = main.hands.trains.all.size()
	main.hands.trains.add(train)

func _table() -> void:
	for piece in [["curve", 13, 0, 0], ["curve", 14, 10, 1], ["curve", 1, 11, 2], ["curve", 0, 1, 3]]:
		_put(piece[0], piece[1], piece[2], piece[3])
	for x in range(2, 13):
		if x < 5 or x > 7:
			_put("straight", x, 0)
		_put("straight", x, 11)
	_put("station", 7, 0, 2)
	for y in range(2, 10):
		_put("straight", 0, y, 1)
		_put("straight", 14, y, 1)
	for line in [[Vector2i(-2, 3), Vector2i(12, 3), Vector2i(12, 9), Vector2i(5, 9)], [Vector2i(5, 3), Vector2i(5, 13)]]:
		Roads.draw(main.hands, line)
	for toy in [["barn", 8, 4], ["cow", 6, 4], ["farmer", 7, 4, 1], ["dog", 7, 5], ["cow", 7, 7, 2], ["horse", 6, 5], ["pig", 6, 6], ["sheep", 8, 6], ["sheep", 9, 7, 2],
			["pond", 10, 7], ["duck", 10, 6], ["duck", 7, 6, 2], ["fence", 6, 8], ["fence", 7, 8], ["fence", 8, 8], ["fence", 9, 8], ["cow", 11, 5, 2],
			["house", 1, 5], ["house", 1, 7], ["girl", 3, 6, 1], ["tree", 4, 5], ["tree", 1, 9], ["round_tree", 4, 7], ["bush", 3, 8], ["car", 3, 5],
			["conductor", 4, 1, 1], ["girl", 8, 1, 1], ["car", 8, 2], ["tree", 2, 1], ["tree", 11, 1], ["windmill", 2, 13], ["round_tree", 13, 7],
			["horse", 9, 13], ["tree", 13, 13]]:
		_put(toy[0], toy[1], toy[2], toy[3] if toy.size() > 3 else 0)
	for car in [[-1, 3, 0, 0.7], [1, 3, 2, 0.6], [7, 3, 0, 0.5], [7, 3, 2, 0.5], [12, 6, 1, 0.5], [5, 7, 3, 0.5], [5, 5, 1, 0.4], [8, 9, 0, 0.5], [9, 9, 2, 0.3]]:
		_drive(car[0], car[1], car[2], car[3])
	_train(Vector2(0.5, 3.5))
	_train(Vector2(6.5, 0.5))

## All toys side by side below a train.
func _row() -> void:
	for x in range(1, 15):
		_put("straight", x, 4)
	for toy in [["car", 1], ["horse", 2], ["cow", 3], ["pig", 4], ["sheep", 5], ["dog", 6], ["duck", 7], ["farmer", 8, 1], ["girl", 9, 1], ["bush", 10], ["tree", 11],
			["house", 12]]:
		_put(toy[0], toy[1], 5, toy[2] if toy.size() > 2 else 0)
	_train(Vector2(3, 4.5))

func _picture(title: String) -> void:
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

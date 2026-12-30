extends SceneTree

## Opens a window, saves pictures of the materials and toys to a folder, and prints what each picture costs to draw.

const Hands := preload("res://hands.gd")
const Shapes := preload("res://shapes.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const View := preload("res://view.gd")

var folder := ""
var view: View

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	view = View.new()
	root.add_child(view)
	var empty := Hands.new()
	await _picture("wood-empty", empty)
	view.camera.look_at_floor(TableCamera.START, TableCamera.CELL_FAR)
	await _picture("wood-empty-far", empty)
	view.camera.look_at_floor(TableCamera.START, TableCamera.CELL_NEAR)
	await _picture("wood-empty-close", empty)
	var full := Speed.new(view)
	full._lay_table(false)
	view.set_trees(full._places_for_trees())
	await _picture("wood-full", full.hands)
	view.camera.look_at_floor(Vector2(5, 2.5), TableCamera.CELL_NEAR)
	await _picture("wood-close", full.hands)
	full._lay_table(true)
	await _picture("wood-far", full.hands)
	full.free()
	view.set_trees([])
	view.camera.look_at_floor(Vector2(5, 3.4), TableCamera.CELL_NEAR)
	for turn in 4:
		_put(Shapes.house(), Transform2D(turn * PI / 2, Vector2(0.6 + turn * 2.8, 1.8)))
		_put(Shapes.tree(), Transform2D(turn * PI / 2, Vector2(2.0 + turn * 2.8, 2.2)))
	for color in Shapes.TRAIN_COLORS.size():
		var angle := 0.0 if color < 4 else 1.0
		var place := Vector2(1.6 + color % 4 * 3.0, 4.0 if color < 4 else 7.3)
		for car in 3:
			_put(Shapes.engine(Shapes.TRAIN_COLORS[color]) if car == 0 else Shapes.wagon(Shapes.TRAIN_COLORS[color]), Transform2D(angle, place - Vector2(car * 0.94, 0).rotated(angle)))
	await _picture("wood-toys", empty)
	print("Wood pictures saved")
	quit()

func _put(mesh: Mesh, at: Transform2D) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Shapes.wood()
	node.transform = View._pose(at)
	view.add_child(node)

func _picture(title: String, hands: Hands) -> void:
	view.present(hands)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("%s: %d draw calls, %d primitives" % [title, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

extends SceneTree

## Opens a window, saves pictures of the scenery to a folder, and prints what each toy and a full table cost to draw.

const Hands := preload("res://hands.gd")
const Scenery := preload("res://scenery.gd")
const Walker := preload("res://layout.gd").Walker
const Shapes := preload("res://shapes.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const View := preload("res://view.gd")
const FARM := [["barn", 11, 0, 1], ["windmill", 1, 8, 1], ["pond", 4, 8, 0], ["duck", 6, 8, 2], ["duck", 5, 9, 3], ["duck", 3, 9, 0],
	["horse", 5, 5, 0], ["horse", 7, 6, 1], ["cow", 13, 5, 2], ["cow", 11, 6, 1], ["sheep", 10, 8, 0], ["sheep", 12, 8, 1], ["sheep", 11, 9, 3],
	["pig", 14, 0, 1], ["pig", 14, 1, 2], ["dog", 9, 1, 2], ["farmer", 9, 2, 1], ["conductor", 5, 2, 1], ["girl", 7, 1, 1], ["car", 2, 2, 0], ["car", 16, 3, 1],
	["round_tree", 1, 0, 0], ["round_tree", 8, 8, 1], ["round_tree", 16, 8, 2], ["bush", 3, 0, 0], ["bush", 14, 8, 1], ["bush", 8, 0, 2], ["tree", 0, 5, 0],
	["fence", 9, 7, 0], ["fence", 10, 7, 0], ["fence", 11, 7, 0], ["fence", 12, 7, 0], ["fence", 13, 7, 0], ["fence", 9, 8, 1], ["fence", 9, 9, 1], ["fence", 13, 8, 1], ["fence", 13, 9, 1]]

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
	for kind in Scenery.ALL:
		print("%s: %d triangles" % [kind, Shapes.piece(kind).surface_get_array_index_len(0) / 3])
	await _picture("scenery-turns", _turns())
	var farm := _farm()
	await _picture("scenery-farm", farm)
	view.camera.look_at_floor(Vector2(10, 6.5), TableCamera.CELL_NEAR)
	await _picture("scenery-close", farm)
	await _walk(farm)
	var full := Speed.new(view)
	full._lay_table(false)
	view.set_trees(full._places_for_trees())
	await _picture("scenery-full-without", full.hands)
	_two_of_each(full.hands)
	view.camera.look_at_floor(Vector2(8, 5.5), 76)
	await _picture("scenery-full", full.hands)
	full.free()
	print("Scenery pictures saved")
	quit()

## The farm after a while, and six moments of one walk side by side.
func _walk(farm: Hands) -> void:
	seed(5)
	for i in 60 * 40:
		farm.walkers.advance(1 / 60.0)
	view.camera.look_at_floor(Vector2(8.5, 5), TableCamera.CELL)
	await _picture("walk-table", farm)
	var hands := Hands.new()
	for x in range(-1, 18):
		hands.layout.put("straight", Vector2i(x, 4), 0)
	for toy in [["cow", 7, 5], ["farmer", 7, 6], ["duck", 7, 7]]:
		var it: Walker = hands.layout.walkers[hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)]
		it.goal = it.at + Vector2(1.6, 0)
		it.rest = 0
	view.camera.look_at_floor(Vector2(8.3, 6), TableCamera.CELL_NEAR)
	var part := Rect2i(740, 180, 440, 640)
	var row := Image.create_empty(part.size.x * 6, part.size.y, false, Image.FORMAT_RGB8)
	for i in 6:
		await _picture("walk-frames", hands)
		var seen := root.get_texture().get_image()
		seen.convert(Image.FORMAT_RGB8)
		row.blit_rect(seen, part, Vector2i(part.size.x * i, 0))
		for frame in 45:
			hands.walkers.advance(1 / 60.0)
	row.save_png("%s/walk-frames.png" % folder)

## Every toy in every quarter turn.
func _turns() -> Hands:
	var hands := Hands.new()
	var small := Scenery.ALL.keys().filter(func(kind): return Scenery.ALL[kind].cells.size() == 1)
	for i in small.size():
		for turn in 4:
			hands.layout.put(small[i], Vector2i(i % 3 * 5 + turn, i / 3 * 2 - 1), turn)
	for turn in 4:
		hands.layout.put("barn", Vector2i([0, 4, 7, 9][turn], [9, 9, 10, 10][turn]), turn)
		hands.layout.put("pond", Vector2i([11, 13, 12, 14][turn], [8, 9, 10, 10][turn]), turn)
	view.camera.look_at_floor(Vector2(7.5, 5.2), 104)
	return hands

func _farm() -> Hands:
	var hands := Hands.new()
	for x in range(-1, 18):
		hands.layout.put("straight", Vector2i(x, 4), 0)
	for toy in FARM:
		if not hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), toy[3]):
			push_error("No room for a %s" % toy[0])
	for x in [7, 13]:
		hands.trains.add(hands.trains.landing(Vector2(x, 4.5)))
	hands.trains.all[1].color = 4
	view.camera.look_at_floor(Vector2(8.5, 5), TableCamera.CELL)
	return hands

func _two_of_each(hands: Hands) -> void:
	for kind in Scenery.ALL:
		for turn in 1 if kind in Scenery.ONLY_ONE else 2:
			var is_laid := false
			for y in range(-3, 15):
				for x in range(-3, 19):
					is_laid = is_laid or hands.layout.put(kind, Vector2i(x, y), turn) > 0
			if not is_laid:
				push_error("No room for a %s" % kind)

func _picture(title: String, hands: Hands) -> void:
	view.present(hands, false)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("%s: %d draw calls, %d primitives" % [title, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

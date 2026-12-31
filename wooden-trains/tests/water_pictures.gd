extends SceneTree

## Opens a window and saves pictures of rivers, lakes and boats to a folder.

const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")

var folder := ""
var main: Node2D
var clock := 1000

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://water-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_table()
	for i in 60:
		main._process(0.033)
	main.view.camera.look_at_floor(Vector2(8.5, 5), 94)
	await _picture("water-table")
	main.view.camera.look_at_floor(Vector2(7, 5.6), 118)
	await _picture("water-close")
	for i in 3000:
		main._process(0.033)
		var lifts: Array = main.hands.layout.lifts.values()
		if lifts and lifts.min() == 1.0 and main.hands.layout.boats.values().any(func(boat): return boat.passes and boat.behind != Vector2i.MAX):
			break
	await _picture("water-bridge")
	main.view.camera.look_at_floor(Vector2(8.5, 5), 94)
	main.boxes.pick("water 0")
	for box in 2:
		main.boxes.press("tab %d 2" % box)
		main.boxes.slid[box] = 10 * main.Boxes.TOY_HEIGHT - main.Boxes.list(box).size.y
	await _picture("water-toy-box")
	DirAccess.remove_absolute(Saved.path)
	print("Water pictures saved")
	quit()

static func flood(hands: RefCounted, cells: Array) -> void:
	var middle := func(cell: Vector2i) -> Vector2: return Vector2(cell) + Vector2(0.5, 0.5)
	hands.down(0, middle.call(cells[0]), Vector2(-99, -99), true, false, true)
	for cell in cells.slice(1):
		hands.move(0, middle.call(cell))
	hands.up(0, middle.call(cells.back()))

func _table() -> void:
	var hands: RefCounted = main.hands
	var layout: RefCounted = hands.layout
	for piece in [["curve", 14, 0, 0], ["curve", 15, 10, 1], ["curve", 2, 11, 2], ["curve", 1, 1, 3], ["bridge", 9, 11, 0]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(3, 14):
		layout.put("straight", Vector2i(x, 0), 0)
		layout.put("straight", Vector2i(x, 11), 0)
	layout.put("drawbridge", Vector2i(1, 7), 1, 900, 1)
	for y in range(2, 10):
		if y < 7:
			layout.put("straight", Vector2i(1, y), 1)
		layout.put("straight", Vector2i(15, y), 1)
	Roads.draw(hands, [Vector2i(3, 2), Vector2i(13, 2), Vector2i(13, 8), Vector2i(10, 8)])
	for y in range(4, 8):
		flood(hands, [Vector2i(4 + int(y in [4, 7]), y), Vector2i(9 - int(y == 4), y)])
	flood(hands, [Vector2i(6, 4), Vector2i(6, -1)])
	flood(hands, [Vector2i(9, 6), Vector2i(11, 6), Vector2i(11, 13)])
	flood(hands, [Vector2i(4, 6), Vector2i(3, 6), Vector2i(3, 8), Vector2i(0, 8)])
	for toy in [["boat", 6, 5, 0], ["boat", 8, 7, 3], ["boat", 11, 7, 1], ["boat", 6, 1, 3], ["boat", 4, 5, 2], ["duck", 7, 6, 0], ["tree", 10, 4, 0], ["round_tree", 12, 4, 0], ["house", 4, 3, 0], ["cow", 12, 7, 0], ["girl", 8, 3, 1], ["bush", 5, 9, 0]]:
		layout.lay({"kind": toy[0], "cell": Vector2i(toy[1], toy[2]), "turn": toy[3]})
	for car in [[4, 2, 0], [10, 2, 2]]:
		layout.put("car", Vector2i(car[0], car[1]), car[2])
	for place in [Vector2(11, 0.5), Vector2(6, 11.5)]:
		var train: RefCounted = hands.trains.landing(place)
		if train:
			train.color = hands.next_color()
			hands.trains.add(train)

func _picture(title: String) -> void:
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

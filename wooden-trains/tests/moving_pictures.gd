extends SceneTree

## Opens a window and saves pictures of the pieces that move and of the long bridge to a folder.

const Hands := preload("res://hands.gd")
const Layout := preload("res://layout.gd")
const TableCamera := preload("res://table_camera.gd")
const Saved := preload("res://saved.gd")
const View := preload("res://view.gd")
## A ring with a drawbridge and a long bridge, and inside it a turntable with tracks on all sides, one of which leads below the bridge.
const DEPOT := [["curve", 14, 0, 0], ["curve", 15, 7, 1], ["curve", 1, 8, 2], ["curve", 0, 1, 3], ["drawbridge", 9, 0, 0], ["long_bridge", 4, 8, 0], ["turntable", 6, 4, 0],
	["straight", 7, 6, 1], ["straight", 7, 2, 1], ["end_stop", 7, 1, 3], ["straight", 5, 4, 0], ["straight", 4, 4, 0], ["straight", 3, 4, 0], ["end_stop", 2, 4, 2],
	["straight", 9, 4, 0], ["straight", 10, 4, 0], ["straight", 11, 4, 0], ["end_stop", 12, 4, 0], ["end_stop", 6, 6, 3], ["end_stop", 8, 6, 3],
	["barn", 12, 5, 0], ["conductor", 5, 2, 1], ["girl", 10, 2, 1], ["duck", 11, 1, 1], ["windmill", 3, 2, 0], ["round_tree", 13, 2, 0], ["cow", 3, 6, 0], ["sheep", 2, 5, 1], ["bush", 9, 2, 0], ["tree", 2, 2, 0]]

var folder := ""

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	var view := View.new()
	root.add_child(view)
	var hands := _table()
	for title in ["at-rest", "moving", "moved"]:
		if title != "at-rest":
			for i in 38 if title == "moving" else 90:
				hands.trains.advance(1 / 60.0)
		else:
			hands.trains.advance(0)
		view.camera.look_at_floor(Vector2(7.5, 5), 100)
		view.present(hands, false)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/pieces-%s.png" % [folder, title])
		if title == "at-rest":
			for id in hands.layout.pieces:
				if hands.layout.pieces[id].has("way"):
					hands.layout.wishes[id] = true
	view.free()
	await _depot()
	print("Moving pictures saved")
	quit()

## A turntable with a train and tracks on three sides, a drawbridge each way, and a long bridge over three tracks.
func _table() -> Hands:
	var hands := Hands.new()
	var layout := hands.layout
	layout.put("turntable", Vector2i(2, 3), 0)
	layout.put("turntable", Vector2i(12, 7), 0)
	layout.put("drawbridge", Vector2i(5, 3), 0)
	layout.put("drawbridge", Vector2i(13, 2), 1)
	layout.put("long_bridge", Vector2i(3, 8), 0)
	for x in [0, 1, 8, 9]:
		layout.put("straight", Vector2i(x, 3), 0)
	for y in [0, 1, 5]:
		layout.put("straight", Vector2i(3, y), 1)
	for x in [5, 6, 7]:
		for y in range(6, 11):
			layout.put("straight", Vector2i(x, y), 1)
	for at in [[Vector2(3.5, 3.5), 0], [Vector2(6.5, 8.5) - Layout.lean, 4], [Vector2(5.5, 7.4), 1], [Vector2(7.5, 9.6), 6]]:
		var train := hands.trains.landing(at[0])
		if train:
			train.color = at[1]
			hands.trains.add(train)
	return hands

func _depot() -> void:
	Saved.path = "user://moving-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	var main: Node2D = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	var layout: Layout = main.hands.layout
	for piece in DEPOT:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 14):
		layout.put("straight", Vector2i(x, 0), 0)
		layout.put("straight", Vector2i(x, 8), 0)
	for y in range(2, 7):
		layout.put("straight", Vector2i(0, y), 1)
		layout.put("straight", Vector2i(15, y), 1)
	for x in [6, 7, 8]:
		for y in [7, 8, 9]:
			layout.put("straight", Vector2i(x, y), 1)
		layout.put("end_stop", Vector2i(x, 10), 1)
	for at in [[Vector2(4, 0.5), true], [Vector2(7.5, 4.5), false], [Vector2(5.4, 8.5) - Layout.lean * 0.72, false], [Vector2(4, 4.5), false], [Vector2(8.5, 9.4), false]]:
		var train: RefCounted = main.hands.trains.landing(at[0])
		train.color = main.hands.next_color()
		train.goes = at[1]
		main.hands.trains.add(train)
	for id in layout.pieces:
		if layout.pieces[id].kind == "drawbridge":
			layout.wishes[id] = true
	for i in 140:
		main._process(1 / 60.0)
	for id in layout.pieces:
		if layout.pieces[id].kind == "turntable":
			layout.wishes[id] = true
	main.boxes.slid = [336.0, 224.0]
	for i in 34:
		main._process(1 / 60.0)
	main.view.camera.look_at_floor(Vector2(8, 5.2), 88)
	main._process(0.0)
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/pieces-depot.png" % folder)
	DirAccess.remove_absolute(Saved.path)

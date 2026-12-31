extends SceneTree

## Opens a window and saves pictures of all kinds of engines and wagons to a folder: whole trains on the table, and close.

const Saved := preload("res://saved.gd")
const Stock := preload("res://stock.gd")
const LINES := [1, 3, 5, 7]
## By line, where a train is dropped, its engine, its wagons and its color.
const TRAINS := [
	[Vector2(10, 1.5), Stock.EXPRESS, 6, 0, []],
	[Vector2(4.3, 3.5), Stock.STEAM, 3, 4, []],
	[Vector2(11.6, 3.5), Stock.DIESEL, 5, 1, []],
	[Vector2(4.3, 5.5), Stock.TANK_ENGINE, 4, 2, []],
	[Vector2(11.7, 5.5), Stock.STEAM, 5, 6, [Stock.COACH, Stock.LOGS, Stock.TANKER, Stock.BOX, Stock.COACH]],
	[Vector2(4.4, 7.5), Stock.EXPRESS, 3, 3, []],
	[Vector2(11.7, 7.5), Stock.DIESEL, 5, 7, [Stock.TANKER, Stock.TANKER, Stock.LOGS, Stock.LOGS, Stock.BOX]],
]
const RING := [["curve", 7, 0, 0], ["curve", 8, 4, 1], ["curve", 1, 5, 2], ["curve", 0, 1, 3], ["pond", 3, 2, 0], ["conductor", 6, 3, 1], ["tree", 2, 3, 0]]

var folder := ""
var main: Node2D

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://stock-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	for y in LINES:
		for x in range(1, 16):
			main.hands.layout.put("straight", Vector2i(x, y), 0)
	for piece in [["tree", 2, 0], ["house", 12, 0], ["tree", 15, 2], ["cow", 3, 2], ["conductor", 8, 6], ["round_tree", 2, 6], ["girl", 13, 6]]:
		main.hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), 0)
	for it in TRAINS:
		var like: RefCounted = main.hands.trains.Train.new()
		like.engine = it[1]
		like.wagons = it[2]
		like.kinds.assign(it[4])
		var train: RefCounted = main.hands.trains.landing(it[0], like)
		if not train:
			push_error("No room for a train at %s" % it[0])
			continue
		train.color = it[3]
		main.hands.trains.add(train)
	main.hands.offered = [Stock.EXPRESS, Stock.TANK_ENGINE]
	main.view.camera.look_at_floor(Vector2(8.5, 4.6), 88)
	await _picture("all-kinds")
	main.view.camera.look_at_floor(Vector2(8.5, 4.6), 46)
	await _picture("all-kinds-small")
	main.hands.trains.clear()
	for id in main.hands.layout.pieces.keys():
		main.hands.layout.take(id)
	for piece in RING:
		main.hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 7):
		for y in [0, 5]:
			main.hands.layout.put("straight", Vector2i(x, y), 0)
	for y in [2, 3]:
		for x in [0, 8]:
			main.hands.layout.put("straight", Vector2i(x, y), 1)
	var express: RefCounted = main.hands.trains.Train.new()
	express.engine = Stock.EXPRESS
	express.wagons = 7
	express = main.hands.trains.landing(Vector2(4.5, 5.5), express)
	main.hands.trains.add(express)
	express.set_step(2)
	main.hands.offered = [Stock.DIESEL, Stock.TANK_ENGINE]
	main.view.camera.look_at_floor(Vector2(4.5, 2.9), 150)
	for i in 200:
		main._process(1 / 60.0)
	await _picture("red-express-near")
	main.hands.trains.clear()
	var mixed: RefCounted = main.hands.trains.Train.new()
	mixed.engine = Stock.TANK_ENGINE
	mixed.wagons = 7
	mixed.kinds.assign([Stock.COACH, Stock.LOGS, Stock.TANKER, Stock.BOX, Stock.TENDER, Stock.SALON, Stock.LOGS])
	mixed = main.hands.trains.landing(Vector2(4.5, 5.5), mixed)
	mixed.color = 2
	main.hands.trains.add(mixed)
	main.follow.selected = mixed
	main.hands.offered = [Stock.EXPRESS, Stock.DIESEL]
	main.view.camera.look_at_floor(Vector2(4.5, 3.4), 140)
	await _picture("wagon-kinds")
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Stock pictures saved")
	quit()

func _picture(title: String) -> void:
	main.queue_redraw()
	main._process(1 / 60.0)
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

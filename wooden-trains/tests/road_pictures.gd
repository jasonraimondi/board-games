extends SceneTree

## Opens a window and saves pictures of roads and cars to a folder.

const Hands := preload("res://hands.gd")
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
	Saved.path = "user://road-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_village()
	main.drawers.pick("road 0")
	main.queue_redraw()
	await _picture("roads-first")
	for car in [[4, 2, 0], [10, 2, 2], [6, 5, 0], [11, 5, 2], [8, 3, 3], [5, 8, 1], [13, 3, 1], [3, 6, 3]]:
		main.hands.layout.put("car", Vector2i(car[0], car[1]), car[2])
	main.hands.layout.put("car", Vector2i(10, 3), 0)
	for i in 100:
		main._process(0.033)
	await _picture("roads-cars")
	main.view.camera.look_at_floor(Vector2(8, 5), 200)
	await _picture("roads-close")
	main._press("clear")
	_village()
	main.view.camera.look_at_floor(Vector2(8, 3), 200)
	var layout: RefCounted = main.hands.layout
	for car in [[8, 1, 3], [8, 6, 3], [6, 2, 0]]:
		layout.put("car", Vector2i(car[0], car[1]), car[2])
	var train: RefCounted = main.hands.trains.landing(Vector2(6, 0.5))
	train.goes = true
	main.hands.trains.add(train)
	for i in 300:
		main._process(0.033)
		if layout.cars.values().any(func(car): return car.waits > 0) and train.track.any(func(entry): return entry.x == layout.track_across(Vector2i(8, 0))):
			break
	await _picture("roads-train")
	main._press("clear")
	_village()
	main.view.camera.look_at_floor(Vector2(8, 5), 200)
	layout.put("cow", Vector2i(11, 5), 1)
	layout.put("girl", Vector2i(10, 3), 1)
	layout.put("dog", Vector2i(6, 3), 0)
	for car in [[9, 5, 0], [6, 5, 0], [10, 7, 2]]:
		layout.put("car", Vector2i(car[0], car[1]), car[2])
	for i in 30:
		layout.walkers.values()[0].rest = 1
		main._process(0.033)
	await _picture("roads-cow")
	DirAccess.remove_absolute(Saved.path)
	print("Road pictures saved")
	quit()

func _village() -> void:
	var layout: RefCounted = main.hands.layout
	for piece in [["curve", 14, 0, 0], ["curve", 15, 8, 1], ["curve", 2, 9, 2], ["curve", 1, 1, 3]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(3, 14):
		layout.put("straight", Vector2i(x, 0), 0)
		layout.put("straight", Vector2i(x, 9), 0)
	for y in range(2, 8):
		layout.put("straight", Vector2i(1, y), 1)
		layout.put("straight", Vector2i(15, y), 1)
	for line in [[Vector2i(3, 2), Vector2i(13, 2), Vector2i(13, 7), Vector2i(3, 7), Vector2i(3, 2)], [Vector2i(8, -1), Vector2i(8, 7)], [Vector2i(3, 5), Vector2i(17, 5)], [Vector2i(5, 7), Vector2i(5, 11)]]:
		Roads.draw(main.hands, line)

func _picture(title: String) -> void:
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

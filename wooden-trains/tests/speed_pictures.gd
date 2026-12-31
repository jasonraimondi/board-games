extends SceneTree

## Opens a window and saves pictures of the lever and the wagons in the menu of a train, and of long and short trains, to a folder.

const Saved := preload("res://saved.gd")
## A ring with two bridges in it, and a line with a turntable below them.
const PIECES := [["curve", 15, 0, 0], ["curve", 16, 7, 1], ["curve", 1, 8, 2], ["curve", 0, 1, 3], ["bridge", 5, 0, 0], ["station", 6, 8, 0], ["turntable", 7, 4, 0],
	["end_stop", 2, 4, 2], ["end_stop", 14, 4, 0], ["barn", 12, 2, 0], ["windmill", 3, 2, 0], ["cow", 11, 6, 0], ["conductor", 5, 6, 1], ["tree", 13, 6, 0]]
const LINES := [[2, 0, 4, 0], [10, 0, 14, 0], [2, 8, 5, 8], [9, 8, 14, 8], [0, 2, 0, 6], [16, 2, 16, 6], [3, 4, 6, 4], [10, 4, 13, 4]]
## Where each train is dropped, with its wagons and the step of its lever.
const TRAINS := [[Vector2(11.5, 0.5), 5, 3], [Vector2(11.5, 8.5), 0, 1], [Vector2(8.5, 4.5), 4, 0], [Vector2(0.5, 4.5), 3, 2]]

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
	Saved.path = "user://speed-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	for piece in PIECES:
		if not main.hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3]):
			push_error("No room for a %s" % piece[0])
	for line in LINES:
		for x in range(line[0], line[2] + 1):
			for y in range(line[1], line[3] + 1):
				main.hands.layout.put("straight", Vector2i(x, y), 0 if line[1] == line[3] else 1)
	for it in TRAINS:
		var like: RefCounted = main.hands.trains.Train.new()
		like.wagons = it[1]
		var train: RefCounted = main.hands.trains.landing(it[0], like)
		train.color = main.hands.next_color()
		main.hands.trains.add(train)
		train.set_step(it[2])
	main.view.camera.look_at_floor(Vector2(8.5, 5.1), 88)
	main.follow.selected = main.hands.trains.all[0]
	_go_on(12)
	await _picture("menu")
	main.follow.selected = main.hands.trains.all[2]
	await _picture("menu-parked")
	main.follow.selected = main.hands.trains.all[1]
	await _picture("menu-engine-alone")
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Speed pictures saved")
	quit()

func _go_on(frames: int) -> void:
	for i in frames:
		main._process(1 / 60.0)

func _picture(title: String) -> void:
	_go_on(1)
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/speed-%s.png" % [folder, title])

extends SceneTree

## Opens a window and saves pictures of the racks, drawers and shelf to a folder.

const Pictures := preload("res://tests/pictures.gd")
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
	Saved.path = "user://pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	await _picture("drawers-empty")
	_village()
	await _picture("drawers-closed")
	for side in 2:
		for number in 2:
			main._press("drawer %d %d" % [side, side * 2 + number])
	main.drawers.pick("track 0")
	await _picture("drawers-open")
	for side in 2:
		for number in [4, 5]:
			main._press("drawer %d %d" % [side, number])
	main.drawers.pick("water 0")
	await _picture("drawers-rides")
	_hold_toys()
	await _picture("drawers-held")
	main._drop_fingers()
	main._press("follow %d" % main.hands.trains.all[0].color)
	await _picture("drawers-menu")
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Drawer pictures saved")
	quit()

func _village() -> void:
	for piece in Pictures.VILLAGE:
		main.hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for place in [Vector2(5, 0.5), Vector2(4, 8.5), Vector2(10.5, 3)]:
		var like: RefCounted = main.hands.Trains.Train.new()
		like.engine = main.hands.trains.all.size()
		var train: RefCounted = main.hands.trains.landing(place, like)
		train.color = main.hands.next_color()
		main.hands.trains.add(train)
	main._press("show all")

func _hold_toys() -> void:
	var at := {"station": Vector2(900, 400), "windmill": Vector2(1400, 700), "horse": Vector2(160, 1010), "long_bridge": Vector2(300, 250)}
	var finger := 0
	for kind in at:
		finger += 1
		main.places[finger] = at[kind]
		main.hands.bring(finger, kind, main.view.camera.screen_to_ground(at[kind]))
	main.places[9] = Vector2(1620, 800)
	main.hands.carry(9, main.view.camera.screen_to_ground(main.places[9]), 1)

func _picture(name: String) -> void:
	# The clock stands still, and the drawers go on with the frames.
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print(name)

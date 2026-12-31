extends SceneTree

## Opens a window and saves pictures of the trash bins to a folder.

const Bins := preload("res://bins.gd")
const Saved := preload("res://saved.gd")
const Scale := preload("res://tests/scale_pictures.gd")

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
	Saved.path = "user://bin-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_table()
	main.view.camera.look_at_floor(Vector2(7, 5), 80)
	_hold(1, "bridge", Vector2(1250, 640))
	await _picture("bins-held")
	_hold(2, "cow", Bins.PLACES[0].get_center())
	await _picture("bins-over")
	_hold(2, "long_bridge", Bins.PLACES[0].get_center())
	_carry(3, 15, Bins.PLACES[1].get_center())
	await _picture("bins-over-large")
	_hold(2, "windmill", Bins.PLACES[0].get_center())
	_hold(3, "tight_curve", Bins.PLACES[1].get_center())
	await _picture("bins-over-others")
	main.hands.cancel(3)
	main.places.erase(3)
	main._press("follow 0")
	main._process(0.0)
	await _picture("bins-menu")
	main.view.camera.look_at_floor(Vector2(7, 5), 40)
	main.follow.stop(main.view.camera)
	await _picture("bins-far")
	main.view.camera.look_at_floor(Vector2(7, 5), 156)
	await _picture("bins-near")
	DirAccess.remove_absolute(Saved.path)
	print("Bin pictures saved")
	quit()

func _table() -> void:
	var scale := Scale.new()
	scale.main = main
	scale._table()
	scale.free()

func _hold(finger: int, kind: String, at: Vector2) -> void:
	main.hands.bring(finger, kind, main.view.camera.screen_to_ground(at))
	main.places[finger] = at

func _carry(finger: int, wagons: int, at: Vector2) -> void:
	main.hands.carry(finger, main.view.camera.screen_to_ground(at))
	main.hands.carried[finger].new.wagons = wagons
	main.places[finger] = at

func _picture(title: String) -> void:
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

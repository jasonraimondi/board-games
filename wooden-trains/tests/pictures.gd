extends SceneTree

## Opens a window and saves pictures of the game to a folder.

const TableCamera := preload("res://table_camera.gd")
const LOOP := [Vector2(3.5, 2.5), Vector2(10.0, 2.4), Vector2(12.4, 4.2), Vector2(12.5, 6.5), Vector2(10.6, 8.6), Vector2(5.0, 8.5), Vector2(2.6, 7.0)]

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
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	await _picture("empty")
	_touch(LOOP[0], true)
	for place in LOOP.slice(1):
		_drag(place)
	await _picture("drawing", LOOP.back())
	_drag(Vector2(2.6, 5.3))
	await _picture("preview", Vector2(2.6, 5.3))
	_touch(Vector2(2.6, 5.3), false)
	_touch(TableCamera.screen_to_ground(main.BOXES[0].get_center()), true)
	_drag(Vector2(7.5, 3.1))
	await _picture("carrying", Vector2(7.5, 3.1))
	_touch(Vector2(7.5, 3.1), false)
	main.hands.trains.all[0].goes = true
	_step(2900)
	await _picture("running")
	main._press("speed")
	for setting in 5:
		main.speed.choose(setting)
		_step(3000)
		await _picture("speed-%d" % (setting + 1))
	main._press("back")
	await _picture("after-speed")
	main._press("speed")
	main.set_process(true)
	var began := Time.get_ticks_msec()
	while main.speed.results.size() < 5 or not main.speed.is_done():
		if Time.get_ticks_msec() - began > 120000:
			push_error("The speed test did not end")
			break
		await process_frame
	main.set_process(false)
	await _picture("speed")
	print("Pictures saved")
	quit()

func _step(milliseconds: int) -> void:
	for i in roundi(milliseconds / 16.0):
		main._process(0.016)

func _picture(title: String, finger := Vector2.INF) -> void:
	var mark := Node2D.new()
	if finger != Vector2.INF:
		mark.draw.connect(func(): mark.draw_circle(TableCamera.ground_to_screen(finger), 30, Color(1, 1, 1, 0.55)))
	root.add_child(mark)
	main._process(0.0)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080):
		push_error("The picture is %s" % image.get_size())
	image.save_png("%s/step1-%s.png" % [folder, title])
	mark.free()

func _touch(at: Vector2, is_down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = TableCamera.ground_to_screen(at)
	event.pressed = is_down
	Input.parse_input_event(event)

func _drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = TableCamera.ground_to_screen(at)
	Input.parse_input_event(event)

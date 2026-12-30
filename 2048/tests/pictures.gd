extends SceneTree

## Opens a window, saves pictures of the game to a folder, and measures its frames while it plays itself.

const Saved := preload("res://saved.gd")
const MIDDLE := [256, 64, 8, 2, 128, 32, 4, 0, 16, 8, 2, 0, 4, 2, 0, 0]
const MERGING := [2, 2, 4, 4, 32, 32, 8, 8, 128, 64, 64, 16, 512, 256, 256, 2]
const WINNING := [1024, 1024, 8, 2, 128, 32, 4, 0, 16, 8, 2, 0, 4, 2, 0, 0]
const ENDING := [0, 64, 8, 32, 128, 16, 64, 8, 16, 256, 32, 16, 8, 32, 16, 128]
const MAX := [8, 2048, 2048, 4, 128, 512, 32, 4, 16, 8, 2, 0, 4, 2, 0, 0]
const PICTURE_SETS := ["egypt", "homes"]
const HIGH := [8192, 512, 32, 4, 4096, 256, 16, 2, 2048, 128, 8, 2, 1024, 64, 4, 0]
const FROM_4 := [4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072]
const VALUES := [2, 4, 8, 16, 256, 128, 64, 32, 512, 1024, 2048, 4096, 0, 131072, 16384, 8192]

var folder := ""
var main: Node2D

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	Saved.path = "user://pictures.save"
	_run.call_deferred()

func _run() -> void:
	DirAccess.remove_absolute(Saved.path)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	seed(7)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.sound.muted = true
	main.set_process(false)
	await _picture("start", 400)
	_deal(MIDDLE, 3148, 5120)
	await _picture("playing", 400)
	_touch(Vector2(1000, 560), true)
	_drag(Vector2(1034, 561))
	await _picture("leaning", 16)
	_touch(Vector2(1000, 560), false)
	_deal(MERGING, 5520, 6000)
	_step(400)
	_flick(Vector2i.LEFT)
	await _picture("merging", 128)
	_deal(WINNING, 18432, 18432)
	_step(400)
	_flick(Vector2i.LEFT)
	await _picture("won", 1200)
	_deal(ENDING, 2212, 18432)
	_step(400)
	seed(1)
	_flick(Vector2i.LEFT)
	await _picture("game-over", 1200)
	_deal(VALUES, 99999, 99999)
	await _picture("values", 400)
	_start_with("numbers")
	main._press("tiles")
	await _picture("skins", 100)
	for skin in PICTURE_SETS:
		_start_with(skin)
		await _picture(skin + "-start", 400)
		main._press("tiles")
		await _picture(skin + "-choose", 100)
		main._press("close")
		_deal(HIGH, 9364, 18432)
		await _picture(skin + "-playing", 400)
		_deal(FROM_4, 99999, 99999)
		await _picture(skin + "-values", 400)
	_start_with("numbers", "start max")
	_deal(MAX, 41236, 41236)
	await _picture("max-playing", 400)
	_flick(Vector2i.LEFT)
	await _picture("max-vanish-1", 130)
	await _picture("max-vanish-2", 200)
	await _picture("max-vanish-3", 400)
	for skin in PICTURE_SETS:
		_start_with(skin, "start max")
		_deal(MAX, 41236, 41236)
		_step(400)
		_flick(Vector2i.LEFT)
		await _picture(skin + "-max-vanish-1", 130)
		await _picture(skin + "-max-vanish-2", 200)
	_start_with("numbers", "start max")
	_deal(MAX, 41236, 41236)
	main._press("restart")
	await _picture("max-choose", 100)
	_deal(ENDING, 45332, 41236)
	_step(400)
	seed(1)
	_flick(Vector2i.LEFT)
	await _picture("max-over", 1200)
	main._press("start")
	_deal(MIDDLE, 3148, 5120)
	main._press("restart")
	await _picture("new-game", 100)
	main._press("start")
	main.set_process(true)
	await _measure()
	for skin in PICTURE_SETS:
		_start_with(skin)
		await _measure()
	DirAccess.remove_absolute(Saved.path)
	print("Pictures saved")
	quit()

func _start_with(skin: String, way := "start") -> void:
	main._press("restart")
	main._press("skin " + skin)
	main._press(way)

func _deal(cells: Array, score: int, best: int) -> void:
	main.game.cells = PackedInt32Array(cells)
	main.game.score = score
	main.game.status = "playing"
	main.game.past_win = false
	if main.game.is_max:
		main.saved.best_max = best
	else:
		main.saved.best = best
	main.shown_score = score
	main.shown_best = best
	main.panel.open("", 0, main.saved.skin)
	main.grid.deal(main.game)
	main.queue_redraw()

func _step(milliseconds: int) -> void:
	for i in roundi(milliseconds / 16.0):
		main._process(0.016)

func _picture(title: String, milliseconds: int) -> void:
	_step(milliseconds)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080):
		push_error("The picture is %s" % image.get_size())
	image.save_png("%s/%s.png" % [folder, title if title.get_slice("-", 0) in PICTURE_SETS + ["max"] else "2048-godot-" + title])

func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	Input.parse_input_event(event)

func _drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	Input.parse_input_event(event)

func _flick(direction: Vector2i) -> void:
	_touch(Vector2(900, 500), true)
	_touch(Vector2(900, 500) + direction * 100.0, false)

func _measure() -> void:
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var draws := []
	var frames := []
	var swipes := []
	var last := Time.get_ticks_usec()
	for i in 600:
		if main.game.status != "playing":
			main._press("start")
		if i % 8 == 0:
			_touch(Vector2(900, 500), true)
		elif i % 8 == 1:
			_drag(Vector2(920, 502))
		elif i % 8 == 2:
			var began := Time.get_ticks_usec()
			_touch(Vector2(900, 500) + [Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT, Vector2.UP].pick_random() * 90, false)
			swipes.append((Time.get_ticks_usec() - began) / 1000.0)
		await process_frame
		frames.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		draws.append(RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu())
	print("%s, %.1f MB of pictures" % [main.saved.skin, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6])
	print("Screen %.0f Hz, %s" % [DisplayServer.screen_get_refresh_rate(), RenderingServer.get_video_adapter_name()])
	for entry in [["frame to frame", frames.slice(5)], ["drawing, CPU", draws.slice(5)], ["one swipe with its save", swipes]]:
		entry[1].sort()
		print("%s: median %.2f ms, 99%% %.2f ms, longest %.2f ms" % [entry[0], entry[1][entry[1].size() / 2],
			entry[1][entry[1].size() * 99 / 100], entry[1].back()])

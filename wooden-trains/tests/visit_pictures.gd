extends SceneTree

## Opens a window and saves pictures of the shepherd to a folder: how she plays, a heart over her, and animals that walk away when she
## woofs. With "film" as a second word, it also saves each frame of a visit.

const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const STEP := 1 / 60.0
const FARM := [["house", 2, 1], ["round_tree", 5, 1], ["bush", 14, 2], ["tree", 15, 7], ["fence", 5, 8], ["fence", 6, 8], ["fence", 7, 8], ["bush", 8, 8], ["round_tree", 2, 7]]

var folder := ""
var main: Node2D
var frames := 0

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://visit-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	for scale in ["in scale", "smaller", "big"]:
		Sizes.show(scale)
		var end: String = "" if scale == "in scale" else "-" + scale
		await _bow(end)
		await _heart(end)
	Sizes.show("in scale")
	await _woof()
	if "film" in OS.get_cmdline_user_args():
		await _film()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Visit pictures saved")
	quit()

func _lay(toys: Array) -> void:
	seed(4)
	main._press("clear")
	for x in range(-2, 20):
		main.hands.layout.put("straight", Vector2i(x, 0), 0)
	for toy in FARM + toys:
		if not main.hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), toy[3] if toy.size() > 3 else 0):
			push_error("No room for a %s" % toy[0])

func _until(done: Callable, most := 60 * 90) -> void:
	for i in most:
		if done.call():
			return
		main._process(STEP)
	push_error("This never came")

func _her() -> RefCounted:
	return main.hands.layout.walkers[main.hands.layout.find("shepherd")]

func _bow(end: String) -> void:
	_lay([["shepherd", 7, 5], ["dog", 10, 5, 2]])
	_until(func(): return _her().bow == 1)
	main.view.camera.look_at_floor(_her().at + Vector2(0.6, 0), 156)
	await _picture("play-bow" + end)

func _heart(end: String) -> void:
	_lay([["shepherd", 7, 5], ["girl", 10, 5, 1], ["farmer", 11, 3, 1]])
	_until(func(): return main.hands.visits.heart > 0.8 and main.hands.visits.heart < 2)
	main.view.camera.look_at_floor(_her().at + Vector2(0.4, -0.3), 156)
	await _picture("heart" + end)

func _woof() -> void:
	_lay([["shepherd", 9, 5], ["cow", 11, 4, 2], ["sheep", 10, 6], ["pig", 7, 6, 1], ["horse", 7, 4], ["duck", 11, 6, 1]])
	main.view.camera.look_at_floor(Vector2(9.5, 5), 120)
	var before: int = main.hands.woofs.count
	_until(func(): return main.hands.woofs.count > before)
	await _picture("woof-1-now")
	for i in 60 * 3:
		main._process(STEP)
	await _picture("woof-2-after-three-seconds")

func _film() -> void:
	_lay([["shepherd", 4, 5], ["girl", 8, 4, 1], ["farmer", 11, 6, 1], ["cow", 13, 4]])
	var middle := Vector2(6.5, 5)
	for i in 30 * 14:
		middle = middle.lerp(_her().at + Vector2(0.8, 0), 0.05)
		main.view.camera.look_at_floor(middle, 156)
		main._process(STEP)
		main._process(STEP)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/film-%04d.jpg" % [folder, i], 0.92)

func _picture(title: String) -> void:
	main.queue_redraw()
	main._process(0.0)
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

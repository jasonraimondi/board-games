extends SceneTree

## Opens a window and saves pictures of the crane, the shed and the wash at work to a folder, and says how long their frames take.

const Pictures := preload("res://tests/pictures.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0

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
	seed(4)
	Saved.path = "user://pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	await _all_three()
	await _four_washes()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Rail pictures saved")
	quit()

func _ring() -> void:
	for piece in [["curve", 14, 0, 0], ["curve", 15, 9, 1], ["curve", 1, 10, 2], ["curve", 0, 1, 3]]:
		_put(piece[0], piece[1], piece[2], piece[3])

func _fill_up() -> void:
	for x in range(2, 14):
		_put("straight", x, 0)
		_put("straight", x, 10)
	for y in range(2, 9):
		_put("straight", 0, y, 1)
		_put("straight", 15, y, 1)

func _put(kind: String, x: int, y: int, turn := 0) -> void:
	main.hands.layout.put(kind, Vector2i(x, y), turn)

func _train(at: Vector2, kinds: Array, way: int) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = kinds.size()
	like.kinds.assign(kinds)
	var train: Trains.Train = main.hands.trains.landing(at, like)
	train.color = main.hands.next_color()
	main.hands.trains.add(train)
	train.way = way * int(signf(main.hands.trains.cars(train)[0].x.x + main.hands.trains.cars(train)[0].x.y))
	train.goes = true
	return train

func _until(done: Callable) -> void:
	for i in 6000:
		if done.call():
			return
		main._process(STEP)

func _all_three() -> void:
	_ring()
	_put("shed", 3, 0)
	_put("station", 9, 0)
	_put("crane", 8, 10)
	_put("wash", 3, 10)
	_put("wash", 0, 4, 1)
	_fill_up()
	for thing in [["cow", 9, 7], ["truck", 11, 8], ["horse", 7, 8], ["house", 8, 5], ["tree", 13, 5], ["girl", 10, 6], ["boy", 5, 3], ["tree", 2, 8], ["bush", 2, 3], ["round_tree", 13, 8], ["farmer", 12, 7], ["sheep", 5, 7]]:
		_put(thing[0], thing[1], thing[2])
	var sleeper := _train(Vector2(9, 0.5), [Stock.COACH, Stock.COACH], -1)
	_until(func(): return sleeper.stops_for > 0 and sleeper.served == main.hands.layout.owner_of(Vector2i(4, 0)))
	var worker := _train(Vector2(11.5, 10.5), [Stock.FLAT, Stock.BOX], -1)
	_until(func(): return worker.loads.values().any(func(load): return load.has("hangs")))
	var washed := _train(Vector2(0.5, 5.3), [Stock.BOX, Stock.FLAT], -1)
	main.hands.trains.put_on(washed, Vector2i(2, 0), {"kind": "pig"})
	main._press("show all")
	for i in 50:
		main._process(STEP)
	await _picture("rails-at-work")
	main.view.camera.look_at_floor(Vector2(9.5, 9.2), 230)
	await _picture("crane-at-work")
	main.view.camera.look_at_floor(Vector2(1.5, 4.5), 200)
	await _picture("wash-upright")
	main.view.camera.look_at_floor(Vector2(4.5, 0.9), 230)
	await _picture("shed-asleep")
	main.hands.trains.end_stop(sleeper)
	_until(func(): return main.hands.trains.cars(sleeper)[0].origin.x < 2.6)
	main.view.camera.look_at_floor(Vector2(4.5, 0.9), 230)
	await _picture("shed-awake")
	main.hands.clear()

func _four_washes() -> void:
	_ring()
	for wash in [[3, 0, 0], [9, 0, 0], [3, 10, 0], [9, 10, 0]]:
		_put("wash", wash[0], wash[1], wash[2])
	_fill_up()
	var first := _train(Vector2(6.5, 0.5), [Stock.BOX, Stock.FLAT, Stock.COACH], 1)
	for other in [[Vector2(13.5, 0.5), 1], [Vector2(6.5, 10.5), -1], [Vector2(13, 10.5), -1]]:
		_train(other[0], [Stock.BOX, Stock.FLAT], other[1])
	main._press("show all")
	_until(func(): return main.hands.motion.washing.size() > 2)
	await _picture("four-washes")
	main.view.camera.look_at_floor(Vector2(10.5, 1.5), 230)
	_until(func(): return main.hands.trains.cars(first)[0].origin.x > 11.4)
	main.view.camera.look_at_floor(Vector2(10.5, 1.0), 230)
	await _picture("wash-at-work")
	main._press("show all")
	var times := []
	for i in 240:
		var began := Time.get_ticks_usec()
		main._process(STEP)
		times.append((Time.get_ticks_usec() - began) / 1000.0)
		await process_frame
	times.sort()
	print("A frame of four washes costs the game %.2f ms, and at most %.2f ms in 95 of 100; %d are at work" % [times[120], times[228], main.hands.motion.washing.size()])

func _picture(name: String) -> void:
	main._process(0.0001)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))

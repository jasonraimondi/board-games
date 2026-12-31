extends SceneTree

## Opens a window and saves pictures of the game to a folder.

const Follow := preload("res://follow.gd")
const Saved := preload("res://saved.gd")

const LOOP := [Vector2(3.5, 2.5), Vector2(10.0, 2.4), Vector2(12.4, 4.2), Vector2(12.5, 6.5), Vector2(10.6, 8.6), Vector2(5.0, 8.5), Vector2(2.6, 7.0)]
## Goes far beyond the first view, around the first loop.
const LARGE := [Vector2(-3.5, -3.5), Vector2(3, -3.5), Vector2(5, -6.5), Vector2(18, -6.5), Vector2(21.5, -3), Vector2(21.5, 4), Vector2(25.5, 7),
	Vector2(25.5, 13), Vector2(22, 16.5), Vector2(14, 16.5), Vector2(11, 13.5), Vector2(4, 13.5), Vector2(1, 16.5), Vector2(-5, 16.5), Vector2(-8.5, 13),
	Vector2(-8.5, 1), Vector2(-6, -3.2)]
const INNER := [Vector2(2.5, 11.5), Vector2(16, 11.5), Vector2(18.5, 9), Vector2(18.5, 2), Vector2(16, -0.5), Vector2(2, -0.5), Vector2(-0.5, 2), Vector2(-0.5, 9.5)]
const VILLAGE := [["curve", 14, 0, 0], ["curve", 15, 7, 1], ["curve", 1, 8, 2], ["curve", 0, 1, 3],
	["straight", 15, 2, 1], ["straight", 15, 3, 1], ["straight", 15, 4, 1], ["straight", 15, 5, 1], ["straight", 15, 6, 1],
	["straight", 0, 2, 1], ["straight", 0, 3, 1], ["straight", 0, 4, 1], ["straight", 0, 5, 1], ["straight", 0, 6, 1],
	["straight", 2, 0, 0], ["station", 3, 0, 0], ["tunnel", 6, 0, 0], ["straight", 8, 0, 0], ["switch_right", 9, 0, 0], ["road", 11, 0, 0], ["straight", 12, 0, 0], ["straight", 13, 0, 0],
	["straight", 10, 2, 1], ["straight", 10, 3, 1], ["cross", 10, 4, 0], ["straight", 10, 5, 1], ["end_stop", 10, 6, 1], ["straight", 9, 4, 0], ["end_stop", 8, 4, 2],
	["straight", 11, 4, 0], ["end_stop", 12, 4, 0],
	["straight", 2, 8, 0], ["straight", 3, 8, 0], ["bridge", 4, 8, 0], ["straight", 9, 8, 0], ["straight", 10, 8, 0], ["straight", 11, 8, 0], ["straight", 12, 8, 0], ["straight", 13, 8, 0],
	["end_stop", 6, 6, 3], ["straight", 6, 7, 1], ["straight", 6, 8, 1], ["straight", 6, 9, 1], ["end_stop", 6, 10, 1],
	["barn", 2, 2, 0], ["house", 8, 2, 0], ["farmer", 5, 2, 1], ["dog", 5, 3, 0], ["cow", 7, 3, 1], ["horse", 6, 2, 2], ["fence", 2, 5, 0], ["fence", 3, 5, 0], ["fence", 4, 5, 0],
	["sheep", 2, 6, 0], ["sheep", 4, 6, 2], ["pig", 3, 6, 1], ["pond", 12, 2, 0], ["duck", 12, 1, 0], ["duck", 14, 3, 2], ["windmill", 13, 6, 0], ["round_tree", 12, 6, 0], ["bush", 14, 5, 0],
	["car", 11, 1, 1], ["car", 11, -1, 1], ["conductor", 6, -1, 1], ["girl", 2, -1, 0], ["tree", 8, -1, 0], ["round_tree", 13, -1, 0], ["bush", 8, 6, 0], ["tree", 9, 6, 0]]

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
	main.set_process(false)
	await _picture("empty")
	main.boxes.is_track_picked = true
	main.queue_redraw()
	await _picture("empty-picked")
	_touch(LOOP[0], true)
	for place in LOOP.slice(1):
		_drag(place)
	await _picture("drawing", [LOOP.back()])
	_drag(Vector2(2.6, 5.3))
	await _picture("preview", [Vector2(2.6, 5.3)])
	_touch(Vector2(2.6, 5.3), false)
	_touch(main.view.camera.screen_to_ground(main.BOXES[0].get_center()), true)
	_drag(Vector2(7.5, 3.1))
	await _picture("carrying", [Vector2(7.5, 3.1)])
	_touch(Vector2(7.5, 3.1), false)
	main.hands.trains.all[0].goes = true
	_step(2900)
	await _picture("running")
	main.view.camera.look_at_floor(Vector2(8, 5), 48)
	for loop in [LARGE, INNER]:
		_draw_loop(loop)
	main._press("show all")
	_step(1500)
	await _picture("large")
	main.view.camera.look_at_floor(Vector2(18, 0), 104)
	await _picture("slid")
	main.view.camera.look_at_floor(Vector2(10, 3), 156)
	await _picture("near")
	main.view.camera.look_at_floor(Vector2(8.5, 5), 48)
	for place in [Vector2(14, -6.5), Vector2(-8.5, 7), Vector2(25.5, 10), Vector2(10, 11.5), Vector2(8, -0.5)]:
		_place_train(place)
	_step(1500)
	await _picture("many")
	for place in [Vector2(-0.5, 5), Vector2(0, -3.5)]:
		_place_train(place)
	_step(200)
	await _picture("no-more")
	main._press("speed")
	for row in main.Speed.ROWS.size():
		main.speed.choose(row)
		_step(3000)
		await _picture("speed-%d" % (row + 1))
	main._press("back")
	await _picture("after-speed")
	main._press("clear")
	await _picture("cleared")
	_draw_loop(LOOP + [Vector2(2.6, 5.3)])
	for place in [Vector2(6, 2.5), Vector2(10.7, 7.5)]:
		_place_train(place)
	# The end of a curve that sticks out from under the second train.
	_hold(1, Vector2(12.5, 7.3))
	_drag(Vector2(6.5, 5.6), 1)
	_touch(Vector2(4.6, 0.5), true, 2)
	_drag(Vector2(12.2, 0.4), 2)
	await _picture("together", [Vector2(6.5, 5.6), Vector2(12.2, 0.4)])
	main._press("clear")
	for line in [[1, 7, 3], [10, 15, 4], [2, 7, 8], [9, 14, 8], [9, 10, 1]]:
		for x in range(line[0], line[1]):
			main.hands.layout.put("straight", Vector2i(x, line[2]), 0)
	_place_train(Vector2(3, 3.5))
	main.hands.trains.all[0].goes = false
	_hold(1, Vector2(9.5, 1.5))
	_drag(Vector2(7.8, 9.3), 1)
	_touch(Vector2(7.3, 3.5), true, 2)
	_drag(Vector2(8.8, 4.0), 2)
	await _picture("snap", [Vector2(7.8, 9.3), Vector2(8.8, 4.0)])
	_touch(Vector2(7.8, 9.3), false, 1)
	_touch(Vector2(8.8, 4.0), false, 2)
	await _picture("snapped")
	main._press("clear")
	await _all_pieces()
	await _full_table()
	main._press("clear")
	await _village()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Pictures saved")
	quit()

## A loop with a siding, a bridge above another line, and a crossing.
func _all_pieces() -> void:
	var layout: RefCounted = main.hands.layout
	for x in [3, 4, 5, 6, 12]:
		layout.put("straight", Vector2i(x, 2), 0)
	layout.put("bridge", Vector2i(7, 2), 0)
	layout.put("curve", Vector2i(13, 2), 0)
	layout.put("switch_left", Vector2i(14, 4), 1)
	layout.put("straight", Vector2i(14, 6), 1)
	layout.put("curve", Vector2i(14, 7), 1)
	for x in range(3, 13):
		layout.put("straight", Vector2i(x, 8), 2)
	layout.put("curve", Vector2i(2, 8), 2)
	for y in [4, 5, 6]:
		layout.put("straight", Vector2i(1, y), 3)
	layout.put("curve", Vector2i(1, 3), 3)
	for y in range(-1, 11):
		layout.put("straight", Vector2i(9, y), 1)
	layout.put("switch_right", Vector2i(3, 5), 0)
	layout.put("straight", Vector2i(5, 5), 0)
	for toy in [["tree", Vector2i(12, 5)], ["tree", Vector2i(11, 4)], ["house", Vector2i(6, 6)], ["tree", Vector2i(3, 0)]]:
		layout.put(toy[0], toy[1], 0)
	for place in [Vector2(9.5, 1.8), Vector2(9.4, 3.2), Vector2(4, 8.5)]:
		_place_train(place)
		main.hands.trains.all.back().goes = false
	await _picture("above-and-below")
	main.view.camera.look_at_floor(Vector2(9.5, 3), 156)
	await _picture("bridge-near")
	main._press("follow %d" % main.hands.trains.all[0].color)
	_step(1500)
	await _picture("following-on-a-bridge")
	main._press("follow %d" % main.hands.trains.all[0].color)
	main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
	main.hands.trains.clear()
	_touch(Vector2(9.5, 1.8), true, 1)
	_step(500)
	_drag(Vector2(9.5, 4.2), 1)
	var slot: Vector2 = main.Boxes.list(0).position + Vector2(56, 60)
	_touch(main.view.camera.screen_to_ground(slot), true, 2)
	_drag(Vector2(6.8, 5.2), 2)
	await _picture("in-the-hand", [Vector2(9.5, 4.2), Vector2(6.8, 5.2)])

## The table of the speed test in the game itself, with trees between the tracks.
func _full_table() -> void:
	var full: Node2D = main.Speed.new(main.view)
	full._lay_table(false)
	main.hands = full.hands
	full.free()
	main.hands.drop()
	for place in [[2, 1], [4, 1], [6, 2], [9, 1], [12, 1], [14, 2], [1, 7], [5, 7], [7, 8], [10, 7], [13, 7], [14, 9], [0, 5], [15, 5], [1, -1], [11, -1], [1, 11], [13, 11]]:
		main.hands.layout.put("tree", Vector2i(place[0], place[1]), 0)
	main._press("show all")
	_step(3000)
	await _picture("full")
	main._press("follow 4")
	_step(6000)
	await _picture("full-following")

## Track pieces of every kind among scenery of every kind.
func _village() -> void:
	for box in 2:
		main._press("tab %d %d" % [box, box + 2])
	main.boxes.slid[1] = 5.0 * main.Boxes.TOY_HEIGHT
	_touch(main.view.camera.screen_to_ground(main.Boxes.list(0).position + Vector2(56, 2.5 * main.Boxes.TOY_HEIGHT)), true)
	_drag(Vector2(5.5, 5))
	await _picture("scenery-box", [Vector2(5.5, 5)])
	_touch(Vector2(5.5, 5), false)
	main._press("clear")
	for piece in VILLAGE:
		if not main.hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3]):
			push_error("No room for a %s" % piece[0])
	main._press("show all")
	for place in [Vector2(5, 0.5), Vector2(4, 8.5), Vector2(10.5, 3)]:
		_place_train(place)
		main.hands.trains.all.back().goes = false
	main.boxes.slid[1] = 0.0
	main.boxes.slid[0] = 3.0 * main.Boxes.TOY_HEIGHT
	await _picture("village")
	var finger: Vector2 = Vector2(11.5, 8.5)
	_touch(main.view.camera.screen_to_ground(main.Eraser.PLACES[0].get_center()), true)
	for x in [9.5, 10.5]:
		_drag(finger + Vector2(x - 11.5, 0))
		main._process(0.0)
		clock += 400
		main._process(0.0)
	_drag(finger)
	await _picture("eraser", [finger])
	_touch(finger, false)
	for i in 2:
		main._press("take back")
	main.view.camera.look_at_floor(Vector2(8, 4), 130)
	await _picture("village-near")
	main.hands.trains.all[0].goes = true
	main._press("follow %d" % main.hands.trains.all[0].color)
	_step(1500)
	await _picture("menu")
	main._press("turn")
	_step(1500)
	await _picture("menu-backward")
	for color in Follow.PLACES.size():
		main.hands.trains.all[0].color = color
		main.queue_redraw()
		await _picture("menu-%d" % color)

func _draw_loop(points: Array) -> void:
	_touch(points[0], true)
	for place in points.slice(1):
		_drag(place)
	_touch(points.back(), false)

func _hold(finger: int, at: Vector2) -> void:
	_touch(at, true, finger)
	_step(400)

func _place_train(at: Vector2) -> void:
	_touch(main.view.camera.screen_to_ground(main.BOXES[0].get_center()), true)
	_drag(at)
	_touch(at, false)
	main.hands.trains.all.back().goes = true

func _step(milliseconds: int) -> void:
	for i in roundi(milliseconds / 16.0):
		clock += 16
		main._process(0.016)

func _picture(title: String, fingers := []) -> void:
	var mark := Node2D.new()
	for finger in fingers:
		mark.draw.connect(func(): mark.draw_circle(main.view.camera.ground_to_screen(finger), 30, Color(1, 1, 1, 0.55)))
	root.add_child(mark)
	main._process(0.0)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1920, 1080):
		push_error("The picture is %s" % image.get_size())
	image.save_png("%s/%s.png" % [folder, title])
	mark.free()

func _touch(at: Vector2, is_down: bool, finger := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = main.view.camera.ground_to_screen(at)
	event.pressed = is_down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	clock += 200

func _drag(at: Vector2, finger := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = main.view.camera.ground_to_screen(at)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

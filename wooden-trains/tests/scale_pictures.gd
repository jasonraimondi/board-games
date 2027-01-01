extends SceneTree

## Opens a window and saves pictures of a table that shows how large the toys are beside each other to a folder.

const Eraser := preload("res://eraser.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Trains := preload("res://trains.gd")
const Sizes := preload("res://sizes.gd")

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
	Saved.path = "user://scale-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return 1000
	root.add_child(main)
	main.set_process(false)
	_table()
	main.view.camera.look_at_floor(Vector2(7, 5), 80)
	await _picture("scale-table")
	main.view.camera.look_at_floor(Vector2(4.55, 4.4), 156)
	await _picture("scale-close")
	for size in ["smaller", "big"]:
		Sizes.show(size)
		await _picture("scale-close-" + size)
	Sizes.show(Sizes.USUAL)
	main.view.camera.look_at_floor(Vector2(7, 6), 40)
	await _picture("scale-far")
	main._press("clear")
	_row()
	main.view.camera.look_at_floor(Vector2(7.6, 5), 104)
	await _picture("scale-row")
	main._press("clear")
	_neighbors()
	main.view.camera.look_at_floor(Vector2(4.5, 4), 156)
	await _picture("scale-neighbors")
	await _picture("scale-frames", ["duck", "car", "cow", "girl"])
	main.view.camera.look_at_floor(Vector2(4.5, 4), 40)
	await _picture("scale-frames-far", ["duck", "car", "cow", "girl"])
	main._press("clear")
	_joined()
	main.view.camera.look_at_floor(Vector2(7.5, 5), 92)
	await _picture("scale-joined")
	DirAccess.remove_absolute(Saved.path)
	print("Scale pictures saved")
	quit()

func _put(kind: String, x: int, y: int, turn := 0) -> void:
	if not main.hands.layout.put(kind, Vector2i(x, y), turn):
		push_error("No room for %s at %d, %d" % [kind, x, y])

## A car that drives this way, this far along its cell.
func _drive(x: int, y: int, to: int, along := 0.5) -> void:
	main.hands.layout.lay_on_road(main.hands.layout._last_id + 1, "car", Vector2i(x, y), Vector2i(Lanes.opposite(to), to), along)

func _train(at: Vector2) -> void:
	var train: RefCounted = main.hands.trains.landing(at)
	train.color = main.hands.trains.all.size()
	main.hands.trains.add(train)

func _table() -> void:
	for piece in [["curve", 13, 0, 0], ["curve", 14, 10, 1], ["curve", 1, 11, 2], ["curve", 0, 1, 3]]:
		_put(piece[0], piece[1], piece[2], piece[3])
	for x in range(2, 13):
		if x < 5 or x > 7:
			_put("straight", x, 0)
		_put("straight", x, 11)
	_put("station", 7, 0, 2)
	for y in range(2, 10):
		_put("straight", 0, y, 1)
		_put("straight", 14, y, 1)
	for line in [[Vector2i(-2, 3), Vector2i(12, 3), Vector2i(12, 9), Vector2i(5, 9)], [Vector2i(5, 3), Vector2i(5, 13)]]:
		Roads.draw(main.hands, line)
	for toy in [["barn", 8, 4], ["cow", 6, 4], ["farmer", 7, 4, 1], ["dog", 7, 5], ["cow", 7, 7, 2], ["horse", 6, 5], ["pig", 6, 6], ["sheep", 8, 6], ["sheep", 9, 7, 2],
			["pond", 10, 7], ["duck", 10, 6], ["duck", 7, 6, 2], ["fence", 6, 8], ["fence", 7, 8], ["fence", 8, 8], ["fence", 9, 8], ["cow", 11, 5, 2],
			["house", 1, 5], ["house", 1, 7], ["girl", 3, 6, 1], ["tree", 4, 5], ["tree", 1, 9], ["round_tree", 4, 7], ["bush", 3, 8], ["car", 3, 5],
			["conductor", 4, 1, 1], ["girl", 8, 1, 1], ["car", 8, 2], ["tree", 2, 1], ["tree", 11, 1], ["windmill", 2, 13], ["round_tree", 13, 7],
			["horse", 9, 13], ["tree", 13, 13]]:
		_put(toy[0], toy[1], toy[2], toy[3] if toy.size() > 3 else 0)
	for car in [[-1, 3, 0, 0.7], [1, 3, 2, 0.6], [7, 3, 0, 0.5], [7, 3, 2, 0.5], [12, 6, 1, 0.5], [5, 7, 3, 0.5], [5, 5, 1, 0.4], [8, 9, 0, 0.5], [9, 9, 2, 0.3]]:
		_drive(car[0], car[1], car[2], car[3])
	_train(Vector2(0.5, 3.5))
	_train(Vector2(6.5, 0.5))

## All toys side by side below a train.
func _row() -> void:
	for x in range(1, 15):
		_put("straight", x, 4)
	for toy in [["car", 1], ["horse", 2], ["cow", 3], ["pig", 4], ["sheep", 5], ["dog", 6], ["duck", 7], ["farmer", 8, 1], ["girl", 9, 1], ["bush", 10], ["tree", 11],
			["house", 12]]:
		_put(toy[0], toy[1], 5, toy[2] if toy.size() > 2 else 0)
	_train(Vector2(3, 4.5))

## A person beside a door, a cow beside a car, a car beside a wagon.
func _neighbors() -> void:
	for x in range(0, 10):
		_put("straight", x, 2)
	_train(Vector2(4, 2.5))
	for toy in [["car", 3, 3], ["cow", 4, 3], ["house", 1, 4], ["farmer", 1, 5, 1], ["girl", 2, 5, 1], ["horse", 6, 4], ["conductor", 7, 4, 1], ["barn", 7, 5], ["dog", 5, 5],
			["duck", 4, 6], ["sheep", 2, 6]]:
		_put(toy[0], toy[1], toy[2], toy[3] if toy.size() > 3 else 0)

## A long train on a ring with switches, small toys beside them, and the eraser on a cow.
func _joined() -> void:
	for piece in [["curve", 13, 0, 0], ["curve", 14, 8, 1], ["curve", 1, 9, 2], ["curve", 0, 1, 3], ["switch_right", 4, 0, 0], ["switch_left", 9, 9, 0]]:
		_put(piece[0], piece[1], piece[2], piece[3])
	for x in range(2, 13):
		for y in [0, 9]:
			if main.hands.layout.is_free(Vector2i(x, y)):
				_put("straight", x, y)
	for y in range(2, 8):
		_put("straight", 0, y, 1)
		_put("straight", 14, y, 1)
	for toy in [["house", 4, 4], ["girl", 6, 4, 1], ["car", 6, 5], ["tree", 3, 6], ["barn", 10, 4], ["farmer", 9, 5, 1], ["horse", 10, 7], ["cow", 8, 6], ["sheep", 7, 7], ["duck", 3, 1],
			["dog", 5, 6], ["bush", 12, 6]]:
		_put(toy[0], toy[1], toy[2], toy[3] if toy.size() > 3 else 0)
	var like := Trains.Train.new()
	like.wagons = 15
	var train: RefCounted = main.hands.trains.landing(Vector2(14.5, 5.5), like)
	main.hands.trains.add(train)
	for id in main.hands.layout.pieces:
		if main.hands.layout.pieces[id].kind == "switch_right":
			main.hands.layout.let_alternate(id, true)
	main.view.camera.look_at_floor(Vector2(7.5, 5), 92)
	main._down(5, Eraser.PLACES[0].get_center())
	main._move(5, main.view.camera.ground_to_screen(Vector2(8.5, 6.5)))

## The eraser covers a toy that is about to go.
func _fade(kinds: Array) -> void:
	var pieces: Dictionary = main.hands.layout.pieces
	for id in pieces:
		if pieces[id].kind in kinds:
			main.hands.fading[id] = true
	main.view.present(main.hands)

func _picture(title: String, fading := []) -> void:
	main._process(0.0)
	_fade(fading)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

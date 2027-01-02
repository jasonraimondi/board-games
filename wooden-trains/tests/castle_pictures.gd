extends SceneTree

## Saves pictures of the castle to the folder that is given.

const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")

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
	Saved.path = "user://pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main._process(0)
	main.set_process(false)
	_turns()
	await _picture("castle-four-turns", Vector2(13, 2.6), 72)
	main.hands.clear()
	lay_table(main.hands)
	await _picture("castle-table", Vector2(8, 5.5), 104)
	for side in 2:
		main._press("drawer %d 0" % side)
	main.drawers.advance(1, 0)
	await _picture("castle-in-the-drawer", Vector2(8, 5.5), 104)
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Castle pictures saved")
	quit()

func _picture(name: String, middle: Vector2, cell: float) -> void:
	main.view.camera.look_at_floor(middle, cell)
	main.view.show_controls(main.drawers, main.hands, main.follow.shelf(main.hands.trains.all))
	main.view.show_erasers(main.eraser)
	main.view.show_bins([], main.hands)
	main.view.present(main.hands)
	main.queue_redraw()
	for i in 5:
		await process_frame
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print(name)

static func _train(hands: RefCounted, id: int, at: float, engine: int, kinds: Array, color: int) -> void:
	var train := Trains.Train.new()
	train.engine = engine
	train.wagons = kinds.size()
	train.kinds.assign(kinds)
	train.color = color
	train.track.assign([Vector2i(id, 1)])
	train.at = at
	hands.trains.add(train)

## The castle in its four turns, each with a train near its top.
func _turns() -> void:
	for turn in 4:
		var at := Vector2i((Vector2(3.5 + 6.5 * turn, 4.5) - Kinds.middle("castle", turn)).floor())
		_train(main.hands, main.hands.layout.put("castle", at, turn), 10.5, turn, [Stock.BOX, Stock.FLAT, Stock.BOX], turn)

static func lay_table(hands: RefCounted) -> void:
	var layout: RefCounted = hands.layout
	for piece in [["castle", 3, 6, 0], ["curve", 14, 6, 0], ["straight", 15, 8, 1], ["curve", 15, 9, 1], ["station", 7, 10, 0], ["curve", 2, 10, 2], ["straight", 1, 8, 1], ["curve", 1, 7, 3],
			["curve", 10, 1, 3], ["curve", 14, 0, 0], ["curve", 15, 3, 1], ["curve", 11, 4, 2], ["straight", 10, 2, 1], ["straight", 15, 2, 1],
			["straight", 12, 0, 0], ["straight", 13, 0, 0], ["straight", 12, 4, 0], ["straight", 13, 4, 0],
			["barn", 12, 2, 0], ["house", 11, 8, 0], ["tree", 13, 8, 0], ["round_tree", 14, 8, 0], ["windmill", 1, 1, 0], ["tree", 1, 4, 0], ["round_tree", 9, 1, 0], ["tree", 9, 3, 0], ["bush", 14, 2, 0],
			["cow", 4, 8, 0], ["sheep", 5, 9, 1], ["horse", 6, 8, 2], ["farmer", 3, 9, 0], ["girl", 8, 8, 0], ["boy", 9, 8, 1], ["red_haired_girl", 10, 9, 0]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(3, 14):
		for y in [6, 10]:
			layout.put("straight", Vector2i(x, y), 0)
	_train(hands, layout.owner_of(Vector2i(4, 4)), 9.5, Stock.STEAM, [Stock.BOX, Stock.FLAT, Stock.BOX], 0)
	_train(hands, layout.owner_of(Vector2i(7, 10)), 2.9, Stock.DIESEL, [Stock.COACH, Stock.COACH], 1)

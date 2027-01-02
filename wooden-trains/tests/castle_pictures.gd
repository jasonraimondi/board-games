extends SceneTree

## Saves pictures of the castle, of the night and of the page of the settings to the folder that is given.

const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")

var folder := ""
var main: Node2D
var dark := 0.0

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://pictures-test.json"
	Sound.path = "user://pictures-test.cfg"
	DirAccess.remove_absolute(Sound.path)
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
	main.hands.bring(1, "castle", main.view.camera.screen_to_ground(Vector2(170, 620)))
	await _picture("castle-in-a-hand", Vector2(8, 5.5), 104)
	main.hands.cancel(1)
	dark = 1.0
	await _picture("night-with-drawers", Vector2(8, 5.5), 104)
	for side in 2:
		main._press("drawer %d 0" % side)
	main.drawers.advance(1, 1000)
	await _picture("night-table", Vector2(8, 5.5), 104)
	dark = 0.5
	await _picture("night-dusk", Vector2(8, 5.5), 104)
	dark = 1.0
	_lay_jobs()
	await _picture("night-far", Vector2(8, 10), TableCamera.CELL_FAR)
	await _picture("night-jobs", Vector2(8, 15), 90)
	main.hands.bring(1, "cow", Vector2(8.3, 5))
	for level in [0.0, 1.0]:
		dark = level
		await _picture("near-by-%s" % ("night" if level else "day"), Vector2(6, 1.5), TableCamera.CELL_NEAR, [0, 1])
	main.hands.clear()
	await _farm()
	main.hands.clear()
	await _rescue()
	await _settings_page()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Castle pictures saved")
	quit()

func _picture(name: String, middle: Vector2, cell: float, bins := []) -> void:
	main.view.camera.look_at_floor(middle, cell)
	main.view.show_controls(main.drawers, main.hands, main.follow.shelf(main.hands.trains.all))
	main.view.show_erasers(main.eraser)
	main.view.show_bins(bins, main.hands)
	main.view.present(main.hands)
	while dark and main.view.find_glass():
		pass
	main.view.show_night(dark, main.hands)
	await _shot(name)

func _shot(name: String) -> void:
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

## Below the table: a crane, a shed and a wash, a road with cars, animals and a pond.
func _lay_jobs() -> void:
	var layout: RefCounted = main.hands.layout
	for piece in [["crane", 1, 14, 0], ["shed", 6, 14, 0], ["wash", 11, 14, 0], ["straight", 4, 14, 0], ["straight", 5, 14, 0], ["straight", 9, 14, 0], ["straight", 10, 14, 0], ["end_stop", 14, 14, 0], ["end_stop", 0, 14, 2],
			["turntable", 1, 18, 0], ["tunnel", 5, 18, 0], ["drawbridge", 8, 18, 0], ["pond", 12, 18, 0], ["sheep", 13, 17, 0], ["cow", 14, 18, 1], ["farmer", 11, 17, 0], ["shepherd", 10, 16, 0], ["boat", 0, 16, 0]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in 12:
		layout.join_street(Vector2i(2 + x, 16), 0)
	layout.put("car", Vector2i(3, 16), 0)
	layout.put("school_bus", Vector2i(7, 16), 0)
	_train(main.hands, layout.owner_of(Vector2i(6, 14)), 2.8, Stock.ELECTRIC, [Stock.ELECTRIC_COACH, Stock.FLAT], 3)
	main.hands.cranes.advance(0.01)

## Corn and hearts, and a shepherd who greets a person.
func _farm() -> void:
	seed(3)
	var hands: RefCounted = main.hands
	for toy in [["farmer", 5, 5], ["cow", 7, 5], ["sheep", 6, 7], ["pig", 4, 7], ["house", 9, 3], ["shepherd", 10, 7], ["girl", 12, 7]]:
		hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)
	var wanted := ["corn", "hearts"]
	for frame in 60 * 90:
		hands.walkers.advance(1 / 60.0)
		hands.visits.advance(1 / 60.0)
		hands.feeding.advance(1 / 60.0, [])
		if wanted.size() == 2 and _lies_there(hands.feeding.grains()) or wanted.size() == 1 and hands.feeding.hearts.any(func(heart): return heart.age > 0.5) and hands.visits.heart < 2:
			await _picture("night-" + wanted.pop_front(), Vector2(8, 5.5), 104)
		if wanted.is_empty():
			return

static func _lies_there(corn: Array[Vector3]) -> bool:
	return corn.size() > 6 and corn.all(func(at): return at.y == 0)

## The rescue train on the climb, after a crash there.
func _rescue() -> void:
	seed(4)
	var hands: RefCounted = main.hands
	hands.trains.let_crash(true)
	lay_table(hands)
	hands.trains.clear()
	var castle: int = hands.layout.find("castle")
	for i in 2:
		_train(hands, castle, [6.0, 11.0][i], i, [Stock.BOX], i)
		hands.trains.all[i].way = [1, -1][i]
		hands.trains.all[i].goes = true
	for frame in 60 * 60:
		hands.trains.advance(1 / 60.0)
		hands.rescue.advance(1 / 60.0)
		if hands.rescue.cars and hands.rescue.away < 0.01:
			break
	for level in [0.0, 1.0]:
		dark = level
		await _picture("rescue-by-%s" % ("night" if level else "day"), Vector2(7, 4.5), 130)

func _settings_page() -> void:
	main._press("settings")
	await _shot("settings")
	for card in ["night", "crashes", "sound", "sizes"]:
		main._press(card)
	await _shot("settings-changed")
	for card in ["night", "crashes", "sound", "sizes", "sizes"]:
		main._press(card)
	main._press("close")

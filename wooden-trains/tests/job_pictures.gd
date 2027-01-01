extends SceneTree

## Opens a window and saves pictures of trains at stations, with people and things on them, to a folder.

const Pictures := preload("res://tests/pictures.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")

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
	Saved.path = "user://job-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	_station()
	await _picture("job-station", Vector2(8, 3.1), 200)
	var steam: Trains.Train = main.hands.trains.all[1]
	await _picture("job-cow", main.hands.trains.cars(steam)[1].origin + Vector2(0, -0.4), 330)
	main.view.camera.look_at_floor(Vector2(10, 5), 110)
	main.follow.hides = false
	main.drawers.press(0, 3, clock)
	await _frames(40)
	root.get_texture().get_image().save_png(folder.path_join("job-drawer.png"))
	main.drawers.open.clear()
	main._press("clear")
	_loads()
	await _picture("job-loads", Vector2(7, 3.8), 150)
	main._press("clear")
	_people()
	Sizes.show("big")
	await _picture("job-people", Vector2(8, 5), 156)
	Sizes.show(Sizes.USUAL)
	main.free()
	DirAccess.remove_absolute(Saved.path)
	print("Job pictures saved")
	quit()

func _train(at: Vector2, engine: int, kinds: Array) -> Trains.Train:
	var like := Trains.Train.new()
	like.engine = engine
	like.wagons = kinds.size()
	like.kinds.assign(kinds)
	var train: Trains.Train = main.hands.trains.landing(at, like)
	train.color = main.hands.next_color(engine)
	main.hands.trains.add(train)
	return train

## A train stands at the station, with people on the way to it, and the cargo train goes by on the other track.
func _station() -> void:
	seed(2)
	var layout: RefCounted = main.hands.layout
	layout.put("station", Vector2i(7, 2), 0)
	for x in range(-9, 28):
		if x < 7 or x > 9:
			layout.put("straight", Vector2i(x, 2), 0)
		layout.put("straight", Vector2i(x, 5), 0)
	for toy in [["house", 2, 0], ["tree", 5, -1], ["round_tree", 12, 0], ["barn", 13, 7], ["bush", 11, 3], ["farmer", 12, 4], ["shepherd", 4, 7], ["boy", 6, 0], ["grandmother", 8, 0], ["grandfather", 10, 0], ["traveler", 9, -1], ["red_haired_girl", 7, -1]]:
		layout.put(toy[0], Vector2i(toy[1], toy[2]), 1)
	var coaches := _train(Vector2(1, 2.5), Stock.DIESEL, [Stock.COACH, Stock.COACH, Stock.FLAT])
	var cargo := _train(Vector2(10, 5.5), Stock.STEAM, [Stock.FLAT, Stock.FLAT, Stock.BOX])
	main.hands.trains.put_on(cargo, Vector2i(1, 0), {"kind": "cow"})
	main.hands.trains.put_on(cargo, Vector2i(2, 0), {"kind": "tree"})
	main.hands.trains.put_on(coaches, Vector2i(3, 0), {"kind": "girl"})
	coaches.goes = true
	for frame in 60 * 20:
		if coaches.stops_for > 0 and (coaches.stops_for < 0.6 or coaches.loads.size() >= 3):
			break
		clock += 16
		main._process(1 / 60.0)

func _loads() -> void:
	for y in [1, 3, 5]:
		for x in range(-2, 18):
			main.hands.layout.put("straight", Vector2i(x, y), 0)
	var row := _train(Vector2(6, 1.5), 1, range(8).map(func(_i): return Stock.FLAT))
	for car in 8:
		main.hands.trains.put_on(row, Vector2i(car + 1, 0), {"kind": ["cow", "horse", "sheep", "pig", "dog", "shepherd", "duck", "farmer"][car]})
	row = _train(Vector2(6, 3.5), 2, range(8).map(func(_i): return Stock.FLAT))
	for car in 7:
		main.hands.trains.put_on(row, Vector2i(car + 1, 0), {"kind": ["car", "boat", "tree", "round_tree", "bush", "conductor", "girl"][car]})
	row = _train(Vector2(5, 5.5), Stock.EXPRESS, [Stock.TENDER, Stock.SALON, Stock.COACH, Stock.COACH, Stock.FLAT, Stock.FLAT])
	main.hands.trains.put_on(row, Vector2i(2, 0), {"kind": "girl", "rides": true})
	main.hands.trains.put_on(row, Vector2i(3, 0), {"kind": "conductor", "rides": true})
	main.hands.trains.put_on(row, Vector2i(4, 0), {"kind": "girl", "rides": true})
	main.hands.trains.put_on(row, Vector2i(5, 0), {"kind": "girl", "rides": true})

func _people() -> void:
	var all: Array = main.hands.Scenery.PEOPLE
	for i in all.size():
		for turn in 4:
			main.hands.layout.stand(main.hands.layout.put(all[i], Vector2i(4 + i, 3 + turn), turn), Vector2(4.5 + i, 3.5 + turn), turn * PI / 2)
	for id in main.hands.layout.walkers:
		main.hands.layout.walkers[id].rest = 1000.0

func _picture(name: String, middle: Vector2, cell: float) -> void:
	main.follow.hides = true
	main.view.camera.look_at_floor(middle, cell)
	await _frames(40 if name != "job-station" else 4)
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print(name)

## The clock stands still, and toys go on with the frames.
func _frames(count: int) -> void:
	for i in count:
		await process_frame

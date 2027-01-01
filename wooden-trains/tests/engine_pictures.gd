extends SceneTree

## Opens a window and saves pictures of the newer engines, their wagons and the cabooses to a folder.

const Fixture := preload("res://tests/board_fixture.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const Roads := preload("res://tests/roads.gd")
const Water := preload("res://tests/water_pictures.gd")
const DOWN := PI / 2
const RED := 0
const BLUE := 1
const GREEN := 2
const PURPLE := 3
const TURQUOISE := 6

var folder := ""
var only := ""
var main: Node2D
## Cars that stand for a close picture, each as [kind, color, pose].
var placed := []
var nodes: Array[Node] = []

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	only = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://engine-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return 1000
	root.add_child(main)
	main.set_process(false)
	for it in [["diesel", _diesels, Vector2(2.3, 0.72), 540.0], ["smoke-stack-train", _westerns, Vector2(2.3, 0.72), 540.0], ["cabooses", _cabooses, Vector2(2.0, 0.75), 470.0],
			["bullet-and-electric", _others, Vector2(1.85, 1.33), 412.0], ["all-together", _everything, Vector2(4.5, 1.6), 262.0], ["colors", _colors, Vector2(7.0, 4.0), 130.0]]:
		if only in ["", it[0]]:
			_clear()
			it[1].call()
			await _close_picture(it[0], it[2], it[3])
	for it in [["table", _table], ["drawer", _drawer], ["menu", _menu], ["menus", _menus], ["train-western", _train.bind(Stock.WESTERN)], ["train-bullet", _train.bind(Stock.BULLET)], ["train-electric", _train.bind(Stock.ELECTRIC)],
			["train-diesel", _train.bind(Stock.DIESEL)], ["buffer", _buffer], ["turntable", _turntable], ["tight-curves", _tight_curves], ["riders", _riders]]:
		if only in ["", it[0]]:
			_clear()
			await it[1].call(it[0])
	DirAccess.remove_absolute(Saved.path)
	print("Engine pictures saved")
	quit()

func _clear() -> void:
	main._press("clear")
	main._press("show all")
	main.hands.trains.clear()
	main.hands.layout.boats.clear()
	# So that the smoke of the last picture is gone.
	main.hands.motion.advance(10.0)
	main.drawers.open.clear()
	main.follow.hides = false
	main.modulate.a = 1
	placed.clear()
	for node in nodes:
		node.free()
	nodes.clear()

func _put(kind: String, x: int, y: int, turn := 0) -> void:
	if not main.hands.layout.put(kind, Vector2i(x, y), turn):
		push_error("No room for %s at %d, %d" % [kind, x, y])

func _rows(ys: Array, from: int, to: int) -> void:
	for y in ys:
		for x in range(from, to):
			_put("straight", x, y)

func _column(x: int) -> void:
	for y in range(-1, 5):
		_put("straight", x, y, 1)

## The middle of the first car is here, and the others are behind it.
func _line_up(kinds: Array, color: int, x: float, y: float, angle := 0.0) -> void:
	for i in kinds.size():
		var at: Vector2 = Vector2(x, y) - Vector2.from_angle(angle) * (Trains.CARS[i] - Trains.CARS[0])
		placed.append([kinds[i], color, Transform3D(Basis(Vector3.UP, -angle), Vector3(at.x, 0, at.y))])

func _diesels() -> void:
	_rows([0, 1], -1, 3)
	_column(3)
	_line_up([Stock.EXPRESS, Stock.TENDER], RED, 2.4, 0.5)
	_line_up([Stock.DIESEL, Stock.COACH], BLUE, 2.4, 1.5)
	_line_up([Stock.DIESEL, Stock.COACH], BLUE, 3.5, 1.4, DOWN)

func _westerns() -> void:
	_rows([0, 1], -1, 3)
	_column(3)
	_line_up([Stock.EXPRESS, Stock.TENDER], RED, 2.4, 0.5)
	_line_up([Stock.WESTERN, Stock.COAL_CAR], TURQUOISE, 2.4, 1.5)
	_line_up([Stock.WESTERN, Stock.COAL_CAR], TURQUOISE, 3.5, 1.4, DOWN)

func _cabooses() -> void:
	_rows([0, 1], -1, 3)
	_column(3)
	_line_up([Stock.EXPRESS, Stock.TENDER], RED, 2.4, 0.5)
	_line_up([Stock.COAL_CAR, Stock.BALCONY, Stock.LOOKOUT], TURQUOISE, 2.4, 1.5)
	_line_up([Stock.LOOKOUT], RED, 3.5, 1.5, -DOWN)

func _others() -> void:
	_rows([0, 1], -1, 3)
	_column(3)
	_line_up([Stock.EXPRESS], RED, 2.45, 0.5)
	_line_up([Stock.ELECTRIC, Stock.ELECTRIC_COACH], GREEN, 1.4, 0.5)
	_line_up([Stock.BULLET, Stock.BULLET_COACH, Stock.BULLET_COACH], PURPLE, 2.4, 1.5)
	_line_up([Stock.ELECTRIC], GREEN, 3.5, 0.6, DOWN)
	_line_up([Stock.BULLET], PURPLE, 3.5, 2.0, DOWN)

func _everything() -> void:
	_rows([0, 1, 2], 0, 9)
	_line_up([Stock.EXPRESS, Stock.TENDER, Stock.SALON, Stock.BALCONY], RED, 4.55, 0.5)
	_line_up([Stock.WESTERN, Stock.COAL_CAR, Stock.LOOKOUT], TURQUOISE, 7.6, 0.5)
	_line_up([Stock.DIESEL, Stock.COACH, Stock.COACH, Stock.BALCONY], BLUE, 4.55, 1.5)
	_line_up([Stock.ELECTRIC, Stock.ELECTRIC_COACH, Stock.LOOKOUT], GREEN, 7.6, 1.5)
	_line_up([Stock.BULLET, Stock.BULLET_COACH, Stock.BULLET_COACH, Stock.BULLET_COACH], PURPLE, 6.0, 2.5)

## Everything that shows the color of its train, in every color.
func _colors() -> void:
	_rows(range(8), 0, 14)
	for color in Trains.MOST:
		var x := 13.5
		for kinds in [[Stock.DIESEL, Stock.COACH], [Stock.WESTERN, Stock.COAL_CAR], [Stock.BULLET, Stock.BULLET_COACH], [Stock.ELECTRIC, Stock.ELECTRIC_COACH]]:
			_line_up(kinds, color, x, color + 0.5)
			x -= 2.1

func _close_picture(title: String, middle: Vector2, cell: float) -> void:
	main.follow.hides = true
	main.modulate.a = 0
	for it in placed:
		var node := MeshInstance3D.new()
		node.mesh = main.view._car_meshes[Vector3i(it[0], 0 if Stock.is_caboose(it[0]) else it[1], 0)]
		node.transform = it[2]
		node.material_override = main.view._painted
		node.layers = View.STANDING
		main.view.add_child(node)
		nodes.append(node)
	# Nearer than the game allows, which look_at_floor() would not do.
	var camera: Camera3D = main.view.camera
	camera.look_at_floor(middle, cell)
	camera.cell = cell
	camera.size = 1080 / cell
	camera.far = 40
	camera.transform = Transform3D(camera.basis, Vector3(middle.x, 0, middle.y) + camera.basis.z * 15)
	await _save(title)

func _save(title: String) -> void:
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

func _bring(engine: int, at: Vector2, caboose := Stock.NO_CABOOSE) -> Trains.Train:
	var train: Trains.Train = main.hands.trains.landing(at, main.Hands.new_train(engine))
	if not train:
		push_error("No room for a %s at %s" % [Stock.NAMES[engine], at])
		return null
	train.color = main.hands.next_color(engine)
	main.hands.trains.add(train)
	while caboose != Stock.NO_CABOOSE and train.kind(train.wagons) != caboose:
		main.hands.trains.change_caboose(train)
	return train

func _drive(seconds: float) -> void:
	for train in main.hands.trains.all:
		train.goes = true
	for i in int(seconds * 60):
		main._process(1 / 60.0)

func _large_table() -> void:
	for piece in [["curve", 14, 0, 0], ["curve", 15, 9, 1], ["curve", 1, 10, 2], ["curve", 0, 1, 3], ["curve", 11, 3, 0], ["curve", 12, 7, 1], ["curve", 7, 8, 2], ["curve", 6, 4, 3]]:
		_put(piece[0], piece[1], piece[2], piece[3])
	_rows([0, 10], 2, 14)
	_rows([3, 8], 8, 11)
	for y in range(2, 9):
		_put("straight", 0, y, 1)
		_put("straight", 15, y, 1)
	for y in range(5, 7):
		_put("straight", 6, y, 1)
		_put("straight", 12, y, 1)
	Roads.draw(main.hands, [Vector2i(2, 2), Vector2i(13, 2)])
	for y in [4, 5, 6]:
		Water.flood(main.hands, [Vector2i(2, y), Vector2i(4, y)])
	for toy in [["house", 9, 5], ["girl", 8, 5, 1], ["farmer", 11, 6, 1], ["cow", 9, 6], ["sheep", 10, 6, 2], ["tree", 8, 7], ["round_tree", 11, 5], ["cow", 4, 8], ["horse", 2, 8, 2], ["tree", 5, 9], ["bush", 5, 7], ["tree", 14, 4],
			["dog", 13, 6], ["windmill", 14, 7], ["pig", 3, 9]]:
		main.hands.layout.lay({"kind": toy[0], "cell": Vector2i(toy[1], toy[2]), "turn": toy[3] if toy.size() > 3 else 0})

func _table(title: String) -> void:
	_large_table()
	_bring(Stock.WESTERN, Vector2(11, 0.5))
	_bring(Stock.BULLET, Vector2(8.5, 10.5))
	_bring(Stock.ELECTRIC, Vector2(0.5, 5.5), Stock.BALCONY)
	_bring(Stock.DIESEL, Vector2(9, 3.5), Stock.LOOKOUT)
	main.hands.trains.put_on(main.hands.trains.all[0], Vector2i(2, 0), {"kind": "cow"})
	_drive(3.0)
	await _save(title)

func _drawer(title: String) -> void:
	_large_table()
	for side in 2:
		Fixture.slot(main.drawers, "western", side)
	await _save(title)

func _menu(title: String) -> void:
	_large_table()
	var train := _bring(Stock.EXPRESS, Vector2(11, 0.5), Stock.LOOKOUT)
	main.follow.selected = train
	await _save(title)

## The shelf with the menu of every new train, with each caboose, without one, and without room for one.
func _menus(_title: String) -> void:
	_rows([5], 1, 15)
	for it in [[Stock.WESTERN, Stock.LOOKOUT, "western"], [Stock.BULLET, Stock.NO_CABOOSE, "bullet"], [Stock.ELECTRIC, Stock.BALCONY, "electric"], [Stock.DIESEL, Stock.NO_CABOOSE, "diesel"], [Stock.STEAM, Stock.BALCONY, "steam"]]:
		main.hands.trains.clear()
		var train := _bring(it[0], Vector2(11, 5.5), it[1])
		main.follow.selected = train
		if it[0] == Stock.STEAM:
			train.kinds.assign(range(Stock.ENGINES, Stock.NAMES.size() - 1))
			train.kinds[-1] = Stock.BALCONY
			train.wagons = train.kinds.size()
		if it[0] == Stock.DIESEL:
			while main.hands.trains.has_room_for_wagon(train):
				main.hands.trains.add_wagon(train)
		await _save("menu-%s" % it[2])

func _train(title: String, engine: int) -> void:
	_rows([0], -3, 10)
	_bring(engine, Vector2(3.0, 0.5))
	main.follow.hides = true
	_drive(1.2)
	var cars: Array = main.hands.trains.cars(main.hands.trains.all[0])
	var middle: Vector2 = (cars[0].origin + cars[-1].origin) / 2
	var camera: Camera3D = main.view.camera
	var cell := 1500.0 / (cars.size() * 0.94 + 0.3)
	camera.look_at_floor(middle, cell)
	camera.cell = cell
	camera.size = 1080 / cell
	camera.far = 40
	camera.transform = Transform3D(camera.basis, Vector3(middle.x, 0, middle.y) + camera.basis.z * 15)
	main.modulate.a = 0
	await _save(title)

func _buffer(title: String) -> void:
	for row in 4:
		_rows([row * 2], 0, 7)
		_put("end_stop", 7, row * 2)
	for row in 4:
		_bring([Stock.WESTERN, Stock.BULLET, Stock.ELECTRIC, Stock.EXPRESS][row], Vector2(4, row * 2 + 0.5))
	for i in 600:
		for train in main.hands.trains.all:
			train.goes = train.way > 0 and not train.turns
		main._process(1 / 60.0)
		if main.hands.trains.all.all(func(train): return train.way < 0 or train.turns):
			break
	main.view.camera.look_at_floor(Vector2(5.5, 3.5), 140)
	await _save(title)

func _turntable(title: String) -> void:
	_put("turntable", 5, 3)
	_rows([3], 1, 5)
	_rows([3], 8, 12)
	_bring(Stock.BULLET, Vector2(6.5, 3.5))
	main.view.camera.look_at_floor(Vector2(6.5, 3.5), 140)
	await _save(title)

## Narrow rings with the tightest curves at their ends, and a new engine on each.
func _tight_curves(title: String) -> void:
	for ring in 3:
		var joint := Vector3i(0, ring * 6 + 1, 0)
		for kind in ["straight", "straight", "tight_curve", "tight_curve", "straight", "straight", "tight_curve", "tight_curve"]:
			joint = _join(kind, joint)
		_bring([Stock.WESTERN, Stock.BULLET, Stock.ELECTRIC][ring], Vector2(1, ring * 3 + 0.5), [Stock.LOOKOUT, Stock.BALCONY, Stock.LOOKOUT][ring])
	main.view.camera.look_at_floor(Vector2(1, 4), 140)
	_drive(2.6)
	await _save(title)

## Lays a piece that turns right, or none, at this open joint, and returns its other end.
func _join(kind: String, joint: Vector3i) -> Vector3i:
	for turn in 4:
		for first in 2:
			var end := Kinds.ends(kind, Vector2i.ZERO, turn)[first]
			var cell := Vector2i(joint.x - end.x, joint.y - end.y) / 2
			var other := Kinds.ends(kind, cell, turn)[1 - first]
			if end.z == (joint.z + 2) % 4 and other.z == (joint.z if kind == "straight" else (joint.z + 1) % 4):
				_put(kind, cell.x, cell.y, turn)
				return other
	return joint

func _riders(title: String) -> void:
	_rows([0, 1, 2], 0, 7)
	var trains := [_bring(Stock.BULLET, Vector2(3.5, 0.5)), _bring(Stock.ELECTRIC, Vector2(3.5, 1.5)), _bring(Stock.BULLET, Vector2(3.5, 2.5))]
	for i in 2:
		for car in 2:
			main.hands.trains.put_on(trains[i], Vector2i(car + 1, 0), {"kind": ["conductor", "grandmother", "boy", "traveler"][i * 2 + car], "rides": true})
	main.follow.hides = true
	main.modulate.a = 0
	var camera: Camera3D = main.view.camera
	var middle := Vector2(3.0, 1.3)
	camera.look_at_floor(middle, 380)
	camera.cell = 380
	camera.size = 1080 / 380.0
	camera.far = 40
	camera.transform = Transform3D(camera.basis, Vector3(middle.x, 0, middle.y) + camera.basis.z * 15)
	await _save(title)

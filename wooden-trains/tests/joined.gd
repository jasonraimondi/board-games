extends SceneTree

## Where the parts of the game meet: following a train over a bridge and through a switch, the sounds of the new pieces, and what the
## toy boxes hide.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const SHORT := ["click", "knock", "bump", "whistle"]
const RING := [["curve", 14, 0, 0], ["curve", 15, 3, 1], ["curve", 1, 4, 2], ["curve", 0, 1, 3], ["straight", 0, 2, 1], ["straight", 15, 2, 1],
	["bridge", 6, 0, 0], ["straight", 11, 0, 0], ["switch_left", 12, 0, 0]]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100
var heard := []

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://joined-test.json"
	Sound.path = "user://joined-test.cfg"
	for test in [_follow_around, _tap_while_following, _lift_the_bridge, _sounds, _show_all, _glide_beside_boxes]:
		DirAccess.remove_absolute(Saved.path)
		main = load("res://main.tscn").instantiate()
		main.now = func(): return clock
		root.add_child(main)
		main.set_process(false)
		main.boxes.is_track_picked = true
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Joined")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)
	for sound in SHORT:
		# A short sound can be over before a busy computer comes to ask its player.
		if main.sound._began.get(sound, -INF) == main.sound._clock:
			heard.append(sound)
			main.sound.players[sound].stop()

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _touch(phase: int, finger: int, at: Vector2) -> void:
	_frame([[finger, phase, at.x, at.y]])

func _down(at: Vector2) -> int:
	next_id += 1
	_touch(BEGAN, next_id, at)
	return next_id

func _tap(at: Vector2) -> void:
	var finger := _down(at)
	_wait(100)
	_touch(ENDED, finger, at)

func _drag(from: Vector2, to: Vector2) -> void:
	var finger := _down(from)
	_wait(200)
	for i in range(1, 21):
		_touch(MOVED, finger, from.lerp(to, i / 20.0))
	_touch(ENDED, finger, to)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

## The sounds that begin with this and shortly after.
func _hear(what: Callable) -> Array:
	_wait(1000)
	heard.clear()
	what.call()
	_wait(200)
	return heard.duplicate()

## A ring with a bridge and a switch, and a red train that goes toward them and is followed.
func _follow_on_ring() -> RefCounted:
	var layout: RefCounted = main.hands.layout
	for piece in RING:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 6):
		layout.put("straight", Vector2i(x, 0), 0)
	for x in range(2, 14):
		layout.put("straight", Vector2i(x, 4), 2)
	var train: RefCounted = main.hands.trains.landing(Vector2(4, 0.5))
	main.hands.trains.add(train)
	train.goes = true
	_tap(main.Follow.buttons(main.hands.trains)["follow 0"].get_center())
	_wait(1000)
	return train

func _id_of(kind: String) -> int:
	var layout: RefCounted = main.hands.layout
	return layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == kind)[0]

func _follow_around() -> void:
	var train := _follow_on_ring()
	var ids := {}
	var highest := 0.0
	var furthest := 0.0
	for i in 1200:
		_frame()
		for entry in train.track:
			ids[entry.x] = true
		var up: Vector2 = main.hands.trains.heights(train)[1]
		highest = maxf(highest, up.x)
		var middle: Vector2 = main.hands.trains.cars(train)[0].origin
		furthest = maxf(furthest, main.view.camera.unproject_position(Vector3(middle.x, up.x, middle.y)).distance_to(Vector2(960, 540)))
	check.same(ids.size(), main.hands.layout.pieces.size(), "a followed train goes around, over the bridge and through the switch")
	check.same([is_equal_approx(highest, Kinds.BRIDGE_HEIGHT), main.follow.train], [true, train], "up to the deck, and is still followed")
	check.yes(furthest < 80, "it stays in the middle of the screen, also on the deck, found %.1f pixels" % furthest)

func _tap_while_following() -> void:
	var train := _follow_on_ring()
	var layout: RefCounted = main.hands.layout
	var id := _id_of("switch_left")
	while train.track[0].x != _id_of("bridge"):
		_frame()
	var sounds := _hear(func():
		# The floor moves on below a finger that stays where it is.
		_tap(_seen(Vector2(12.9, 0.5))))
	check.same([layout.pieces[id].way, main.follow.train, sounds], [1, train, ["click"]], "a tap on a switch sets it with a click, and the train is still followed")
	_wait(4000)
	check.yes(Vector2i(main.hands.trains.cars(train)[0].origin.floor()) in layout.cells_of(id) and main.follow.train == train, "the train takes the branch")
	check.same(layout.pieces[id].way, 1, "that was set")

func _lift_the_bridge() -> void:
	var train := _follow_on_ring()
	var id := _id_of("bridge")
	while train.track[0].x != id or train.at < 4.2:
		_frame()
	var finger := _down(_seen(Vector2(7.0, 0.5)))
	_wait(Feel.HOLD_TIME + 50)
	check.same([main.hands.held.size(), main.hands.trains.loose], [1, [train]], "a finger lifts the bridge from under a followed train")
	check.same(main.follow.train, null, "which is not followed any longer")
	var middle: Vector2 = main.view.camera.middle
	_wait(500)
	check.same(main.view.camera.middle, middle, "and the floor stands still")
	_touch(ENDED, finger, _seen(Vector2(7.0, 0.5)))

func _slot(kind: String) -> Vector2:
	return Fixture.slot(main.boxes, kind)

func _sounds() -> void:
	var layout: RefCounted = main.hands.layout
	var x := 500
	for kind in ["switch_left", "bridge", "station", "tree", "house"]:
		x += 200
		check.same(_hear(_drag.bind(_slot(kind), Vector2(x, 300))), ["click", "knock"], "a %s from the box sounds like other pieces" % kind)
	check.same(layout.pieces.size(), 5, "and lies on the table")
	check.same(_hear(_drag.bind(_slot("house"), main.BOXES[0].get_center())), ["knock"], "one that is put back knocks")
	main.hands.clear()
	var id: int = layout.put("switch_right", Vector2i(6, 5), 0)
	check.same([_hear(func(): _tap(_seen(Vector2(6.5, 5.5)))), layout.pieces[id].turn], [["click"], 1], "a tap that turns a switch clicks")
	main.hands.clear()
	layout.put("switch_right", Vector2i(6, 5), 0)
	for y in range(7, 12):
		layout.put("straight", Vector2i(7, y), 1)
	var train: RefCounted = main.hands.trains.landing(Vector2(7.5, 9.5))
	main.hands.trains.add(train)
	_wait(1000)
	check.same(_hear(func():
		train.way = -1
		train.goes = true
		_wait(1500)), ["whistle"], "a train that sets a switch does not click")
	check.same(layout.pieces.values()[0].way, 1, "although it has set it")

func _show_all() -> void:
	var boxes: Array = main.BOXES + main.TOY_BOXES
	for width in [4, 14, 20, 35]:
		main.hands.clear()
		for x in width:
			for y in [0, 6]:
				main.hands.layout.put("straight", Vector2i(x, y), 0)
		main._press("show all")
		var hidden: Array = main.hands.layout.cells().filter(func(cell):
			var place := Rect2(_seen(cell), Vector2.ZERO).expand(_seen(cell + Vector2i.ONE))
			return not Rect2(0, 0, 1920, 1080).encloses(place) or boxes.any(func(box): return box.intersects(place)))
		check.same(hidden, [], "all of a table %d cells wide is seen beside the boxes" % width)

## A finger that draws must not have to go under a box to move the floor.
func _glide_beside_boxes() -> void:
	for side in [[1650.0, 1500.0, 1], [270.0, 420.0, -1]]:
		main.hands.clear()
		main.view.camera.show_all([])
		var from := Vector2(960, 540)
		var finger := _down(from)
		_wait(200)
		for goal in [[side[1], 0], [side[0], side[2]]]:
			for i in range(1, 41):
				_touch(MOVED, finger, from.lerp(Vector2(goal[0], 540), i / 40.0))
			from.x = goal[0]
			var before: float = main.view.camera.middle.x
			_wait(1000)
			check.same(signi(roundi((main.view.camera.middle.x - before) * 10)), goal[1], "a line at x %d moves the floor by %d" % [goal[0], goal[1]])
		_touch(ENDED, finger, Vector2(side[0], 540))

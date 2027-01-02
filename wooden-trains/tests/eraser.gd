extends SceneTree

## The erasers below the tools, with Board's touches.

const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Follow := preload("res://follow.gd")
const Kinds := preload("res://kinds.gd")
const Paint := preload("res://paint.gd")
const Saved := preload("res://saved.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
## 12 mm on Board, in pixels.
const FINGERTIP := 45

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://eraser-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	main.drawers.picked = "track"
	for test in [_places, _right_below_the_finger, _frame_beyond_the_finger, _middle_of_a_line, _sweep, _each_kind, _erase_and_draw, _under_a_train, _bridge_and_crossing, _save, _take_back, _floor_stays, _ends]:
		test.call()
		check.same(main.eraser.is_out(), false, "every eraser is back")
		main._press("clear")
	await _words_on_an_empty_table()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Eraser")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _touch(phase: int, finger: int, at: Vector2) -> void:
	_frame([[finger, phase, at.x, at.y]])

func _down(at: Vector2) -> int:
	next_id += 1
	_touch(BEGAN, next_id, at)
	return next_id

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _take_eraser(at: Vector2, box := 0) -> int:
	var finger := _down(Eraser.PLACES[box].get_center())
	_touch(MOVED, finger, at)
	return finger

func _erase(at: Vector2, box := 0) -> void:
	var finger := _take_eraser(at, box)
	_wait(Feel.ERASE_TIME)
	_touch(ENDED, finger, at)

func _line(from: int, to: int, y := 5) -> void:
	for x in range(from, to):
		main.hands.layout.put("straight", Vector2i(x, y), 0)

func _lying() -> Array:
	var found: Array = main.hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell])
	found.sort()
	return found

func _columns() -> Array:
	return _lying().map(func(piece): return piece[1].x)

func _count(shapes: Dictionary, shape: String) -> int:
	return shapes[shape].multimesh.visible_instance_count

func _words_on_an_empty_table() -> void:
	main.drawers.picked = "track"
	main.queue_redraw()
	await process_frame
	var words := []
	main.draw.connect(func(): words.append(main.drawers.picked))
	var finger := _down(Eraser.PLACES[0].get_center())
	await process_frame
	words.clear()
	_touch(MOVED, finger, Vector2(600, 300))
	await process_frame
	check.same(words, [""], "the words that track is picked go as soon as the eraser leaves its rack")
	_touch(ENDED, finger, Vector2(600, 300))

func _places() -> void:
	var others: Array = main.Drawers.buttons().values() + main.Bins.PLACES + Follow.EYES + [main.KEPT, main.EXIT, Follow.MENU_SHELF]
	for box in 2:
		var place: Rect2 = Eraser.PLACES[box]
		check.yes(Rect2(0, 0, 1920, 1080).encloses(place) and not others.any(func(other): return other.grow(-0.01).intersects(place)), "eraser %d has a place of its own" % box)

## The usual zoom shows a cell as 104 by 80 pixels.
func _right_below_the_finger() -> void:
	for box in 2:
		for aside in [Vector2(-46, 0), Vector2(46, 0), Vector2(0, -14), Vector2(0, 14)]:
			main._press("clear")
			for y in [4, 5, 6]:
				_line(6, 9, y)
			var at: Vector2 = _seen(Vector2(7.5, 5.5)) + aside
			var finger := _take_eraser(at, box)
			_frame()
			var picture: MeshInstance3D = main.view._erasers[box]
			var middle: Vector2 = main.view.camera.unproject_position(picture.global_transform * picture.mesh.get_aabb().get_center())
			check.yes(middle.distance_to(at) < 3, "the picture of eraser %d has its middle on the finger, found %s" % [box, middle - at])
			_wait(Feel.ERASE_TIME)
			_touch(ENDED, finger, at)
			check.same([main.hands.layout.pieces.size(), main.hands.layout.is_free(Vector2i(7, 5))], [8, true], "it takes the piece at the finger, also near its edge")

func _frame_beyond_the_finger() -> void:
	for kind in ["straight", "sheep", "car", "tree", "street", "bridge", "wide_curve"]:
		for cell in [40.0, 104.0, 156.0]:
			main._press("clear")
			main.view.camera.look_at_floor(Vector2(7.5, 5.5), cell)
			var id: int = main.hands.layout.put(kind, Vector2i(7, 5), 0)
			_frame()
			var piece: Rect2 = main.view.rect_of(main.hands, id)
			var seen: Array = main.hands.layout.cells_of(id).map(func(place): return _seen(Vector2(place) + Vector2(0.5, 0.5)))
			check.yes(seen.all(func(place): return piece.grow(2).has_point(place)) or main.hands.layout.walkers.has(id) or main.hands.layout.cars.has(id), "a %s is measured where it lies" % kind)
			var frame := Paint.around(piece)
			check.yes(frame.encloses(piece) and frame.size.x >= 2 * FINGERTIP and frame.size.y >= 2 * FINGERTIP, "the frame of a %s is seen around a finger with %d pixels for a cell" % [kind, cell])
	main.view.camera.look_at_floor(main.TableCamera.START, main.TableCamera.CELL)

func _middle_of_a_line() -> void:
	_line(4, 11)
	for box in 2:
		var middle := 7 - box * 2
		var before := _columns()
		var goal := _seen(Vector2(middle + 0.5, 5.5))
		var finger := _down(Eraser.PLACES[box].get_center())
		_wait(1000)
		check.same(_columns(), before, "an eraser in its place takes nothing")
		_touch(MOVED, finger, goal)
		_wait(Feel.ERASE_TIME - 5 * FRAME)
		check.same([_columns(), _count(main.view._track, "straight"), _count(main.view._preview, "straight")], [before, before.size() - 1, 1], "the piece below the finger is pale before it goes")
		_wait(6 * FRAME)
		var after := before.filter(func(x): return x != middle)
		check.same([_columns(), main.sound.players.knock.playing, _count(main.view._preview, "straight")], [after, true, 0], "then it alone goes, with a knock")
		_wait(3000)
		check.same(_columns(), after, "and its neighbors stay, however long the finger rests there")
		_touch(ENDED, finger, goal)
		_frame()
		check.same(main.eraser.middle(box), Eraser.PLACES[box].get_center(), "a finger that lifts leaves the eraser in its place")

func _sweep() -> void:
	_line(3, 14)
	var before := _columns()
	var finger := _take_eraser(_seen(Vector2(3.5, 5.5)))
	for i in 60:
		_touch(MOVED, finger, _seen(Vector2(3.5 + i / 6.0, 5.5)))
	check.same(_columns(), before, "an eraser that is only moved over track on its way takes nothing")
	for x in [12, 11, 10]:
		_touch(MOVED, finger, _seen(Vector2(x + 0.5, 5.5)))
		_wait(Feel.ERASE_TIME)
	check.same(_columns(), range(3, 10) + [13], "and a slow one takes one piece after the other")
	_touch(ENDED, finger, Vector2(900, 300))
	# In pieces a second, and how many of twelve go before the finger lifts beyond the last one.
	for sweep in [[2, 12], [3, 12], [5, 0], [10, 0]]:
		main._press("clear")
		_line(2, 14)
		finger = _take_eraser(_seen(Vector2(2.02, 5.5)))
		for i in floori(12.5 / sweep[0] * 1000 / FRAME):
			_touch(MOVED, finger, _seen(Vector2(2.02 + i * sweep[0] * FRAME / 1000.0, 5.5)))
		_touch(ENDED, finger, _seen(Vector2(14.6, 5.5)))
		check.same(12 - main.hands.layout.pieces.size(), sweep[1], "a sweep over %d pieces in a second takes %d of 12" % sweep)

func _each_kind() -> void:
	for kind in Kinds.ALL:
		main.hands.layout.put(kind, Vector2i(7, 5), 0)
		_frame()
		var shape: String = "street_alone" if kind == "street" else "water 0 0" if kind == "water" else kind
		var place := Vector2(7.5, 5.5) if Kinds.ALL[kind].ends else Vector2(7, 5) + Kinds.middle(kind, 0)
		var finger := _take_eraser(_seen(place, 0.3 if Kinds.TALL.has(kind) else 0.0))
		check.same([main.hands.layout.pieces.size(), _count(main.view._track, shape), _count(main.view._preview, shape), _count(main.view._outline, kind)], [1, 0, 1, 1], "a %s below the finger is pale, in a frame" % kind)
		_wait(Feel.ERASE_TIME)
		_touch(ENDED, finger, Vector2(900, 300))
		check.same([main.hands.layout.pieces, main.hands.layout.cells()], [{}, []], "and goes")

func _erase_and_draw() -> void:
	_line(4, 11, 3)
	var goal := _seen(Vector2(7.5, 3.5))
	var eraser := _take_eraser(goal)
	var other := _take_eraser(_seen(Vector2(9.5, 3.5)), 1)
	main.drawers.picked = "track"
	var pencil := _down(_seen(Vector2(4.5, 7.5)))
	for i in 40:
		_frame([[eraser, MOVED, goal.x + i % 3, goal.y], [pencil, MOVED, _seen(Vector2(4.5 + i / 8.0, 7.5)).x, _seen(Vector2(4.5, 7.5)).y]])
	check.same(main.hands.layout.pieces.values().filter(func(piece): return piece.cell.y == 3).map(func(piece): return piece.cell.x), [4, 5, 6, 8, 10], "two people erase")
	check.yes(main.hands.layout.pieces.values().filter(func(piece): return piece.cell.y == 7).size() >= 5, "while a third one draws")
	var drawn := _lying().filter(func(piece): return piece[1].y == 7)
	_touch(MOVED, eraser, _seen(Vector2(6.5, 7.5)))
	_wait(Feel.ERASE_TIME)
	check.same(_lying().filter(func(piece): return piece[1].y == 7), drawn.filter(func(piece): return piece[1].x != 6), "an eraser may take a piece out of a line that is being drawn")
	_touch(MOVED, pencil, _seen(Vector2(12.5, 7.5)))
	check.yes(main.hands.layout.is_free(Vector2i(6, 7)) and _lying().size() > drawn.size() + 4, "which goes on at its end")
	var second := _down(Eraser.PLACES[0].get_center())
	_touch(MOVED, second, _seen(Vector2(4.5, 3.5)))
	_wait(1000)
	check.yes(_lying().has(["straight", Vector2i(4, 3)]), "a second finger finds no eraser in an empty place")
	for finger in [eraser, other, pencil, second]:
		_touch(ENDED, finger, Vector2(900, 300))

func _under_a_train() -> void:
	_line(3, 13)
	var train: RefCounted = main.hands.trains.landing(Vector2(7.5, 5.5))
	main.hands.trains.add(train)
	var under: Array = train.track.map(func(entry): return main.hands.layout.pieces[entry.x].cell.x)
	var before := _columns()
	for x in under:
		var finger := _take_eraser(_seen(Vector2(x + 0.5, 5.6)))
		_wait(1500)
		check.same([_columns(), main.hands.trains.all, main.hands.fading], [before, [train], {}], "a piece with a train on it stays and is not pale, and so does the train")
		_touch(ENDED, finger, Vector2(900, 300))
	_erase(_seen(Vector2(3.5, 5.5)))
	check.same(_columns(), before.slice(1), "a free piece of the same track goes")
	train.stands = main.hands.trains.cars(train)
	main.hands.trains.free_piece(train.track[0].x)
	check.same(main.hands.trains.loose.size(), 1, "a train that has lost its track")
	before = _columns()
	var finger := _take_eraser(_seen(Vector2(7.5, 5.6)))
	_wait(1500)
	check.same([_columns(), main.hands.trains.loose.size()], [before, 1], "is safe too, with what lies below it")
	_touch(ENDED, finger, Vector2(900, 300))
	main.hands.trains.clear()

func _bridge_and_crossing() -> void:
	var layout: RefCounted = main.hands.layout
	for y in range(3, 9):
		layout.put("straight", Vector2i(7, y), 1)
	layout.put("bridge", Vector2i(5, 5), 0)
	var deck := _seen(Vector2(7.5, 5.5), Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT)
	var finger := _take_eraser(deck)
	_wait(Feel.ERASE_TIME)
	var kinds := func(): return _lying().map(func(piece): return piece[0])
	check.same(kinds.call(), ["straight", "straight", "straight", "straight", "straight", "straight"], "the bridge goes first")
	_wait(Feel.ERASE_NEXT_TIME - 10 * FRAME)
	check.same(_lying().size(), 6, "and the track where it was does not follow at once")
	_touch(ENDED, finger, deck)
	main.hands.take_back()
	check.yes(layout.pieces.values().any(func(piece): return piece.kind == "bridge") and layout.pieces.size() == 7, "taken back, the bridge is above the track again")
	_erase(_seen(Vector2(7.5, 6.5)))
	check.same([layout.pieces.size(), layout.is_free(Vector2i(7, 6))], [6, true], "the track in front of the bridge goes alone")
	main._press("clear")
	for i in range(3, 9):
		layout.put("straight", Vector2i(i, 5), 0)
		layout.put("straight", Vector2i(6, i), 1) if i != 5 else 0
	var second: int = layout.put("straight", Vector2i(6, 5), 1)
	var place := _seen(Vector2(6.5, 5.5))
	finger = _take_eraser(place)
	check.same([_count(main.view._track, "crossing"), _count(main.view._preview, "straight")], [0, 1], "of a crossing one straight is pale")
	_wait(Feel.ERASE_TIME)
	check.same([layout.pieces.size(), layout.pieces.has(second)], [11, false], "the one that was laid last goes")
	_wait(Feel.ERASE_NEXT_TIME + 5 * FRAME)
	check.same([layout.pieces.size(), layout.is_free(Vector2i(6, 5))], [10, true], "and the other one after a longer stay")
	_touch(ENDED, finger, place)

func _save() -> void:
	_line(4, 11)
	_erase(_seen(Vector2(7.5, 5.5)))
	_wait(1000)
	check.same(Saved.read().layout.pieces, main.hands.layout.pieces, "an erased piece is gone from the saved table")
	check.same(Saved.read().layout.pieces.size(), 6, "which has the others")

func _take_back() -> void:
	var arrow: Vector2 = Fixture.button(main, "take back")
	_line(4, 11)
	main.hands.layout.put("switch_left", Vector2i(11, 5), 0, 50, 1)
	_frame()
	var before := _lying()
	check.same(main._button_at(arrow), "shelf", "there is no arrow before anything is erased")
	for at in [Vector2(5.5, 5.5), Vector2(8.5, 5.5), Vector2(11.5, 5.5)]:
		_erase(_seen(at))
	check.same([_lying().size(), main._button_at(arrow)], [5, "take back"], "after erasing there is one")
	_touch(ENDED, _down(arrow), arrow)
	check.same([_lying().size(), main.hands.layout.pieces.values().back()], [6, {"kind": "switch_left", "cell": Vector2i(11, 5), "turn": 0, "way": 1}], "a tap brings the last piece back as it was")
	main.hands.layout.put("tree", Vector2i(8, 5), 0)
	_touch(ENDED, _down(arrow), arrow)
	check.same([_columns(), main._button_at(arrow)], [[4, 5, 6, 7, 9, 10, 11, 8], "shelf"], "a piece whose place is taken is passed over, and without another the arrow goes")
	_erase(_seen(Vector2(8.5, 5.5), 0.3))
	for i in 2:
		_touch(ENDED, _down(arrow), arrow)
	check.same(main.hands.layout.pieces.size(), before.size(), "until its place is free again")
	_erase(_seen(Vector2(5.5, 5.5)))
	main._press("clear")
	_touch(ENDED, _down(arrow), arrow)
	check.same([main.hands.layout.pieces.size(), main._button_at(arrow)], [before.size() - 1, "shelf"], "after a clear the arrow brings the whole table, and nothing that was erased before")

func _floor_stays() -> void:
	_line(3, 13)
	main.hands.trains.add(main.hands.trains.landing(Vector2(7.5, 5.5)))
	main._press("follow 0")
	_wait(1500)
	var finger := _take_eraser(Vector2(900, 200))
	check.same(main.follow.train, null, "an eraser on the table ends the following")
	var middle: Vector2 = main.view.camera.middle
	main._press("follow 0")
	main._press("show all")
	var hand := [_down(Vector2(700, 800)), _down(Vector2(900, 800))]
	for i in 20:
		_frame([[hand[0], MOVED, 700 + i * 9, 800], [hand[1], MOVED, 900 + i * 9, 800]])
	check.same([main.follow.train, main.view.camera.middle], [null, middle], "and nobody can move the floor below it")
	for touch in hand + [finger]:
		_touch(ENDED, touch, Vector2(900, 200))
	main.hands.trains.clear()

func _ends() -> void:
	_line(3, 13)
	var before := _lying()
	var goal := _seen(Vector2(7.5, 5.5))
	var finger := _take_eraser(goal)
	_wait(150)
	_touch(CANCELED, finger, goal)
	_wait(1000)
	check.same(_lying(), before, "a canceled touch takes nothing")
	finger = _take_eraser(goal)
	_wait(150)
	board.pause_result_received.emit("RESUME", "", [])
	_wait(1000)
	check.same([_lying(), main.hands.fading], [before, {}], "nor does one that Board's menu cuts off")
	main.hands.layout.put("tree", Vector2i(0, 7), 0)
	for hidden in [Fixture.slot(main.drawers, "tree"), main.Drawers.front(0, 1).get_center(), Fixture.button(main, "show all")]:
		var place: Vector2 = main.view.camera.screen_to_ground(hidden)
		main.hands.layout.put("bush", Vector2i(place.floor()), 0)
		var count: int = main.hands.layout.pieces.size()
		finger = _take_eraser(hidden)
		_wait(1000)
		check.same(main.hands.layout.pieces.size(), count, "what lies hidden below a drawer or a button stays")
		_touch(ENDED, finger, hidden)

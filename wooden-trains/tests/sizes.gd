extends SceneTree

## The sizes of the toys that Board's menu offers: a change on a full table, touch in each, and what is left after a restart.

const Alternating := preload("res://alternating.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Follow := preload("res://follow.gd")
const Paint := preload("res://paint.gd")
const Saved := preload("res://saved.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Sound := preload("res://sound.gd")
const FRAME := 16
## 12 mm on Board, in pixels.
const FINGERTIP := 45
## By title, how long a cow, a car beside a road and one on it, and a house are.
const LENGTHS := {
	"Toys: in scale": [0.43, 0.48, 0.48, 1.76],
	"Toys: smaller": [0.36, 0.48, 0.48, 1.4],
	"Toys: big": [0.95, 0.87, 0.48, 1.76],
}

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://sizes-test.json"
	Sound.path = "user://sizes-test.cfg"
	board.bound = true
	for test in [_full_table, _touch_in_each, _erase_in_each, _change_while_erasing, _beside_a_switch, _hidden_controls, _restart, _odd_files]:
		_forget()
		test.call()
		main.free()
	_forget()
	check.finish(self, "Sizes")

func _forget() -> void:
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_wait(100)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)

func _touch(phase: int, at: Vector2) -> void:
	board.report([[50, phase, at.x, at.y]])
	_wait(FRAME)

func _tap_in_menu() -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", "sizes", [])

func _title() -> String:
	return board.contexts.back().customButtons.filter(func(button): return button.id == "sizes")[0].title

func _length(kind: String, poses: Array) -> float:
	var bounds := Shapes.piece(kind).get_aabb().size
	return poses[0].basis.x.length() * bounds.x

## What the table would be in a file, but a toy that comes back from a hand has a new number.
func _saved() -> Array:
	var table: Dictionary = JSON.parse_string(Saved.to_text(main.hands))
	var toys: Array = table.pieces.map(func(piece): return JSON.stringify(piece.merged({"id": 0}, true)))
	toys.sort()
	return [toys, table.trains]

func _full_table() -> void:
	DirAccess.copy_absolute("res://tests/full-table-f16b131.json", Saved.path)
	_open()
	var layout: RefCounted = main.hands.layout
	check.same([layout.pieces.size(), layout.walkers.size(), layout.cars.size()], [124, 23, 5], "the table is full")
	var titles := []
	for i in 4:
		titles.append(_title())
		var drawn := [_length("cow", main.view._walkers_shown.cow), _length("car", main.view._lying_shown.car), _length("car", main.view._drivers_shown.car), _length("house", main.view._lying_shown.house)]
		check.yes(range(4).all(func(k): return absf(drawn[k] - LENGTHS[_title()][k]) < 0.006), "%s: the whole table is drawn so at once, found %s" % [_title(), drawn])
		var cars: Array = layout.cars.values().map(func(car): return car.place().origin)
		var walkers: Array = layout.walkers.values().map(func(it): return it.at)
		_wait(4000)
		check.yes(layout.cars.values().map(func(car): return car.place().origin) != cars and layout.walkers.values().map(func(it): return it.at) != walkers, "cars drive on and animals walk on")
		var bush: int = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "bush")[0]
		main.view.camera.look_at_floor(Vector2(layout.pieces[bush].cell) + Vector2(0.5, 0.5), 104)
		var at: Vector2 = main.view.camera.ground_to_screen(Vector2(layout.pieces[bush].cell) + Vector2(0.5, 0.5))
		_touch(1, at)
		_wait(Feel.HOLD_TIME + 100)
		_touch(2, at + Vector2(0, 150))
		check.same(main.hands.held.size(), 1, "a finger holds a bush")
		var before := _saved()
		_tap_in_menu()
		check.same([main.hands.held.size(), _saved()], [0, before], "a change of the size leaves every toy, train and car where it is, and the bush goes back")
		_wait(FRAME)
		_touch(3, at + Vector2(0, 150))
		check.same([layout.pieces.size(), layout.walkers.size(), layout.cars.size()], [124, 23, 5], "and none is lost once the finger lifts")
	_wait(FRAME)
	_tap_in_menu()
	_wait(FRAME)
	check.yes(absf(_length("house", main.view._lying_shown.house) - 1.76) < 0.006, "a table on which nothing else changes is drawn anew too")
	check.same(titles, ["Toys: in scale", "Toys: smaller", "Toys: big", "Toys: in scale"], "each tap in Board's menu goes on to the next size")

func _touch_in_each() -> void:
	_open()
	var layout: RefCounted = main.hands.layout
	var behind := {}
	for i in 3:
		var track: int = layout.put("straight", Vector2i(6, 4), 0)
		layout.put("horse", Vector2i(6, 5), 0)
		behind[_title()] = layout.piece_at(Vector2(6.5, 4.7)) == track
		main.hands.clear()
		layout = main.hands.layout
		for kind in Scenery.WALKERS:
			layout.put("street", Vector2i(6, 5), 0, 100, 5)
			var on_road: int = layout.put(kind, Vector2i(6, 5), 0)
			var on_floor: int = layout.put(kind, Vector2i(9, 5), 0)
			check.same([layout.piece_at(Vector2(6.9, 5.5)), layout.piece_at(Vector2(10.05, 5.5))], [on_road, on_floor], "%s: a finger beside a %s takes it, on a road and on the floor" % [_title(), kind])
			main.hands.clear()
			layout = main.hands.layout
		_tap_in_menu()
		_wait(FRAME)
	check.same(behind, {"Toys: in scale": true, "Toys: smaller": true, "Toys: big": false}, "the track right behind a horse is free for a finger, unless the horse is so big that it hides it")

## Pixels on the screen of a place on the floor.
func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

func _tap(at: Vector2, finger := 51) -> void:
	for phase in [1, 3]:
		board.report([[finger, phase, at.x, at.y]])
		_wait(100)

func _take_eraser(at: Vector2) -> void:
	_touch(1, Eraser.PLACES[0].get_center())
	_touch(2, at)

## An animal that stays where it is, and looks to the right.
func _put(kind: String, cell: Vector2i) -> int:
	var id: int = main.hands.layout.put(kind, cell, 0)
	if main.hands.layout.walkers.has(id):
		main.hands.layout.walkers[id].is_new = false
		main.hands.layout.walkers[id].rest = 1000.0
	return id

func _erase_in_each() -> void:
	_open()
	for i in 3:
		var lengths := {"cow": LENGTHS[_title()][0], "car": LENGTHS[_title()][1], "house": LENGTHS[_title()][3]}
		for cell in [40.0, 104.0, 156.0]:
			main.view.camera.look_at_floor(Vector2(7.5, 5.5), cell)
			for kind in ["cow", "car", "house", "duck", "girl", "bush", "fence"]:
				main.hands.clear()
				var id := _put(kind, Vector2i(7, 5))
				_take_eraser(_seen(Vector2(7.5, 5.5)))
				check.same([main.hands.fading.keys(), main.view._outline[kind].multimesh.visible_instance_count], [[id], 1], "%s: a %s below the eraser is in a frame" % [_title(), kind])
				var piece: Rect2 = main.view.rect_of(main.hands, id)
				check.yes(not lengths.has(kind) or absf(piece.size.x - lengths[kind] * cell) < 0.02 * cell, "%s: the frame is measured from the %s as it is drawn, found %s at %d" % [_title(), kind, piece.size, cell])
				var frame := Paint.around(piece)
				check.yes(frame.encloses(piece) and frame.encloses(Rect2(_seen(Vector2(7.5, 5.5)), Vector2.ZERO).grow(FINGERTIP / 2.0)), "%s: and seen around the %s and the finger at %d" % [_title(), kind, cell])
				_wait(Feel.ERASE_TIME)
				_touch(3, Vector2(900, 200))
				check.same(main.hands.layout.pieces, {}, "%s: and the %s goes" % [_title(), kind])
		main.view.camera.look_at_floor(Vector2(7.5, 5.5), 104)
		for kind in ["cow", "duck", "car"]:
			main.hands.clear()
			var street: int = main.hands.layout.put("street", Vector2i(7, 5), 0)
			if kind == "car":
				main.hands.layout.lay_on_road(900, "car", Vector2i(7, 5), Vector2i(2, 0), 0.5)
			else:
				_put(kind, Vector2i(7, 5))
			var place: Vector2 = main.hands.layout.cars[900].place().origin if kind == "car" else Vector2(7.5, 5.5)
			_take_eraser(_seen(place + Vector2(0.3, 0)))
			_wait(Feel.ERASE_TIME)
			_touch(3, Vector2(900, 200))
			check.same(main.hands.layout.pieces.keys(), [street], "%s: an eraser right beside a %s on a road takes it, and not the road" % [_title(), kind])
		_tap_in_menu()
		_wait(Feel.AFTER_MENU + FRAME)

func _change_while_erasing() -> void:
	_open()
	main.view.camera.look_at_floor(Vector2(7.5, 5.5), 104)
	var id := _put("cow", Vector2i(7, 5))
	for i in 3:
		_take_eraser(_seen(Vector2(7.5, 5.5)))
		_wait(150)
		check.same(main.hands.fading.keys(), [id], "the cow is about to go")
		_tap_in_menu()
		_touch(2, _seen(Vector2(7.5, 5.5)))
		_wait(1000)
		check.same([main.hands.layout.pieces.keys(), main.hands.fading, main.eraser.is_out(), main.eraser.is_in_hand(0)], [[id], {}, false, false], "%s: after a change of the size it stays, without a frame, and the eraser is back" % _title())
		check.yes(absf(_length("cow", main.view._walkers_shown.cow) - LENGTHS[_title()][0]) < 0.006, "%s: and it is drawn in its new size" % _title())
		_touch(3, _seen(Vector2(7.5, 5.5)))
	_take_eraser(_seen(Vector2(7.5, 5.5)))
	_wait(Feel.ERASE_TIME)
	_touch(3, Vector2(900, 200))
	check.same(main.hands.layout.pieces, {}, "a new touch with the eraser takes it")

func _beside_a_switch() -> void:
	_open()
	for i in 3:
		main.hands.clear()
		var layout: RefCounted = main.hands.layout
		main.view.camera.look_at_floor(Vector2(7.5, 5.5), 104)
		for x in range(4, 12):
			if x != 7 and x != 8:
				layout.put("straight", Vector2i(x, 5), 0)
		var switch: int = layout.put("switch_right", Vector2i(7, 5), 0)
		var free: Vector2i = Alternating.places(layout)[switch]
		var duck := _put("duck", free)
		_wait(FRAME)
		var button: Vector2 = main.alternating.shown[switch]
		var cell := Vector2i(main.view.camera.screen_to_ground(button).floor())
		check.same([cell != free, layout.owners_of(cell)], [true, []], "%s: a duck where the button was is not hidden, for the button goes to another free cell" % _title())
		var heading: float = layout.walkers[duck].heading
		_tap(button)
		check.same([layout.pieces[switch].get("alternates", false), layout.walkers[duck].heading], [true, heading], "%s: a tap on the button is for the switch" % _title())
		_tap(_seen(Vector2(free) + Vector2(0.5, 0.5)))
		check.same([layout.pieces[switch].get("alternates", false), layout.walkers[duck].heading != heading], [true, true], "%s: and one on the duck is for the duck" % _title())
		_tap_in_menu()
		_wait(Feel.AFTER_MENU + FRAME)
		check.same(main.alternating.shown.get(switch), button, "a change of the size leaves the button where it is")

func _hidden_controls() -> void:
	for i in 3:
		_open()
		for k in i:
			_tap_in_menu()
			_wait(Feel.AFTER_MENU + FRAME)
		var title := _title()
		var layout: RefCounted = main.hands.layout
		for x in range(0, 12):
			layout.put("straight", Vector2i(x, 5), 0)
		main.hands.trains.add(main.hands.trains.landing(Vector2(5, 5.5)))
		_put("cow", Vector2i(7, 7))
		_wait(FRAME)
		_tap(Fixture.button(main, "follow 0"))
		_wait(1500)
		var from := _seen(Vector2(7.5, 7.5))
		_touch(1, from)
		_wait(Feel.HOLD_TIME + 100)
		_touch(2, from + Vector2(0, 60))
		check.same([main.follow.train != null, main.hands.held.size()], [true, 1], "%s: a finger holds a cow while the screen follows a train" % title)
		_tap(Follow.EYES[0].get_center())
		check.same([main.follow.hides, main.view._held.cow.multimesh.visible_instance_count], [true, 1], "%s: it is still there after all controls are hidden" % title)
		var goal: Vector2 = main.Drawers.chest(0).get_center()
		_touch(2, goal)
		_wait(100)
		check.same(main.view._outline.cow.multimesh.visible_instance_count, 1, "%s: a frame shows where it lands above a hidden drawer" % title)
		_touch(3, goal)
		check.same([main.hands.held, layout.walkers.size(), main.follow.hides], [{}, 1, true], "%s: and there it lands" % title)
		_tap_in_menu()
		_wait(Feel.AFTER_MENU + FRAME)
		check.yes(_title() != title and absf(_length("cow", main.view._walkers_shown.cow) - LENGTHS[_title()][0]) < 0.006, "%s: the size also changes while the controls are hidden" % _title())
		if i < 2:
			main.free()
			_forget()

func _restart() -> void:
	_open()
	check.same(_title(), "Toys: in scale", "a Board without the setting has toys in scale")
	board.pause_result_received.emit("CUSTOM_ACTION", "crashes", [])
	for wanted in ["Toys: smaller", "Toys: big"]:
		_tap_in_menu()
		main.free()
		Sizes.shown = Sizes.USUAL
		_open()
		check.same([_title(), main.hands.trains.crashes], [wanted, true], "the size is the same after a restart, and so are the crashes")

func _odd_files() -> void:
	for value in ["huge", 3, "", ["big"], {}]:
		var settings := ConfigFile.new()
		settings.set_value("toys", "size", value)
		settings.set_value("sound", "on", false)
		settings.save(Sound.path)
		if is_instance_valid(main):
			main.free()
		Sizes.shown = "big"
		_open()
		check.same([_title(), main.sound.is_on], ["Toys: in scale", false], "an unknown size %s in the file is the usual one, and the rest of the file counts" % [value])
	_tap_in_menu()
	_wait(FRAME)
	check.same(_title(), "Toys: smaller", "and a tap goes on from there")

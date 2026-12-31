extends SceneTree

## The sizes of the toys that Board's menu offers: a change on a full table, touch in each, and what is left after a restart.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Saved := preload("res://saved.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Sound := preload("res://sound.gd")
const FRAME := 16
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
	for test in [_full_table, _touch_in_each, _restart, _odd_files]:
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
		var drawn := [_length("cow", main.view._walkers_shown.cow), _length("car", main.view._lying_shown.car), _length("car", main.view._drivers_shown), _length("house", main.view._lying_shown.house)]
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

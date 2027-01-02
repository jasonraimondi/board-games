extends SceneTree

## The page of the settings, with Board's touches.

const Cards := preload("res://settings_page.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Night := preload("res://night.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const Sound := preload("res://sound.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
## The middles of the cards.
const NIGHT := Vector2(610, 295)
const CRASHES := Vector2(1310, 295)
const SOUND := Vector2(610, 785)
const SIZES := Vector2(1310, 785)
const CROSSES := [Vector2(154, 540), Vector2(1766, 540)]
const NOWHERE := Vector2(40, 200)
const USUAL := {"night": true, "crashes": false, "sound": true, "sizes": "in scale"}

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
	Saved.path = "user://settings-test.json"
	Sound.path = "user://settings-test.cfg"
	board.bound = true
	for test in [_page, _places, _cards, _slips, _two_fingers, _canceled, _closes, _stands_still, _night_at_once, _old_file, _broken_files, _opens_over_others]:
		_forget()
		test.call()
		main.free()
	_forget()
	Sizes.show(Sizes.USUAL)
	check.finish(self, "Settings")

func _forget() -> void:
	for file in [Saved.path, Saved.path + ".new", Sound.path]:
		DirAccess.remove_absolute(file)

func _open() -> void:
	Sizes.shown = Sizes.USUAL
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_wait(200)

func _open_page() -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", "settings", [])
	_wait(Feel.AFTER_MENU + FRAME)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)

func _frame(touches: Array) -> void:
	board.report(touches)
	_wait(FRAME)

func _tap(at: Vector2, up_at := at) -> void:
	next_id += 1
	_frame([[next_id, BEGAN, at.x, at.y]])
	if up_at != at:
		_frame([[next_id, MOVED, up_at.x, up_at.y]])
	_frame([[next_id, ENDED, up_at.x, up_at.y]])

## What the game does, and not only what the page shows.
func _now() -> Dictionary:
	return {"night": main.has_night, "crashes": main.hands.trains.crashes, "sound": main.sound.is_on, "sizes": Sizes.shown}

func _in_file() -> Array:
	var file := ConfigFile.new()
	file.load(Sound.path)
	return [file.get_value("table", "night", ""), file.get_value("trains", "crash", ""), file.get_value("sound", "on", ""), file.get_value("toys", "size", "")]

func _page() -> void:
	_open()
	check.same(main.page, null, "the page is closed at the start")
	_open_page()
	check.same([main.page != null, root.disable_3d, main.page.states], [true, true, USUAL], "Settings in Board's menu opens it, and it shows what is set")
	_open_page()
	check.same(main.get_children().filter(func(child): return child is Cards).size(), 1, "only once")
	check.same(board.contexts.size(), 1, "Board's menu stays as it is")

func _places() -> void:
	_open()
	var kept := Rect2(1824, 16, 80, 80)
	var all: Array = Cards.CARDS.map(Cards.card) + Cards.CROSSES
	check.same([Cards.card("night").get_center(), Cards.card("crashes").get_center(), Cards.card("sound").get_center(), Cards.card("sizes").get_center()], [NIGHT, CRASHES, SOUND, SIZES], "four cards")
	for i in all.size():
		check.yes(Rect2(0, 0, 1920, 1080).encloses(all[i]) and not all[i].intersects(kept) and range(i).all(func(j): return not all[j].intersects(all[i])), "%s is on the screen, beside all others and Board's button" % all[i])

func _cards() -> void:
	_open()
	_open_page()
	var wanted := USUAL.duplicate()
	for step in [[NIGHT, "night", false], [CRASHES, "crashes", true], [SOUND, "sound", false], [SIZES, "sizes", "smaller"], [SIZES, "sizes", "big"]]:
		_tap(step[0])
		wanted[step[1]] = step[2]
		check.same([_now(), main.page.states], [wanted, wanted], "a tap on the card changes %s to %s, and the card shows it" % [step[1], step[2]])
	check.same(_in_file(), [false, true, false, "big"], "all is in the file")
	main.free()
	_open()
	check.same(_now(), wanted, "and the same after a restart")
	_open_page()
	for at in [NIGHT, CRASHES, SOUND, SIZES]:
		_tap(at)
	check.same([_now(), _in_file()], [USUAL, [true, false, true, "in scale"]], "another tap changes each back")

func _slips() -> void:
	_open()
	_open_page()
	for to in [NOWHERE, SOUND, CROSSES[0]]:
		_tap(NIGHT, to)
		_tap(NOWHERE, NIGHT)
		check.same([_now(), _in_file(), main.page != null], [USUAL, ["", "", "", ""], true], "a finger that slides off to %s changes nothing" % to)

func _two_fingers() -> void:
	_open()
	_open_page()
	_frame([[1, BEGAN, NIGHT.x, NIGHT.y], [2, BEGAN, SIZES.x, SIZES.y]])
	_frame([[1, ENDED, NIGHT.x, NIGHT.y], [2, MOVED, SIZES.x, SIZES.y]])
	_frame([[2, ENDED, SIZES.x, SIZES.y]])
	check.same(_now(), {"night": false, "crashes": false, "sound": true, "sizes": "smaller"}, "two people can change two things at once")

func _canceled() -> void:
	_open()
	_open_page()
	_frame([[1, BEGAN, NIGHT.x, NIGHT.y]])
	_frame([[1, CANCELED, NIGHT.x, NIGHT.y]])
	check.same([_now(), main.page._pressed], [USUAL, {}], "a touch that Board takes back changes nothing")

func _closes() -> void:
	_open()
	for cross in CROSSES:
		_open_page()
		_tap(cross)
		check.same([main.page, root.disable_3d], [null, false], "a cross at either end closes the page")
		var drawers: int = main.drawers.open.size()
		_tap(Fixture.button(main, "drawer 0 0"))
		check.same(main.drawers.open.size(), drawers, "the second tap of a child does not land on what is there now")
		_wait(Feel.AFTER_MENU)

func _stands_still() -> void:
	_open()
	for x in range(3, 12):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	var train: RefCounted = main.hands.trains.landing(Vector2(6, 5.5))
	main.hands.trains.add(train)
	train.goes = true
	_wait(500)
	_open_page()
	var before: Array = [Saved.to_text(main.hands), main.day_time]
	_wait(3000)
	check.same([Saved.to_text(main.hands), main.day_time], before, "trains and the time of day stand still while the page is open")
	_tap(CROSSES[1])
	_wait(500)
	check.yes(Saved.to_text(main.hands) != before[0] and main.day_time > before[1], "and go on after that")

func _night_at_once() -> void:
	_open()
	main.day_time = Night.DAY + Night.DUSK + 10
	_open_page()
	_tap(NIGHT)
	_tap(CROSSES[0])
	_wait(100)
	check.same(main.view.night.visible, false, "night that is switched off is over at once")
	_open_page()
	_tap(NIGHT)
	_tap(CROSSES[0])
	_wait(500)
	check.yes(main.view.night.level > 0 and main.view.night.level < 0.1, "switched on again, the dusk begins right away")
	_wait(40000)
	check.same(main.view.night.level, 1.0, "and then it is night")

func _write(values: Array) -> void:
	var file := ConfigFile.new()
	for value in values:
		file.set_value(value[0], value[1], value[2])
	file.save(Sound.path)

func _old_file() -> void:
	_write([["sound", "on", false], ["trains", "crash", true], ["toys", "size", "big"]])
	var before := FileAccess.get_file_as_string(Sound.path)
	_open()
	check.same(_now(), {"night": true, "crashes": true, "sound": false, "sizes": "big"}, "a file from before keeps its settings, and night comes")
	check.same(FileAccess.get_file_as_string(Sound.path), before, "and is not changed by a start")
	_open_page()
	_tap(NIGHT)
	check.same(_in_file(), [false, true, false, "big"], "a change leaves the others in the file")

func _broken_files() -> void:
	for value in ["no", 3, [], {}, 0.0, Vector2.ZERO]:
		_write([["table", "night", value], ["sound", "on", value], ["trains", "crash", value], ["toys", "size", value]])
		if is_instance_valid(main):
			main.free()
		_open()
		check.same(_now(), USUAL, "%s in the file is the usual setting" % [value])
	FileAccess.open(Sound.path, FileAccess.WRITE).store_string("no settings [[[")
	main.free()
	_open()
	check.same(_now(), USUAL, "and so is all in a file that cannot be read")

func _opens_over_others() -> void:
	_open()
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	_open_page()
	check.same([main.speed, main.page != null], [null, true], "the page closes the speed test")
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	check.same([main.speed != null, main.page, root.disable_3d], [true, null, false], "and the speed test closes the page")
	_open_page()
	board.pause_result_received.emit("CUSTOM_ACTION", "clear", [])
	check.same([main.speed, main.page, root.disable_3d], [null, null, false], "and so does Clear the table")

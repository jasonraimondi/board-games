extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const TableCamera := preload("res://table_camera.gd")
const FRAME := 16
const SHORT := ["click", "knock", "bump", "whistle", "horn", "bell", "woof"]
## A closed loop with the blue train, and a straight line of six pieces with the red one near its left end.
const TABLE := """{"format": 1, "pieces": [
	{"id": 1, "kind": "curve", "cell": [4, 2], "turn": 0}, {"id": 2, "kind": "curve", "cell": [5, 4], "turn": 1},
	{"id": 3, "kind": "curve", "cell": [3, 5], "turn": 2}, {"id": 4, "kind": "curve", "cell": [2, 3], "turn": 3},
	{"id": 5, "kind": "straight", "cell": [2, 9], "turn": 0}, {"id": 6, "kind": "straight", "cell": [3, 9], "turn": 0},
	{"id": 7, "kind": "straight", "cell": [4, 9], "turn": 0}, {"id": 8, "kind": "straight", "cell": [5, 9], "turn": 0},
	{"id": 9, "kind": "straight", "cell": [6, 9], "turn": 0}, {"id": 10, "kind": "straight", "cell": [7, 9], "turn": 0}],
	"trains": [{"color": "blue", "track": [[1, 0, 1], [4, 0, 1]], "at": 0.8},
		{"color": "red", "track": [[7, 0, 1], [6, 0, 1], [5, 0, 1]], "at": 0.8}]}"""

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100
## The short sounds that began since the last look, and how loud, in dB.
var heard := []
var levels := []
## How much louder the right speaker has them than the left one, in dB.
var sides := []

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://sound-test.json"
	Sound.path = "user://sound-test.cfg"
	board.bound = true
	_forget()
	_waves()
	_start()
	_track()
	_bursts()
	_toys()
	_trains()
	_signals()
	_rests()
	_on_or_off()
	_places()
	_bars()
	_two_whistles()
	_walked_away()
	_wanders()
	_outside()
	_followed()
	_long_train()
	_ends()
	await _mix()
	main.free()
	_forget()
	check.finish(self, "Sound")

func _forget() -> void:
	for file in [Saved.path, Saved.path + ".new", Sound.path]:
		DirAccess.remove_absolute(file)

func _open(table := TABLE) -> void:
	if main:
		main.free()
		main = null
	var file := FileAccess.open(Saved.path, FileAccess.WRITE)
	file.store_string(table)
	file.close()
	_restart()

func _restart() -> void:
	if main:
		main.free()
	board.contexts.clear()
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)

func _frame() -> void:
	clock += FRAME
	main._process(FRAME / 1000.0)
	for sound in SHORT:
		var player: AudioStreamPlayer2D = main.sound.players[sound]
		if player.playing:
			heard.append(sound)
			var ears := _ears(player)
			levels.append(snappedf(linear_to_db(maxf(ears.x, ears.y)), 0.01))
			sides.append(_side(ears))
			player.stop()

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

## The short sounds that begin in this time from now, and in what was done just before.
func _hear(milliseconds := 100) -> Array:
	heard.clear()
	levels.clear()
	sides.clear()
	_wait(milliseconds)
	return heard.duplicate()

func _rolls() -> bool:
	return main.sound.rolls.any(func(player): return player.playing)

## What the left and the right speaker get of a player, as the engine pans it. _mix() measures that this is true.
func _ears(player: AudioStreamPlayer2D) -> Vector2:
	var right := 0.5 + (player.position.x / 1920 - 0.5) * player.panning_strength * 0.25
	return Vector2(1 - right, right) * player.volume_linear if player.playing else Vector2.ZERO

func _side(ears: Vector2) -> float:
	return snappedf(linear_to_db(ears.y / ears.x), 0.01)

func _touch(at: Vector2) -> void:
	next_id += 1
	for phase in [1, 3]:
		board.report([[next_id, phase, at.x, at.y]])

func _tap(train: RefCounted) -> void:
	var at: Vector2 = main.hands.trains.cars(train)[1].origin
	main.hands.down(1, at)
	main.hands.up(1, at)

func _start() -> void:
	_open()
	check.same([_hear(1000), _rolls()], [[], false], "a table from the file makes no sound at the start")
	check.same(main.hands.trains.all.size(), 2, "although it has trains")
	# Not from Sound.ROLL: the compiler reads a property of a constant before the game sets it.
	var roll: AudioStreamWAV = main.sound.rolls[0].stream
	check.same([roll.loop_mode, roll.loop_begin, roll.loop_end], [AudioStreamWAV.LOOP_FORWARD, 0, roll.data.size() / 2 - 1], "the loop of the rolling ends at the last frame of its data")

func _track() -> void:
	_open()
	main.view.camera.look_at_floor(Vector2(6, 12), 104)
	_wait(1000)
	main.hands.down(1, Vector2(2.5, 14.5))
	main.hands.move(1, Vector2(3.6, 14.5))
	check.same(_hear(), ["click"], "a new piece clicks")
	check.same(levels, [0.0], "at its full level after a calm")
	_wait(1000)
	check.same(_hear(1000), [], "a finger that rests lays nothing")
	main.hands.up(1, Vector2(3.6, 14.5))
	check.same(_hear(), [], "and a lift that joins nothing is silent")
	var before: int = main.hands.layout.pieces.size()
	main.hands.down(1, Vector2(9.5, 14.5))
	main.hands.move(1, Vector2(5.9, 14.5))
	_wait(1000)
	heard.clear()
	main.hands.up(1, Vector2(5.9, 14.5))
	var drawn: int = main.hands.layout.pieces.size()
	check.same(_hear(), ["click"], "a lift that joins two tracks clicks")
	check.yes(drawn > before and main.hands.layout.loose_ends().size() == 4, "and has closed the gap")

func _bursts() -> void:
	_open()
	_wait(1000)
	main.hands.down(1, Vector2(0.5, 14.5))
	main.hands.move(1, Vector2(30.5, 14.5))
	check.yes(main.hands.layout.pieces.size() > 30, "a fast stroke lays many pieces at once")
	check.same(_hear(), ["click"], "which click once")
	_wait(1000)
	heard.clear()
	levels.clear()
	for i in 62:
		main.hands.layout.put("straight", Vector2i(i, 20), 0)
		_frame()
	check.yes(heard.size() >= 5 and heard.size() <= 10, "a piece in every frame of a second gives 5 to 10 clicks, found %d" % heard.size())
	check.yes(levels.slice(1).all(func(level): return level <= -6), "that are softer after the first, found %s" % [levels])

func _toys() -> void:
	_open()
	_wait(1000)
	main.hands.carry(1, Vector2(1, 1))
	check.same(_hear(), [], "a train out of the box")
	main.hands.up(1, Vector2(5.5, 9.5))
	check.same([_hear(), main.hands.trains.all.size()], [["knock"], 2], "that does not fit is back in its box with a knock")
	_open(TABLE.replace(""",
		{"color": "red", "track": [[7, 0, 1], [6, 0, 1], [5, 0, 1]], "at": 0.8}""", ""))
	_wait(1000)
	main.hands.carry(1, Vector2(1, 1))
	_wait(1000)
	main.hands.up(1, Vector2(5.5, 9.5))
	check.same([_hear(), main.hands.trains.all.size()], [["knock"], 2], "a train that is put on the track knocks")
	_wait(1000)
	main.hands.carry(1, Vector2(1, 1))
	_wait(100)
	main.hands.put_away(1)
	check.same(_hear(), ["knock"], "and so does one that is put away")
	_open()
	_wait(1000)
	main.hands.down(1, Vector2(7.5, 9.5))
	main.hands.hold(1, Vector2(7.5, 9.5))
	check.same([_hear(), main.hands.held.size()], [[], 1], "lifting a piece is silent")
	main.hands.move(1, Vector2(12.5, 15.5))
	main.hands.up(1, Vector2(12.5, 15.5))
	check.same(_hear(), ["click", "knock"], "putting it down is a knock and a click")
	_wait(1000)
	main.hands.down(1, Vector2(12.5, 15.5))
	main.hands.hold(1, Vector2(12.5, 15.5))
	_wait(100)
	main.hands.put_away(1)
	check.same(_hear(), ["knock"], "putting it away is a knock alone")

func _trains() -> void:
	_open()
	_wait(1000)
	var loop: RefCounted = main.hands.trains.all[0]
	var line: RefCounted = main.hands.trains.all[1]
	_tap(loop)
	check.same([_hear(), _rolls()], [["whistle"], true], "a tap starts a train with a whistle, and it rolls")
	_wait(1000)
	check.same(_hear(5000), [], "around the loop there is nothing else")
	_tap(line)
	check.same(_hear(400), ["whistle"], "the second train whistles too")
	check.same(range(8).filter(func(color): return main.sound.rolls[color].playing), [0, 1], "each of the two trains rolls by itself")
	_tap(loop)
	_wait(1500)
	check.same([loop.speed, line.goes], [0.0, true], "the first train stands")
	heard.clear()
	var bumps := 0
	var was_silent := true
	for i in 1200:
		var waited: bool = line.waits > 0
		_frame()
		if line.waits > 0 and not waited:
			bumps += 1
		if line.waits > 0 and line.waits < 0.5:
			was_silent = was_silent and not _rolls()
	check.yes(bumps >= 4, "the train on the line comes to its ends")
	check.same([heard.count("bump"), heard.size()], [bumps, bumps], "each of them is one bump, without a whistle on the way back")
	check.yes(was_silent, "and nothing rolls while it waits there")
	_tap(line)
	_wait(1500)
	check.same([_hear(1000), _rolls()], [[], false], "when all trains stand, it is silent")
	_one_waits_for_another()

func _one_waits_for_another() -> void:
	_open(TABLE.replace('"cell": [7, 9], "turn": 0}]', '"cell": [7, 9], "turn": 0}, ' + ", ".join(range(8, 14).map(func(x): return '{"id": %d, "kind": "straight", "cell": [%d, 9], "turn": 0}' % [x + 3, x])) + "]"))
	main.hands.carry(1, Vector2(1, 1))
	main.hands.up(1, Vector2(12.5, 9.5))
	check.same(main.hands.trains.all.size(), 3, "another train stands on the line")
	_wait(1000)
	var line: RefCounted = main.hands.trains.all[1]
	_tap(line)
	heard.clear()
	for i in 600:
		_frame()
		if line.waits > 0:
			break
	check.yes(line.waits > 1.5, "a train waits for it")
	_wait(1900)
	check.same(heard, ["whistle"], "and does not bump")

func _press_menu(button: String) -> void:
	_touch(main.Follow.MENU_BUTTONS[button].get_center())

func _signals() -> void:
	_open()
	_wait(1000)
	main._press("follow 1")
	_wait(1000)
	for sound in ["horn", "bell"]:
		var player: AudioStreamPlayer2D = main.sound.players[sound]
		_press_menu(sound)
		check.same([_hear(), levels], [[sound], [0.0]], "a tap on the %s is heard" % sound)
		for i in 6:
			_press_menu(sound)
			_wait(64)
		check.same([heard, levels], [[sound, sound, sound, sound, sound, sound, sound], [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]], "so is each of six fast taps, at the full level")
		check.same(player.max_polyphony, 1, "and each cuts off the last")
		var pitches := []
		for color in 8:
			main.follow.selected.color = color
			_press_menu(sound)
			pitches.append(player.pitch_scale)
		check.yes(range(1, 8).all(func(i): return pitches[i] / pitches[i - 1] > 1.05), "each train has a pitch of its own, found %s" % [pitches])
		check.yes(absf(pitches[0] - 0.7492) < 0.0001 and absf(pitches[7] - 1.4983) < 0.0001, "over one octave, from red to gray")
		main.follow.selected.color = 1
		_wait(100)
		_press_sound()
		_press_menu(sound)
		check.same(_hear(), [], "with the sound off it is silent")
		_press_sound()
		_wait(400)
		_press_menu(sound)
		check.same(_hear(), [sound], "and with the sound on it is heard again")
	_press_menu("turn")
	check.same(_hear(1000), [], "to turn a train that stands makes no sound")
	check.yes(range(AudioServer.get_bus_effect_count(0)).any(func(i): return AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter), "a limiter keeps the horn, the bell and all other sounds from clipping together")

func _rests() -> void:
	_open()
	_wait(1000)
	var loop: RefCounted = main.hands.trains.all[0]
	var line: RefCounted = main.hands.trains.all[1]
	_tap(loop)
	_wait(500)
	var ways := {
		"Board's settings button is touched": [func(): _touch(Vector2(1864, 56)), func(): board.pause_result_received.emit("RESUME", "", [])],
		"the menu is left without an answer": [func(): _touch(Vector2(1864, 56)), func(): _touch(Vector2(900, 60))],
		"the app is paused": [func(): main.notification(NOTIFICATION_APPLICATION_PAUSED), func(): main.notification(NOTIFICATION_APPLICATION_RESUMED)],
	}
	for way in ways:
		check.yes(_rolls(), "a train rolls before %s" % way)
		ways[way][0].call()
		check.same(_rolls(), false, "at once silent when %s" % way)
		_tap(line)
		check.same([_hear(500), _rolls()], [[], false], "and it stays so")
		ways[way][1].call()
		check.same([_hear(500), _rolls()], [[], true], "afterwards it rolls again, and nothing is made up for")
	board.pause_result_received.emit("CUSTOM_ACTION", "speed", [])
	check.same([_hear(3000), _rolls()], [[], false], "the speed test is silent")
	main._press("back")
	_wait(500)
	check.same(_rolls(), true, "and the table after it is not")

func _is_on() -> bool:
	return main._settings().sound

func _press_sound() -> void:
	Fixture.tap_setting(main, "sound")

func _on_or_off() -> void:
	_open()
	_wait(1000)
	check.same(_is_on(), true, "at first there is sound")
	_tap(main.hands.trains.all[0])
	_wait(500)
	var table := Saved.to_text(main.hands)
	_press_sound()
	check.same(_rolls(), false, "which ends the rolling at once")
	check.same(Saved.to_text(main.hands), table, "and is no part of the table")
	_tap(main.hands.trains.all[1])
	check.same([_hear(1000), _rolls(), _is_on()], [[], false, false], "nothing is heard, and the page shows it")
	_restart()
	_wait(500)
	_tap(main.hands.trains.all[0])
	check.same([_hear(1000), _rolls(), _is_on()], [[], false, false], "it is still off after a restart")
	_press_sound()
	_wait(500)
	check.same([_rolls(), _is_on()], [true, true], "on again, the train is heard")
	_restart()
	_wait(500)
	_tap(main.hands.trains.all[0])
	check.same(_hear(1000), ["whistle"], "also after a restart")

## Eight trains on lines below each other, far enough apart for all sides of the screen.
func _open_full() -> void:
	_open('{"format": 1, "pieces": [], "trains": []}')
	for color in 8:
		for x in 40:
			main.hands.layout.put("straight", Vector2i(x, color * 2), 0)
		main.hands.carry(1, Vector2(1, 1))
		main.hands.up(1, Vector2(20.5, color * 2 + 0.5))
		main.hands.trains.all[color].color = color
	_wait(1000)

## So that this place on the floor is at this place on the screen.
func _look(place: Vector2, at: Vector2, cell := 104.0) -> void:
	main.view.camera.look_at_floor(place, cell)
	main.view.camera.pull(TableCamera.SCREEN / 2, at)

func _middle(train: RefCounted) -> Vector2:
	return main.hands.trains.cars(train)[1].origin

func _engine(train: RefCounted) -> Vector2:
	return main.hands.trains.cars(train)[0].origin

func _near(found: float, wanted: float, what: String, within := 0.3) -> void:
	check.yes(absf(found - wanted) <= within, "%s, found %.2f, wanted %.2f" % [what, found, wanted])

func _places() -> void:
	for x in [0, 960, 1920]:
		var wanted: float = {0: -9.54, 960: 0.0, 1920: 9.54}[x]
		var name: String = {0: "left", 960: "middle", 1920: "right"}[x]
		_open_full()
		main.hands.trains.let_crash(true)
		var train: RefCounted = main.hands.trains.all[3]
		var end: Vector2 = main.hands.trains.cars(train)[0].origin
		_look(end, Vector2(x, 540))
		_tap(train)
		_hear()
		check.same([heard, levels], [["whistle"], [0.0]], "a train that starts on the %s whistles at the full level" % name)
		_near(sides[0], wanted, "and there")
		_wait(500)
		_look(_engine(train), Vector2(x, 540))
		for sound in ["horn", "bell"]:
			main.sound.play_signal(sound, train)
			_near(_side(_ears(main.sound.players[sound])), wanted, "the %s of a train on the %s" % [sound, name])
			main.sound.players[sound].stop()
		_look(Vector2(20.5, 20.5), Vector2(x, 540))
		main.hands.layout.put("straight", Vector2i(20, 20), 0)
		_hear()
		check.same(heard, ["click"], "a new piece")
		_near(sides[0], wanted, "clicks on the %s" % name)
		_wait(600)
		main.hands.down(5, Vector2(20.5, 20.5))
		main.hands.up(5, Vector2(20.5, 20.5))
		_hear()
		check.same(heard, ["click"], "a tap that turns it")
		_near(sides[0], wanted, "clicks on the %s" % name)
		_wait(600)
		main.hands.erase(main.hands.layout.piece_at(Vector2(20.5, 20.5)))
		_hear()
		check.same(heard, ["knock"], "the eraser")
		_near(sides[0], wanted, "knocks on the %s" % name)
		_wait(600)
		main.hands.bring(5, "straight", Vector2(20.5, 24.5))
		_wait(100)
		main.hands.put_away(5)
		_hear()
		check.same(heard, ["knock"], "a piece out of a hand")
		_near(sides[0], wanted, "knocks on the %s" % name)
		_wait(600)
		var other: RefCounted = main.hands.trains.all[5]
		_look(main.hands.trains.cars(other)[-2].origin, Vector2(x, 540))
		main.hands.trains.take_wagon(other)
		_hear()
		check.same(heard, ["knock"], "a wagon that is taken off")
		_near(sides[0], wanted, "knocks on the %s" % name)
		_wait(600)
		other = main.hands.trains.all[6]
		_look(_middle(other), Vector2(x, 540))
		main.hands.trains.call("_throw_off", main.hands.trains.all.filter(func(it): return it == other))
		main.sound.follow(main.hands, 0.016, true, null)
		var player: AudioStreamPlayer2D = main.sound.players.knock
		check.yes(player.playing, "a crash is heard")
		_near(_side(_ears(player)), wanted, "on the %s" % name)
		_open()
		_wait(1000)
		var line: RefCounted = main.hands.trains.all[1]
		line.goes = true
		while line.waits == 0:
			clock += FRAME
			main.hands.trains.advance(0.016)
		_look(main.hands.trains.cars(line)[0].origin, Vector2(x, 540))
		main.sound.follow(main.hands, 0.016, true, null)
		check.yes(main.sound.players.bump.playing, "a bump is heard")
		_near(_side(_ears(main.sound.players.bump)), wanted, "on the %s" % name)

## The musical track has a player for each of its bars.
func _bars() -> void:
	_open()
	var chimes: int = main.hands.layout.put("chimes", Vector2i(0, 14), 0)
	check.yes(chimes > 0, "a musical track lies on the table")
	_look(Vector2(1.5, 14.5), Vector2(960, 540))
	_wait(1000)
	var playing := func(): return range(8).filter(func(bar): return main.sound.bars[bar].playing)
	check.same(playing.call(), [], "it is silent by itself")
	check.same(main.sound.bars.map(func(player): return snappedf(player.pitch_scale, 0.001)), [1.0, 1.122, 1.26, 1.498, 1.682, 2.0, 2.245, 2.52], "its notes rise")
	var touch := func(bar: int): main.hands.chimes.heard.append({"bar": bar, "at": Vector2(1.5, 14.5), "level": 1.0})
	var listen := func(): main.sound.follow(main.hands, FRAME / 1000.0, true, null)
	touch.call(2)
	touch.call(5)
	listen.call()
	check.same(playing.call(), [2, 5], "two bars ring at once")
	_near(linear_to_db(main.sound.bars[2].volume_linear * 0.5), 0.0, "at their full level in the middle")
	main.hands.chimes.heard.clear()
	main.sound.bars[2].stop()
	touch.call(2)
	listen.call()
	check.same(playing.call(), [5], "the same one does not begin again at once")
	for i in 7:
		main.hands.chimes.heard.clear()
		listen.call()
	main.hands.chimes.heard.append({"bar": 2, "at": Vector2(1.5, 14.5), "level": 0.5})
	listen.call()
	check.same(playing.call(), [2, 5], "but a moment later")
	_near(linear_to_db(main.sound.bars[2].volume_linear / main.sound.bars[5].volume_linear), -6.0, "a wagon is softer")
	_press_sound()
	check.same(playing.call(), [], "sound off ends them")
	touch.call(3)
	listen.call()
	check.same(playing.call(), [], "and lets none begin")
	_press_sound()
	main.hands.chimes.heard.clear()
	listen.call()
	check.same(playing.call(), [], "nor is one played late when it is on again")

func _two_whistles() -> void:
	_open_full()
	var trains: Array = main.hands.trains.all
	for color in [2, 5]:
		_look(main.hands.trains.cars(trains[color])[0].origin, Vector2(0 if color == 2 else 1920, 540))
		trains[color].goes = true
		for i in 10:
			clock += FRAME
			main._process(FRAME / 1000.0)
	var found: Array = main.sound.get_children().filter(func(player): return player.playing and player.stream == Sound.SOUNDS.whistle).map(func(player): return _side(_ears(player)))
	found.sort()
	check.yes(found.size() == 2 and found[0] < -8 and found[1] > 8, "a whistle on the right leaves one on the left where it is, found %s" % [found])

func _walked_away() -> void:
	_open()
	var id: int = main.hands.layout.put("cow", Vector2i(8, 14), 0)
	_wait(1000)
	var cow: RefCounted = main.hands.layout.walkers[id]
	cow.at = Vector2(10.3, 14.5)
	cow.goal = cow.at
	cow.rest = 100.0
	_look(cow.at, Vector2(1920, 540))
	main.hands.down(1, cow.at)
	main.hands.up(1, cow.at)
	check.same(_hear(), ["click"], "a tap turns a cow that has walked away from its home")
	_near(sides[0], 9.54, "and clicks where the cow is now")

## A train that drives across the whole screen.
func _wanders() -> void:
	_open_full()
	var train: RefCounted = main.hands.trains.all[3]
	_look(_engine(train), Vector2(100, 540))
	var start: float = main.view.camera.ground_to_screen(_engine(train)).x
	train.goes = true
	train.pace = 3
	var player: AudioStreamPlayer2D = main.sound.rolls[3]
	main.sound.play_signal("horn", train)
	_wait_for_roll()
	var before := _ears(player)
	var first := _side(before)
	var step := 0.0
	var always_right := true
	var both := true
	var horn := _side(_ears(main.sound.players.horn))
	while main.view.camera.ground_to_screen(_engine(train)).x < 1820:
		clock += FRAME
		main._process(FRAME / 1000.0)
		var now := _ears(player)
		always_right = always_right and _side(now) >= _side(before)
		both = both and minf(now.x, now.y) > 0.11 and maxf(now.x, now.y) < 0.351
		step = maxf(step, (now - before).abs()[(now - before).abs().max_axis_index()])
		before = now
	check.yes(start < 200 and first < -7 and _side(before) > 7, "a train goes from the left to the right, and its sound too, found %.1f and %.1f dB" % [first, _side(before)])
	check.yes(always_right and step < 0.01, "steadily, found %.4f in a frame" % step)
	check.yes(both, "with some in both speakers, and none above the level of one train")
	check.yes(horn < -7 and _side(_ears(main.sound.players.horn)) > 7, "its horn goes along with it")
	main.view.camera.look_at_floor(_engine(train) + Vector2(5, 0), 104)
	_settle()
	step = 0.0
	before = _ears(player)
	_near(_side(before), -4.81, "it is on the left")
	main.view.camera.look_at_floor(_engine(train) - Vector2(5, 0), 60)
	for i in 60:
		clock += FRAME
		main.sound.follow(main.hands, 0.016, true, null)
		var now := _ears(player)
		step = maxf(step, (now - before).abs()[(now - before).abs().max_axis_index()])
		before = now
	check.yes(step > 0.001 and step < 0.05, "a camera that jumps does not make the sound jump, found %.4f in a frame" % step)
	_near(_side(before), 2.74, "which ends where the train is")

func _wait_for_roll() -> void:
	for i in 40:
		clock += FRAME
		main._process(FRAME / 1000.0)

## Stands still for the measurement, but sounds as if it drives.
func _settle() -> void:
	for i in 60:
		main.sound.follow(main.hands, 0.016, true, null)

func _outside() -> void:
	_open_full()
	var train: RefCounted = main.hands.trains.all[3]
	train.speed = 1.0
	var player: AudioStreamPlayer2D = main.sound.rolls[3]
	for wanted in [[Vector2(0, 540), 0.35, 0.1167], [Vector2(-600, 540), 0.175, 0.0583], [Vector2(-1800, 540), 0.0875, 0.0292], [Vector2(960, 540), 0.35, 0.35], [Vector2(960, 1680), 0.175, 0.175]]:
		_look(_engine(train), wanted[0])
		_settle()
		var ears := _ears(player)
		_near(ears.x, wanted[1], "a train at %s in the left speaker" % wanted[0], 0.001)
		_near(ears.y, wanted[2], "and in the right one", 0.001)
	_look(_engine(train), Vector2(2520, 540))
	_settle()
	_near(_ears(player).y, 0.175, "one beyond the right edge is softer too", 0.001)
	_near(_ears(player).x, 0.0583, "and comes from the right", 0.001)

func _followed() -> void:
	_open_full()
	for train in main.hands.trains.all:
		train.goes = true
	main._press("follow 3")
	_wait(1500)
	for hides in [false, true]:
		main.follow.hides = hides
		_wait(200)
		var ears: Array = main.sound.rolls.map(func(player): return _ears(player))
		check.same(main.follow.train, main.hands.trains.all[3], "a train is followed")
		_near(ears[3].x, 0.35, "it is heard at its full level, controls hidden %s" % hides, 0.005)
		_near(ears[3].y, 0.35, "on both sides", 0.005)
		check.yes(range(8).all(func(color): return color == 3 or ears[color].x > 0.05 and ears[color].x < 0.18), "and the others are heard, but softer, found %s" % [ears])
	main._press("show all")
	_wait(500)
	check.same(main.follow.train, null, "when nothing is followed")
	_near(_ears(main.sound.rolls[3])[0] / _ears(main.sound.rolls[4])[0], 1.0, "all are alike again", 0.05)

## The camera keeps the engine in the middle of the screen, and most of the wagons are outside.
func _long_train() -> void:
	_open_full()
	var train: RefCounted = main.hands.trains.all[3]
	while main.hands.trains.has_room_for_wagon(train):
		main.hands.trains.add_wagon(train)
	check.same(train.wagons, 15, "a train with all its wagons")
	train.goes = true
	main._press("follow 3")
	for way in [1, -1]:
		if way < 0:
			main.hands.trains.reverse(train)
		_wait(3000)
		var name: String = {1: "pulls", -1: "pushes"}[way]
		check.same([train.way, train.speed > 0, main.follow.train], [way, true, train], "its engine %s, and is followed" % name)
		check.yes(main.view.camera.ground_to_screen(main.hands.trains.cars(train)[8].origin).x < 300, "the middle of the train is far to the left")
		var roll := _ears(main.sound.rolls[3])
		_near(roll.x, 0.35, "an engine that %s rolls at its full level on the left" % name, 0.005)
		_near(roll.y, 0.35, "and on the right", 0.005)
		for sound in ["horn", "bell"]:
			var player: AudioStreamPlayer2D = main.sound.players[sound]
			main.sound.play_signal(sound, train)
			_near(_side(_ears(player)), 0, "its %s begins in the middle of the screen" % sound)
			_wait_for_roll()
			check.yes(player.playing, "its %s still sounds" % sound)
			_near(_side(_ears(player)), 0, "and stays there")
			player.stop()

func _ends() -> void:
	_open_full()
	for train in main.hands.trains.all:
		train.goes = true
	_wait(600)
	check.same(main.sound.rolls.map(func(player): return player.playing), [true, true, true, true, true, true, true, true], "eight trains roll")
	var lifted: RefCounted = main.hands.trains.all[2]
	main.sound.play_signal("horn", lifted)
	main.hands.down(1, _middle(lifted))
	main.hands.move(1, _middle(lifted) + Vector2(0, 0.5))
	check.same(main.hands.carried.keys(), [1], "one is lifted")
	_wait(400)
	check.same(main.sound.rolls.map(func(player): return player.playing), [true, true, false, true, true, true, true, true], "and it alone is silent")
	main.hands.trains.call("_throw_off", main.hands.trains.all.filter(func(it): return it.color == 5))
	_wait(400)
	check.same(main.sound.rolls.map(func(player): return player.playing), [true, true, false, true, true, false, true, true], "so is one that crashes")
	_press_sound()
	check.same(_rolls(), false, "sound off ends all at once")
	_press_sound()
	_wait(400)
	check.same(main.sound.rolls.filter(func(player): return player.playing).size(), 6, "and sound on brings them back")

## What really comes out: the root mean square and the peak of the left and the right side, over one round of the rolling.
func _record(seconds := 4.0) -> Dictionary:
	var capture: AudioEffectCapture = AudioServer.get_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var settle := capture.get_pushed_frames() + 12000
	while capture.get_pushed_frames() < settle:
		await process_frame
	capture.clear_buffer()
	var frames := PackedVector2Array()
	while frames.size() < seconds * 48000:
		await process_frame
		frames.append_array(capture.get_buffer(capture.get_frames_available()))
	var power := Vector2.ZERO
	var peak := Vector2.ZERO
	for frame in frames:
		power += frame * frame
		peak = peak.max(frame.abs())
	return {"rms": Vector2(sqrt(power.x / frames.size()), sqrt(power.y / frames.size())), "peak": peak}

func _mix() -> void:
	check.same([AudioServer.get_speaker_mode(), AudioServer.get_mix_rate()], [AudioServer.SPEAKER_MODE_STEREO, 48000.0], "the output is stereo")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 5
	AudioServer.add_bus_effect(0, capture)
	_open_full()
	var trains: Array = main.hands.trains.all
	trains[3].speed = 1.0
	for wanted in [["left", Vector2(0, 540), -45.0, -54.5], ["middle", Vector2(960, 540), -45.0, -45.0], ["right", Vector2(1920, 540), -54.5, -45.0], ["left, outside", Vector2(-600, 540), -51.0, -60.6]]:
		_look(_engine(trains[3]), wanted[1])
		_settle()
		var found: Dictionary = await _record()
		var rms := Vector2(linear_to_db(found.rms.x), linear_to_db(found.rms.y))
		print("One train %s: left %.1f, right %.1f dBFS" % [wanted[0], rms.x, rms.y])
		_near(rms.x, wanted[2], "one train %s, in the left speaker" % wanted[0], 0.7)
		_near(rms.y, wanted[3], "one train %s, in the right speaker" % wanted[0], 0.7)
	for train in trains:
		train.speed = 1.0
	for x in [960, 0]:
		_look(Vector2(20.5, 7.5), Vector2(x, 540), 60)
		main.sound.rest()
		main.sound.wake()
		_settle()
		var all: Dictionary = await _record()
		var peak := linear_to_db(maxf(all.peak.x, all.peak.y))
		print("Eight trains at %d: left %.1f, right %.1f, peak %.1f dBFS" % [x, linear_to_db(all.rms.x), linear_to_db(all.rms.y), peak])
		check.yes(peak < -22.4 and maxf(all.rms.x, all.rms.y) < db_to_linear(-35.5), "eight trains at once are no louder than the one rolling was, with a peak of -22.5 and a level of -35.9 dB")
	await _everything()
	main.sound.toggle()
	var off: Dictionary = await _record(0.5)
	check.same(off.peak, Vector2.ZERO, "with the sound off nothing comes out")
	main.sound.toggle()
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)

## Eight trains roll, and all other sounds play at their full level, two whistles and all eight bars among them, so that their highest points
## come together.
func _everything() -> void:
	var before := AudioEffectCapture.new()
	before.buffer_length = 5
	AudioServer.add_bus_effect(0, before, 0)
	var after: AudioEffectCapture = AudioServer.get_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	var others: Array = main.sound.get_children().filter(func(player): return player not in main.sound.rolls)
	check.same(others.size(), 16, "there are seven sounds, a second whistle and eight bars")
	before.clear_buffer()
	after.clear_buffer()
	for player in others:
		main.sound._aim(player, main.view.camera.middle, 1)
		player.play(maxf(0, _peak_time(player.stream) - 0.001 * player.pitch_scale))
	var until := after.get_pushed_frames() + 48000
	while after.get_pushed_frames() < until:
		await process_frame
	var peaks := [before, after].map(func(capture): return Array(capture.get_buffer(capture.get_frames_available())).map(func(frame): return maxf(absf(frame.x), absf(frame.y))).max())
	print("All sounds at once: peak %.1f dBFS before the limiter, %.1f dBFS after it" % peaks.map(linear_to_db))
	check.yes(peaks[0] > 1 and peaks[1] < 1, "all sounds at once would clip, and the limiter keeps them below that, found %s" % [peaks])
	for player in others:
		player.stop()
	AudioServer.remove_bus_effect(0, 0)

func _peak_time(stream: AudioStreamWAV) -> float:
	var samples := range(stream.data.size() / 2).map(func(i): return stream.data.decode_s16(i * 2))
	return float(samples.find(samples.max())) / stream.mix_rate

## Nobody can listen here, so the files are measured.
func _waves() -> void:
	var peaks := {}
	var loudest := {}
	var waves := {}
	for sound in Sound.SOUNDS.keys() + ["bar", "roll"]:
		var stream := AudioStreamWAV.load_from_file("res://sounds/%s.wav" % sound)
		var samples := PackedFloat32Array()
		for i in stream.data.size() / 2:
			samples.append(stream.data.decode_s16(i * 2) / 32768.0)
		waves[sound] = samples
		peaks[sound] = 0.0
		loudest[sound] = 0.0
		var sum := 0.0
		var part := stream.mix_rate / 20
		for from in range(0, samples.size(), part):
			var power := 0.0
			for value in samples.slice(from, from + part):
				peaks[sound] = maxf(peaks[sound], absf(value))
				power += value * value
				sum += value
			loudest[sound] = maxf(loudest[sound], sqrt(power / part))
		print("%s: %.3f s, peak %.1f dBFS, loudest 50 ms %.1f dBFS" % [sound, stream.get_length(), linear_to_db(peaks[sound]), linear_to_db(loudest[sound])])
		check.yes(absf(sum / samples.size()) < 0.002, "%s has no offset" % sound)
		if sound != "roll":
			check.yes(absf(samples[0]) < 0.003 and absf(samples[-1]) < 0.003, "%s begins and ends at zero" % sound)
			var longest: float = {"horn": 2.2, "bell": 3.9}.get(sound, 0.8)
			check.yes(stream.get_length() > 0.04 and stream.get_length() < longest, "%s is not longer than %.1f s" % [sound, longest])
			check.yes(peaks[sound] >= peaks.get("roll", 0.0), "%s is not below the rolling" % sound)
	check.yes(peaks.values().reduce(func(sum, peak): return sum + peak) + peaks.whistle - peaks.horn - peaks.bell - peaks.woof - peaks.bar < 1, "all sounds at once without the horn, the bell, the woof and the bars, with two whistles, do not clip")
	check.yes(peaks.roll + 2 * peaks.whistle + peaks.click + 8 * peaks.bar < 1, "nor do all eight bars over a train that starts and rolls")
	check.yes(linear_to_db(loudest.bar / loudest.whistle) < -3 and loudest.bar > loudest.roll, "a bar is softer than the whistle and louder than the rolling")
	check.yes(peaks.roll + 2 * peaks.whistle + peaks.click + peaks.horn + peaks.bell < 1, "nor do the horn and the bell over trains that start and roll")
	check.yes(peaks.roll + 2 * peaks.whistle + peaks.click + peaks.knock + peaks.woof < 1, "nor does the woof over a train that starts and a toy that is put down")
	check.yes(linear_to_db(loudest.woof / loudest.horn) < -3 and loudest.woof > 2 * loudest.roll, "the woof is softer than the horn and louder than the rolling")
	check.yes(absf(linear_to_db(loudest.bell / loudest.horn)) < 1.5, "the bell is about as loud as the horn")
	_horn_wave(waves.horn)
	_bell_wave(waves.bell)
	check.yes(peaks.click < peaks.knock and peaks.click < peaks.bump, "the click is the softest wood")
	check.yes(loudest.roll < loudest.whistle / 2 and loudest.roll < loudest.knock / 2, "the rolling is quiet")
	var roll: PackedFloat32Array = waves.roll
	var steps := []
	for i in range(1, roll.size()):
		steps.append(absf(roll[i] - roll[i - 1]))
	steps.sort()
	# The engine goes on at the second frame after the last one.
	var seam := absf(roll[1] - roll[-1])
	check.yes(seam <= steps[int(steps.size() * 0.95)], "the seam of the loop is a step like the others, found %.5f" % seam)
	check.same([Sound.ROLL.format, Sound.ROLL.data.size()], [AudioStreamWAV.FORMAT_16_BITS, roll.size() * 2], "the game has it uncompressed")

func _level(wave: PackedFloat32Array, from: float, to: float) -> float:
	var part := wave.slice(int(from * 48000), int(to * 48000))
	var power := 0.0
	for value in part:
		power += value * value
	return sqrt(power / part.size())

## How strong one pitch is in half a second.
func _tone(wave: PackedFloat32Array, from: float, pitch: float) -> float:
	var sum := Vector2.ZERO
	for i in 24000:
		sum += Vector2.from_angle(TAU * pitch * i / 48000) * wave[int(from * 48000) + i] * (0.5 - 0.5 * cos(TAU * i / 24000))
	return sum.length() / 12000

func _horn_wave(wave: PackedFloat32Array) -> void:
	check.yes(_level(wave, 0.1, 0.25) > 0.05 and _level(wave, 0.85, 1.85) > 0.05, "the horn blows short and then long")
	check.same(_level(wave, 0.51, 0.65), 0.0, "with a pause between")
	var between: float = [450, 540, 660, 820].map(func(pitch): return _tone(wave, 1.0, pitch)).max()
	for pitch in [494, 587, 740]:
		check.yes(_tone(wave, 1.0, pitch) > 3 * between, "and %d Hz is one of its tones" % pitch)

func _bell_wave(wave: PackedFloat32Array) -> void:
	var strokes := []
	for i in range(2, 370):
		if _level(wave, i * 0.01, i * 0.01 + 0.02) > 1.5 * _level(wave, i * 0.01 - 0.02, i * 0.01):
			if strokes.is_empty() or i * 0.01 - strokes[-1] > 0.1:
				strokes.append(i * 0.01)
	check.yes(_level(wave, 0, 0.05) > 0.05 and strokes.size() == 3 and range(3).all(func(i): return absf(strokes[i] - [0.52, 1.04, 1.56][i]) < 0.03), "the bell strikes at the start and three times after it, found %s" % [strokes])
	var ring := _level(wave, 2.8, 2.9)
	check.yes(ring > 0.003 and ring < _level(wave, 1.6, 1.7) / 4, "and rings on after the last stroke, ever softer, found %.4f" % ring)
	var between: float = [450, 570, 700, 900].map(func(pitch): return _tone(wave, 0, pitch)).max()
	for pitch in [520, 619, 1040]:
		check.yes(_tone(wave, 0, pitch) > 10 * between, "and %d Hz is one of its tones" % pitch)

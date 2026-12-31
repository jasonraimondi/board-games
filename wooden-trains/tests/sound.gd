extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
const Feel := preload("res://feel.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const FRAME := 16
const SHORT := ["click", "knock", "bump", "whistle", "horn", "bell"]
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
		var player: AudioStreamPlayer = main.sound.players[sound]
		if player.playing:
			heard.append(sound)
			levels.append(player.volume_db)
			player.stop()

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

## The short sounds that begin in this time from now, and in what was done just before.
func _hear(milliseconds := 100) -> Array:
	heard.clear()
	levels.clear()
	_wait(milliseconds)
	return heard.duplicate()

func _rolls() -> bool:
	return main.sound.players.roll.playing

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

func _track() -> void:
	_open()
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
	var one: float = main.sound.players.roll.volume_db
	check.same(_hear(5000), [], "around the loop there is nothing else")
	_tap(line)
	check.same(_hear(400), ["whistle"], "the second train whistles too")
	var two: float = main.sound.players.roll.volume_db
	check.yes(two > one + 2 and two <= 0, "two trains sound fuller than one, found %.1f and %.1f dB" % [one, two])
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
		var player: AudioStreamPlayer = main.sound.players[sound]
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

func _title() -> Array:
	return board.contexts.back().customButtons.filter(func(button): return button.id == "sound").map(func(button): return button.title)

func _press_sound() -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", "sound", [])

func _on_or_off() -> void:
	_open()
	_wait(1000)
	check.same(_title(), ["Turn sound off"], "Board's menu offers to turn the sound off")
	_tap(main.hands.trains.all[0])
	_wait(500)
	var table := Saved.to_text(main.hands)
	_press_sound()
	check.same(_rolls(), false, "which ends the rolling at once")
	check.same(Saved.to_text(main.hands), table, "and is no part of the table")
	_tap(main.hands.trains.all[1])
	check.same([_hear(1000), _rolls(), _title()], [[], false, ["Turn sound on"]], "nothing is heard, and the menu offers the way back")
	_restart()
	_wait(500)
	_tap(main.hands.trains.all[0])
	check.same([_hear(1000), _rolls(), _title()], [[], false, ["Turn sound on"]], "it is still off after a restart")
	_press_sound()
	_wait(500)
	check.same([_rolls(), _title()], [true, ["Turn sound off"]], "on again, the train is heard")
	_restart()
	_wait(500)
	_tap(main.hands.trains.all[0])
	check.same(_hear(1000), ["whistle"], "also after a restart")

## Nobody can listen here, so the files are measured.
func _waves() -> void:
	var peaks := {}
	var loudest := {}
	var waves := {}
	for sound in Sound.SOUNDS:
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
	check.yes(peaks.values().reduce(func(sum, peak): return sum + peak) + peaks.whistle - peaks.horn - peaks.bell < 1, "all sounds at once without the horn and the bell, with two whistles, do not clip")
	check.yes(peaks.roll + 2 * peaks.whistle + peaks.click + peaks.horn + peaks.bell < 1, "nor do the horn and the bell over trains that start and roll")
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
	var seam := absf(roll[0] - roll[-1])
	check.yes(seam <= steps[int(steps.size() * 0.95)], "the seam of the loop is a step like the others, found %.5f" % seam)
	check.same([Sound.SOUNDS.roll.format, Sound.SOUNDS.roll.data.size()], [AudioStreamWAV.FORMAT_16_BITS, roll.size() * 2], "the game has it uncompressed")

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

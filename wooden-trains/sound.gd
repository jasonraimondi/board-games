extends Node

## Watches the table and plays what happens on it. Only the horn and the bell are played by a button.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const SOUNDS := {
	"click": preload("res://sounds/click.wav"),
	"knock": preload("res://sounds/knock.wav"),
	"bump": preload("res://sounds/bump.wav"),
	"whistle": preload("res://sounds/whistle.wav"),
	"horn": preload("res://sounds/horn.wav"),
	"bell": preload("res://sounds/bell.wav"),
	"woof": preload("res://sounds/woof.wav"),
}
const ROLL := preload("res://sounds/roll.wav")
const BAR := preload("res://sounds/bar.wav")
## By bar of the musical track, its note in half tones above that of the file. In this scale of five tones any two sound well together.
const NOTES := [0, 2, 4, 7, 9, 12, 14, 16]

static var path := "user://settings.cfg"

var is_on := true
## Board's menu may lie over the game, or the app is paused.
var is_resting := false
var camera: TableCamera
var players := {}
## By color of the train.
var rolls: Array[AudioStreamPlayer2D] = []
## By bar of the musical track. With one player for each, many trains are never louder than all eight bars.
var bars: Array[AudioStreamPlayer2D] = []
## The whistle before the last one can still sound, at another place.
var _other_whistle := _player(SOUNDS.whistle)
## By player, how loud it is on the side where it is louder.
var _levels := {}
## By horn or bell, the train that it belongs to.
var _callers := {}
var _clock := 0.0
## By sound, or number of a bar, when it last began.
var _began := {}
## The table as it was at the last look.
var _table: Hands
var _version := 0
var _newest := 0
var _taps := 0
var _crashes := 0
var _erases := 0
var _woofs := 0
## By finger that holds something, where it is.
var _holding := {}
## By train: {goes, stops, waits, wagons, kinds}.
var _trains := {}

func _ready() -> void:
	var settings := ConfigFile.new()
	settings.load(path)
	is_on = switch_in(settings, "sound", "on", true)
	for sound in SOUNDS:
		players[sound] = _player(SOUNDS[sound])
	for color in Trains.MOST:
		rolls.append(_player(ROLL))
	for note in NOTES:
		bars.append(_player(BAR))
		bars.back().pitch_scale = 2 ** (note / 12.0)
	for player in players.values() + rolls + bars + [_other_whistle]:
		add_child(player)
	# With the horn and the bell, all sounds at once could be too loud for the speaker.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	var roll: AudioStreamWAV = ROLL
	roll.loop_mode = AudioStreamWAV.LOOP_FORWARD
	# The engine also plays the frame at `loop_end`. One beyond the last is outside the data and can crash the game.
	roll.loop_end = roundi(roll.get_length() * roll.mix_rate) - 1

## The engine pans it by where it is on the screen. How soft it is far away is decided here instead.
static func _player(stream: AudioStream) -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.attenuation = 0
	player.panning_strength = 4 * Feel.SIDE
	return player

## What a file of settings has for a switch, or the usual if that is neither on nor off.
static func switch_in(settings: ConfigFile, section: String, key: String, usual: bool) -> bool:
	var value: Variant = settings.get_value(section, key, usual)
	return value if value is bool else usual

func toggle() -> void:
	is_on = not is_on
	if not is_on:
		_hush()
	var settings := ConfigFile.new()
	settings.load(path)
	settings.set_value("sound", "on", is_on)
	settings.save(path)

func rest() -> void:
	is_resting = true
	_hush()

func wake() -> void:
	is_resting = false

func _hush() -> void:
	for player in get_children():
		player.stop()

## Must be called once in every frame, after the trains and the camera have moved. A table that it has not seen before makes no sound by
## being there. `followed` is the train that the camera follows, or null.
func follow(hands: Hands, delta: float, is_heard: bool, followed: Trains.Train) -> void:
	_clock += delta
	var heard := _changes(hands)
	var is_new := hands != _table
	_table = hands
	if not is_on or is_resting or not is_heard:
		return _roll([], null, delta)
	if not is_new:
		for sound in heard:
			_play(sound[0], sound[1])
		for ring in hands.chimes.heard:
			_ring(ring.bar, ring.at, ring.level)
	for sound in _callers:
		if players[sound].playing and _callers[sound] in hands.trains.all:
			_aim(players[sound], _engine_of(_callers[sound]), 1, delta / Feel.HEARD_MOVES)
	_roll(hands.trains.all.filter(func(train): return train.speed > 0), followed, delta)

func _engine_of(train: Trains.Train) -> Vector2:
	return _table.trains.cars(train)[0].origin

## An animal can have walked away from its cell.
static func _place_of(layout: Layout, id: int) -> Vector2:
	return layout.walkers[id].at if layout.walkers.has(id) else _middle_of_piece(layout.pieces[id])

static func _middle_of_piece(piece: Dictionary) -> Vector2:
	return Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn)

## Each is [sound, place on the floor].
func _changes(hands: Hands) -> Array:
	var heard := []
	if hands != _table or hands.layout.version != _version:
		_version = hands.layout.version
		var newest: int = hands.layout.pieces.keys().max() if hands.layout.pieces else 0
		if newest > _newest:
			heard.append(["click", _place_of(hands.layout, newest)])
		if newest > _newest or hands != _table:
			_newest = newest
		if hands.layout.taps_version != _taps:
			_taps = hands.layout.taps_version
			if hands.layout.pieces.has(hands.layout.tapped):
				heard.append(["click", _place_of(hands.layout, hands.layout.tapped)])
	if hands.trains.crashes_version != _crashes:
		_crashes = hands.trains.crashes_version
		var cars := []
		for train in hands.trains.loose:
			if train.tumbles == Feel.TUMBLE_TIME:
				cars.append_array(train.fell_from)
		if cars:
			heard.append(["knock", cars.reduce(func(sum, car): return sum + car.origin, Vector2.ZERO) / cars.size()])
	if hands.erases != _erases:
		_erases = hands.erases
		if hands.erased:
			heard.append(["knock", _middle_of_piece(hands.erased.back())])
	if hands.woofs.count != _woofs:
		_woofs = hands.woofs.count
		heard.append(["woof", hands.woofs.at])
	heard.append_array(hands.rescue.heard)
	var held := _holding
	_holding = {}
	for in_hand in [hands.held, hands.carried]:
		for finger in in_hand:
			_holding[finger] = in_hand[finger].at
	for finger in held:
		if not _holding.has(finger):
			heard.append(["knock", held[finger]])
	var before := _trains
	_trains = {}
	for train in hands.trains.all:
		var was: Dictionary = before.get(train, {"goes": false, "stops": false, "waits": false, "wagons": train.wagons, "kinds": train.kinds})
		_trains[train] = {"goes": train.goes, "stops": train.stops_for > 0, "waits": train.waits > 0, "wagons": train.wagons, "kinds": train.kinds.duplicate()}
		if train.wagons != was.wagons:
			heard.append(["click" if train.wagons > was.wagons else "knock", hands.trains.cars(train)[-1].origin])
		elif train.kinds != was.kinds:
			heard.append(["click", hands.trains.cars(train)[-1].origin])
		if train.goes and (not was.goes or was.stops and train.stops_for == 0):
			heard.append(["whistle", hands.trains.cars(train)[0].origin])
		# A train that waits for another one has not hit anything, and waits longer.
		if train.waits > 0 and not was.waits and train.waits <= Feel.TURN_BACK_AFTER:
			heard.append(["bump", hands.trains.cars(train)[0 if train.way > 0 else -1].origin])
	return heard

## For the horn and the bell of a train. Each begins at once and at its full level. It cuts off the last one, so that fast taps are many short sounds and never louder.
func play_signal(sound: String, train: Trains.Train) -> void:
	if not is_on or is_resting:
		return
	players[sound].pitch_scale = 2 ** (Feel.HORN_PITCHES[train.color] / 12.0)
	_callers[sound] = train
	_aim(players[sound], _engine_of(train), 1)
	players[sound].play()

## Many at once are one sound, and those that follow each other fast are softer.
func _play(sound: String, at: Vector2) -> void:
	var since: float = _clock - _began.get(sound, -INF)
	if since < Feel.SOUND_GAP:
		return
	_began[sound] = _clock
	if sound == "whistle":
		var last: AudioStreamPlayer2D = players.whistle
		players.whistle = _other_whistle
		_other_whistle = last
	var player: AudioStreamPlayer2D = players[sound]
	_aim(player, at, db_to_linear(remap(clampf(since, Feel.SOUND_GAP, Feel.SOUND_CALM), Feel.SOUND_GAP, Feel.SOUND_CALM, Feel.SOUND_SOFTEST, 0)))
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()

func _ring(bar: int, at: Vector2, level: float) -> void:
	if _clock - _began.get(bar, -INF) < Feel.SOUND_GAP:
		return
	_began[bar] = _clock
	_aim(bars[bar], at, level)
	bars[bar].play()

func _roll(moving: Array, followed: Trains.Train, delta: float) -> void:
	var by_color := {}
	for train in moving:
		by_color[train.color] = train
	var part := delta / Feel.HEARD_MOVES
	for color in rolls.size():
		var player := rolls[color]
		var train: Trains.Train = by_color.get(color)
		if train:
			var at := _engine_of(train)
			var pitch: float = Feel.ROLL_PITCHES[train.pace]
			if not player.playing:
				_aim(player, at, 0)
				player.pitch_scale = pitch
				player.play(color * Feel.ROLL_APART)
			_aim(player, at, Feel.ROLL_LEVEL * (Feel.NOT_FOLLOWED if followed and train != followed else 1.0), part, part * Feel.ROLL_LEVEL)
			player.pitch_scale = move_toward(player.pitch_scale, pitch, part)
		elif player.playing:
			_set_level(player, move_toward(_levels[player], 0, part * Feel.ROLL_LEVEL))
			if _levels[player] == 0:
				player.stop()

## Moves a sound to where this place on the floor is on the screen, or to the nearest edge, by at most this part of the screen, and its
## level by at most `fade`.
func _aim(player: AudioStreamPlayer2D, at: Vector2, level: float, part := INF, fade := part) -> void:
	var seen := camera.ground_to_screen(at)
	var edge := seen.clamp(Vector2.ZERO, TableCamera.SCREEN)
	player.position = player.position.move_toward(edge, part * TableCamera.SCREEN.x)
	level *= Feel.HALF_AWAY / (Feel.HALF_AWAY + seen.distance_to(edge))
	_set_level(player, move_toward(_levels.get(player, 0.0), level, fade))

## The engine gives the two sides 0.5 each in the middle, and more to one than the other elsewhere. Here the louder side always has the
## whole level, so that no speaker ever gets more than it would without stereo.
func _set_level(player: AudioStreamPlayer2D, level: float) -> void:
	_levels[player] = level
	player.volume_linear = level * 2 / (1 + Feel.SIDE * absf(player.position.x / TableCamera.SCREEN.x * 2 - 1))

extends Node

## Watches the table and plays what happens on it. Only the horn and the bell are played by a button.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Trains := preload("res://trains.gd")
const SOUNDS := {
	"click": preload("res://sounds/click.wav"),
	"knock": preload("res://sounds/knock.wav"),
	"bump": preload("res://sounds/bump.wav"),
	"whistle": preload("res://sounds/whistle.wav"),
	"horn": preload("res://sounds/horn.wav"),
	"bell": preload("res://sounds/bell.wav"),
	"roll": preload("res://sounds/roll.wav"),
}

static var path := "user://settings.cfg"

var is_on := true
## Board's menu may lie over the game, or the app is paused.
var is_resting := false
var players := {}
var _clock := 0.0
## By sound, when it last began.
var _began := {}
## The table as it was at the last look.
var _table: Hands
var _version := 0
var _newest := 0
var _taps := 0
var _crashes := 0
var _erases := 0
var _holding := []
## By train: {goes, waits, wagons}.
var _trains := {}
var _rolling := 0.0

func _ready() -> void:
	var settings := ConfigFile.new()
	settings.load(path)
	is_on = settings.get_value("sound", "on", true)
	for sound in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = SOUNDS[sound]
		add_child(player)
		players[sound] = player
	players.whistle.max_polyphony = 2
	# With the horn and the bell, all sounds at once could be too loud for the speaker.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	var roll: AudioStreamWAV = SOUNDS.roll
	roll.loop_mode = AudioStreamWAV.LOOP_FORWARD
	roll.loop_end = roundi(roll.get_length() * roll.mix_rate)

func menu_button() -> Dictionary:
	return {"id": "sound", "title": "Turn sound off" if is_on else "Turn sound on", "icon": "square"}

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
	_rolling = 0
	for player in players.values():
		player.stop()

## Must be called once in every frame, after the trains have moved. A table that it has not seen before makes no sound by being there.
func follow(hands: Hands, delta: float, is_heard: bool) -> void:
	_clock += delta
	var heard := _changes(hands)
	var is_new := hands != _table
	_table = hands
	if not is_on or is_resting or not is_heard:
		return _roll([], delta)
	if not is_new:
		for sound in heard:
			_play(sound)
	_roll(hands.trains.all.filter(func(train): return train.speed > 0), delta)

func _changes(hands: Hands) -> Array:
	var heard := []
	if hands != _table or hands.layout.version != _version:
		_version = hands.layout.version
		var newest: int = hands.layout.pieces.keys().max() if hands.layout.pieces else 0
		if newest > _newest:
			heard.append("click")
		if newest > _newest or hands != _table:
			_newest = newest
		if hands.layout.taps_version != _taps:
			_taps = hands.layout.taps_version
			heard.append("click")
	if hands.trains.crashes_version != _crashes:
		_crashes = hands.trains.crashes_version
		heard.append("knock")
	if hands.erases != _erases:
		_erases = hands.erases
		heard.append("knock")
	var held := _holding
	_holding = hands.held.keys() + hands.carried.keys()
	if held.any(func(finger): return finger not in _holding):
		heard.append("knock")
	var before := _trains
	_trains = {}
	for train in hands.trains.all:
		var was: Dictionary = before.get(train, {"goes": false, "waits": false, "wagons": train.wagons})
		_trains[train] = {"goes": train.goes, "waits": train.waits > 0, "wagons": train.wagons}
		if train.wagons != was.wagons:
			heard.append("click" if train.wagons > was.wagons else "knock")
		if train.goes and not was.goes:
			heard.append("whistle")
		# A train that waits for another one has not hit anything, and waits longer.
		if train.waits > 0 and not was.waits and train.waits <= Feel.TURN_BACK_AFTER:
			heard.append("bump")
	return heard

## For the horn and the bell of a train. Each begins at once and at its full level. It cuts off the last one, so that fast taps are many short sounds and never louder.
func play_signal(sound: String, color: int) -> void:
	if not is_on or is_resting:
		return
	players[sound].pitch_scale = 2 ** (Feel.HORN_PITCHES[color] / 12.0)
	players[sound].play()

## Many at once are one sound, and those that follow each other fast are softer.
func _play(sound: String) -> void:
	var since: float = _clock - _began.get(sound, -INF)
	if since < Feel.SOUND_GAP:
		return
	_began[sound] = _clock
	var player: AudioStreamPlayer = players[sound]
	player.volume_db = remap(clampf(since, Feel.SOUND_GAP, Feel.SOUND_CALM), Feel.SOUND_GAP, Feel.SOUND_CALM, Feel.SOUND_SOFTEST, 0)
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()

func _roll(moving: Array, delta: float) -> void:
	_rolling = move_toward(_rolling, sqrt(float(moving.size()) / Trains.MOST), delta / Feel.ROLL_FADE)
	var player: AudioStreamPlayer = players.roll
	if moving:
		var pitch: float = moving.map(func(train): return Feel.ROLL_PITCHES[train.pace]).reduce(func(sum, it): return sum + it) / moving.size()
		player.pitch_scale = move_toward(player.pitch_scale, pitch, delta / Feel.ROLL_FADE)
	if _rolling > 0:
		player.volume_linear = _rolling
		if not player.playing:
			player.play()
	elif player.playing:
		player.stop()

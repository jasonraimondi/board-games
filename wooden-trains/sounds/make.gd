extends SceneTree

## Makes all sounds of the game: `bash build.sh sounds`.

const RATE := 24000
## By sound, its peak. All sounds at once without the horn, the bell and the woof, but with two whistles, must stay below 1.
const PEAKS := {"click": 0.18, "knock": 0.24, "bump": 0.24, "whistle": 0.12, "woof": 0.2, "bar": 0.055, "roll": 0.075}
## Wood rings at a few pitches that fade fast. Each is [start in seconds, pitch in Hz, fade to a third in seconds, strength].
const RINGS := {
	"click": [[0, 880, 0.011, 1.0], [0, 2050, 0.006, 0.5], [0, 3300, 0.003, 0.2]],
	"knock": [[0, 310, 0.032, 1.0], [0, 760, 0.018, 0.6], [0, 1420, 0.008, 0.3]],
	"bump": [[0, 190, 0.045, 1.0], [0, 430, 0.03, 0.7], [0, 900, 0.01, 0.3], [0.07, 350, 0.025, 0.4], [0.07, 820, 0.012, 0.25]],
	"bar": [[0, 523.25, 0.13, 1.0], [0, 2056, 0.05, 0.3], [0, 4814, 0.015, 0.12]],
}
const RINGS_FOR := 6
const WHISTLE := [[659, 1.0], [831, 0.8], [988, 0.6]]
const WHISTLE_OVERTONES := {1: 1.0, 3: 0.12}
const BLOW_TIME := 0.5
const WOOF_TIME := 0.32
## The pitch of the throat in Hz, by the part of the time that has gone. It rises fast and falls, as in a large dog that is glad.
const WOOF_PITCHES := [[0.0, 130.0], [0.16, 215.0], [0.45, 185.0], [1.0, 105.0]]
## The mouth opens and closes: each hollow in it is [pitch in Hz when closed, when open, width in Hz, strength].
const WOOF_HOLLOWS := [[300.0, 620.0, 170.0, 1.0], [700.0, 1080.0, 230.0, 0.6], [2100.0, 2500.0, 500.0, 0.12]]
const WOOF_BREATH := 0.35
## The breath of the horn and the strike of the bell need higher tones than the wood.
const SIGNAL_RATE := 48000
## The level of the loudest 50 milliseconds of the horn and the bell. Breath and strike make single peaks, which say little about how loud it is.
const SIGNAL_LEVEL := 0.0891
## A steam whistle with three chambers, each [pitch in Hz, strength], and its two blows, each [start in seconds, length].
const HORN := [[494, 1.0], [587, 0.9], [740, 0.75]]
const HORN_OVERTONES := [1.0, 0.22, 0.16, 0.05, 0.04]
const BLOWS := [[0.0, 0.5], [0.66, 1.5]]
const ATTACK := 0.08
const FALL := 0.22
## At the end of a blow the pitch sinks by this many half tones, in this time.
const BEND := 0.7
const BEND_TIME := 0.3
const BREATH := 0.45
const WAVER := 0.06
const WAVER_RATE := 5.5
const EDGE := 0.004
## The nearer to 1, the longer the air rings in a chamber.
const PIPE := 0.997
const BELL := 520.0
const BELL_TIME := 3.8
## Each [start in seconds, strength].
const STROKES := [[0.0, 1.0], [0.52, 0.85], [1.04, 0.95], [1.56, 0.8]]
## Each [pitch as a multiple of BELL, strength, fade to a third in seconds]. No simple multiples: that is what makes metal sound like a bell.
const PARTIALS := [[0.502, 0.35, 1.5], [1.0, 0.8, 1.0], [1.19, 0.75, 0.85], [1.506, 0.3, 0.6], [2.0, 1.0, 0.55], [2.52, 0.35, 0.35], [3.01, 0.4, 0.28], [4.17, 0.3, 0.17], [5.43, 0.2, 0.11], [6.8, 0.12, 0.07]]
## Each partial is two pitches about this far apart, in Hz.
const BEAT := 1.6
## The clapper hits the far side of the bell softer in the high partials.
const DULL := 0.25
const CLAPPER := 0.18
const ROLL_TIME := 4.0
## Two axles cross a joint, this often in one loop.
const JOINTS := 8
const AXLES := [0.0, 0.13]

var random := RandomNumberGenerator.new()

func _init() -> void:
	random.seed = 1
	for sound in RINGS:
		var seconds := 0.0
		for ring in RINGS[sound]:
			seconds = maxf(seconds, ring[0] + ring[2] * RINGS_FOR)
		var samples := _silence(seconds)
		for ring in RINGS[sound]:
			_ring(samples, ring)
		_save(sound, samples)
	_save("whistle", _blow(WHISTLE, WHISTLE_OVERTONES, 0.25))
	_save("roll", _roll())
	_save("horn", _horn(), SIGNAL_RATE)
	_save("bell", _bell(), SIGNAL_RATE)
	_save("woof", _woof())
	print("Sounds made")
	quit()

static func _silence(seconds: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(ceili(seconds * RATE) + 1)
	return samples

## What rings beyond the end goes on at the start, for the loop. The other sounds are long enough.
func _ring(samples: PackedFloat32Array, ring: Array) -> void:
	var count := int(ring[2] * RINGS_FOR * RATE)
	for i in count:
		var edge := minf(1, minf(i / 24.0, (count - i) / 100.0))
		samples[(int(ring[0] * RATE) + i) % samples.size()] += sin(TAU * ring[1] * i / RATE) * exp(-i / (ring[2] * RATE)) * edge * ring[3]

func _blow(tones: Array, overtones: Dictionary, breath_strength: float) -> PackedFloat32Array:
	var samples := _silence(BLOW_TIME)
	var phase := 0.0
	var breath := 0.0
	for i in samples.size():
		var time := float(i) / RATE
		var left := BLOW_TIME - time
		phase += TAU / RATE * (1 - 0.05 * exp(-time / 0.03) - 0.04 * smoothstep(0.12, 0, left))
		breath += 0.3 * (random.randf_range(-1, 1) - breath)
		var value := breath * breath_strength
		for tone in tones:
			for overtone in overtones:
				value += tone[1] * overtones[overtone] * sin(overtone * phase * tone[0])
		samples[i] = value * smoothstep(0, 0.04, time) * smoothstep(0, 0.14, left)
	return samples

func _woof() -> PackedFloat32Array:
	random.seed = 1
	var samples := _silence(WOOF_TIME)
	var phase := 0.0
	var low := 0.0
	var lower := 0.0
	for i in samples.size():
		var time := float(i) / RATE
		var part := time / WOOF_TIME
		var pitch := 0.0
		for p in range(1, WOOF_PITCHES.size()):
			if part <= WOOF_PITCHES[p][0] or p == WOOF_PITCHES.size() - 1:
				pitch = lerpf(WOOF_PITCHES[p - 1][1], WOOF_PITCHES[p][1], smoothstep(WOOF_PITCHES[p - 1][0], WOOF_PITCHES[p][0], part))
				break
		phase += TAU * pitch / RATE
		var is_open := smoothstep(0, 0.2, part) * smoothstep(1, 0.4, part)
		var value := 0.0
		for overtone in range(1, 24):
			var through := 0.12 / overtone
			for hollow in WOOF_HOLLOWS:
				through += hollow[3] * exp(-((overtone * pitch - lerpf(hollow[0], hollow[1], is_open)) / hollow[2]) ** 2)
			value += through / sqrt(overtone) * sin(overtone * phase)
		var noise := random.randf_range(-1, 1)
		low += 0.35 * (noise - low)
		lower += 0.08 * (low - lower)
		value += WOOF_BREATH * (low - lower) * (1 + 2 * part)
		# Each second beat of the throat is weaker, which makes it rough.
		value *= 1 + 0.3 * sin(phase / 2)
		samples[i] = value * smoothstep(0, 0.018, time) * exp(-4.5 * maxf(0, part - 0.25)) * smoothstep(0, 0.1, WOOF_TIME - time)
	return samples

func _horn() -> PackedFloat32Array:
	random.seed = 1
	var samples := PackedFloat32Array()
	samples.resize(int((BLOWS[-1][0] + BLOWS[-1][1]) * SIGNAL_RATE))
	for blow in BLOWS:
		for tone in HORN:
			_chamber(samples, blow, tone)
	return samples

## Each chamber has its own delay and its own waver, so that they do not sound like one organ pipe.
func _chamber(samples: PackedFloat32Array, blow: Array, tone: Array) -> void:
	var delay := random.randf_range(0, 0.25) * ATTACK
	var waver_phase := random.randf_range(0, TAU)
	var waver_rate := WAVER_RATE * random.randf_range(0.85, 1.15)
	var drift := 0.0
	var phase := 0.0
	var air_gain := sqrt(2 * (1 - PIPE * PIPE)) * sin(TAU * tone[0] / SIGNAL_RATE)
	var air := [0.0, 0.0]
	var low := 0.0
	var lower := 0.0
	for i in int(blow[1] * SIGNAL_RATE):
		var time := float(i) / SIGNAL_RATE
		var left: float = blow[1] - time
		var valve := smoothstep(0, ATTACK, time) * smoothstep(0, FALL, left)
		var speech := smoothstep(delay, delay + ATTACK, time) * smoothstep(0, FALL, left - 0.02)
		drift += 0.0006 * (random.randf_range(-1, 1) - drift)
		var waver := WAVER * (3 - 2 * speech) * (sin(TAU * waver_rate * time + waver_phase) + 20 * drift)
		var bend := BEND * smoothstep(BEND_TIME, 0, left)
		var step: float = TAU * tone[0] / SIGNAL_RATE * 2 ** (-bend / 12) * (1 - 0.055 * (1 - speech) + 0.1 * waver)
		phase += step
		var value := 0.0
		for o in HORN_OVERTONES.size():
			value += HORN_OVERTONES[o] * speech ** (1 + 0.6 * o) * sin((o + 1) * phase)
		value *= 1 + waver
		var noise := random.randf_range(-1, 1)
		var ring: float = noise * air_gain + 2 * PIPE * cos(step) * air[0] - PIPE * PIPE * air[1]
		air = [ring, air[0]]
		low += 0.45 * (noise - low)
		lower += 0.12 * (low - lower)
		# Steam is heard before the chamber speaks, and after it stops.
		var steam := sqrt(valve) * (0.35 + 0.65 * (1 - speech))
		value += BREATH * (0.9 * ring * sqrt(valve) + (low - lower) * steam)
		samples[int(blow[0] * SIGNAL_RATE) + i] += tone[1] * value * smoothstep(0, EDGE, time) * smoothstep(0, EDGE, left)

func _bell() -> PackedFloat32Array:
	random.seed = 1
	var samples := PackedFloat32Array()
	samples.resize(int(BELL_TIME * SIGNAL_RATE))
	# With one beat for all partials the whole bell would swell and fade like an organ.
	var beats := PARTIALS.map(func(_partial): return BEAT * random.randf_range(0.3, 1.7))
	for s in STROKES.size():
		var stroke: Array = STROKES[s]
		var start := int(stroke[0] * SIGNAL_RATE)
		var dull := DULL if s % 2 else 0.0
		for p in PARTIALS.size():
			var partial: Array = PARTIALS[p]
			var pitch: float = BELL * partial[0]
			var strength: float = stroke[1] * partial[1] * (1 - dull * smoothstep(1, 3, partial[0]))
			for i in mini(samples.size() - start, int(partial[2] * 8 * SIGNAL_RATE)):
				var time := float(i) / SIGNAL_RATE
				samples[start + i] += strength * exp(-time / partial[2]) * minf(1, time / 0.0008) * (0.75 * sin(TAU * pitch * time) + 0.25 * sin(TAU * (pitch + beats[p]) * time))
		var low := 0.0
		for i in int(0.02 * SIGNAL_RATE):
			var time := float(i) / SIGNAL_RATE
			var noise := random.randf_range(-1, 1)
			low += 0.3 * (noise - low)
			samples[start + i] += CLAPPER * stroke[1] * (noise - low) * exp(-time / 0.003) * minf(1, time / 0.0005)
	for i in samples.size():
		samples[i] *= smoothstep(0, 0.6, float(samples.size() - 1 - i) / SIGNAL_RATE)
	return samples

func _roll() -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(ROLL_TIME * RATE))
	var noise := samples.duplicate()
	for i in noise.size():
		noise[i] = random.randf_range(-1, 1)
	var low := 0.0
	var lower := 0.0
	var lowest := 0.0
	# The filters go around twice, so that they end as they began and the loop has no seam.
	for i in noise.size() * 2:
		var at := i % noise.size()
		low += 0.1 * (noise[at] - low)
		lower += 0.1 * (low - lower)
		lowest += 0.03 * (lower - lowest)
		samples[at] = (lower - lowest) * (1 + 0.2 * sin(TAU * 3 * at / noise.size()))
	for joint in JOINTS:
		for axle in AXLES:
			var strength := random.randf_range(0.12, 0.2)
			var time: float = joint * ROLL_TIME / JOINTS + axle + random.randf_range(0, 0.015)
			_ring(samples, [time, 420, 0.014, strength])
			_ring(samples, [time, 980, 0.006, strength * 0.4])
	return samples

static func _loudest(samples: PackedFloat32Array) -> float:
	var loudest := 0.0
	var part := SIGNAL_RATE / 20
	for from in range(0, samples.size() - part, part / 10):
		var power := 0.0
		for i in range(from, from + part):
			power += samples[i] * samples[i]
		loudest = maxf(loudest, sqrt(power / part))
	return loudest

static func _save(sound: String, samples: PackedFloat32Array, rate := RATE) -> void:
	var strength := 0.0
	if PEAKS.has(sound):
		var peak := 0.0
		for value in samples:
			peak = maxf(peak, absf(value))
		strength = PEAKS[sound] / peak
	else:
		strength = SIGNAL_LEVEL / _loudest(samples)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, roundi(samples[i] * strength * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	stream.save_to_wav("res://sounds/%s.wav" % sound)

extends SceneTree

## Makes all sounds of the game: `bash build.sh sounds`.

const RATE := 24000
## By sound, its peak. All sounds at once without the horn, but with two whistles, must stay below 1.
const PEAKS := {"click": 0.18, "knock": 0.24, "bump": 0.24, "whistle": 0.12, "horn": 0.24, "roll": 0.075}
## Wood rings at a few pitches that fade fast. Each is [start in seconds, pitch in Hz, fade to a third in seconds, strength].
const WOOD := {
	"click": [[0, 880, 0.011, 1.0], [0, 2050, 0.006, 0.5], [0, 3300, 0.003, 0.2]],
	"knock": [[0, 310, 0.032, 1.0], [0, 760, 0.018, 0.6], [0, 1420, 0.008, 0.3]],
	"bump": [[0, 190, 0.045, 1.0], [0, 430, 0.03, 0.7], [0, 900, 0.01, 0.3], [0.07, 350, 0.025, 0.4], [0.07, 820, 0.012, 0.25]],
}
const RINGS_FOR := 6
const WHISTLE := [[659, 1.0], [831, 0.8], [988, 0.6]]
const WHISTLE_OVERTONES := {1: 1.0, 3: 0.12}
## An octave lower, and brighter.
const HORN := [[330, 1.0], [415, 0.8], [494, 0.7]]
const HORN_OVERTONES := {1: 1.0, 2: 0.6, 3: 0.4, 4: 0.25, 5: 0.15, 6: 0.1}
const BLOW_TIME := 0.5
const ROLL_TIME := 4.0
## Two axles cross a joint, this often in one loop.
const JOINTS := 8
const AXLES := [0.0, 0.13]

var random := RandomNumberGenerator.new()

func _init() -> void:
	random.seed = 1
	for sound in WOOD:
		var seconds := 0.0
		for ring in WOOD[sound]:
			seconds = maxf(seconds, ring[0] + ring[2] * RINGS_FOR)
		var samples := _silence(seconds)
		for ring in WOOD[sound]:
			_ring(samples, ring)
		_save(sound, samples)
	_save("whistle", _blow(WHISTLE, WHISTLE_OVERTONES, 0.25))
	_save("roll", _roll())
	_save("horn", _blow(HORN, HORN_OVERTONES, 0.1))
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

static func _save(sound: String, samples: PackedFloat32Array) -> void:
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, roundi(samples[i] * PEAKS[sound] / peak * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	stream.save_to_wav("res://sounds/%s.wav" % sound)

extends Node

const SETTINGS := "user://sound.cfg"
const RATE := 22050
const NOISE := 0
const LEVEL := {"card": 0.3, "next": 0.12, "win": 0.4}
# Each layer is [start in seconds, pitch in Hz or NOISE, fade in seconds, strength].
const LAYERS := {
	"card": [[0, NOISE, 0.03, 0.8], [0.05, 210, 0.03, 0.5], [0.05, NOISE, 0.01, 0.8]],
	"next": [[0, 587, 0.07, 1.0], [0, 1174, 0.03, 0.2]],
	"win": [[0, 523, 0.16, 0.8], [0.1, 659, 0.16, 0.8], [0.2, 784, 0.18, 0.8], [0.32, 1047, 0.26, 0.9], [0.32, 523, 0.26, 0.4]],
}

var on := true
var players := {}

static func wave(sound: String) -> PackedFloat32Array:
	var seconds := 0.0
	for layer in LAYERS[sound]:
		seconds = maxf(seconds, layer[0] + layer[2] * 6)
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var random := RandomNumberGenerator.new()
	random.seed = 1
	for layer in LAYERS[sound]:
		var first := int(layer[0] * RATE)
		var step: float = layer[1] * TAU / RATE
		var keep := exp(-1.0 / (layer[2] * RATE))
		var strength: float = layer[3]
		var smooth := 0.0
		var count := mini(int(layer[2] * 6 * RATE), samples.size() - first)
		for i in count:
			var value := sin(i * step)
			if layer[1] == NOISE:
				smooth += 0.22 * (random.randf_range(-1, 1) - smooth)
				value = smooth * 2.5
			var edge := minf(1, minf(i / 90.0, (count - 1 - i) / 90.0))
			samples[first + i] += value * strength * edge
			strength *= keep
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	for i in samples.size():
		samples[i] *= LEVEL[sound] / peak
	return samples

func _ready() -> void:
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	on = saved.get_value("sound", "on", true)
	for sound in LAYERS:
		var samples := wave(sound)
		var bytes := PackedByteArray()
		bytes.resize(samples.size() * 2)
		for i in samples.size():
			bytes.encode_s16(i * 2, int(samples[i] * 32767))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.data = bytes
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.max_polyphony = 4
		add_child(player)
		players[sound] = player

func play(sound: String) -> void:
	if on:
		players[sound].play()

func hush() -> void:
	for player in players.values():
		player.stop()

func toggle() -> void:
	on = not on
	var saved := ConfigFile.new()
	saved.set_value("sound", "on", on)
	saved.save(SETTINGS)
	if on:
		play("card")
	else:
		hush()

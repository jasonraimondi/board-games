extends Node

const RATE := 24000
const SCALE := [262, 294, 330, 392, 440, 523, 587, 659, 784, 880, 1047]
## Each note is [start in seconds, first pitch in Hz, last pitch, length in seconds, strength].
const NOTES := {
	"slide": [[0, 240, 150, 0.06, 0.09]],
	"blocked": [[0, 110, 70, 0.1, 0.16]],
	"deal": [[0, 392, 392, 0.14, 0.09], [0.08, 523, 523, 0.2, 0.09]],
	"vanish": [[0, 523, 1047, 0.12, 0.1], [0.06, 784, 784, 0.25, 0.1], [0.12, 1047, 1047, 0.25, 0.1], [0.18, 1319, 1319, 0.3, 0.1], [0.24, 1568, 1568, 0.6, 0.1]],
	"won": [[0, 523, 523, 0.4, 0.1], [0.14, 659, 659, 0.4, 0.1], [0.28, 784, 784, 0.4, 0.1], [0.42, 1047, 1047, 1.0, 0.1]],
	"over": [[0, 392, 392, 0.3, 0.1], [0.2, 330, 330, 0.3, 0.1], [0.4, 262, 262, 0.7, 0.1]],
}

var muted := false
var players := {}

## Bigger merges sound higher.
static func merge_name(value: int) -> String:
	return "merge %d" % mini(roundi(log(value) / log(2)) - 2, SCALE.size() - 1)

static func wave(notes: Array) -> PackedByteArray:
	var seconds := 0.0
	for note in notes:
		seconds = maxf(seconds, note[0] + note[3])
	var samples := PackedFloat32Array()
	samples.resize(ceili(seconds * RATE) + 1)
	for note in notes:
		var first := int(note[0] * RATE)
		var count := int(note[3] * RATE)
		var phase := 0.0
		for i in count:
			var part := float(i) / count
			phase += TAU * note[1] * pow(float(note[2]) / note[1], part) / RATE
			# A swell of 2 ms, then an even fade to a thousandth. The last samples go to zero, so nothing clicks.
			var strength: float = note[4] * minf(1, i / (0.002 * RATE)) * pow(0.001, part) * minf(1, (count - i) / 48.0)
			samples[first + i] += sin(phase) * strength
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1, 1) * 32767))
	return bytes

func _ready() -> void:
	for sound in NOTES:
		_add(sound, NOTES[sound])
	for step in SCALE.size():
		_add("merge %d" % step, [[0, 240, 150, 0.06, 0.09], [0, SCALE[step], SCALE[step], 0.2, 0.12]])

func _add(sound: String, notes: Array) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = wave(notes)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.max_polyphony = 4
	add_child(player)
	players[sound] = player

func play(sound: String) -> void:
	if not muted:
		players[sound].play()

func hush() -> void:
	for player in players.values():
		player.stop()

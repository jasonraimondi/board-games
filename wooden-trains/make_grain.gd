extends SceneTree

## Makes grain.png, the one texture of all wood: godot --headless --script res://make_grain.gd
## It repeats in both directions, and the grain runs along x. Red is the fine streaks, green the dark pores, blue the broad figure.

const SIZE := 1024

var _dice := RandomNumberGenerator.new()

func _init() -> void:
	_dice.seed = 7
	var streaks := [_noise(6, 90), _noise(12, 210), _noise(30, 500)]
	var pores := _noise(44, 300)
	var where := _noise(5, 24)
	var bends := [_noise(3, 4), _noise(6, 11)]
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var streak: float = streaks[0][i] * 0.4 + streaks[1][i] * 0.35 + streaks[2][i] * 0.25
			var pore := smoothstep(0.7, 0.9, pores[i] + (where[i] - 0.5) * 0.35)
			# Rings of a trunk, cut lengthwise: slowly darker, then quickly pale again.
			var ring := fposmod(y * 13.0 / SIZE + bends[0][i] * 5.0 + bends[1][i] * 0.9, 1.0)
			var figure := smoothstep(0.0, 0.8, ring) * (1.0 - smoothstep(0.88, 1.0, ring))
			image.set_pixel(x, y, Color(clampf((streak - 0.5) * 1.7 + 0.5, 0, 1), pore, figure))
	image.save_png("res://grain.png")
	quit()

## Smooth noise from 0 to 1 with this many knots along and across.
func _noise(along: int, across: int) -> PackedFloat32Array:
	var knots := PackedFloat32Array()
	for i in along * across:
		knots.append(_dice.randf())
	var found := PackedFloat32Array()
	found.resize(SIZE * SIZE)
	for y in SIZE:
		var v := float(y) * across / SIZE
		var row := int(v) * along
		var next_row := (int(v) + 1) % across * along
		var down := smoothstep(0.0, 1.0, v - int(v))
		for x in SIZE:
			var u := float(x) * along / SIZE
			var knot := int(u)
			var next := (knot + 1) % along
			var right := smoothstep(0.0, 1.0, u - knot)
			found[y * SIZE + x] = lerpf(lerpf(knots[row + knot], knots[row + next], right),
				lerpf(knots[next_row + knot], knots[next_row + next], right), down)
	return found

extends RefCounted

const Rules := preload("res://rules.gd")
const DIRECTIONS := [Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP]

## Looks one slide and one new tile ahead, and keeps the big tiles in a snake from the bottom left.
static func best(played: Rules) -> Vector2i:
	var most := -1.0
	var found := Vector2i.LEFT
	var game := Rules.new()
	game.is_max = played.is_max
	for direction in DIRECTIONS:
		game.cells = played.cells
		var shift: Dictionary = game.shift(direction)
		if not shift.moved:
			continue
		if shift.vanished:
			return direction
		var worth := 0.0
		var empty := range(16).filter(func(cell): return shift.cells[cell] == 0)
		for cell in empty:
			game.cells = shift.cells.duplicate()
			game.cells[cell] = 2
			var next := 0.0
			for reply in DIRECTIONS:
				var after: Dictionary = game.shift(reply)
				if after.moved:
					next = maxf(next, _worth(after.cells))
			worth += next / empty.size()
		if worth > most:
			most = worth
			found = direction
	return found

static func _worth(cells: PackedInt32Array) -> float:
	const SNAKE := [12, 13, 14, 15, 11, 10, 9, 8, 4, 5, 6, 7, 3, 2, 1, 0]
	var total := 0.0
	var weight := 1.0
	for cell in SNAKE:
		total += cells[cell] * weight
		weight *= 0.5
	return total * (1 + 0.1 * cells.count(0))

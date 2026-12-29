extends RefCounted

const WIN := 2048

## 16 values, row by row from the top left. 0 is an empty cell.
var cells := PackedInt32Array()
var score := 0
var status := "playing"
var past_win := false

## `random` gives numbers from 0 to 1.
func start(random := randf) -> void:
	cells.resize(16)
	cells.fill(0)
	score = 0
	status = "playing"
	past_win = false
	_add_tile(random)
	_add_tile(random)

func go_on() -> void:
	past_win = true
	status = "playing" if _can_slide() else "over"

## What a slide would do, without the new tile. `moves` has the new cell of every tile.
func shift(direction: Vector2i) -> Dictionary:
	var after := PackedInt32Array()
	after.resize(16)
	var moves := {}
	var merged := []
	var gained := 0
	for lane in 4:
		var place := -1
		var can_merge := false
		for step in 4:
			var from := _cell(direction, lane, step)
			var value := cells[from]
			if value == 0:
				continue
			if can_merge and after[_cell(direction, lane, place)] == value:
				value *= 2
				gained += value
				merged.append(_cell(direction, lane, place))
				can_merge = false
			else:
				place += 1
				can_merge = true
			moves[from] = _cell(direction, lane, place)
			after[moves[from]] = value
	var moved := moves.keys().any(func(from): return moves[from] != from)
	return {"cells": after, "moves": moves, "merged": merged, "gained": gained, "moved": moved}

## Returns the shift with the cell of the new tile as `born`, or nothing when no tile can move that way.
func slide(direction: Vector2i, random := randf) -> Dictionary:
	if status != "playing":
		return {}
	var result := shift(direction)
	if not result.moved:
		return {}
	cells = result.cells
	score += result.gained
	result.born = _add_tile(random)
	if not past_win and result.merged.any(func(cell): return cells[cell] >= WIN):
		status = "won"
	elif not _can_slide():
		status = "over"
	return result

func _can_slide() -> bool:
	return 0 in cells or shift(Vector2i.LEFT).moved or shift(Vector2i.UP).moved

func _add_tile(random: Callable) -> int:
	var empty := range(16).filter(func(cell): return cells[cell] == 0)
	var cell: int = empty[mini(int(random.call() * empty.size()), empty.size() - 1)]
	cells[cell] = 2 if random.call() < 0.9 else 4
	return cell

## Step 0 is at the edge that the tiles slide to.
static func _cell(direction: Vector2i, lane: int, step: int) -> int:
	match direction:
		Vector2i.LEFT: return lane * 4 + step
		Vector2i.RIGHT: return lane * 4 + 3 - step
		Vector2i.UP: return step * 4 + lane
		_: return (3 - step) * 4 + lane

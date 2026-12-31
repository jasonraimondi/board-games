extends Node2D

const Paint := preload("res://paint.gd")
const Rules := preload("res://rules.gd")
## From the middle of a tile to its corners.
const SIZE := 96.0
## The pieces and signs share a tile without covering each other: the number in the middle, a resource's symbol on both sides of it.
const TOKEN := 48.0
const SYMBOL := 11.0
const SYMBOL_AT := 60.0
const PATH := 12.0
const TOWN := 36.0
const PORT := 41.0
## From the middle of the coast's edge.
const PORT_AT := 61.0
const REACH := 56.0

var game: Rules
## The color of each player.
var colors: Array = []
## What may be tapped now, as [kind, place].
var options := []
## The option that a second tap confirms, or nothing.
var chosen := []

static func at(spot: Vector2i) -> Vector2:
	return Vector2(spot.x * SIZE * sqrt(3) / 2, spot.y * SIZE / 2)

static func corner_at(corner: int) -> Vector2:
	return at(Rules.corner_spots[corner])

static func tile_at(tile: int) -> Vector2:
	return at(Rules.tile_spots[tile])

static func edge_at(edge: int) -> Vector2:
	return (corner_at(Rules.edges[edge][0]) + corner_at(Rules.edges[edge][1])) / 2

static func port_at(edge: int) -> Vector2:
	var middle := edge_at(edge)
	var tile: int = Rules.corner_tiles[Rules.edges[edge][0]].filter(func(near): return near in Rules.corner_tiles[Rules.edges[edge][1]])[0]
	return middle + (middle - tile_at(tile)).normalized() * PORT_AT

static func spot_of(option: Array) -> Vector2:
	match option[0]:
		"path": return edge_at(option[1])
		"tile": return tile_at(option[1])
	return corner_at(option[1])

## The nearest option under a finger, or nothing.
func option_at(point: Vector2) -> Array:
	var found := []
	var nearest := INF
	for option in options:
		var distance := spot_of(option).distance_to(point)
		if distance < (SIZE * 0.85 if option[0] == "tile" else REACH) and distance < nearest:
			nearest = distance
			found = option
	return found

func _draw() -> void:
	for tile in Rules.tile_spots.size():
		draw_colored_polygon(_hexagon(tile_at(tile), SIZE + 22), Paint.SHORE)
	for edge in game.ports:
		_port(edge)
	for tile in Rules.tile_spots.size():
		_tile(tile)
	for option in options:
		if option != chosen:
			_option(option)
	for edge in game.paths:
		_path(edge, colors[game.paths[edge]])
	for corner in game.outposts:
		_outpost(corner_at(corner), colors[game.outposts[corner]])
	for corner in game.towns:
		_town(corner_at(corner), colors[game.towns[corner]])
	_bandit(tile_at(game.bandit), 1.0)
	if chosen and chosen[0] in ["path", "outpost", "town", "tile"]:
		_chosen()

static func _hexagon(middle: Vector2, size: float) -> PackedVector2Array:
	var found := PackedVector2Array()
	for side in 6:
		found.append(middle + Vector2.UP.rotated(side * PI / 3) * size)
	return found

func _outline(middle: Vector2, size: float, color: Color, width: float) -> void:
	var line := _hexagon(middle, size)
	line.append(line[0])
	line.append(line[1])
	draw_polyline(line, color, width, true)

func _port(edge: int) -> void:
	var spot := port_at(edge)
	for corner in Rules.edges[edge]:
		draw_line(corner_at(corner), spot, Paint.CHALK, 7, true)
	var resource: int = game.ports[edge]
	var face := Paint.CHALK if resource == Rules.ANY else Paint.LAND[resource]
	draw_circle(spot, PORT, Paint.CHALK, true, -1, true)
	draw_circle(spot, PORT - 4, face, true, -1, true)
	_both_ways(spot, 22, "3:1" if resource == Rules.ANY else "2:1", 27, Paint.ink_on(face))
	if resource == Rules.ANY:
		for each in 5:
			draw_circle(spot + Vector2((each - 2) * 12, 0), 5, Paint.LAND[each], true, -1, true)
	else:
		Paint.symbol(self, spot, resource, 10, Paint.ink_on(face))

## Upright for one long side of the table above the middle, and for the other one below it.
func _both_ways(middle: Vector2, distance: float, message: String, size: int, color: Color) -> void:
	for angle in [0.0, PI]:
		draw_set_transform(middle, angle)
		Paint.text(self, Vector2(0, -distance), message, size, 800, color)
	draw_set_transform(Vector2.ZERO)

func _tile(tile: int) -> void:
	var middle := tile_at(tile)
	var terrain: int = game.terrain[tile]
	var number: int = game.numbers[tile]
	draw_colored_polygon(_hexagon(middle, SIZE), Paint.SEA)
	draw_colored_polygon(_hexagon(middle, SIZE - 4), Paint.LAND[terrain])
	if terrain == Rules.WASTELAND:
		return
	var ink := Paint.ink_on(Paint.LAND[terrain])
	for side in [-1, 1]:
		Paint.symbol(self, middle + Vector2(side * SYMBOL_AT, 0), terrain, SYMBOL, ink)
	var is_rolled: bool = game.dice.size() == 2 and game.dice[0] + game.dice[1] == number and tile != game.bandit
	if is_rolled:
		_outline(middle, SIZE - 9, Color.WHITE, 9)
	draw_circle(middle, TOKEN, Paint.GOLD if is_rolled else Paint.CHALK, true, -1, true)
	var color := Color("c01f2e") if number in [6, 8] else Paint.INK
	# Upside down, a 6 looks like a 9.
	var is_lined := number in [6, 9]
	_both_ways(middle, 28 if is_lined else 24, str(number), 46, color)
	if is_lined:
		for side in [-1, 1]:
			draw_line(middle + Vector2(-15, side * 8), middle + Vector2(15, side * 8), color, 4)
	var pips := 6 - absi(7 - number)
	for pip in pips:
		draw_circle(middle + Vector2((pip - (pips - 1) / 2.0) * 9, 0), 3.5, color, true, -1, true)

func _option(option: Array) -> void:
	var spot := spot_of(option)
	match option[0]:
		"path":
			var reach := (corner_at(Rules.edges[option[1]][1]) - spot) * 0.5
			draw_line(spot - reach, spot + reach, Paint.INK, 18, true)
			draw_line(spot - reach * 0.94, spot + reach * 0.94, Paint.GOLD, 11, true)
		"outpost":
			draw_circle(spot, 16, Paint.INK, true, -1, true)
			draw_circle(spot, 12, Paint.GOLD, true, -1, true)
		"town":
			draw_circle(spot, 33, Paint.INK, true, -1, true)
			draw_circle(spot, 30, Paint.GOLD, true, -1, true)
		"tile":
			_outline(spot, SIZE - 9, Paint.GOLD, 5)

func _path(edge: int, color: Color) -> void:
	var middle := edge_at(edge)
	var reach := (corner_at(Rules.edges[edge][1]) - middle) * 0.72
	draw_line(middle - reach * 1.08, middle + reach * 1.08, Paint.INK, PATH * 2, true)
	draw_line(middle - reach, middle + reach, color, 16, true)

func _outpost(spot: Vector2, color: Color) -> void:
	draw_circle(spot, 23, Paint.INK, true, -1, true)
	draw_circle(spot, 18, color, true, -1, true)

func _town(spot: Vector2, color: Color) -> void:
	draw_colored_polygon(_hexagon(spot, TOWN), Paint.INK)
	draw_colored_polygon(_hexagon(spot, 30), color)
	draw_circle(spot, 11, Paint.INK, true, -1, true)

func _bandit(middle: Vector2, strength: float) -> void:
	if game.terrain[game.bandit] != Rules.WASTELAND or middle != tile_at(game.bandit):
		middle.x -= 60
	var dark := Color(Color.BLACK, strength)
	draw_circle(middle + Vector2(0, 12), 19, dark, true, -1, true)
	draw_circle(middle + Vector2(0, -14), 13, dark, true, -1, true)
	draw_circle(middle + Vector2(0, -14), 5, Color(Paint.CHALK, strength), true, -1, true)

func _chosen() -> void:
	var spot := spot_of(chosen)
	var color: Color = colors[game.turn]
	if chosen[0] == "tile":
		_outline(spot, SIZE - 9, Paint.GOLD, 12)
		_bandit(spot, 0.6)
		return
	draw_circle(spot, 48, Color(Paint.GOLD, 0.55), true, -1, true)
	draw_arc(spot, 48, 0, TAU, 48, Paint.GOLD, 6, true)
	match chosen[0]:
		"path": _path(chosen[1], color)
		"outpost": _outpost(spot, color)
		"town": _town(spot, color)

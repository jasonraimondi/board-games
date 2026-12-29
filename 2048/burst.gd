extends Node2D

const Feel := preload("res://feel.gd")
const Paint := preload("res://paint.gd")

## The tiles that vanish in one place. They still have to slide there.
var _tiles: Array
var _place: Vector2
var _points := 0
var _since := -Feel.CONTACT

func _init(tiles: Array, place: Vector2) -> void:
	_tiles = tiles
	_place = place
	for tile in tiles:
		_points += tile.value
		tile.show_behind_parent = true
		add_child(tile)
		tile.slide_to(place)

func advance(delta: float) -> void:
	_since += delta
	for tile in _tiles:
		tile.advance(delta)
		if _since >= 0:
			var part := minf(_since / Feel.VANISH, 1)
			tile.visible = tile == _tiles[0]
			tile.scale = Vector2.ONE * (1 + Feel.VANISH_SIZE * Feel.eased(part))
			tile.modulate.a = 1 - part
	queue_redraw()
	if _since >= Feel.BURST:
		queue_free()

func _draw() -> void:
	if _since < 0:
		return
	var part := minf(_since / Feel.BURST, 1)
	var far := Feel.eased(part)
	draw_arc(_place, 90 + 130 * far, 0, TAU, 64, Color(Paint.GOLD, 1 - part), 14 * (1 - part), true)
	for spark in 16:
		var way := Vector2.from_angle(TAU * spark / 16)
		draw_circle(_place + way * (80 + (190 if spark % 2 else 130) * far), 12 * (1 - part), Paint.CHALK if spark % 2 else Paint.GOLD, true, -1, true)
	var fade := minf(1, (1 - part) * 4)
	var middle := _place - Vector2(0, 50 * far)
	Paint.box(self, Rect2(middle - Vector2(140, 52), Vector2(280, 104)), Color(Paint.INK, 0.9 * fade), 52)
	Paint.text(self, middle, "+%d" % _points, 80, 900, Color(Paint.GOLD, fade))

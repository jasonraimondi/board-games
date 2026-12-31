extends Node2D

## A box over the island, drawn once for each long side of the table, with the code for phones between. Its origin is the middle of the screen.

const Paint := preload("res://paint.gd")
const WIDTH := 720.0
const SIDE := 260.0
const CODE := 300.0

var title := ""
var hint := ""
## Button id to label. The first of several is the main one.
var choices := {}
## The code to scan, and the same link to type.
var code: Texture2D
var link := ""
## Why phones cannot join, or nothing.
var trouble := ""

func open(new_title: String, new_hint: String, new_choices: Dictionary, new_link: String, new_trouble := "") -> void:
	title = new_title
	hint = new_hint
	choices = new_choices
	link = new_link
	trouble = new_trouble
	show()
	queue_redraw()

func _middle() -> float:
	return CODE + 40 if link else 110.0 if trouble else 0.0

func box() -> Rect2:
	var size := Vector2(WIDTH, 2 * SIDE + _middle())
	return Rect2(-size / 2, size)

func _button(index: int) -> Rect2:
	var width := (WIDTH - 48 - 12 * (choices.size() - 1)) / choices.size()
	return Rect2(24 - WIDTH / 2 + index * (width + 12), _middle() / 2 + 152, width, 88)

func button_at(point: Vector2) -> String:
	for index in choices.size():
		if _button(index).has_point(point) or _button(index).has_point(-point):
			return choices.keys()[index]
	return ""

func _draw() -> void:
	Paint.box(self, box(), Paint.INK, 32, Paint.CHALK)
	if link and code:
		var frame := Rect2(-CODE / 2, -CODE / 2, CODE, CODE)
		Paint.box(self, frame, Color.WHITE, 16)
		draw_texture_rect(code, frame.grow(-4), false)
	else:
		draw_line(Vector2(-300, 0), Vector2(300, 0), Color(Paint.CHALK, 0.3), 3)
	var edge := _middle() / 2
	for angle in [0.0, PI]:
		draw_set_transform(Vector2.ZERO, angle)
		Paint.text(self, Vector2(0, edge + 58), title, 84, 900, Paint.CHALK)
		Paint.text(self, Vector2(0, edge + 118), hint, 33, 700, Paint.CHALK)
		if not link and trouble:
			Paint.text(self, Vector2(0, 32), trouble + " Tap to play here.", 30, 700, Paint.GOLD)
		for index in choices.size():
			Paint.button(self, _button(index), choices.values()[index], index == 0 and choices.size() > 1, 34)
	if link:
		# Beside the code, for a phone that cannot scan.
		for angle in [PI / 2, -PI / 2]:
			draw_set_transform(Vector2.ZERO, angle)
			Paint.text(self, Vector2(0, CODE / 2 + 44), link.get_slice("/", 2), 28, 600, Paint.CHALK)
			Paint.text(self, Vector2(0, CODE / 2 + 86), "/%s/" % link.get_slice("/", 3), 34, 700, Paint.CHALK)
	draw_set_transform(Vector2.ZERO)

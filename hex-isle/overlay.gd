extends Node2D

## A box over the island, drawn once for each long side of the table. Its origin is the middle of the screen.

const Paint := preload("res://paint.gd")
const SIZE := Vector2(720, 520)

var title := ""
var hint := ""
var face := Paint.INK
## Button id to label. The first of several is the main one.
var choices := {}

func open(new_title: String, new_hint: String, new_choices: Dictionary, new_face := Paint.INK) -> void:
	title = new_title
	hint = new_hint
	choices = new_choices
	face = new_face
	show()
	queue_redraw()

func _button(index: int) -> Rect2:
	var width := (SIZE.x - 48 - 12 * (choices.size() - 1)) / choices.size()
	return Rect2(24 - SIZE.x / 2 + index * (width + 12), 152, width, 88)

func button_at(point: Vector2) -> String:
	for index in choices.size():
		if _button(index).has_point(point) or _button(index).has_point(-point):
			return choices.keys()[index]
	return ""

func _draw() -> void:
	Paint.box(self, Rect2(-SIZE / 2, SIZE), face, 32, Paint.CHALK)
	var ink := Paint.ink_on(face)
	for angle in [0.0, PI]:
		draw_set_transform(Vector2.ZERO, angle)
		Paint.text(self, Vector2(0, 58), title, 84, 900, ink)
		Paint.text(self, Vector2(0, 118), hint, 32, 700, ink)
		for index in choices.size():
			Paint.button(self, _button(index), choices.values()[index], index == 0 and choices.size() > 1)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(-300, 0), Vector2(300, 0), Color(ink, 0.3), 3)

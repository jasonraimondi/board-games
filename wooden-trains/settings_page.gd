extends Node2D

## The page of the settings, over the whole screen. Each card changes one of them with a tap. What happens then is up to main.gd.

const Paint := preload("res://paint.gd")
const Sizes := preload("res://sizes.gd")
const TableCamera := preload("res://table_camera.gd")
## Pixels. They keep clear of the place in which Board draws its settings button.
const CARD := Vector2(660, 450)
const APART := 40.0
const CARDS := ["night", "crashes", "sound", "sizes"]
## One at both ends of the table.
const CROSSES: Array[Rect2] = [Rect2(104, 490, 100, 100), Rect2(1716, 490, 100, 100)]
const FLOOR := Color("4a2e1f")
const SKY := Color("26335c")
const DAY_SKY := Color("8cc4e8")
const WORDS := {
	"night": ["Always day", "Night comes"],
	"crashes": ["Trains wait", "Trains crash"],
	"sound": ["Quiet", "Sound"],
}
const SIZE_WORDS := {"in scale": "Toys: in scale", "smaller": "Toys: smaller", "big": "Toys: big"}

## By card, whether it is on. That of the toys is the name of their size.
var states := {}
## By finger, the button that it went down on.
var _pressed := {}

static func card(name: String) -> Rect2:
	var number := CARDS.find(name)
	var first := (TableCamera.SCREEN - CARD * 2 - Vector2.ONE * APART) / 2
	return Rect2(first + Vector2(number % 2, number / 2) * (CARD + Vector2.ONE * APART), CARD)

static func _button_at(at: Vector2) -> String:
	for side in 2:
		if CROSSES[side].has_point(at):
			return "close %d" % side
	for name in CARDS:
		if card(name).has_point(at):
			return name
	return ""

func show_states(new_states: Dictionary) -> void:
	states = new_states
	queue_redraw()

func down(finger: int, at: Vector2) -> void:
	_pressed[finger] = _button_at(at)
	queue_redraw()

## Returns what the finger wants: a card, "close", or "".
func up(finger: int, at: Vector2) -> String:
	var button: String = _pressed.get(finger, "")
	let_go(finger)
	return button.get_slice(" ", 0) if button == _button_at(at) else ""

func let_go(finger: int) -> void:
	_pressed.erase(finger)
	queue_redraw()

func drop() -> void:
	_pressed.clear()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, TableCamera.SCREEN), FLOOR)
	for name in CARDS:
		var rect := card(name)
		var is_on: bool = name == "sizes" or states[name]
		Paint.box(self, rect.grow(10), Paint.PICKED if name in _pressed.values() else Paint.CHALK_DARK, 28)
		Paint.box(self, rect, Color("5d4636") if is_on else Color("3b302a"), 20)
		var middle := rect.get_center()
		var words: String = SIZE_WORDS[states.sizes] if name == "sizes" else WORDS[name][int(states[name])]
		for turn in [0.0, PI]:
			draw_set_transform(middle, turn)
			Paint.text(self, Vector2(0, CARD.y / 2 - 48), words, 52, 700, Paint.CHALK)
		draw_set_transform(middle)
		call("_draw_" + name, states[name])
		draw_set_transform(Vector2.ZERO)
	for side in 2:
		Paint.cross_button(self, CROSSES[side], "close %d" % side in _pressed.values())

func _draw_night(is_on: bool) -> void:
	Paint.box(self, Rect2(-230, -112, 460, 224), SKY if is_on else DAY_SKY, 30)
	if not is_on:
		for i in 12:
			var out := Vector2.from_angle(i * TAU / 12)
			draw_line(out * 66, out * 92, Paint.PICKED, 12, true)
		draw_circle(Vector2.ZERO, 54, Paint.PICKED, true, -1, true)
		return
	draw_circle(Vector2.ZERO, 76, Color("fff0b8"), true, -1, true)
	draw_circle(Vector2(36, -18), 64, SKY, true, -1, true)
	for star in [Vector2(-170, -58), Vector2(-120, 46), Vector2(130, -62), Vector2(176, 30), Vector2(106, 62), Vector2(-186, 74), Vector2(40, -20)]:
		var tips := range(8).map(func(i): return star + Vector2.from_angle(i * TAU / 8) * (16.0 if i % 2 == 0 else 5.0))
		draw_colored_polygon(PackedVector2Array(tips), Paint.CHALK)

## An engine from the side, with its wheels at the bottom and its front at the right.
func _engine(at: Vector2, turn: float, color: Color, way: int) -> void:
	var middle := card("crashes").get_center()
	draw_set_transform(middle + at, turn, Vector2(way, 1))
	Paint.box(self, Rect2(-82, -24, 150, 50), color, 12)
	Paint.box(self, Rect2(-82, -70, 62, 90), color, 10)
	Paint.box(self, Rect2(-68, -56, 34, 30), Paint.DARK, 6)
	Paint.box(self, Rect2(26, -62, 24, 44), Paint.DARK, 6)
	for x in [-52, 0, 46]:
		draw_circle(Vector2(x, 34), 22, Paint.DARK, true, -1, true)
		draw_circle(Vector2(x, 34), 9, Paint.PICKED, true, -1, true)
	draw_set_transform(middle)

func _draw_crashes(is_on: bool) -> void:
	if not is_on:
		draw_line(Vector2(-240, 62), Vector2(240, 62), Paint.CHALK_DARK, 10)
		_engine(Vector2(-135, 0), 0, Paint.HALT, 1)
		_engine(Vector2(135, 0), 0, Color("3f7fc4"), -1)
		return
	var burst := range(20).map(func(i): return Vector2.from_angle(i * TAU / 20) * (Vector2(104, 92) if i % 2 == 0 else Vector2(56, 50)))
	draw_colored_polygon(PackedVector2Array(burst), Paint.PICKED)
	_engine(Vector2(-130, 4), -0.5, Paint.HALT, 1)
	_engine(Vector2(130, 4), 0.5, Color("3f7fc4"), -1)

func _draw_sound(is_on: bool) -> void:
	var ink := Paint.CHALK if is_on else Color("8f867a")
	Paint.box(self, Rect2(-130, -36, 60, 72), ink, 8)
	draw_colored_polygon(PackedVector2Array([Vector2(-84, -36), Vector2(-14, -92), Vector2(-14, 92), Vector2(-84, 36)]), ink)
	if is_on:
		for far in [46, 86, 126]:
			draw_arc(Vector2(-10, 0), far, -0.85, 0.85, 24, ink, 15, true)
	else:
		draw_line(Vector2(30, -46), Vector2(122, 46), Paint.BAD, 18, true)
		draw_line(Vector2(30, 46), Vector2(122, -46), Paint.BAD, 18, true)

## A duck from the side, in the three sizes. The one in use stands on yellow.
func _draw_sizes(size: String) -> void:
	var middle := card("sizes").get_center()
	for place in [["smaller", -190, 0.45], ["in scale", -45, 0.7], ["big", 150, 1.15]]:
		var is_used: bool = place[0] == size
		var large: float = place[2]
		if is_used:
			draw_set_transform(middle)
			Paint.box(self, Rect2(place[1] - 105 * large, -100, 210 * large, 200), Paint.PICKED, 24)
		draw_set_transform(middle + Vector2(place[1], 84), 0, Vector2.ONE * large)
		var ink := Color("fffaf0") if is_used else Color("a5988a")
		var beak := Color("e8792b") if is_used else Color("867a6e")
		draw_colored_polygon(PackedVector2Array([Vector2(56, -116), Vector2(88, -104), Vector2(56, -94)]), beak)
		draw_colored_polygon(PackedVector2Array(range(24).map(func(i): return Vector2(-8, -42) + Vector2.from_angle(i * TAU / 24) * Vector2(72, 42))), ink)
		draw_circle(Vector2(36, -104), 28, ink, true, -1, true)
		draw_colored_polygon(PackedVector2Array([Vector2(14, -100), Vector2(60, -90), Vector2(56, -36), Vector2(2, -40)]), ink)
		draw_circle(Vector2(44, -110), 5, Paint.DARK)
	draw_set_transform(middle)

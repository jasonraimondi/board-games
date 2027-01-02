extends RefCounted

const CHALK := Color("f6f1e3")
const CHALK_DIM := Color("c3cfbd")
const CHALK_DARK := Color("d3c8b0")
const DARK := Color("2e2520")
const GOOD := Color("9be08c")
const PICKED := Color("ffd23f")
const GO := Color("2f8f3a")
const HALT := Color("c23b2e")
const BAD := Color("ff9c7a")
## At least, for a fingertip is 12 mm wide, which is 45 pixels.
const ERASE_FRAME := Vector2(104, 104)
## The height of a digit or capital in Roboto, as a part of the font size.
const CAPITAL := 0.711

static var _fonts := {}

static func font(weight: int) -> Font:
	if not _fonts.has(weight):
		var made := FontVariation.new()
		made.base_font = load("res://font/Roboto.ttf")
		made.variation_opentype = {"weight": weight}
		_fonts[weight] = made
	return _fonts[weight]

static func box(item: CanvasItem, rect: Rect2, color: Color, radius := 16) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	item.draw_style_box(style, rect)

static func frame(item: CanvasItem, rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(8)
	style.set_corner_radius_all(16)
	item.draw_style_box(style, rect)

## Around a piece that is about to go. A finger lies on it, so that the frame must be seen on all sides of the finger.
static func erase_frame(item: CanvasItem, piece: Rect2) -> void:
	frame(item, around(piece).grow(4), DARK)
	frame(item, around(piece), PICKED)

static func around(piece: Rect2) -> Rect2:
	var size := (piece.size + Vector2(32, 32)).max(ERASE_FRAME)
	return Rect2(piece.get_center() - size / 2, size)

## `middle` is the middle of the capitals' height. `align` says which side of the text is at its x.
static func text(item: CanvasItem, middle: Vector2, message: String, size: int, weight: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var width := font(weight).get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var before := width / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else width if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0
	item.draw_string(font(weight), Vector2(middle.x - before, middle.y + size * CAPITAL / 2).round(), message, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func button(item: CanvasItem, rect: Rect2, label: String, is_held: bool) -> void:
	_key(item, rect, is_held)
	text(item, rect.get_center(), label, 32, 700, CHALK)

## A picture of a whole loop between the four corners of a frame.
static func show_all_button(item: CanvasItem, rect: Rect2, is_held: bool) -> void:
	_key(item, rect, is_held)
	var middle := rect.get_center()
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = middle + side * Vector2(38, 28)
		item.draw_polyline([corner - side * Vector2(14, 0), corner, corner - side * Vector2(0, 14)], CHALK, 5, true)
	item.draw_set_transform(middle, 0, Vector2(1, 0.6))
	item.draw_arc(Vector2.ZERO, 22, 0, TAU, 32, CHALK, 6, true)
	item.draw_set_transform(Vector2.ZERO)

## An arrow that turns back, pale while there is nothing to take back.
static func take_back_button(item: CanvasItem, rect: Rect2, is_held: bool, works: bool) -> void:
	if works:
		_key(item, rect, is_held)
	else:
		box(item, rect, Color(DARK, 0.3))
	var ink := Color(CHALK, 1.0 if works else 0.3)
	var middle := rect.get_center() + Vector2(4, 4)
	item.draw_arc(middle, 24, -PI * 0.75, PI * 0.75, 32, ink, 7, true)
	var out := Vector2.from_angle(-PI * 0.75)
	var end := middle + out * 24
	item.draw_colored_polygon([end + out * 16, end - out * 16, end + out.orthogonal() * 24], ink)

static func cross_button(item: CanvasItem, rect: Rect2, is_held: bool) -> void:
	_key(item, rect, is_held)
	for side in [-1, 1]:
		item.draw_line(rect.get_center() - Vector2(28, 28 * side), rect.get_center() + Vector2(28, 28 * side), CHALK, 14, true)

static func plus_button(item: CanvasItem, middle: Vector2, is_held: bool) -> void:
	item.draw_circle(middle, 58 if is_held else 62, GO, true, -1, true)
	for size in [Vector2(76, 16), Vector2(16, 76)]:
		item.draw_rect(Rect2(middle - size / 2, size), CHALK)

## Bright while something is above it that would be gone if the finger lifted.
static func bin_button(item: CanvasItem, rect: Rect2, is_below: bool) -> void:
	box(item, rect, BAD if is_below else DARK)
	var ink := DARK if is_below else CHALK
	var middle := rect.get_center()
	item.draw_rect(Rect2(middle + Vector2(-14, -48), Vector2(28, 10)), ink)
	item.draw_rect(Rect2(middle + Vector2(-42, -36), Vector2(84, 10)), ink)
	item.draw_colored_polygon([middle + Vector2(-34, -20), middle + Vector2(34, -20), middle + Vector2(28, 46), middle + Vector2(-28, 46)], ink)
	for x in [-15, 0, 15]:
		item.draw_line(middle + Vector2(x, -10), middle + Vector2(x * 0.85, 36), BAD if is_below else DARK, 5, true)

## The eye alone is pale, for a table on which all else is hidden.
static func eye_button(item: CanvasItem, rect: Rect2, is_held: bool, is_alone: bool) -> void:
	if not is_alone:
		_key(item, rect, is_held)
	elif is_held:
		box(item, rect.grow(-4), Color(DARK, 0.4))
	else:
		box(item, rect, Color(DARK, 0.25))
	var ink := Color(CHALK, 0.45) if is_alone else CHALK
	var lid := range(17).map(func(i): return Vector2(-32 + i * 4, -20 * sin(i / 16.0 * PI)))
	var under := lid.map(func(corner): return -corner)
	item.draw_polyline(PackedVector2Array((lid + under.slice(1)).map(func(corner): return rect.get_center() + corner)), ink, 6, true)
	item.draw_circle(rect.get_center(), 10, ink, true, -1, true)

## Two arrows that go back and forth, dark on yellow while the switch alternates, and pale and struck out while it does not. The tip of
## the button points to its switch.
static func alternate_button(item: CanvasItem, middle: Vector2, radius: float, to_switch: Vector2, is_on: bool) -> void:
	var size := radius / 44
	var back := Color(DARK, 1.0 if is_on else 0.6)
	var ink := DARK if is_on else CHALK
	var aside := to_switch.orthogonal() * 15 * size
	item.draw_colored_polygon([middle + to_switch * 54 * size, middle + to_switch * 38 * size + aside, middle + to_switch * 38 * size - aside], back)
	item.draw_circle(middle, 40 * size, back, true, -1, true)
	if is_on:
		item.draw_circle(middle, 34 * size, PICKED, true, -1, true)
	for side in [-1, 1]:
		var line := middle + Vector2(0, side * 11 * size)
		item.draw_line(line - Vector2(22 * size, 0), line + Vector2(22 * size, 0), ink, 6 * size, true)
		var tip := line - Vector2(side * 26 * size, 0)
		item.draw_colored_polygon([tip, tip + Vector2(side * 14, -10) * size, tip + Vector2(side * 14, 10) * size], ink)
	if not is_on:
		# Between the tips of the two arrows, not over them.
		item.draw_line(middle - Vector2(25, 25) * size, middle + Vector2(25, 25) * size, DARK, 11 * size, true)
		item.draw_line(middle - Vector2(25, 25) * size, middle + Vector2(25, 25) * size, BAD, 6 * size, true)

static func _key(item: CanvasItem, rect: Rect2, is_held: bool) -> void:
	box(item, rect.grow(-4) if is_held else rect, DARK.lightened(0.15) if is_held else DARK)

## A ring with an arrow: a tap here gives the next one.
static func next_sign(item: CanvasItem, middle: Vector2, ink := CHALK) -> void:
	item.draw_circle(middle, 22, DARK, true, -1, true)
	item.draw_arc(middle, 11, -PI * 0.2, PI * 1.35, 24, ink, 5, true)
	var end := Vector2.from_angle(PI * 1.35)
	var ahead := end.orthogonal() * -1
	item.draw_colored_polygon([middle + end * 11 + ahead * 12, middle + end * 18, middle + end * 4], ink)

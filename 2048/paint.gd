extends RefCounted

const INK := Color("1b2035")
const TABLE := Color("1d3a3a")
const WELL := Color("142a2b")
const CELL := Color("24474a")
const CHALK := Color("f6f1e3")
const CHALK_DIM := Color("a9c0b8")
const GOLD := Color("ffc531")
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

static func box(item: CanvasItem, rect: Rect2, color: Color, radius: float, border := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(radius))
	style.corner_detail = 12
	if border.a:
		style.border_color = border
		style.set_border_width_all(5)
	item.draw_style_box(style, rect)

## `middle` is the middle of the capitals' height. `align` says which side of the text is at its x.
static func text(item: CanvasItem, middle: Vector2, message: String, size: int, weight: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var width := font(weight).get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var left := middle.x - (width / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
	item.draw_string(font(weight), Vector2(left, middle.y + size * CAPITAL / 2).round(), message, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func button(item: CanvasItem, rect: Rect2, label: String, is_main: bool, is_held: bool) -> void:
	var face := GOLD if is_main else CELL
	if is_held:
		rect = rect.grow(-4)
		face = face.darkened(0.15) if is_main else face.lightened(0.12)
	box(item, rect, face, 16)
	text(item, rect.get_center(), label, 32, 700, INK if is_main else CHALK)

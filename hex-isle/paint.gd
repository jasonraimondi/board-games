extends RefCounted

const INK := Color("14202b")
const SEA := Color("17344a")
const SHORE := Color("2a5876")
const CELL := Color("22465f")
const CHALK := Color("f6f1e3")
const CHALK_DIM := Color("9db4c2")
const GOLD := Color("ffc531")
## One for each resource of the rules, then the wasteland.
const LAND: Array[Color] = [Color("2f7d46"), Color("b8562f"), Color("9ccc52"), Color("e3b93c"), Color("8b95a1"), Color("d8c9a3")]
## One for each place at the table, clockwise from the upper left.
const PLAYERS: Array[Color] = [Color("d92b3a"), Color("2f6fed"), Color("f7f7f7"), Color("9a2fc4")]
const NAMES := ["Red", "Blue", "White", "Purple"]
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

static func ink_on(face: Color) -> Color:
	return INK if face.get_luminance() > 0.5 else Color.WHITE

static func box(item: CanvasItem, rect: Rect2, color: Color, radius: float, border := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(radius))
	style.corner_detail = 12
	if border.a:
		style.border_color = border
		style.set_border_width_all(6)
	item.draw_style_box(style, rect)

## `middle` is the middle of the capitals' height. `align` says which side of the text is at its x.
static func text(item: CanvasItem, middle: Vector2, message: String, size: int, weight: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var width := font(weight).get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var left: float = middle.x - {HORIZONTAL_ALIGNMENT_CENTER: width / 2, HORIZONTAL_ALIGNMENT_RIGHT: width}.get(align, 0.0)
	item.draw_string(font(weight), Vector2(left, middle.y + size * CAPITAL / 2).round(), message, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## A shape for each resource, for eyes that cannot tell the colors apart. Each looks the same from both long sides.
static func symbol(item: CanvasItem, middle: Vector2, resource: int, radius: float, color: Color) -> void:
	match resource:
		0:
			item.draw_arc(middle, radius * 0.85, 0, TAU, 32, color, radius * 0.3, true)
			item.draw_circle(middle, radius * 0.35, color, true, -1, true)
		1:
			for side in [-1, 1]:
				item.draw_rect(Rect2(middle + Vector2(side * radius * 0.2 - radius * 0.8, side * radius * 0.45 - radius * 0.35),
					Vector2(1.6, 0.7) * radius), color)
		2:
			for step in 4:
				item.draw_circle(middle + Vector2.from_angle(PI / 4 + step * PI / 2) * radius * 0.5, radius * 0.5, color, true, -1, true)
		3:
			for step in [-1, 0, 1]:
				item.draw_line(middle + Vector2(step * 0.7, -1) * radius, middle + Vector2(step * 0.7, 1) * radius, color, radius * 0.38, true)
		4:
			item.draw_colored_polygon([middle + Vector2.UP * radius, middle + Vector2.RIGHT * radius, middle + Vector2.DOWN * radius,
				middle + Vector2.LEFT * radius], color)

## The open Guards of one player.
static func shield(item: CanvasItem, middle: Vector2, color: Color, count: String, is_largest: bool) -> void:
	for layer in [[21.0, GOLD if is_largest else INK], [16.0, color]]:
		var size: float = layer[0]
		item.draw_colored_polygon([middle + Vector2(-size, -size), middle + Vector2(size, -size), middle + Vector2(size, size * 0.3),
			middle + Vector2(0, size * 1.25), middle + Vector2(-size, size * 0.3)], layer[1])
	text(item, middle + Vector2(0, -2), count, 26, 900, ink_on(color))

static func button(item: CanvasItem, rect: Rect2, label: String, is_main: bool, size := 32) -> void:
	box(item, rect, GOLD if is_main else CELL.lightened(0.15), 16)
	text(item, rect.get_center(), label, size, 700, INK if is_main else CHALK)

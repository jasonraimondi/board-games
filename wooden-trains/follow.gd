extends RefCounted

## The shelf with a button for every train on the track, and a menu for the one that is selected. Keeps the engine of one train in the middle of the screen.

const Feel := preload("res://feel.gd")
const Paint := preload("res://paint.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
## The shelf in the middle below the table: a button that shows the whole table, one for every train on the track, and the arrow that takes
## back. While a train is selected, its menu takes the place of the trains.
const KEY := Vector2(100, 84)
const KEYS_APART := 6.0
const SHELF_RIM := 11.0
const SHELF_END := 1072.0
## The same while it holds the menu. Both of its ends are beside the bins.
const MENU_KEY := Vector2(84, 96)
const MENU_RIM := 9.0
const MENU_END := 1074.0
const MENU_KEYS_APART := 5.0
const MENU_KEYS_HIGH := 84.0
## By button of the menu, its width. "follow" is the button of the train itself.
const MENU_WIDTHS := {"follow": 80.0, "turn": 120.0, "pace 0": 80.0, "pace 1": 80.0, "pace 2": 80.0, "pace 3": 80.0, "fewer": 80.0, "kind": 100.0, "more": 80.0,
	"caboose": 80.0, "horn": 80.0, "bell": 80.0, "deselect": 80.0}
static var MENU_BUTTONS := _menu_buttons()
## The menu of the selected train, and the whole shelf with it.
static var MENU: Rect2 = MENU_BUTTONS.values().reduce(func(all, rect): return all.merge(rect)).grow(6)
static var MENU_SHELF := MENU.grow_individual(MENU_KEY.x + KEYS_APART + MENU_RIM, MENU_RIM, MENU_KEY.x + KEYS_APART + MENU_RIM, MENU_RIM)
## While the screen follows a train, a tap on an eye hides all else that lies over the table, or brings it back. Each long
## side of the table has one near it, at the same place for the people there, and above and below the train in the middle.
const EYES: Array[Rect2] = [Rect2(916, 860, 88, 88), Rect2(916, 132, 88, 88)]

## How large the pictures on the buttons of the menu are drawn.
const TURN_SIZE := 0.47
const KIND_SIZE := 0.72
const HORN_SIZE := 0.66
const BELL_SIZE := 0.72
const CABOOSE_SIZE := 0.95
## By engine as numbered in Stock, the blocks, the wheels and the other parts of its picture. A wheel is its middle and its radius.
const PICTURES := [
	[[Rect2(-29, -23, 26, 6), Rect2(-26, -18, 20, 30), Rect2(-8, -8, 34, 20), Rect2(11, -22, 9, 16)], [Vector3(-16, 15, 8), Vector3(2, 15, 8), Vector3(19, 15, 8)], []],
	[[Rect2(-37, -20, 42, 22), Rect2(5, -20, 8, 4), Rect2(5, -8, 8, 10), Rect2(-38, 5, 77, 7), Rect2(-32, -25, 11, 4), Rect2(-17, -25, 11, 4)], [Vector3(-28, 16, 6), Vector3(-14, 16, 6), Vector3(14, 16, 6), Vector3(28, 16, 6)],
		[[Vector2(13, -20), Vector2(16, -20), Vector2(16, 2), Vector2(13, 2)], [Vector2(19, -12), Vector2(31, -9), Vector2(37, -3), Vector2(38, 2), Vector2(19, 2)]]],
	[[Rect2(-24, -23, 30, 6), Rect2(-21, -18, 6, 14), Rect2(-3, -18, 6, 14), Rect2(-24, -6, 44, 18), Rect2(9, -26, 9, 22)], [Vector3(-13, 15, 8), Vector3(10, 15, 8)], []],
	[[Rect2(-38, -17, 20, 5), Rect2(-36, -13, 5, 12), Rect2(-24, -13, 5, 12), Rect2(-36, -3, 72, 13), Rect2(-6, -9, 10, 8), Rect2(20, -19, 8, 18), Rect2(17, -22, 14, 5)],
		[Vector3(-27, 15, 8), Vector3(-9, 15, 8), Vector3(9, 15, 8), Vector3(27, 15, 8)], []],
	[[Rect2(-35, -17, 27, 6), Rect2(-32, -11, 5, 10), Rect2(-17, -11, 5, 10), Rect2(-32, -2, 58, 12), Rect2(-12, -6, 38, 6), Rect2(11, -14, 8, 10)],
		[Vector3(-22, 12, 11), Vector3(7, 17, 6), Vector3(21, 17, 6)],
		[[Vector2(11, -13), Vector2(3, -23), Vector2(7, -29), Vector2(23, -29), Vector2(27, -23), Vector2(19, -13)], [Vector2(26, 0), Vector2(41, 19), Vector2(28, 19)]]],
	[[Rect2(-38, 5, 50, 7)], [Vector3(-24, 15, 8), Vector3(13, 15, 8)], [[Vector2(-38, 1), Vector2(-38, -15), Vector2(-35, -18), Vector2(-5, -18), Vector2(2, 1)],
		[Vector2(1, -17), Vector2(11, -12), Vector2(25, -4), Vector2(36, 2), Vector2(43, 8), Vector2(42, 12), Vector2(12, 12)]]],
	[[Rect2(-12, -13, 24, 25), Rect2(-16, -17, 32, 5), Rect2(-38, -2, 26, 14), Rect2(12, -2, 26, 14), Rect2(-11, -32, 22, 4)], [Vector3(-26, 15, 8), Vector3(26, 15, 8)],
		[[Vector2(-4, -17), Vector2(-15, -23), Vector2(-4, -29), Vector2(2, -29), Vector2(-8, -23), Vector2(2, -17)], [Vector2(4, -17), Vector2(15, -23), Vector2(4, -29), Vector2(-2, -29), Vector2(8, -23), Vector2(-2, -17)]]],
]
const CABOOSE_WHEELS := [Vector3(-20, 14, 7), Vector3(13, 14, 7)]
## By caboose, the blocks of its picture with their colors, and the heads of those who stand on it, with the radius.
const CABOOSES := {
	Stock.LOOKOUT: [[[Rect2(-33, 2, 60, 5), Paint.DARK], [Rect2(-14, -14, 39, 16), Stock.Bodies.RED], [Rect2(-10, -10, 8, 8), Paint.CHALK], [Rect2(2, -10, 8, 8), Paint.CHALK], [Rect2(14, -10, 8, 8), Paint.CHALK],
		[Rect2(-18, -19, 47, 5), Stock.SLATE], [Rect2(-4, -31, 21, 12), Stock.Bodies.RED], [Rect2(0, -28, 13, 7), Stock.WARM], [Rect2(-7, -35, 27, 5), Paint.CHALK_DARK],
		[Rect2(-26, -12, 9, 14), Stock.Bodies.BLUE], [Rect2(-33, -11, 4, 13), Stock.Bodies.YELLOW], [Rect2(-33, -11, 17, 3), Stock.Bodies.YELLOW]], [[Vector3(-21.5, -17, 5), Stock.Bodies.SKIN]]],
	Stock.BALCONY: [[[Rect2(-33, 2, 60, 5), Stock.SLATE], [Rect2(0, -14, 26, 16), Stock.Bodies.YELLOW], [Rect2(3, -10, 8, 8), Stock.Bodies.GLASS], [Rect2(15, -10, 8, 8), Stock.Bodies.GLASS],
		[Rect2(-2, -29, 6, 15), Stock.Bodies.RED], [Rect2(4, -29, 6, 15), Paint.CHALK_DARK], [Rect2(10, -29, 6, 15), Stock.Bodies.RED], [Rect2(16, -29, 6, 15), Paint.CHALK_DARK], [Rect2(22, -29, 6, 15), Stock.Bodies.RED],
		[Rect2(-16, -9, 10, 11), Scenery.ROSE], [Rect2(-33, -7, 4, 9), Paint.CHALK_DARK], [Rect2(-33, -7, 31, 3), Paint.CHALK_DARK]], [[Vector3(-11, -14, 6), Stock.Bodies.HAIRS[0]]]],
}
## The outline of a caboose that is not there. Its blocks only touch, so that it can be pale.
const NO_CABOOSE := [Rect2(-33, 2, 60, 5), Rect2(-14, -14, 39, 16), Rect2(-18, -19, 47, 5), Rect2(-4, -31, 21, 12), Rect2(-7, -36, 27, 5), Rect2(-33, -11, 4, 13), Rect2(-29, -11, 15, 3)]

## The train that the menu is for, or null. It can be selected without being followed.
var selected: Trains.Train
## The train whose engine is in the middle of the screen, or null.
var train: Trains.Train
## Only the eyes lie over the table. Ends with the following.
var hides := false
## The zoom that people chose for following.
var _cell := 0.0
## The zoom of the camera when following ended.
var _left_at := 0.0
## How far the view was from the engine and from the chosen zoom at the start, and the seconds since then.
var _apart := Vector2.ZERO
var _ratio := 1.0
var _time := 0.0
## The two fingers of a hand, and where they were when they came, or at the last look if they pinch.
var _pair := []
var _middle := Vector2.ZERO
var _spread := 1.0
var _pinches := false

static func _menu_buttons() -> Dictionary:
	var found := {}
	var x := 0.0
	for button in MENU_WIDTHS:
		if x and not (button.begins_with("pace ") and button != "pace 0"):
			x += MENU_KEYS_APART
		found[button] = Rect2(x, MENU_END - MENU_RIM - 6 - MENU_KEYS_HIGH, MENU_WIDTHS[button], MENU_KEYS_HIGH)
		x += MENU_WIDTHS[button]
	for button in found:
		found[button].position.x += (TableCamera.SCREEN.x - x) / 2
	return found

static func _by_color(trains: Array) -> Array:
	var found := trains.duplicate()
	found.sort_custom(func(one, other): return one.color < other.color)
	return found

## By name, all that lies on the shelf, for these trains on the track.
func buttons(trains: Array) -> Dictionary:
	var found := {}
	if selected:
		var size := Vector2(MENU_KEY.x, MENU_KEY.y)
		found["show all"] = Rect2(MENU_SHELF.position + Vector2.ONE * MENU_RIM, size)
		for button in MENU_BUTTONS:
			found["follow %d" % selected.color if button == "follow" else button] = MENU_BUTTONS[button]
		found["take back"] = Rect2(MENU_SHELF.end - Vector2.ONE * MENU_RIM - size, size)
		return found
	var names := ["show all"] + _by_color(trains).map(func(it): return "follow %d" % it.color) + ["take back"]
	var left := (TableCamera.SCREEN.x - names.size() * (KEY.x + KEYS_APART) + KEYS_APART) / 2
	for i in names.size():
		found[names[i]] = Rect2(Vector2(left + i * (KEY.x + KEYS_APART), SHELF_END - SHELF_RIM - KEY.y), KEY)
	return found

func shelf(trains: Array) -> Rect2:
	if selected:
		return MENU_SHELF
	return buttons(trains).values().reduce(func(all, rect): return all.merge(rect)).grow(SHELF_RIM)

func eyes() -> Dictionary:
	return {"eye 0": EYES[0], "eye 1": EYES[1]} if train or hides else {}

## What the menu shows of the selected train.
func shown(trains: Trains) -> Dictionary:
	if not selected:
		return {}
	return {"heads": selected.heads(), "step": selected.step(), "pace": selected.pace, "wagons": selected.wagons, "kinds": range(selected.wagons).map(func(i): return selected.kind(i + 1)),
		"ordinary": selected.ordinary(), "has room": trains.has_room_for_wagon(selected)}

func start(new_train: Trains.Train, trains: Trains, camera: TableCamera) -> void:
	if not train and not is_equal_approx(camera.cell, _left_at):
		_cell = minf(camera.cell * Feel.FOLLOW_CLOSER, TableCamera.CELL_NEAR)
	train = new_train
	_apart = camera.middle - _place(trains)
	_ratio = camera.cell / _cell
	_time = 0.0
	_pair = []

func stop(camera: TableCamera) -> void:
	train = null
	hides = false
	_left_at = camera.cell

func advance(trains: Trains, camera: TableCamera, delta: float) -> void:
	_time += delta
	var left := 1 - smoothstep(0, Feel.FOLLOW_TIME, _time)
	camera.look_at_floor(_place(trains) + _apart * left, _cell * pow(_ratio, left))

func _place(trains: Trains) -> Vector2:
	return trains.cars(train)[0].origin

## Zooms if the hand pinches, and returns whether it slides the floor instead. A hand that pinches does so until it lifts, however
## far it wanders. `is_certain` says that no third finger will show that it is a palm.
func hand_slides(pair: Array, places: Dictionary, is_certain: bool) -> bool:
	var is_new := pair != _pair
	_pair = pair.duplicate()
	if pair.is_empty():
		return false
	var middle: Vector2 = (places[pair[0]] + places[pair[1]]) / 2
	var spread := maxf(1, places[pair[0]].distance_to(places[pair[1]]))
	if is_new:
		_middle = middle
		_spread = spread
		_pinches = false
	if not is_certain:
		return false
	if _pinches:
		_cell = clampf(_cell * spread / _spread, TableCamera.CELL_FAR, TableCamera.CELL_NEAR)
		_spread = spread
	elif absf(spread - _spread) >= Feel.PINCH_WIDTH:
		_pinches = true
		_spread = spread
	return not _pinches and middle.distance_to(_middle) >= Feel.SLIDE_WIDTH

func draw_eyes(item: CanvasItem, held: Array) -> void:
	var all := eyes()
	for button in all:
		Paint.eye_button(item, all[button], button in held, hides)

func draw(item: CanvasItem, trains: Trains, held: Array, can_take_back: bool) -> void:
	var all := buttons(trains.all)
	Paint.show_all_button(item, all["show all"], "show all" in held)
	Paint.take_back_button(item, all["take back"], can_take_back and "take back" in held, can_take_back)
	if selected:
		_draw_menu(item, held, shown(trains))
	for on_track in trains.all:
		var button := "follow %d" % on_track.color
		if all.has(button):
			_draw_train(item, all[button].grow(-4 if button in held else 0), on_track)

func _draw_train(item: CanvasItem, rect: Rect2, on_track: Trains.Train) -> void:
	var color := Shapes.in_light(Shapes.TRAIN_COLORS[on_track.color])
	var ink := _ink_on(color)
	var larger := rect.size.x / KEY.x
	Paint.box(item, rect, Paint.DARK)
	if on_track == selected:
		Paint.box(item, rect.grow(-5), ink, 12)
		_draw_engine(item, rect.get_center(), color, on_track.engine, larger)
		if on_track == train:
			_draw_corners(item, rect.grow(-10), Paint.CHALK if ink == Paint.DARK else Paint.DARK)
	else:
		Paint.box(item, rect.grow(-5), color, 12)
		_draw_engine(item, rect.get_center(), ink, on_track.engine, larger)

func _draw_menu(item: CanvasItem, held: Array, now: Dictionary) -> void:
	var color := Shapes.in_light(Shapes.TRAIN_COLORS[selected.color])
	Paint.box(item, MENU, Paint.DARK, 17)
	Paint.box(item, MENU.grow(-3), color, 14)
	_draw_lever(item, now.step, now.pace)
	_draw_wagons(item, MENU_BUTTONS.kind.grow(-4 if "kind" in held and now.ordinary else 0), now.kinds, now.ordinary, color, selected.engine)
	for button: String in MENU_BUTTONS:
		if button in ["follow", "kind"] or button.begins_with("pace "):
			continue
		var works: bool = now.wagons > 0 if button == "fewer" else now["has room"] if button == "more" or button == "caboose" and now.ordinary == now.wagons else true
		var is_held := works and button in held
		var rect: Rect2 = MENU_BUTTONS[button].grow(-4 if is_held else 0)
		Paint.box(item, rect, Paint.CHALK_DIM if is_held else Color(Paint.CHALK, 1.0 if works else 0.35), 12)
		var middle := rect.get_center()
		match button:
			"turn":
				_draw_direction(item, middle, now.heads, selected.engine)
			"fewer", "more":
				var ink := Color(Paint.DARK, 1.0 if works else 0.3)
				item.draw_rect(Rect2(middle - Vector2(26, 6), Vector2(52, 12)), ink)
				if button == "more":
					item.draw_rect(Rect2(middle - Vector2(6, 26), Vector2(12, 20)), ink)
					item.draw_rect(Rect2(middle + Vector2(-6, 6), Vector2(12, 20)), ink)
			"caboose":
				_draw_caboose(item, middle, now.kinds.back() if now.ordinary < now.wagons else Stock.NO_CABOOSE, works)
			"horn":
				_draw_horn(item, middle)
			"bell":
				_draw_bell(item, middle)
			"deselect":
				for side in [-1, 1]:
					item.draw_line(middle - Vector2(21, 21 * side), middle + Vector2(21, 21 * side), Paint.DARK, 11, true)

## Four steps, and a color on the one that is on. For a train that stands, a ring marks the step at which a tap on it sends it off.
static func _draw_lever(item: CanvasItem, step: int, pace: int) -> void:
	var steps := range(4).map(func(i): return MENU_BUTTONS["pace %d" % i])
	Paint.box(item, steps[0].merge(steps[3]), Paint.CHALK, 12)
	Paint.box(item, steps[step], Paint.GO if step else Paint.HALT, 12)
	for i in 4:
		var middle: Vector2 = steps[i].get_center()
		var ink := Paint.CHALK if i == step else Paint.DARK
		if i == 0:
			item.draw_rect(Rect2(middle - Vector2(17, 17), Vector2(34, 34)), ink)
		for part in i:
			var left := middle + Vector2((part - i / 2.0) * 21, 0)
			item.draw_colored_polygon([left + Vector2(0, -18), left + Vector2(21, 0), left + Vector2(0, 18)], ink)
	if step == 0:
		item.draw_arc(steps[pace].get_center(), 36, 0, TAU, 48, Paint.GO, 5, true)

## The engine and a place for every wagon that it can pull, with a picture of the wagon if one is there. They are in rows of five, so that
## people can count them. The last one before the caboose has a frame, because a tap changes it.
static func _draw_wagons(item: CanvasItem, rect: Rect2, wagons: Array, ordinary: int, color: Color, engine: int) -> void:
	Paint.box(item, rect, Paint.DARK)
	var ink := Paint.CHALK if color.srgb_to_linear().get_luminance() < 0.05 else color
	_draw_engine(item, rect.get_center() + Vector2(30, -24), ink, engine, 0.5)
	item.draw_set_transform(rect.get_center(), 0, Vector2.ONE * KIND_SIZE)
	if ordinary:
		Paint.next_sign(item, Vector2(42, 24), Paint.PICKED)
	for i in Trains.MOST_WAGONS:
		var place := Rect2(Vector2(1 - i % 5 * 15, i / 5 * 35 - 47), Vector2(11, 25))
		if i < wagons.size():
			_draw_wagon(item, place, wagons[i], ink)
		else:
			item.draw_rect(place, Color(Paint.CHALK, 0.3), false, 2)
		if i == ordinary - 1:
			item.draw_rect(place.grow(3), Paint.PICKED, false, 2.5)
	item.draw_set_transform(Vector2.ZERO)

## From above, with its front to the right.
static func _draw_wagon(item: CanvasItem, place: Rect2, kind: int, ink: Color) -> void:
	var middle := place.get_center()
	match kind:
		Stock.LOGS:
			for x in [-4, 0, 4]:
				item.draw_rect(Rect2(middle + Vector2(x - 1.5, -12.5), Vector2(3, 25)), ink)
		Stock.TANKER:
			for end in [-7, 7]:
				item.draw_circle(middle + Vector2(0, end), 5.5, ink, true, -1, true)
			item.draw_rect(Rect2(middle - Vector2(5.5, 7), Vector2(11, 14)), ink)
			item.draw_circle(middle, 2.5, Paint.DARK, true, -1, true)
		Stock.OPEN_WAGON:
			item.draw_rect(place.grow(-1.5), Stock.Bodies.RED, false, 3)
			item.draw_rect(Rect2(place.position + Vector2(0, 17), Vector2(3, 5)), Paint.DARK)
			for y in [-6, 0, 6]:
				item.draw_rect(Rect2(middle + Vector2(-2.5, y - 1.5), Vector2(5, 3)), Stock.Bodies.YELLOW)
		Stock.FLAT:
			item.draw_rect(place.grow(-1.5), ink, false, 3)
		Stock.BULLET_COACH:
			for end in [-7, 7]:
				item.draw_circle(middle + Vector2(0, end), 5.5, ink, true, -1, true)
			item.draw_rect(Rect2(middle - Vector2(5.5, 7), Vector2(11, 14)), ink)
			for side in [-2.5, 2.5]:
				item.draw_line(middle + Vector2(side, -8), middle + Vector2(side, 8), Paint.DARK, 1.6)
		Stock.LOOKOUT:
			item.draw_rect(place, Stock.Bodies.RED)
			item.draw_rect(Rect2(middle - Vector2(3.5, 7), Vector2(7, 10)), Paint.CHALK)
		Stock.BALCONY:
			item.draw_rect(place, Stock.Bodies.YELLOW)
			for y in [-9.5, -3.5, 2.5]:
				item.draw_rect(Rect2(middle + Vector2(-5.5, y), Vector2(11, 3)), Stock.Bodies.RED)
		_:
			item.draw_rect(place, ink)
	match kind:
		Stock.COACH:
			for y in [-7, 0, 7]:
				item.draw_circle(middle + Vector2(0, y), 2, Paint.DARK, true, -1, true)
		Stock.TENDER:
			item.draw_rect(place.grow(-2.5), Paint.DARK)
			for y in [-6, 0, 6]:
				item.draw_circle(middle + Vector2(0, y), 2, ink, true, -1, true)
		Stock.SALON:
			item.draw_rect(Rect2(middle - Vector2(1.5, 10), Vector2(3, 20)), Paint.DARK)
		Stock.COAL_CAR:
			item.draw_rect(place.grow(-2), Paint.DARK)
			item.draw_colored_polygon([middle + Vector2(0, -8), middle + Vector2(3.5, 0), middle + Vector2(0, 8), middle + Vector2(-3.5, 0)], ink)
		Stock.ELECTRIC_COACH:
			item.draw_polyline([middle + Vector2(2.5, -9), middle + Vector2(-2.5, 1), middle + Vector2(2.5, -1), middle + Vector2(-2.5, 9)], Paint.DARK, 2)

## The train between two arrows. The dark one is at the end that goes ahead.
static func _draw_direction(item: CanvasItem, middle: Vector2, heads: int, engine: int) -> void:
	_draw_engine(item, middle + Vector2(31, 0) * TURN_SIZE, Paint.DARK, engine, TURN_SIZE)
	item.draw_set_transform(middle, 0, Vector2.ONE * TURN_SIZE)
	item.draw_rect(Rect2(-54, -10, 50, 22), Paint.DARK)
	item.draw_rect(Rect2(-6, 4, 12, 5), Paint.DARK)
	for wheel in [-43, -15]:
		item.draw_circle(Vector2(wheel, 15), 8, Paint.DARK, true, -1, true)
	for side in [-1, 1]:
		var arrow := PackedVector2Array([Vector2(side * 118, 0), Vector2(side * 74, -40), Vector2(side * 74, 40)])
		item.draw_colored_polygon(arrow, Paint.GO if side == heads else Paint.CHALK_DARK)
	item.draw_set_transform(Vector2.ZERO)

## From the side, the one that the train has, or a pale one if it has none.
static func _draw_caboose(item: CanvasItem, middle: Vector2, kind: int, works: bool) -> void:
	item.draw_set_transform(middle + Vector2(1, -4), 0, Vector2.ONE * CABOOSE_SIZE)
	var ink := Paint.DARK
	if kind == Stock.NO_CABOOSE:
		ink = Color(Paint.DARK, 0.3 if works else 0.12)
		for part in NO_CABOOSE:
			item.draw_rect(part, ink)
	else:
		for part in CABOOSES[kind][0]:
			item.draw_rect(part[0], part[1])
		for head in CABOOSES[kind][1]:
			item.draw_circle(Vector2(head[0].x, head[0].y), head[0].z, head[1], true, -1, true)
	for wheel in CABOOSE_WHEELS:
		item.draw_circle(Vector2(wheel.x, wheel.y), wheel.z, ink, true, -1, true)
	if works:
		item.draw_set_transform(middle + Vector2(25, 27), 0, Vector2.ONE * 0.6)
		Paint.next_sign(item, Vector2.ZERO)
	item.draw_set_transform(Vector2.ZERO)

static func _ink_on(color: Color) -> Color:
	return Paint.DARK if color.srgb_to_linear().get_luminance() > 0.5 else Paint.CHALK

static func _draw_horn(item: CanvasItem, middle: Vector2) -> void:
	var ink := Paint.DARK
	item.draw_set_transform(middle + Vector2(-22, 10) * HORN_SIZE, 0, Vector2(1, 0.65) * HORN_SIZE)
	item.draw_arc(Vector2.ZERO, 20, 0, TAU, 32, ink, 7, true)
	item.draw_set_transform(middle + Vector2(0, -3) * HORN_SIZE, 0, Vector2.ONE * HORN_SIZE)
	item.draw_rect(Rect2(-58, -9, 7, 18), ink)
	item.draw_rect(Rect2(-52, -4, 56, 8), ink)
	item.draw_colored_polygon([Vector2(0, -4), Vector2(12, -8), Vector2(20, -15), Vector2(26, -28), Vector2(26, 28), Vector2(20, 15), Vector2(12, 8), Vector2(0, 4)], ink)
	for radius in [18, 32]:
		item.draw_arc(Vector2(24, 0), radius, -0.7, 0.7, 16, ink, 6, true)
	item.draw_set_transform(Vector2.ZERO)

static func _draw_bell(item: CanvasItem, middle: Vector2) -> void:
	var ink := Paint.DARK
	item.draw_set_transform(middle, 0, Vector2.ONE * BELL_SIZE)
	item.draw_circle(Vector2(0, -38), 7, ink, true, -1, true)
	item.draw_circle(Vector2(0, 30), 10, ink, true, -1, true)
	var half := [Vector2(10, -34), Vector2(20, -26), Vector2(25, -12), Vector2(27, 6), Vector2(38, 22)]
	var others := half.map(func(corner): return corner * Vector2(-1, 1))
	others.reverse()
	item.draw_colored_polygon(PackedVector2Array(half + others), ink)
	for side in [0.0, PI]:
		item.draw_arc(Vector2.ZERO, 50, side - 0.5, side + 0.5, 16, ink, 6, true)
	item.draw_set_transform(Vector2.ZERO)

static func _draw_engine(item: CanvasItem, middle: Vector2, color: Color, engine: int, size := 1.0) -> void:
	item.draw_set_transform(middle, 0, Vector2.ONE * size)
	for part in PICTURES[engine][0]:
		item.draw_rect(part, color)
	for wheel in PICTURES[engine][1]:
		item.draw_circle(Vector2(wheel.x, wheel.y), wheel.z, color, true, -1, true)
	for part in PICTURES[engine][2]:
		item.draw_colored_polygon(PackedVector2Array(part), color)
	item.draw_set_transform(Vector2.ZERO)

static func _draw_corners(item: CanvasItem, frame: Rect2, color: Color) -> void:
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = frame.get_center() + side * frame.size / 2
		item.draw_polyline([corner - side * Vector2(15, 0), corner, corner - side * Vector2(0, 15)], color, 5, true)

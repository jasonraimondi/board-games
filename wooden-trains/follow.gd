extends RefCounted

## Has a button for every train on the track, and a menu for the one that is selected. Keeps the engine of one train in the middle of the screen.

const Feel := preload("res://feel.gd")
const Paint := preload("res://paint.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const SIZE := Vector2(112, 88)
## By color. None is beside Exit or Board's settings button, where a miss would end or cover the game,
## and those below the boxes of the trains keep away from the arrow there, which a finger can miss too.
const PLACES: Array[Vector2] = [Vector2(8, 304), Vector2(8, 208), Vector2(8, 720), Vector2(8, 8),
	Vector2(1800, 304), Vector2(1800, 208), Vector2(1800, 720), Vector2(1800, 816)]
## The menu of the selected train, in the middle below the table, and its buttons.
const MENU := Rect2(163, 916, 1594, 152)
## The part of the screen in which a whole layout is shown above the menu.
const CLEAR := Rect2(260, 40, 1400, 866)
const MENU_BUTTONS := {
	"turn": Rect2(179, 932, 260, 120),
	"pace 0": Rect2(455, 932, 116, 120),
	"pace 1": Rect2(571, 932, 116, 120),
	"pace 2": Rect2(687, 932, 116, 120),
	"pace 3": Rect2(803, 932, 116, 120),
	"fewer": Rect2(935, 932, 116, 120),
	"kind": Rect2(1057, 932, 138, 120),
	"more": Rect2(1201, 932, 116, 120),
	"horn": Rect2(1333, 932, 130, 120),
	"bell": Rect2(1479, 932, 130, 120),
	"deselect": Rect2(1625, 932, 116, 120),
}
## While the screen follows a train, a tap on an eye hides all else that lies over the table, or brings it back. Each long
## side of the table has one near it, at the same place for the people there, and above and below the train in the middle.
const EYES: Array[Rect2] = [Rect2(256, 788, 88, 88), Rect2(1576, 204, 88, 88)]

## By engine as numbered in Stock, the blocks and the wheels of its picture.
const PICTURES := [
	[[Rect2(-29, -23, 26, 6), Rect2(-26, -18, 20, 30), Rect2(-8, -8, 34, 20), Rect2(11, -22, 9, 16)], [-16, 2, 19]],
	[[Rect2(-31, -19, 44, 31), Rect2(12, -4, 20, 16), Rect2(-24, -24, 12, 6), Rect2(-7, -24, 12, 6)], [-20, 20]],
	[[Rect2(-24, -23, 30, 6), Rect2(-21, -18, 6, 14), Rect2(-3, -18, 6, 14), Rect2(-24, -6, 44, 18), Rect2(9, -26, 9, 22)], [-13, 10]],
	[[Rect2(-38, -17, 20, 5), Rect2(-36, -13, 5, 12), Rect2(-24, -13, 5, 12), Rect2(-36, -3, 72, 13), Rect2(-6, -9, 10, 8), Rect2(20, -19, 8, 18), Rect2(17, -22, 14, 5)], [-27, -9, 9, 27]],
]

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

static func buttons(trains: Trains) -> Dictionary:
	var found := {}
	for on_track in trains.all:
		found["follow %d" % on_track.color] = Rect2(PLACES[on_track.color], SIZE)
	return found

func eyes() -> Dictionary:
	return {"eye 0": EYES[0], "eye 1": EYES[1]} if train or hides else {}

## By name, the buttons of the menu if a train is selected, and at last the menu itself, where a touch between them does nothing.
func menu() -> Dictionary:
	return MENU_BUTTONS.merged({"menu": MENU}) if selected else {}

## What the menu shows of the selected train.
func shown(trains: Trains) -> Dictionary:
	if not selected:
		return {}
	return {"heads": selected.heads(), "step": selected.step(), "pace": selected.pace, "wagons": selected.wagons, "kinds": range(selected.wagons).map(func(i): return selected.kind(i + 1)), "has room": trains.has_room_for_wagon(selected)}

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

func draw(item: CanvasItem, trains: Trains, held: Array) -> void:
	var all := buttons(trains)
	for on_track in trains.all:
		var button := "follow %d" % on_track.color
		var color := Shapes.in_light(Shapes.TRAIN_COLORS[on_track.color])
		var ink := _ink_on(color)
		var rect: Rect2 = all[button].grow(-4 if button in held else 0)
		Paint.box(item, rect, Paint.DARK)
		if on_track == selected:
			Paint.box(item, rect.grow(-5), ink, 12)
			_draw_engine(item, rect.get_center(), color, on_track.engine)
			if on_track == train:
				_draw_corners(item, rect.grow(-13), Paint.CHALK if ink == Paint.DARK else Paint.DARK)
		else:
			Paint.box(item, rect.grow(-5), color, 12)
			_draw_engine(item, rect.get_center(), ink, on_track.engine)
	if selected:
		_draw_menu(item, held, shown(trains))

func _draw_menu(item: CanvasItem, held: Array, now: Dictionary) -> void:
	var color := Shapes.in_light(Shapes.TRAIN_COLORS[selected.color])
	Paint.box(item, MENU, Paint.DARK, 24)
	Paint.box(item, MENU.grow(-5), color, 20)
	_draw_lever(item, now.step, now.pace)
	_draw_wagons(item, MENU_BUTTONS.kind.grow(-5 if "kind" in held and now.wagons else 0), now.kinds, color, selected.engine)
	for button: String in MENU_BUTTONS:
		if button.begins_with("pace ") or button == "kind":
			continue
		var works: bool = now.wagons > 0 if button == "fewer" else now["has room"] if button == "more" else true
		var is_held := works and button in held
		var rect: Rect2 = MENU_BUTTONS[button].grow(-5 if is_held else 0)
		Paint.box(item, rect, Paint.CHALK_DIM if is_held else Color(Paint.CHALK, 1.0 if works else 0.35))
		var middle := rect.get_center()
		match button:
			"turn":
				_draw_direction(item, middle, now.heads, selected.engine)
			"fewer", "more":
				var ink := Color(Paint.DARK, 1.0 if works else 0.3)
				item.draw_rect(Rect2(middle - Vector2(34, 8), Vector2(68, 16)), ink)
				if button == "more":
					item.draw_rect(Rect2(middle - Vector2(8, 34), Vector2(16, 26)), ink)
					item.draw_rect(Rect2(middle + Vector2(-8, 8), Vector2(16, 26)), ink)
			"horn":
				_draw_horn(item, middle)
			"bell":
				_draw_bell(item, middle)
			"deselect":
				for side in [-1, 1]:
					item.draw_line(middle - Vector2(26, 26 * side), middle + Vector2(26, 26 * side), Paint.DARK, 13, true)

## Four steps with a knob at the one that is on. For a train that stands, a ring marks the step at which a tap on it sends it off.
static func _draw_lever(item: CanvasItem, step: int, pace: int) -> void:
	var steps := range(4).map(func(i): return MENU_BUTTONS["pace %d" % i])
	Paint.box(item, steps[0].merge(steps[3]), Paint.CHALK)
	Paint.box(item, steps[step], Paint.GO if step else Paint.HALT)
	var down := Vector2(0, 36)
	item.draw_line(steps[0].get_center() + down, steps[3].get_center() + down, Paint.DARK, 10, true)
	for i in 4:
		var middle: Vector2 = steps[i].get_center()
		var ink := Paint.CHALK if i == step else Paint.DARK
		item.draw_circle(middle + down, 9, Paint.DARK, true, -1, true)
		if i == 0:
			item.draw_rect(Rect2(middle - Vector2(21, 39), Vector2(42, 42)), ink)
		for part in i:
			var left := middle + Vector2((part - i / 2.0) * 30, -18)
			item.draw_colored_polygon([left + Vector2(0, -24), left + Vector2(30, 0), left + Vector2(0, 24)], ink)
	if step == 0:
		item.draw_arc(steps[pace].get_center() + down, 14, 0, TAU, 32, Paint.DARK, 5, true)
	var knob: Vector2 = steps[step].get_center() + down
	item.draw_circle(knob, 20, Paint.DARK, true, -1, true)
	item.draw_circle(knob, 15, Paint.PICKED, true, -1, true)

## The engine and a place for every wagon that it can pull, with a picture of the wagon if one is there. They are in rows of five, so that
## people can count them. The last one has a frame, because a tap changes it.
static func _draw_wagons(item: CanvasItem, rect: Rect2, wagons: Array, color: Color, engine: int) -> void:
	Paint.box(item, rect, Paint.DARK)
	var ink := Paint.CHALK if color.srgb_to_linear().get_luminance() < 0.05 else color
	item.draw_set_transform(rect.get_center() + Vector2(42, -34), 0, Vector2(0.7, 0.7))
	_draw_engine(item, Vector2.ZERO, ink, engine)
	item.draw_set_transform(Vector2.ZERO)
	if wagons:
		Paint.next_sign(item, rect.get_center() + Vector2(42, 24), Paint.PICKED)
	for i in Trains.MOST_WAGONS:
		var place := Rect2(rect.get_center() + Vector2(1 - i % 5 * 15, i / 5 * 35 - 47), Vector2(11, 25))
		if i < wagons.size():
			_draw_wagon(item, place, wagons[i], ink)
		else:
			item.draw_rect(place, Color(Paint.CHALK, 0.3), false, 2)
		if i == wagons.size() - 1:
			item.draw_rect(place.grow(3), Paint.PICKED, false, 2.5)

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

## The train between two arrows. The dark one is at the end that goes ahead.
static func _draw_direction(item: CanvasItem, middle: Vector2, heads: int, engine: int) -> void:
	item.draw_set_transform(middle)
	_draw_engine(item, Vector2(31, 0), Paint.DARK, engine)
	item.draw_rect(Rect2(-54, -10, 50, 22), Paint.DARK)
	item.draw_rect(Rect2(-6, 4, 12, 5), Paint.DARK)
	for wheel in [-43, -15]:
		item.draw_circle(Vector2(wheel, 15), 8, Paint.DARK, true, -1, true)
	item.draw_set_transform(middle)
	for side in [-1, 1]:
		var arrow := PackedVector2Array([Vector2(side * 118, 0), Vector2(side * 74, -40), Vector2(side * 74, 40)])
		item.draw_colored_polygon(arrow, Paint.GO if side == heads else Paint.CHALK_DARK)
	item.draw_set_transform(Vector2.ZERO)

static func _ink_on(color: Color) -> Color:
	return Paint.DARK if color.srgb_to_linear().get_luminance() > 0.5 else Paint.CHALK

static func _draw_horn(item: CanvasItem, middle: Vector2) -> void:
	var ink := Paint.DARK
	item.draw_set_transform(middle + Vector2(-22, 10), 0, Vector2(1, 0.65))
	item.draw_arc(Vector2.ZERO, 20, 0, TAU, 32, ink, 7, true)
	item.draw_set_transform(middle + Vector2(0, -3))
	item.draw_rect(Rect2(-58, -9, 7, 18), ink)
	item.draw_rect(Rect2(-52, -4, 56, 8), ink)
	item.draw_colored_polygon([Vector2(0, -4), Vector2(12, -8), Vector2(20, -15), Vector2(26, -28), Vector2(26, 28), Vector2(20, 15), Vector2(12, 8), Vector2(0, 4)], ink)
	for radius in [18, 32]:
		item.draw_arc(Vector2(24, 0), radius, -0.7, 0.7, 16, ink, 6, true)
	item.draw_set_transform(Vector2.ZERO)

static func _draw_bell(item: CanvasItem, middle: Vector2) -> void:
	var ink := Paint.DARK
	item.draw_circle(middle + Vector2(0, -38), 7, ink, true, -1, true)
	item.draw_circle(middle + Vector2(0, 30), 10, ink, true, -1, true)
	var half := [Vector2(10, -34), Vector2(20, -26), Vector2(25, -12), Vector2(27, 6), Vector2(38, 22)]
	var others := half.map(func(corner): return corner * Vector2(-1, 1))
	others.reverse()
	item.draw_colored_polygon(PackedVector2Array((half + others).map(func(corner): return middle + corner)), ink)
	for side in [0.0, PI]:
		item.draw_arc(middle, 50, side - 0.5, side + 0.5, 16, ink, 6, true)

static func _draw_engine(item: CanvasItem, middle: Vector2, color: Color, engine: int) -> void:
	for part in PICTURES[engine][0]:
		item.draw_rect(Rect2(middle + part.position, part.size), color)
	for wheel in PICTURES[engine][1]:
		item.draw_circle(middle + Vector2(wheel, 15), 8, color, true, -1, true)

static func _draw_corners(item: CanvasItem, frame: Rect2, color: Color) -> void:
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = frame.get_center() + side * frame.size / 2
		item.draw_polyline([corner - side * Vector2(15, 0), corner, corner - side * Vector2(0, 15)], color, 5, true)

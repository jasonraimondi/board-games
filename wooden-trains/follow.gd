extends RefCounted

## Keeps one train in the middle of the screen, and has a button for every train on the track.

const Feel := preload("res://feel.gd")
const Paint := preload("res://paint.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const SIZE := Vector2(112, 88)
## By color. None is beside Exit or Board's settings button, where a miss would end or cover the game.
const PLACES: Array[Vector2] = [Vector2(8, 304), Vector2(8, 208), Vector2(8, 112), Vector2(8, 16),
	Vector2(1800, 304), Vector2(1800, 208), Vector2(1800, 688), Vector2(1800, 784)]
## By color, the place of the horn while that train is followed: beside its button, but above the toy box there, or on the other side
## of the eraser.
const HORNS: Array[Vector2] = [Vector2(128, 184), Vector2(128, 184), Vector2(128, 104), Vector2(128, 16),
	Vector2(1648, 184), Vector2(1648, 184), Vector2(1528, 784), Vector2(1528, 784)]
const HORN_SIZE := Vector2(144, 104)

## The train in the middle of the screen, or null.
var train: Trains.Train
## The zoom that people chose for following.
var _cell := 0.0
## The zoom of the camera when following ended.
var _left_at := 0.0
## How far the view was from the train and from the chosen zoom at the start, and the seconds since then.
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

## By name, the button of the horn, if a train is followed.
func horn() -> Dictionary:
	return {"horn": Rect2(HORNS[train.color], HORN_SIZE)} if train else {}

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
	_left_at = camera.cell

func advance(trains: Trains, camera: TableCamera, delta: float) -> void:
	_time += delta
	var left := 1 - smoothstep(0, Feel.FOLLOW_TIME, _time)
	camera.look_at_floor(_place(trains) + _apart * left, _cell * pow(_ratio, left))

func _place(trains: Trains) -> Vector2:
	return trains.cars(train)[1].origin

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

func draw(item: CanvasItem, trains: Trains, held: Array) -> void:
	var all := buttons(trains)
	for on_track in trains.all:
		var button := "follow %d" % on_track.color
		var color := Shapes.in_light(Shapes.TRAIN_COLORS[on_track.color])
		var ink := _ink_on(color)
		var rect: Rect2 = all[button].grow(-4 if button in held else 0)
		Paint.box(item, rect, Paint.DARK)
		if on_track == train:
			Paint.box(item, rect.grow(-5), ink, 12)
			_draw_engine(item, rect.get_center(), color)
			_draw_corners(item, rect.grow(-13), Paint.CHALK if ink == Paint.DARK else Paint.DARK)
		else:
			Paint.box(item, rect.grow(-5), color, 12)
			_draw_engine(item, rect.get_center(), ink)
	if train:
		_draw_horn(item, horn().horn.grow(-4 if "horn" in held else 0), Shapes.in_light(Shapes.TRAIN_COLORS[train.color]))

static func _ink_on(color: Color) -> Color:
	return Paint.DARK if color.srgb_to_linear().get_luminance() > 0.5 else Paint.CHALK

static func _draw_horn(item: CanvasItem, rect: Rect2, color: Color) -> void:
	var ink := _ink_on(color)
	Paint.box(item, rect, Paint.DARK)
	Paint.box(item, rect.grow(-5), color, 12)
	var middle := rect.get_center()
	item.draw_set_transform(middle + Vector2(-22, 10), 0, Vector2(1, 0.65))
	item.draw_arc(Vector2.ZERO, 20, 0, TAU, 32, ink, 7, true)
	item.draw_set_transform(middle + Vector2(0, -3))
	item.draw_rect(Rect2(-58, -9, 7, 18), ink)
	item.draw_rect(Rect2(-52, -4, 56, 8), ink)
	item.draw_colored_polygon([Vector2(0, -4), Vector2(12, -8), Vector2(20, -15), Vector2(26, -28), Vector2(26, 28), Vector2(20, 15), Vector2(12, 8), Vector2(0, 4)], ink)
	for radius in [18, 32]:
		item.draw_arc(Vector2(24, 0), radius, -0.7, 0.7, 16, ink, 6, true)
	item.draw_set_transform(Vector2.ZERO)

static func _draw_engine(item: CanvasItem, middle: Vector2, color: Color) -> void:
	for part in [Rect2(-29, -23, 26, 6), Rect2(-26, -18, 20, 30), Rect2(-8, -8, 34, 20), Rect2(11, -22, 9, 16)]:
		item.draw_rect(Rect2(middle + part.position, part.size), color)
	for wheel in [-16, 2, 19]:
		item.draw_circle(middle + Vector2(wheel, 15), 8, color, true, -1, true)

static func _draw_corners(item: CanvasItem, frame: Rect2, color: Color) -> void:
	for side in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = frame.get_center() + side * frame.size / 2
		item.draw_polyline([corner - side * Vector2(15, 0), corner, corner - side * Vector2(0, 15)], color, 5, true)

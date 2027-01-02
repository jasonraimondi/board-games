extends RefCounted

## The musical track. Each car of a train whose middle goes over one of its bars rings that bar, and so does a finger that comes onto it.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Rails := preload("res://rails.gd")
const Rescue := preload("res://rescue.gd")
const Trains := preload("res://trains.gd")
const RESCUE := "rescue"

var layout: Layout
var trains: Trains
var rescue: Rescue
var clock := 0.0
## From a place on the screen to the one on the floor.
var to_floor := func(at: Vector2) -> Vector2: return at
## What rang in this frame, each as {bar, at, level}.
var heard := []
## By piece and bar, as Vector2i(id, bar), the clock when it rang last.
var rang := {}
## The notes that rise, each as {bar, at, clock}.
var notes := []
## What has rung since the last frame.
var _rings := []
var _ids := []
var _known := -1
## By train, and by RESCUE, where its cars were in the last frame. Only for trains on such track.
var _cars := {}
## By finger, the place on the screen up to which it has played. So a floor that moves below it rings nothing.
var _fingers := {}

func _init(on: Layout, with: Trains, and_rescue: Rescue) -> void:
	layout = on
	trains = with
	rescue = and_rescue

## Must be called once in every frame, after the trains have moved. `fingers` has the places on the screen of those that can play.
func advance(delta: float, fingers: Dictionary) -> void:
	clock += delta
	notes = notes.filter(func(note): return clock - note.clock < Feel.CHIME_TIME)
	_look()
	_play_cars()
	for finger in _fingers.keys():
		if not fingers.has(finger):
			_fingers.erase(finger)
	for finger in fingers:
		_play_finger(finger, fingers[finger])
	heard = _rings
	_rings = []

## A finger that could play lifts here, perhaps before any frame has seen it.
func lift(finger: int, at: Vector2) -> void:
	_look()
	_play_finger(finger, at)
	_fingers.erase(finger)

## This finger moves the floor and rings nothing.
func pass_over(finger: int, at: Vector2) -> void:
	_fingers[finger] = at

func has_point(at: Vector2) -> bool:
	var id := layout.piece_at(at)
	return id > 0 and layout.pieces[id].kind == "chimes"

func _look() -> void:
	if layout.version != _known:
		_known = layout.version
		_ids = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "chimes")
		for bar in rang.keys():
			if bar.x not in _ids:
				rang.erase(bar)

func _play_cars() -> void:
	var before := _cars
	_cars = {}
	if _ids.is_empty():
		return
	for train in trains.all:
		var below := train.track.map(func(entry): return entry.x).filter(func(id): return id in _ids)
		if below:
			_cars[train] = trains.cars(train).map(func(car): return car.origin)
			_drive(below, before.get(train, []), _cars[train])
	if rescue.cars:
		_cars[RESCUE] = rescue.cars.map(func(car): return car.origin)
		_drive(_ids, before.get(RESCUE, []), _cars[RESCUE])

func _drive(ids: Array, from: Array, to: Array) -> void:
	for id in ids:
		var inside := _inside(id)
		for car in mini(from.size(), to.size()):
			var was: Vector2 = inside * from[car]
			var at: Vector2 = inside * to[car]
			for bar in Rails.BARS.size():
				var x := Rails.bar_place(bar).x
				if (was.x < x) != (at.x < x) and absf(at.y) < 0.1:
					_ring(id, bar, Feel.CHIME_WAGON if car else 1.0)

func _play_finger(finger: int, at: Vector2) -> void:
	var to: Vector2 = to_floor.call(at)
	var from: Vector2 = to_floor.call(_fingers.get(finger, at))
	if _fingers.has(finger) and from.distance_to(to) < Feel.CHIME_STEP:
		return
	for id in _ids:
		for bar in _bars_between(_inside(id) * from, _inside(id) * to, not _fingers.has(finger)):
			_ring(id, bar, 1.0)
	_fingers[finger] = at

## The bars onto which a finger comes between two places, in their order. That where it was before is one of them only if the finger `is_new`.
static func _bars_between(from: Vector2, to: Vector2, is_new: bool) -> Array:
	var steps := maxi(1, ceili(from.distance_to(to) / Feel.CHIME_STEP))
	var last := -1 if is_new else _bar_at(from)
	var found := []
	for step in range(0 if is_new else 1, steps + 1):
		var bar := _bar_at(from.lerp(to, float(step) / steps))
		if bar != last and bar >= 0:
			found.append(bar)
		last = bar
	return found

static func _bar_at(place: Vector2) -> int:
	var bar := roundi((place.x - Rails.FIRST_BAR) / Rails.BAR_APART)
	return bar if absf(place.y) < Feel.CHIME_WIDE and bar in range(Rails.BARS.size()) else -1

## Whether a finger that goes this way from such a piece plays on it, and does not want to take it.
func is_along(id: int, way: Vector2) -> bool:
	return layout.pieces.has(id) and layout.pieces[id].kind == "chimes" and absf(way.x) > absf(way.y) == (layout.pieces[id].turn % 2 == 0)

## From the floor to the piece, with its first cell in the middle and the track along x.
func _inside(id: int) -> Transform2D:
	return layout.spot(id, 0.5).affine_inverse()

func _ring(id: int, bar: int, level: float) -> void:
	rang[Vector2i(id, bar)] = clock
	var place := Rails.bar_place(bar)
	var at := layout.spot(id, 0.5) * Vector2(place.x, 0)
	_rings.append({"bar": bar, "at": at, "level": level})
	# One for each wagon too would hide the train.
	if level == 1:
		notes.append({"bar": bar, "at": at, "clock": clock})

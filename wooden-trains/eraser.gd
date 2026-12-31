extends RefCounted

## The two erasers, one below each toy box. A finger drags one over the table, and the piece right below the finger goes away once the
## finger has stayed on it for a moment. Until then the piece is pale, in a frame that is larger than a fingertip. When the finger lifts, the eraser is back in its place. Places are pixels.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const TableCamera := preload("res://table_camera.gd")
const PLACES: Array[Rect2] = [Rect2(128, 788, 112, 96), Rect2(1680, 788, 112, 96)]

## By finger: {box, at, is_out, id, since, last}. `id` is the piece below the finger, `since` when the finger came to it, and `last` the place
## on the floor where the last piece went.
var _touches := {}

## Returns whether an eraser lies here. A second finger on it gets nothing.
func down(finger: int, at: Vector2) -> bool:
	for box in PLACES.size():
		if PLACES[box].has_point(at):
			if not _finger_with(box):
				_touches[finger] = {"box": box, "at": at, "is_out": false, "id": 0, "since": 0, "last": Vector2.INF}
			return true
	return false

func has(finger: int) -> bool:
	return _touches.has(finger)

func move(finger: int, at: Vector2) -> void:
	var it: Dictionary = _touches[finger]
	it.at = at
	it.is_out = it.is_out or not PLACES[it.box].has_point(at)

func let_go(finger: int) -> void:
	_touches.erase(finger)

func drop() -> void:
	_touches.clear()

func is_out() -> bool:
	return _touches.values().any(func(it): return it.is_out)

func places_out() -> Array:
	return _touches.values().filter(func(it): return it.is_out).map(func(it): return it.at)

func is_in_hand(box: int) -> bool:
	return _finger_with(box) != []

## The middle of its picture.
func middle(box: int) -> Vector2:
	var finger := _finger_with(box)
	return _touches[finger[0]].at if finger else PLACES[box].get_center()

func _finger_with(box: int) -> Array:
	return _touches.keys().filter(func(finger): return _touches[finger].box == box)

## Must be called once in every frame. `is_covered` tells whether a box or a button hides the table at a point of the screen.
func advance(hands: Hands, camera: TableCamera, time: int, is_covered: Callable) -> void:
	hands.fading.clear()
	for it in _touches.values():
		if not it.is_out:
			continue
		var place := camera.screen_to_ground(it.at)
		var id: int = 0 if is_covered.call(it.at) else hands.layout.piece_at(place)
		if not hands.may_erase(id):
			id = 0
		if id != it.id:
			it.id = id
			it.since = time
		if not id:
			continue
		# A finger that rests where a bridge or a crossing was must not take what lies below at once.
		if time - it.since < (Feel.ERASE_NEXT_TIME if place.distance_to(it.last) < Feel.START else Feel.ERASE_TIME):
			hands.fading[id] = true
			continue
		hands.erase(id)
		it.id = 0
		it.last = place

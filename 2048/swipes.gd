extends RefCounted

const Feel := preload("res://feel.gd")

class Touch:
	var from: Vector2
	var at: Vector2
	var since: int
	var button: String
	## False once it has swiped, or is known to be a hand or a pinch.
	var alive := true
	var progress_at: Vector2
	var progress_since: int

	func _init(place: Vector2, now: int, on_button: String) -> void:
		from = place
		at = place
		progress_at = place
		since = now
		progress_since = now
		button = on_button

	func has_moved() -> bool:
		return alive and button.is_empty() and from.distance_to(at) >= Feel.PINCH

var touches := {}

func down(id: int, at: Vector2, now: int, button := "") -> void:
	touches.erase(id)
	var touch := Touch.new(at, now, button)
	var together := _since(now - Feel.TOGETHER)
	var hand := _since(now - Feel.RESTING)
	if together or hand.size() + 1 >= Feel.HAND:
		touch.alive = false
		for other in hand if hand.size() + 1 >= Feel.HAND else together:
			other.alive = false
	touches[id] = touch

## Returns the direction once, as soon as it is clear, and otherwise Vector2i.ZERO.
func move(id: int, at: Vector2, now: int) -> Vector2i:
	rest(now)
	var touch: Touch = touches.get(id)
	if touch == null or not touch.alive:
		return Vector2i.ZERO
	touch.at = at
	if not touch.button.is_empty():
		touch.alive = touch.from.distance_to(at) < Feel.SWIPE
		return Vector2i.ZERO
	if at.distance_to(touch.progress_at) >= Feel.PROGRESS:
		touch.progress_at = at
		touch.progress_since = now
	var direction := direction_of(at - touch.from)
	if direction == Vector2i.ZERO:
		return direction
	touch.alive = false
	var pinching := touches.values().filter(func(other): return other.has_moved())
	for other in pinching:
		other.alive = false
	return Vector2i.ZERO if pinching else direction

## Returns the direction of a swipe that ends here, or the button that was pressed.
func up(id: int, at: Vector2, now: int) -> Dictionary:
	var direction := move(id, at, now)
	var touch: Touch = touches.get(id)
	touches.erase(id)
	return {"direction": direction, "button": touch.button if touch and touch.alive else ""}

func cancel(id: int) -> void:
	touches.erase(id)

## Board reports nothing while a finger is still, so this needs a call in every frame.
func rest(now: int) -> void:
	for touch in touches.values():
		if touch.button.is_empty():
			touch.alive = touch.alive and now - touch.progress_since <= Feel.RESTING
		else:
			touch.alive = touch.alive and now - touch.since <= Feel.PRESS

func held_button() -> String:
	for touch in touches.values():
		if touch.alive and touch.button:
			return touch.button
	return ""

## How far the tiles follow the finger, along one axis.
func lean() -> Vector2:
	if touches.values().filter(func(touch): return touch.has_moved()).size() > 1:
		return Vector2.ZERO
	var longest := Vector2.ZERO
	for touch in touches.values():
		if touch.alive and touch.button.is_empty():
			var found := lean_of(touch.at - touch.from)
			if found.length() > longest.length():
				longest = found
	return longest

static func direction_of(travel: Vector2) -> Vector2i:
	var far := maxf(absf(travel.x), absf(travel.y))
	var near := minf(absf(travel.x), absf(travel.y))
	if far < Feel.SWIPE or far < near * Feel.STRAIGHT:
		return Vector2i.ZERO
	return Vector2i(_along(travel).sign())

## Nothing on the diagonal, and the whole distance as soon as the direction is clear, so a change of axis cannot jump.
static func lean_of(travel: Vector2) -> Vector2:
	var far := maxf(absf(travel.x), absf(travel.y))
	var near := minf(absf(travel.x), absf(travel.y))
	if far <= Feel.LEAN_FROM:
		return Vector2.ZERO
	var clear := 1.0 if near == 0 else clampf((far / near - 1) / (Feel.STRAIGHT - 1), 0, 1)
	return _along(travel).sign() * minf(far - Feel.LEAN_FROM, Feel.SWIPE) * clear

static func _along(travel: Vector2) -> Vector2:
	return Vector2(travel.x, 0) if absf(travel.x) >= absf(travel.y) else Vector2(0, travel.y)

func _since(time: int) -> Array:
	return touches.values().filter(func(touch): return touch.since >= time)

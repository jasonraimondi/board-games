extends RefCounted

## The trash bins at the two lower corners. They are there only while somebody holds a toy, and what a finger drops there is gone.
## Places are pixels.

const Hands := preload("res://hands.gd")
## The left one takes the place of the button that shows all track. Both end beside the menu of a train.
const PLACES: Array[Rect2] = [Rect2(8, 968, 147, 104), Rect2(1765, 968, 147, 104)]
## The right one gives way to Exit.
const BESIDE_EXIT := 1
## A finger counts from this far around a bin, which is as far as the edge of the screen.
const REACH := 8.0

## By finger that came down where a bin comes up, the number of that bin, until the finger leaves the place.
var _below := {}

## The number of the bin whose place this is, or -1.
static func bin_at(at: Vector2) -> int:
	for bin in PLACES.size():
		if PLACES[bin].grow(REACH).has_point(at):
			return bin
	return -1

func down(finger: int, at: Vector2) -> void:
	if bin_at(at) >= 0:
		_below[finger] = bin_at(at)

func move(finger: int, at: Vector2) -> void:
	if _below.has(finger) and bin_at(at) != _below[finger]:
		_below.erase(finger)

func let_go(finger: int) -> void:
	_below.erase(finger)

func drop() -> void:
	_below.clear()

## The numbers of the bins that are there. None comes up below a finger that lifts a toy in its place, or the toy would be gone when
## the finger lifts.
func shown(hands: Hands, needs_exit: bool) -> Array:
	if not hands.held and not hands.carried:
		return []
	var kept := _below.keys().filter(hands.has_toy).map(func(finger): return _below[finger])
	return range(PLACES.size()).filter(func(bin): return bin not in kept and not (needs_exit and bin == BESIDE_EXIT))

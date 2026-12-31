extends RefCounted

## The shepherd woofs at a dog that comes near. In a hand, neither of them is among the walkers, so then she is silent.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Walkers := preload("res://walkers.gd")

var layout: Layout
## How many woofs there ever were, and the place of the last one.
var count := 0
var at := Vector2.ZERO
## The seconds until the next woof, and how many are still to come before she is quiet for longer.
var _rest := Feel.WOOF_FIRST
var _left := 0

func _init(on: Layout) -> void:
	layout = on

## Must be called once in every frame, after the animals have walked.
func advance(delta: float) -> void:
	_rest -= delta
	if _rest > 0:
		return
	var her: Layout.Walker = null
	for id in layout.walkers:
		if layout.pieces[id].kind == "shepherd":
			her = layout.walkers[id]
	# On a road she must not stop.
	if not her or her.jumps > 0 or layout.is_on_road("shepherd", her.at):
		return
	var dog := _nearest_dog(her.at)
	if not dog:
		if _left:
			_be_quiet()
		return
	Walkers.halt(her, Feel.WOOF_STANDS)
	var ahead := (dog.at - her.at).angle()
	her.heading = rotate_toward(her.heading, ahead, Feel.WALK_TURN * delta)
	if absf(angle_difference(her.heading, ahead)) > 0.01:
		return
	if _left == 0:
		_left = randi_range(1, 2)
	_left -= 1
	count += 1
	at = her.at
	if _left:
		_rest = Feel.WOOF_NEXT
	else:
		_be_quiet()

func _be_quiet() -> void:
	_left = 0
	_rest = randf_range(Feel.WOOF_PAUSE_LEAST, Feel.WOOF_PAUSE_MOST)

func _nearest_dog(from: Vector2) -> Layout.Walker:
	var found: Layout.Walker = null
	for id in layout.walkers:
		var it: Layout.Walker = layout.walkers[id]
		if layout.pieces[id].kind == "dog" and it.at.distance_to(from) <= (found.at.distance_to(from) if found else Feel.WOOF_NEAR):
			found = it
	return found

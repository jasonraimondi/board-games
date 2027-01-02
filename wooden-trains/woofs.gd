extends RefCounted

## The shepherd woofs once every now and then, whatever she does at that moment, and the animals near her walk away. In a hand she is not
## among the walkers. Then she is silent, and the time until the next woof stands still.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
const ANIMALS := ["cow", "horse", "sheep", "pig", "dog", "duck"]
## An animal looks for a way straight away from her first, and then for one at these angles.
const ASIDE := [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]

var layout: Layout
var walkers: Walkers
var visits: Visits
## How many woofs there ever were, and the place of the last one.
var count := 0
var at := Vector2.ZERO
## The seconds until the next woof, or INF while she has never been on the table.
var _rest := INF
## The animals that have heard her and still look for a way, each as [id, how far].
var _alarmed := []

func _init(on: Layout, with: Walkers, whom: Visits) -> void:
	layout = on
	walkers = with
	visits = whom

## Must be called once in every frame, after the animals have walked.
func advance(delta: float) -> void:
	# One in a frame, since a way is slow to find.
	if _alarmed:
		_send_away(_alarmed.pop_front())
	var id := Visits.shepherd(layout)
	if not id:
		return
	var her: Layout.Walker = layout.walkers[id]
	if _rest == INF:
		_rest = randf_range(Feel.WOOF_LEAST, Feel.WOOF_MOST)
	if walkers.herded.has(id):
		return
	_rest -= delta
	if _rest > 0:
		if _rest < Feel.WOOF_STANDS and not walkers.fetching.has(id):
			_turn_to_one(her, delta)
		return
	# Not with a ball in her mouth, but as soon as she has put it down.
	if walkers.fetching.get(id, false):
		return
	_rest = randf_range(Feel.WOOF_LEAST, Feel.WOOF_MOST)
	count += 1
	at = her.at
	# Those further away go first and make room.
	var near := _near(at)
	near.reverse()
	_alarmed = near.map(func(animal): return [animal, Feel.WOOF_AWAY])

## Once, to the sheep that she brings into a field. Nobody walks away.
func sound_from(place: Vector2) -> void:
	count += 1
	at = place
	_rest = randf_range(Feel.WOOF_LEAST, Feel.WOOF_MOST)

## The ids of the animals that hear her, the nearest one first.
func _near(from: Vector2) -> Array:
	var away := func(id): return layout.walkers[id].at.distance_to(from)
	var found := layout.walkers.keys().filter(func(id): return layout.pieces[id].kind in ANIMALS and away.call(id) <= Feel.WOOF_NEAR)
	found.sort_custom(func(one, other): return away.call(one) < away.call(other))
	return found

## On a road, where cars wait for her, she must not stop.
func _turn_to_one(her: Layout.Walker, delta: float) -> void:
	if visits.partner or her.bow > 0 or layout.is_on_road("shepherd", her.at):
		return
	var near := _near(her.at)
	if near:
		Walkers.halt(her, Feel.WOOF_STANDS)
		her.heading = rotate_toward(her.heading, (layout.walkers[near[0]].at - her.at).angle(), Feel.WALK_TURN * delta)

func _send_away(animal: Array) -> void:
	var it: Layout.Walker = layout.walkers.get(animal[0])
	if not it or it.jumps > 0 or walkers.herded.has(animal[0]) or walkers.fed.has(animal[0]) or walkers.fetching.has(animal[0]):
		return
	for aside in ASIDE:
		var goal: Vector2 = it.at + (it.at - at).normalized().rotated(aside) * animal[1]
		if not (animal[0] in walkers.stays and layout.is_gate_between(it.at, goal)) and walkers.send(animal[0], goal, Feel.WALK):
			return
	if animal[1] == Feel.WOOF_AWAY:
		_alarmed.append([animal[0], Feel.WOOF_ASIDE])

extends RefCounted

## A farmer who has animals near him walks to them, or to the fence before them, and throws corn. They come and eat it up, and then a small
## heart pops up over each. None of it is in the saved table.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
const Ways := preload("res://ways.gd")
enum {SEEKS, WALKS, THROWS, EATS}
const ANIMALS := ["cow", "horse", "sheep", "pig", "duck"]
## The most animals that eat at the same corn, and the grains of a handful.
const GUESTS := 4
const GRAINS := 22
## The corn lies this far from the animal, and at one of these angles from the way to the farmer, the best place first.
const AWAY := [1.0, 1.6]
const ASIDE := [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]
const GOLDEN_ANGLE := 2.4

class Meal:
	var farmer: Layout.Walker
	var state := SEEKS
	## The middle of the corn, and the animal for which he comes.
	var at := Vector2.ZERO
	var whom := 0
	var route: Array[Vector2] = []
	var search: Ways
	## The seconds since this state began.
	var clock := 0.0
	## By id.
	var guests := {}

class Guest:
	var it: Layout.Walker
	## Where it eats, and its way there.
	var to := Vector2.ZERO
	var route: Array[Vector2] = []
	var search: Ways
	## The seconds until it goes on, and how often it could not.
	var waits := 0.0
	var tries := 0

var layout: Layout
var walkers: Walkers
var visits: Visits
## By id of the farmer.
var meals := {}
## The small hearts, each as {id, it, kind, age}.
var hearts := []
var _clock := 0.0
var _looks := 0.0
## By id, when a farmer likes to feed again, or an animal to eat.
var _again := {}

func _init(on: Layout, with: Walkers, whom: Visits) -> void:
	layout = on
	walkers = with
	visits = whom

## Must be called once in every frame, after the herding. `waiting` has the ids of those that are below a finger.
func advance(delta: float, waiting := []) -> void:
	_clock += delta
	_looks -= delta
	for heart in hearts:
		heart.age += delta
	hearts = hearts.filter(func(heart): return heart.age < Feel.SMALL_HEART_TIME and layout.walkers.get(heart.id) == heart.it)
	for id in meals.keys():
		if not _go_on(id, meals[id], delta, waiting):
			for guest in meals[id].guests.values():
				guest.it.eats = 0.0
			meals.erase(id)
			_again[id] = _clock + randf_range(Feel.FEED_LEAST, Feel.FEED_MOST)
	if _looks <= 0:
		_looks = Feel.FEED_LOOKS
		for id in layout.walkers:
			if layout.pieces[id].kind == "farmer" and _is_free(id, waiting) and _begin(id, waiting):
				break
	_name_fed()

func _name_fed() -> void:
	walkers.fed.clear()
	for id in meals:
		if layout.walkers.get(id) == meals[id].farmer:
			walkers.fed[id] = true
		walkers.fed.merge(meals[id].guests)

func _is_free(id: int, waiting: Array) -> bool:
	var it: Layout.Walker = layout.walkers[id]
	return it.jumps == 0 and not it.is_new and id not in waiting and not meals.has(id) and not _eats(id) and not walkers.herded.has(id) and visits.partner != it \
		and _again.get(id, 0.0) <= _clock and not layout.is_on_road(layout.pieces[id].kind, it.at)

func _eats(id: int) -> bool:
	return meals.values().any(func(meal): return meal.guests.has(id))

## The hungry animals within this distance, the nearest one first.
func _hungry(from: Vector2, reach: float, waiting: Array) -> Array:
	var away := func(id): return layout.walkers[id].at.distance_to(from)
	var found := layout.walkers.keys().filter(func(id): return layout.pieces[id].kind in ANIMALS and away.call(id) < reach and _is_free(id, waiting))
	found.sort_custom(func(one, other): return away.call(one) < away.call(other))
	return found

## Whether this farmer has found an animal and a place for its corn.
func _begin(id: int, waiting: Array) -> bool:
	var him: Layout.Walker = layout.walkers[id]
	var near := _hungry(him.at, Feel.FEED_NEAR, waiting).filter(func(animal): return not meals.values().any(func(meal): return meal.whom == animal))
	if near.is_empty():
		return false
	var at := _place_beside(near[0], id)
	if at == Vector2.INF:
		_again[near[0]] = _clock + Feel.FEED_LEAST
		return false
	var meal := Meal.new()
	meal.farmer = him
	meal.whom = near[0]
	meal.at = at
	meal.search = Ways.begin(layout, id, _may_throw.bind(at),
		func(place): return maxf(0, place.distance_to(at) - Feel.THROW_MOST), Feel.FEED_NEAR + Feel.THROW_MOST)
	meals[id] = meal
	return true

func _may_throw(from: Vector2, to: Vector2) -> bool:
	var away := from.distance_to(to)
	return away > Feel.THROW_LEAST and away < Feel.THROW_MOST and not _is_before_gate(from)

## Where this animal can go without a gate, and the farmer near enough to throw, with room around for as many others as can be. Or INF if
## there is no place.
func _place_beside(id: int, farmer: int) -> Vector2:
	var him: Vector2 = layout.walkers[farmer].at
	var stands := Ways.room(layout, "farmer", Vector2i(him.floor()), Feel.FIELD_MOST).keys()
	var animal: Vector2 = layout.walkers[id].at
	var room := _room(id, animal)
	var best := Vector2.INF
	var most := 0
	for away in AWAY:
		for angle in ASIDE:
			var at: Vector2 = animal + (him - animal).normalized().rotated(angle) * away
			if at.distance_to(him) < Feel.THROW_LEAST or not _has_room(at) or not Ways.is_in(layout, room, at) or meals.values().any(func(meal): return meal.at.distance_to(at) < Feel.CORN_APART):
				continue
			if not stands.any(func(cell): return _may_throw(Vector2(cell) + Vector2(0.5, 0.5), at)):
				continue
			# The last ones must come round those that eat already.
			var places := _places_around(at, Feel.CORN_AROUND).size() + _places_around(at, 2 * Feel.CORN_AROUND).size()
			if places > most:
				most = places
				best = at
			if places == 2 * GUESTS:
				return at
	return best

## The cells to which an animal can go from here without a gate. A duck also swims.
func _room(id: int, from: Vector2) -> Dictionary:
	return Ways.room(layout, "duck" if layout.pieces[id].kind == "duck" else "sheep", Vector2i(from.floor()), Feel.FIELD_MOST)

func _has_room(at: Vector2) -> bool:
	return layout.is_open("cow", at) and not layout.is_on_road("cow", at) and not _is_before_gate(at)

## Nobody stands still there for long, or a herd could not get in.
func _is_before_gate(at: Vector2) -> bool:
	for x in range(-2, 3):
		for y in range(-2, 3):
			var cell := Vector2i(at.floor()) + Vector2i(x, y)
			if layout.is_gate_open(cell) and at.distance_to(Vector2(cell) + Vector2(0.5, 0.5)) < Feel.FEED_FROM_GATE:
				return true
	return false

func _places_around(middle: Vector2, away: float) -> Array:
	var best := []
	for turn in [0.0, PI / 4]:
		var places := range(GUESTS).map(func(i): return middle + Vector2.from_angle(turn + i * TAU / GUESTS) * away).filter(_has_room)
		if places.size() > best.size():
			best = places
	return best

## False when the meal is over.
func _go_on(id: int, meal: Meal, delta: float, waiting: Array) -> bool:
	var is_here: bool = layout.walkers.get(id) == meal.farmer and id not in waiting and (meal.farmer.jumps == 0 or meal.state >= THROWS)
	meal.clock += delta
	match meal.state:
		SEEKS:
			if not is_here:
				return false
			walkers.hold(id)
			meal.search.step(Feel.WAY_CELLS)
			if meal.search.is_done:
				meal.route = meal.search.route
				_next(meal, WALKS)
		WALKS:
			if not is_here or meal.clock > Feel.FEED_WALKS:
				return false
			if walkers.follow(id, meal.route, Feel.RIDER_PACE):
				return true
			if meal.route:
				# Someone is in his way.
				walkers.hold(id)
				return true
			return _turn_and_throw(id, meal, delta, waiting)
		THROWS:
			if not is_here:
				return false
			walkers.hold(id)
			if meal.clock > Feel.CORN_FLIES:
				_next(meal, EATS)
		EATS:
			if is_here:
				walkers.hold(id)
			if not layout.is_open("duck", meal.at):
				return false
			for guest in meal.guests.keys():
				_feed(meal, guest, delta, waiting)
			if meal.clock < Feel.MEAL_TIME and meal.guests.values().any(func(guest): return guest.it.eats < Feel.EAT_TIME):
				return true
			_finish(meal)
			return false
	return true

static func _next(meal: Meal, state: int) -> void:
	meal.state = state
	meal.clock = 0

## He throws only if someone will come.
func _turn_and_throw(id: int, meal: Meal, delta: float, waiting: Array) -> bool:
	if not _may_throw(meal.farmer.at, meal.at) or not _has_room(meal.at):
		return false
	walkers.hold(id)
	if _turns_to(meal.farmer, meal.at, delta):
		_call(meal, waiting)
		meal.farmer.hop()
		_next(meal, THROWS)
		return not meal.guests.is_empty()
	return true

static func _turns_to(it: Layout.Walker, at: Vector2, delta: float) -> bool:
	var ahead := (at - it.at).angle()
	it.heading = rotate_toward(it.heading, ahead, Feel.WALK_TURN * delta)
	return absf(angle_difference(it.heading, ahead)) < 0.01

## Each gets a place of its own, or the first ones would stand in the way of the others.
func _call(meal: Meal, waiting: Array) -> void:
	var places := _places_around(meal.at, Feel.CORN_AROUND)
	var rooms := {}
	for id in _hungry(meal.at, Feel.CORN_CALLS, waiting):
		if places.is_empty():
			return
		var swims: bool = layout.pieces[id].kind == "duck"
		if not rooms.has(swims):
			rooms[swims] = _room(id, meal.at)
		var guest := Guest.new()
		guest.it = layout.walkers[id]
		if Ways.is_in(layout, rooms[swims], guest.it.at):
			guest.to = places.reduce(func(best, other): return other if other.distance_to(guest.it.at) < best.distance_to(guest.it.at) else best)
			places.erase(guest.to)
			meal.guests[id] = guest

func _feed(meal: Meal, id: int, delta: float, waiting: Array) -> void:
	var guest: Guest = meal.guests[id]
	if layout.walkers.get(id) != guest.it or id in waiting or guest.it.jumps > 0 or guest.tries > Feel.CORN_TRIES:
		guest.it.eats = 0
		meal.guests.erase(id)
		return
	guest.waits -= delta
	if guest.it.at == guest.to:
		walkers.hold(id)
		if _turns_to(guest.it, meal.at, delta):
			guest.it.eats += delta
	elif guest.search:
		walkers.hold(id)
		guest.search.step(Feel.WAY_CELLS)
		if guest.search.is_done:
			guest.route = guest.search.route
			guest.route.append(guest.to)
			guest.search = null
	elif guest.waits > 0:
		walkers.hold(id)
	elif not walkers.follow(id, guest.route, Feel.CORN_PACE):
		_look_again(id, guest)

func _look_again(id: int, guest: Guest) -> void:
	if walkers.send(id, guest.to, Feel.CORN_PACE):
		guest.route = [guest.to]
		return
	walkers.hold(id)
	guest.waits = Feel.CORN_RETRY
	guest.tries += 1
	if guest.tries % 2 == 1:
		var to := guest.to
		# Weak, or the guest and its search would keep each other in memory.
		var who: WeakRef = weakref(guest)
		var is_near := func(place): return place.distance_to(to) < 2 and who.get_ref().search.is_open(place, to) and who.get_ref().search.is_clear(place, to)
		guest.search = Ways.begin(layout, id, is_near, func(place): return Ways.length(place, to), Feel.CORN_CALLS + 3)

## When the corn is gone, all hearts come at once.
func _finish(meal: Meal) -> void:
	for id in meal.guests:
		if meal.guests[id].it.eats > 0:
			hearts.append({"id": id, "it": meal.guests[id].it, "kind": layout.pieces[id].kind, "age": 0.0})
			_again[id] = _clock + randf_range(Feel.HUNGRY_LEAST, Feel.HUNGRY_MOST)

## The places of all grains, as they fly and lie, with their height above the floor.
func grains() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for meal in meals.values():
		if meal.state < THROWS:
			continue
		var left := GRAINS
		if meal.state == EATS:
			left = ceili(GRAINS * (1 - _eaten(meal)))
		for i in left:
			# So that they go everywhere at once, and not from one side.
			var grain := i * 7 % GRAINS
			var at: Vector2 = meal.at + Vector2.from_angle(grain * GOLDEN_ANGLE) * Feel.CORN_WIDTH * sqrt((grain + 0.5) / GRAINS)
			var part := clampf(meal.clock / Feel.CORN_FLIES * 1.3 - 0.3 * grain / GRAINS, 0, 1) if meal.state == THROWS else 1.0
			at = meal.farmer.at.lerp(at, part)
			found.append(Vector3(at.x, 0.3 * (1 - part) + 2.4 * part * (1 - part), at.y))
	return found

static func _eaten(meal: Meal) -> float:
	var sum := 0.0
	for guest in meal.guests.values():
		sum += minf(1, guest.it.eats / Feel.EAT_TIME)
	return sum / maxi(1, meal.guests.size())

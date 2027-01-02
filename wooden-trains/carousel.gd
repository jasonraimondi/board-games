extends RefCounted

## People near a merry-go-round walk to it, hop onto a pony, ride for a while and hop off beside it. It turns by itself while somebody
## rides, and fingers that go round on it turn it. Whoever rides stays one of the things on the floor, so a file always has everybody.

const Ball := preload("res://ball.gd")
const CarouselShapes := preload("res://carousel_shapes.gd")
const Feel := preload("res://feel.gd")
const Herding := preload("res://herding.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Riders := preload("res://riders.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
const Ways := preload("res://ways.gd")
const KIND := "carousel"
## So near to the middle the way round a finger goes says nothing.
const LEAST_OUT := 0.3
## Between the deck and the heads of the riders. What is higher is seen further up than the floor below it, and so is the middle
## round which a finger on it goes.
const RIDER_HEIGHT := 0.35

class Round:
	var at := Vector2.ZERO
	## Above 0, clockwise as seen from above.
	var speed := 0.0
	## By seat, the id of the person on it.
	var riders := {}
	var looks := 0.0

class Guest:
	var it: Layout.Walker
	var to := 0
	var route: Array[Vector2] = []
	var search: Ways
	## The seconds until it gives up, and until it tries again.
	var left := Feel.CAROUSEL_WALKS
	var waits := 0.0

var layout: Layout
var walkers: Walkers
var visits: Visits
var herding: Herding
var ball: Ball
var riders: Riders
## By id of a merry-go-round on the table.
var all := {}
## By id, how far it has turned, also while it is in a hand.
var angles := {}
## By finger that turns one: {id, from, at, is_up, height}. `from` is where it was in the last frame, and `height` that of what it came down on.
var fingers := {}
## By id, the people on their way to one.
var _guests := {}
## By id of a person who rides, the seconds that are left.
var _left := {}
## By id, when that person likes to ride again.
var _again := {}
var _clock := 0.0
## Whether one has searched in this frame.
var _has_searched := false

func _init(on: Layout, walk: Walkers, she_visits: Visits, she_herds: Herding, they_fetch: Ball, they_ride: Riders) -> void:
	layout = on
	walkers = walk
	visits = she_visits
	herding = she_herds
	ball = they_fetch
	riders = they_ride

## The merry-go-round that this is, or on which this person rides, or 0.
func under(id: int) -> int:
	if layout.walkers.has(id):
		id = layout.walkers[id].carrier
	return id if layout.pieces.has(id) and layout.pieces[id].kind == KIND else 0

## Whether a finger that goes from one place to another goes round on what it came down on, and not away from it or across.
## Judged at the height of the riders, since most fingers come down there. On the deck below them it comes out the same.
func is_round(id: int, from: Vector2, to: Vector2) -> bool:
	if not under(id):
		return false
	var out := from - _seen_middle(under(id), RIDER_HEIGHT)
	var way := to - from
	return out.length() > LEAST_OUT and absf(out.normalized().cross(way)) > absf(out.normalized().dot(way))

func middle_of(id: int) -> Vector2:
	return Vector2(layout.pieces[id].cell) + Kinds.middle(KIND, layout.pieces[id].turn)

func _seen_middle(id: int, height: float) -> Vector2:
	return middle_of(id) - Layout.lean * height

func begin(finger: int, id: int, from: Vector2, at: Vector2) -> void:
	fingers[finger] = {"id": under(id), "from": from, "at": at, "is_up": false, "height": RIDER_HEIGHT if layout.walkers.has(id) else CarouselShapes.DECK}

## The floor has moved below a finger that did not.
func shift(finger: int, at: Vector2) -> void:
	fingers[finger].from += at - fingers[finger].at
	fingers[finger].at = at

## What it did since the last frame still counts.
func let_go(finger: int) -> void:
	if fingers.has(finger):
		fingers[finger].is_up = true

func push(id: int) -> void:
	if all.has(id):
		all[id].speed = clampf(all[id].speed + Feel.CAROUSEL_PUSH * (-1 if all[id].speed < 0 else 1), -Feel.CAROUSEL_FASTEST, Feel.CAROUSEL_FASTEST)

## It was laid down again, and has a new id.
func go_on(before: int, id: int) -> void:
	if angles.has(before):
		angles[id] = angles[before]

## Must be called once in every frame, after the ball and before the visits. `waiting` has the ids of those that are below a finger.
func advance(delta: float, waiting := []) -> void:
	_clock += delta
	for id in all.keys():
		if not layout.pieces.has(id):
			for seat in all[id].riders:
				_fall(all[id].riders[seat])
			all.erase(id)
	for id in layout.pieces:
		if layout.pieces[id].kind == KIND:
			if not all.has(id):
				all[id] = Round.new()
				angles.get_or_add(id, 0.0)
			all[id].at = middle_of(id)
			_turn(id, all[id], delta)
			_carry(id, all[id], delta, waiting)
	for finger in fingers.keys():
		if fingers[finger].is_up or not all.has(fingers[finger].id):
			fingers.erase(finger)
		else:
			fingers[finger].from = fingers[finger].at
	_has_searched = herding.is_searching() or ball.is_searching()
	for id in _guests.keys():
		if not _come(id, _guests[id], delta, waiting):
			_guests.erase(id)
			_again[id] = _clock + Feel.CAROUSEL_BLOCKED
	for id in all:
		all[id].looks -= delta
		if all[id].looks <= 0:
			all[id].looks = Feel.RIDER_LOOKS
			_call_one(id, waiting)
	walkers.rides.clear()
	for id in _guests:
		walkers.rides[id] = true
	for round: Round in all.values():
		for id in round.riders.values():
			walkers.rides[id] = true

func _is_held(id: int) -> bool:
	return fingers.values().any(func(it): return it.id == id)

func _turn(id: int, round: Round, delta: float) -> void:
	var on := fingers.values().filter(func(it): return it.id == id)
	if on:
		# The turn that fits best to what all fingers did.
		var along := 0.0
		var weight := 0.0
		for it in on:
			var middle := _seen_middle(id, it.height)
			var from: Vector2 = it.from - middle
			var to: Vector2 = it.at - middle
			along += from.angle_to(to) * from.length() * to.length()
			weight += from.length() * to.length()
		var by := along / maxf(weight, LEAST_OUT ** 2)
		angles[id] += by
		round.speed = lerpf(round.speed, clampf(by / maxf(delta, 0.001), -Feel.CAROUSEL_FASTEST, Feel.CAROUSEL_FASTEST), 1 - exp(-delta / Feel.BALL_LAG))
	else:
		var usual := Feel.CAROUSEL_SPEED * (-1 if round.speed < 0 else 1) if round.riders else 0.0
		round.speed = move_toward(round.speed, usual, Feel.CAROUSEL_SLOWS * delta)
		angles[id] += round.speed * delta
	angles[id] = fposmod(angles[id], TAU)

## How far a pony is up, from its lowest place. Those beside it are down meanwhile.
func rise(id: int, group: int) -> float:
	return Feel.CAROUSEL_RISE * (0.5 - 0.5 * cos(angles.get(id, 0.0) * 3 + group * PI))

## The place of a seat on the floor below it.
func seat(id: int, number: int) -> Vector2:
	var at := CarouselShapes.seat(number, angles[id], 0).origin
	return all[id].at + Vector2(at.x, at.z)

func _carry(id: int, round: Round, delta: float, waiting: Array) -> void:
	for number in round.riders.keys():
		var who: int = round.riders[number]
		if not layout.walkers.has(who) or layout.walkers[who].carrier != id:
			round.riders.erase(number)
			_left.erase(who)
			continue
		var it: Layout.Walker = layout.walkers[who]
		_left[who] -= delta
		it.at = seat(id, number)
		it.goal = it.at
		it.heading = number * TAU / CarouselShapes.SEATS + angles[id] + PI / 2
		# Whoever hops on the pony itself is up already.
		var is_rising := it.from.distance_to(round.at) > CarouselShapes.DECK_RADIUS
		it.up = (CarouselShapes.DECK + CarouselShapes.SADDLE + rise(id, number % 2)) * (1 - it.jumps / Feel.JUMP_TIME * float(is_rising))
		if _left[who] <= 0 and it.jumps == 0 and absf(round.speed) < Feel.CAROUSEL_CALM and who not in waiting and not _is_held(id):
			var spot := _spot_beside(round.at, it.at)
			if spot != Vector2.INF:
				round.riders.erase(number)
				_get_off(who, spot)

func _get_off(id: int, spot: Vector2) -> void:
	var it: Layout.Walker = layout.walkers[id]
	it.hop()
	it.carrier = 0
	it.heading = (spot - it.at).angle()
	it.at = spot
	Walkers.halt(it, randf_range(Feel.REST_NEW_LEAST, Feel.REST_NEW_MOST))
	layout.pieces[id].cell = Vector2i(spot.floor())
	_left.erase(id)
	_again[id] = _clock + randf_range(Feel.RIDER_LEAST, Feel.RIDER_MOST)

## What it rode on has gone.
func _fall(id: int) -> void:
	if layout.walkers.has(id) and layout.walkers[id].carrier:
		_get_off(id, layout.walkers[id].at)
		walkers.settle(id)

## The nearest free place on the floor beside it, or INF.
func _spot_beside(middle: Vector2, from: Vector2) -> Vector2:
	var best := Vector2.INF
	for x in range(-2, 2):
		for y in range(-2, 2):
			var at := middle + Vector2(x, y) + Vector2(0.5, 0.5)
			if _is_beside(at, middle) and at.distance_to(from) < best.distance_to(from) and layout.is_open("girl", at) and not layout.is_on_road("girl", at) and not layout.is_crowded(0.25, at, at):
				best = at
	return best

## Next to one of its sides. A fence on the cells there leaves nobody any room.
func _is_beside(at: Vector2, middle: Vector2) -> bool:
	var edge := at.clamp(middle - Vector2.ONE, middle + Vector2.ONE)
	return at.distance_to(edge) > 0 and at.distance_to(edge) < Feel.CAROUSEL_REACH

func _free_seats(round: Round) -> Array:
	return range(CarouselShapes.SEATS).filter(func(number): return not round.riders.has(number))

## The nearest person who has nothing else to do sets off.
func _call_one(id: int, waiting: Array) -> void:
	var round: Round = all[id]
	if _free_seats(round).size() <= _guests.values().filter(func(guest): return guest.to == id).size() or _guests.values().any(func(guest): return guest.search != null):
		return
	var who := 0
	var nearest := Feel.CAROUSEL_NEAR
	for other in layout.walkers:
		if layout.pieces[other].kind in Riders.PEOPLE and layout.walkers[other].at.distance_to(round.at) < nearest and _is_free(other, waiting):
			nearest = layout.walkers[other].at.distance_to(round.at)
			who = other
	if who:
		var guest := Guest.new()
		guest.it = layout.walkers[who]
		guest.to = id
		_guests[who] = guest
		_seek(who, guest)

func _is_free(id: int, waiting: Array) -> bool:
	var it: Layout.Walker = layout.walkers[id]
	return it.carrier == 0 and it.jumps == 0 and not it.is_new and id not in waiting and not _guests.has(id) and _again.get(id, 0.0) <= _clock \
		and visits.partner != it and not riders.is_going(id) and not layout.is_on_road(layout.pieces[id].kind, it.at)

func _seek(id: int, guest: Guest) -> void:
	var middle: Vector2 = all[guest.to].at
	var me: WeakRef = weakref(self)
	guest.search = Ways.begin(layout, id, func(place): return me.get_ref()._is_beside(place, middle), func(place): return maxf(0, Ways.length(place, middle) - 2), Feel.CAROUSEL_NEAR + 4)

## False when this one rides or does not come.
func _come(id: int, guest: Guest, delta: float, waiting: Array) -> bool:
	guest.left -= delta
	guest.waits -= delta
	if layout.walkers.get(id) != guest.it or not all.has(guest.to) or guest.left <= 0 or id in waiting or guest.it.jumps > 0:
		return false
	var round: Round = all[guest.to]
	if guest.search:
		walkers.hold(id)
		# At most one searches in a frame, so that no frame gets slower.
		if not _has_searched:
			_has_searched = true
			guest.search.step(Feel.WAY_CELLS)
		if guest.search.is_done:
			guest.route = guest.search.route
			guest.search = null
			return not guest.route.is_empty() or _is_beside(guest.it.at, round.at)
	elif guest.waits > 0:
		walkers.hold(id)
	elif guest.route and walkers.follow(id, guest.route, Feel.RIDER_PACE):
		pass
	elif guest.route.is_empty() and _is_beside(guest.it.at, round.at):
		walkers.hold(id)
		guest.it.heading = rotate_toward(guest.it.heading, (round.at - guest.it.at).angle(), Feel.WALK_TURN * delta)
		if absf(round.speed) < Feel.CAROUSEL_CALM:
			return not _get_on(id, guest)
	else:
		# Someone is in the way, or it was moved.
		walkers.hold(id)
		guest.waits = Feel.HERD_RETRY
		_seek(id, guest)
	return true

func _get_on(id: int, guest: Guest) -> bool:
	var round: Round = all[guest.to]
	var seats := _free_seats(round)
	if seats.is_empty():
		return false
	var number: int = seats.reduce(func(best, other): return other if seat(guest.to, other).distance_to(guest.it.at) < seat(guest.to, best).distance_to(guest.it.at) else best)
	round.riders[number] = id
	_left[id] = randf_range(Feel.CAROUSEL_RIDE_LEAST, Feel.CAROUSEL_RIDE_MOST)
	guest.it.hop()
	guest.it.carrier = guest.to
	Walkers.halt(guest.it, 0)
	guest.it.at = seat(guest.to, number)
	guest.it.goal = guest.it.at
	return true

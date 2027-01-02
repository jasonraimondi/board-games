extends RefCounted

## A ball that a finger throws rolls and bounces off what stands in its way. Then a dog brings it back to where it was thrown, the shepherd
## if she can and otherwise another one. The ball is always one of the things on the floor, also in a mouth, so a file always has it.

const Feel := preload("res://feel.gd")
const Herding := preload("res://herding.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Trains := preload("res://trains.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
const Ways := preload("res://ways.gd")
enum {WATCHES, RUNS, TAKES, BRINGS, PRAISED}
enum {GOES, THERE, LOST}
## The first one is asked first.
const DOGS := ["shepherd", "dog"]
## A dog puts the ball down in one of these directions from itself.
const ASIDE := [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]

## What a dog does for a ball.
class Errand:
	var dog := 0
	var it: Layout.Walker
	var ball := 0
	var state := WATCHES
	## The seconds until it gives up, those until the next part of what it does, and those until it goes on.
	var left := Feel.FETCH_TIME
	var next := 0.0
	var waits := 0.0
	var tries := 0
	var to := Vector2.INF
	var route: Array[Vector2] = []
	var search: Ways
	## The clock when it began to look for a way.
	var looks_since := 0.0

var layout: Layout
var trains: Trains
var walkers: Walkers
var visits: Visits
var herding: Herding
## By id of a ball that rolls, its speed in cells in a second.
var speeds := {}
## By id of a ball that someone has thrown and no dog has brought back, where it was thrown.
var thrown := {}
var errands: Array[Errand] = []
## By id, how each ball is turned. Only for the picture.
var turned := {}
var _known := []
var _clock := 0.0
## The clock when the table last changed.
var _changed := 0.0
## By ball and dog, as Vector2i, the clock when that dog began to look for a way to it, and when it had found none. It looks again once the
## table has changed since it began.
var _blocked := {}

func _init(on: Layout, with: Trains, walk: Walkers, she_visits: Visits, she_herds: Herding) -> void:
	layout = on
	trains = with
	walkers = walk
	visits = she_visits
	herding = she_herds

func throw(id: int, at: Vector2, speed: Vector2) -> void:
	layout.stand(id, at, layout.walkers[id].heading)
	speeds[id] = speed.limit_length(Feel.BALL_FASTEST)
	thrown[id] = at

## The dogs at work and their balls, which a crane leaves alone.
func busy() -> Array:
	return thrown.keys() + errands.map(func(errand): return errand.dog) + errands.map(func(errand): return errand.ball)

func is_searching() -> bool:
	return errands.any(func(errand): return errand.search != null)

## Must be called once in every frame, after the animals have walked and before the visits and the herding, which leave her alone while she
## is at work here. `waiting` has the ids of those that are below a finger.
func advance(delta: float, waiting := []) -> void:
	_clock += delta
	var now := [layout.version, layout.loose_trains]
	if now != _known:
		_known = now.duplicate(true)
		_changed = _clock
	for pair in _blocked.keys():
		if _blocked[pair][0] < _changed and _blocked[pair][1] + Feel.FETCH_BLOCKED < _clock:
			_blocked.erase(pair)
	for known in [speeds, thrown, turned]:
		for id in known.keys():
			if not layout.walkers.has(id):
				known.erase(id)
	for id in layout.walkers:
		if layout.pieces[id].kind == "ball" and not layout.walkers[id].carrier:
			if speeds.has(id):
				_roll(id, delta)
			else:
				_give_way(id)
	for errand: Errand in errands.duplicate():
		_go_on(errand, delta)
	for id in thrown:
		if not errands.any(func(errand): return errand.ball == id):
			_call_dog(id, waiting)
	walkers.fetching.clear()
	for errand in errands:
		walkers.fetching[errand.dog] = errand.state == BRINGS

func _roll(id: int, delta: float) -> void:
	var it: Layout.Walker = layout.walkers[id]
	if it.jumps > 0:
		if id in thrown:
			thrown[id] = it.at
		return
	var speed: Vector2 = speeds[id]
	var struck := _in_way_of(id, it.at, it.at + speed * delta)
	if struck:
		var other: Layout.Walker = layout.walkers[struck]
		if speed.length() > Feel.THROW and other.jumps == 0 and not _is_at_work(struck):
			other.hop()
		speed = (it.at - other.at).normalized() * speed.length() * Feel.BALL_KEEPS
	elif not _is_way_open(it.at, it.at + speed * delta):
		speed *= Feel.BALL_KEEPS
		var ways := [speed * Vector2(-1, 1), speed * Vector2(1, -1), -speed].filter(func(way): return _is_way_open(it.at, it.at + way * delta))
		speed = ways[0] if ways else Vector2.ZERO
	var step := speed * delta
	if _in_way_of(id, it.at, it.at + step) or not _is_way_open(it.at, it.at + step):
		speed = Vector2.ZERO
		step = Vector2.ZERO
	it.at += step
	if step:
		var axis := Vector3.UP.cross(Vector3(step.x, 0, step.y)).normalized()
		turned[id] = (Basis(axis, step.length() / (Kinds.tall("ball").y / 2)) * turned.get(id, Basis.IDENTITY)).orthonormalized()
	speed = speed.move_toward(Vector2.ZERO, Feel.BALL_SLOWS * delta)
	# Cars see where it is about to roll.
	it.goal = it.at + speed * Feel.BALL_SEEN
	if speed:
		speeds[id] = speed
	else:
		speeds.erase(id)
		layout.pieces[id].cell = Vector2i(it.at.floor())

func _is_at_work(id: int) -> bool:
	return walkers.herded.has(id) or walkers.fed.has(id) or walkers.fetching.has(id)

## Not where anything lies or a car comes, and not out of the picture or below the controls, where nobody would find it.
func _is_way_open(from: Vector2, to: Vector2) -> bool:
	# The way alone is not exact where it is very short.
	if not layout.is_open("ball", from, to) or not layout.is_open("ball", to) or not layout.is_on_road("ball", from) and not layout.is_safe("ball", from, to):
		return false
	var seen: Array = trains.seen_floor.call()
	var room: Rect2 = seen[0].grow(-Scenery.WALKERS.ball)
	return not (room.has_area() and room.has_point(from) and not room.has_point(to)) and not seen[1].any(func(cover): return cover.has_point(to) and not cover.has_point(from))

## As far as it is seen to reach, unlike the room that it needs to walk.
func _reach(id: int) -> float:
	return Kinds.tall(layout.pieces[id].kind).x * 0.45 + Kinds.tall("ball").x / 2

## The one that a ball would roll against, or 0.
func _in_way_of(id: int, from: Vector2, to: Vector2) -> int:
	for other in layout.walkers:
		var at: Vector2 = layout.walkers[other].at
		if other != id and not layout.walkers[other].carrier and layout.walkers[other].jumps == 0 and (at - from).dot(to - from) > 0 \
				and Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at) < _reach(other):
			return other
	return 0

## One that lies still is in nobody's way: whoever comes to it pushes it aside, or steps over it where it has no room.
func _give_way(id: int) -> void:
	var it: Layout.Walker = layout.walkers[id]
	if it.jumps > 0:
		return
	for other in layout.walkers:
		var by: Layout.Walker = layout.walkers[other]
		if layout.pieces[other].kind == "ball" or by.jumps > 0 or by.at.distance_to(it.at) > _reach(other) - 0.02 or errands.any(func(errand): return errand.dog == other):
			continue
		var away := Vector2.from_angle((it.at - by.at).angle() if it.at != by.at else by.heading + PI / 2)
		for aside in ASIDE.slice(0, 5):
			var way := away.rotated(aside)
			if _is_way_open(it.at, it.at + way * 0.4) and not _in_way_of(id, it.at, it.at + way * 0.4):
				speeds[id] = way * Feel.BALL_PUSHED
				return

func _call_dog(ball: int, waiting: Array) -> void:
	for kind in DOGS:
		for id in layout.walkers:
			if layout.pieces[id].kind == kind and _is_free(id, waiting) and not _blocked.has(Vector2i(ball, id)) and layout.walkers[id].at.distance_to(layout.walkers[ball].at) < Feel.WAY_FAR:
				var errand := Errand.new()
				errand.dog = id
				errand.it = layout.walkers[id]
				errand.ball = ball
				errands.append(errand)
				return

## What she has begun with the sheep she finishes, and after a ball they come first.
func _is_free(id: int, waiting: Array) -> bool:
	var it: Layout.Walker = layout.walkers[id]
	if it.jumps > 0 or id in waiting or layout.is_on_road(layout.pieces[id].kind, it.at) or errands.any(func(errand): return errand.dog == id):
		return false
	return layout.pieces[id].kind != "shepherd" or herding.state <= Herding.ASKS and not herding.is_next

func _go_on(errand: Errand, delta: float) -> void:
	var it := errand.it
	var ball: Layout.Walker = layout.walkers.get(errand.ball)
	errand.left -= delta
	errand.next -= delta
	errand.waits -= delta
	if layout.walkers.get(errand.dog) != it:
		if ball and ball.carrier:
			_let_fall(errand, ball, ball.at)
		_end(errand)
		return
	if not ball:
		# She gets up before she does anything else.
		errand.state = PRAISED
		errand.next = 0
	if errand.state != PRAISED and it.bow > 0:
		it.bow = maxf(0, it.bow - delta / Feel.BOW_TIME)
		walkers.hold(errand.dog)
		return
	match errand.state:
		WATCHES:
			walkers.hold(errand.dog)
			_turn_to(it, ball.at, delta)
			if not speeds.has(errand.ball) and ball.jumps == 0:
				errand.state = RUNS
		RUNS:
			if speeds.has(errand.ball):
				errand.state = WATCHES
				return
			match _run_to(errand, ball.at):
				THERE:
					errand.state = TAKES
					errand.next = Feel.FETCH_TAKES
				LOST:
					_blocked[Vector2i(errand.ball, errand.dog)] = [errand.looks_since, _clock]
					_end(errand)
		TAKES:
			walkers.hold(errand.dog)
			if speeds.has(errand.ball):
				errand.state = WATCHES
			elif _turn_to(it, ball.at, delta) and errand.next <= 0:
				ball.hop()
				ball.carrier = errand.dog
				errand.state = BRINGS
				_carry(errand, ball)
		BRINGS:
			var back: Vector2 = thrown.get(errand.ball, it.at)
			var found := _run_to(errand, back)
			_carry(errand, ball)
			if found != GOES:
				_put_down(errand, ball, back)
				errand.state = PRAISED
				errand.next = Feel.FETCH_PRAISED
				if layout.pieces[errand.dog].kind != "shepherd":
					it.hop()
		PRAISED:
			walkers.hold(errand.dog)
			if ball:
				_turn_to(it, ball.at, delta)
			if layout.pieces[errand.dog].kind == "shepherd":
				var was_down := it.bow == 1
				it.bow = move_toward(it.bow, 1.0 if errand.next > 0 else 0.0, delta / Feel.BOW_TIME)
				if it.bow == 1 and not was_down:
					visits.heart = 0
			if errand.next <= 0 and it.bow == 0:
				_end(errand)

## Returns whether it looks there.
static func _turn_to(it: Layout.Walker, at: Vector2, delta: float) -> bool:
	var ahead := (at - it.at).angle()
	it.heading = rotate_toward(it.heading, ahead, Feel.WALK_TURN * delta)
	return absf(angle_difference(it.heading, ahead)) < 0.01

static func _reaches(on: Layout, from: Vector2, to: Vector2) -> bool:
	return from.distance_to(to) < Feel.FETCH_REACH and on.is_open("ball", from, to)

## False if `to` is in a small closed room without this dog. A search would try the whole floor outside before it knew.
func _can_lead(dog: int, to: Vector2) -> bool:
	var kind: String = layout.pieces[dog].kind
	var at: Vector2 = layout.walkers[dog].at
	var room := {}
	for i in 9:
		var start := Vector2i(to.floor()) + Vector2i(i % 3 - 1, i / 3 - 1)
		if not room.has(start) and _reaches(layout, _middle(start), to):
			room.merge(Ways.room(layout, kind, start, Feel.FIELD_MOST, true))
	return room.size() > Feel.FIELD_MOST or room.keys().any(func(cell): return _middle(cell).distance_to(at) < 1.6 and layout.is_open(kind, at, _middle(cell)))

static func _middle(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)

func _run_to(errand: Errand, to: Vector2) -> int:
	var it := errand.it
	if errand.left <= 0:
		return LOST
	if errand.to != to:
		errand.to = to
		errand.route.clear()
		errand.search = null
	if it.jumps > 0:
		errand.route.clear()
		errand.search = null
		return GOES
	if errand.search:
		walkers.hold(errand.dog)
		# The herding searches in other frames, so that no frame gets slower.
		if not herding.is_searching():
			errand.search.step(Feel.WAY_CELLS)
		if errand.search.is_done:
			errand.route = errand.search.route
			errand.search = null
			return GOES if errand.route else LOST
		return GOES
	if errand.waits > 0:
		walkers.hold(errand.dog)
		return GOES
	if errand.route and walkers.follow(errand.dog, errand.route, Feel.RUN):
		return GOES
	if errand.route.is_empty() and _reaches(layout, it.at, to):
		return THERE
	walkers.hold(errand.dog)
	errand.tries += 1
	if errand.route and errand.tries % 3:
		errand.waits = Feel.HERD_RETRY
		return GOES
	errand.route.clear()
	errand.looks_since = _clock
	if not _can_lead(errand.dog, to):
		return LOST
	# Without this object itself, or the two would keep each other in memory.
	var on := layout
	errand.search = Ways.begin(layout, errand.dog, func(place): return _reaches(on, place, to), func(place): return Ways.length(place, to), Feel.WAY_FAR)
	return GOES

## To the mouth of its dog.
func _carry(errand: Errand, ball: Layout.Walker) -> void:
	var kind: String = layout.pieces[errand.dog].kind
	var mouth: Vector3 = Scenery.MOUTHS[kind] * Kinds.Sizes.of(kind)
	ball.at = errand.it.at + Vector2.from_angle(errand.it.heading) * (mouth.x + Kinds.tall("ball").x * Feel.BALL_IN_MOUTH)
	ball.goal = ball.at
	ball.heading = errand.it.heading

## As near to where it was thrown as the dog can lay it, but not below itself.
func _put_down(errand: Errand, ball: Layout.Walker, back: Vector2) -> void:
	var from := errand.it.at
	var ahead := (back - from).angle() if back.distance_to(from) > 0.01 else errand.it.heading
	var long := clampf(back.distance_to(from), _reach(errand.dog) + 0.02, Feel.FETCH_REACH)
	var places := ASIDE.map(func(aside): return from + Vector2.from_angle(ahead + aside) * long).filter(func(place): return layout.is_open("ball", from, place))
	places.sort_custom(func(one, other): return one.distance_to(back) < other.distance_to(back))
	_let_fall(errand, ball, places[0] if places else ball.at)

func _let_fall(errand: Errand, ball: Layout.Walker, at: Vector2) -> void:
	ball.hop()
	ball.carrier = 0
	ball.at = at
	ball.goal = at
	layout.pieces[errand.ball].cell = Vector2i(at.floor())
	thrown.erase(errand.ball)
	# Her head can be over a gate that someone has shut.
	walkers.settle(errand.ball)

func _end(errand: Errand) -> void:
	errands.erase(errand)
	if layout.walkers.get(errand.dog) != errand.it:
		return
	Walkers.halt(errand.it, Feel.VISIT_WAITS)
	layout.pieces[errand.dog].cell = Vector2i(errand.it.at.floor())
	if layout.pieces[errand.dog].kind == "shepherd":
		herding.come_next()

extends SceneTree

## The ball: how it rolls, who brings it back, and how that fits with the sheep and the visits. All is judged by where things are.

const Ball := preload("res://ball.gd")
const Feel := preload("res://feel.gd")
const Fences := preload("res://tests/fences.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const STEP := 1 / 60.0
const FRAME := 16
## With a gate in its left side.
const FIELD := Rect2(8.5, 3.5, 7, 5)
const GATE := Vector2(8.5, 6.5)
const DOG_REACH := {"shepherd": 0.48, "dog": 0.44}

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
## Everything that went wrong in a long run, each once.
var wrong := {}

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(5)
	_rolls()
	_bounces()
	_in_the_picture()
	_pushed()
	_on_a_road()
	_every_way()
	_only_put_down()
	_who_goes()
	_ends_a_visit()
	_with_the_sheep()
	_again_and_again()
	_while_she_herds()
	_while_she_asks()
	_no_way()
	_gate_opens_soon()
	_gate_opens_while_she_looks()
	_many_without_a_way()
	_still_before_it_lifts()
	_a_field()
	_place_is_built_over()
	_two_balls()
	_saved_at_any_time()
	_taken_from_her()
	_finger_beside()
	_woofs()
	_crane()
	_falls_into_a_gate()
	_cost()
	_by_chance()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://ball-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_touches()
	_slow_push()
	_hook_takes_the_dog()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Ball")

static func tick(hands: Hands, pointers := []) -> void:
	hands.trains.advance(STEP)
	hands.rescue.advance(STEP, pointers)
	hands.walkers.advance(STEP, pointers)
	hands.measure(STEP)
	hands.ball.advance(STEP, hands.waiting())
	hands.visits.advance(STEP)
	hands.herding.advance(STEP, hands.waiting())
	hands.feeding.advance(STEP, hands.waiting())
	hands.riders.advance(STEP, hands.waiting(), hands.touched_places())
	hands.work_cranes(STEP)
	hands.cars.advance(STEP, hands.waiting())
	hands.boats.advance(STEP, hands.waiting())
	hands.woofs.advance(STEP)

## The seconds until this is so, or INF.
static func until(hands: Hands, done: Callable, most := 60.0) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		tick(hands)
	return INF

static func animal(hands: Hands, kind: String, at: Vector2) -> int:
	var id := hands.layout.put(kind, Vector2i(at.floor()), 0)
	hands.layout.stand(id, at, 0)
	return id

static func of(hands: Hands, kind: String) -> Array:
	return hands.layout.walkers.keys().filter(func(id): return hands.layout.pieces[id].kind == kind)

static func place(hands: Hands, id: int) -> Vector2:
	return hands.layout.walkers[id].at

## As a finger does it.
static func throw(hands: Hands, at: Vector2, speed: Vector2) -> int:
	hands.bring(77, "ball", at - speed * 0.3)
	for i in 18:
		hands.move(77, at - speed * (17 - i) * STEP)
		tick(hands)
	hands.up(77, at)
	return hands.layout.pieces.keys().max()

static func lies(hands: Hands, id: int) -> bool:
	return hands.layout.walkers.has(id) and not hands.ball.speeds.has(id) and hands.layout.walkers[id].carrier == 0 and hands.layout.walkers[id].jumps == 0

static func is_back(hands: Hands, id: int) -> bool:
	return lies(hands, id) and not hands.ball.thrown.has(id) and hands.ball.errands.is_empty()

func _rolls() -> void:
	for speed in [3.0, 6.0, 20.0]:
		var hands := Hands.new()
		var id := throw(hands, Vector2(0.5, 0.5), Vector2(speed, 0))
		until(hands, func(): return lies(hands, id))
		var wanted: float = {3.0: 2.05, 6.0: 8.18, 20.0: 9.6}[speed]
		check.yes(absf(place(hands, id).x - 0.5 - wanted) < 0.25 and place(hands, id).y == 0.5, "thrown at %d, it rolls about %.1f cells, found %.2f" % [speed, wanted, place(hands, id).x - 0.5])
		check.same(hands.layout.pieces[id].cell, Vector2i(place(hands, id).floor()), "and its cell is where it lies")
		check.same(hands.ball.thrown.keys(), [id], "and it waits for a dog")

func _bounces() -> void:
	for what in ["house", "straight", "water", "fence", "pond", "tree"]:
		var hands := Hands.new()
		for y in range(-4, 5):
			hands.layout.put(what, Vector2i(5, y), 1)
		var id := throw(hands, Vector2(0.5, 0.5), Vector2(6, 0.5))
		var furthest := [0.0]
		until(hands, func():
			furthest[0] = maxf(furthest[0], place(hands, id).x)
			return lies(hands, id))
		check.yes(furthest[0] > 3.5 and furthest[0] < 5.36 and place(hands, id).x < 4.5, "%s throws it back, at %.2f and %.2f" % [what, furthest[0], place(hands, id).x])
	var corner := Hands.new()
	for i in range(-4, 5):
		corner.layout.put("tree", Vector2i(5, i), 0)
		corner.layout.put("tree", Vector2i(i, 5), 0)
	var into := throw(corner, Vector2(2.5, 2.5), Vector2(4, 4))
	until(corner, func(): return lies(corner, into))
	check.yes(place(corner, into).x < 4.3 and place(corner, into).y < 4.3, "a corner throws it back, to %s" % place(corner, into))
	var hands := Hands.new()
	var cow := animal(hands, "cow", Vector2(5.5, 0.5))
	hands.layout.walkers[cow].rest = 100
	var id := throw(hands, Vector2(0.5, 0.5), Vector2(6, 0))
	var hops := [0.0]
	until(hands, func():
		hops[0] = maxf(hops[0], hands.layout.walkers[cow].jumps)
		return lies(hands, id))
	check.yes(hops[0] > 0 and place(hands, id).x < 5, "a cow hops and the ball comes back")

func _in_the_picture() -> void:
	var hands := Hands.new()
	hands.trains.seen_floor = func(): return [Rect2(0, 0, 10, 6), [Rect2(4, 0, 2, 2)]]
	for way in [Vector2(6, 2), Vector2(-5, 4), Vector2(1, -6), Vector2(6.4, 0), Vector2(0, 6.4)]:
		for from in [Vector2(1.5, 1.5), Vector2(8.5, 4.5)]:
			var id := throw(hands, from, way)
			var is_seen := [true]
			until(hands, func():
				is_seen[0] = is_seen[0] and Rect2(0, 0, 10, 6).has_point(place(hands, id)) and not Rect2(4, 0, 2, 2).has_point(place(hands, id))
				return lies(hands, id))
			check.yes(is_seen[0], "thrown from %s at %s, it stays where it is seen" % [from, way])

func _pushed() -> void:
	var hands := Hands.new()
	var id := hands.layout.put("ball", Vector2i(5, 0), 0)
	var cow := animal(hands, "cow", Vector2(2.5, 0.5))
	hands.layout.walkers[cow].rest = 100
	tick(hands)
	check.yes(hands.walkers.send(cow, Vector2(5.5, 0.5), 0.8), "a ball is in nobody's way")
	until(hands, func(): return place(hands, cow).x == 5.5, 12)
	check.yes(place(hands, cow).x == 5.5 and place(hands, id).distance_to(place(hands, cow)) > 0.25, "a cow walks on and pushes it aside")
	check.same(hands.ball.thrown, {}, "which is no throw")

func _on_a_road() -> void:
	var hands := Hands.new()
	for x in 20:
		hands.layout.put("street", Vector2i(x, 3), 0, hands.layout.pieces.size() + 1, 5)
	var id := hands.layout.put("ball", Vector2i(10, 3), 0)
	check.yes(hands.layout.is_on_road("ball", place(hands, id)), "a ball on a road")
	var taken := until(hands, func(): return not hands.layout.is_on_road("ball", place(hands, id)), 10)
	check.yes(taken > 3 and taken < 7, "is beside it after a while")

func _every_way() -> void:
	for kind in ["shepherd", "dog"]:
		for i in 16:
			var hands := Hands.new()
			var dog := animal(hands, kind, Vector2(3.5, 2.5))
			for cell in [Vector2i(-4, -3), Vector2i(7, 1), Vector2i(-2, 6), Vector2i(4, 7), Vector2i(1, -5)]:
				hands.layout.put("tree", cell, 0)
			var from := Vector2(1.5, 0.5)
			var id := throw(hands, from, Vector2.from_angle(i * TAU / 16) * 5)
			var was_far := [0.0]
			var had := [false]
			var hearts := [INF]
			var taken := until(hands, func():
				was_far[0] = maxf(was_far[0], place(hands, id).distance_to(from))
				had[0] = had[0] or hands.layout.walkers[id].carrier == dog
				hearts[0] = minf(hearts[0], hands.visits.heart)
				return is_back(hands, id))
			check.yes(taken < 25 and had[0] and was_far[0] > 1.5 and place(hands, id).distance_to(from) <= 1, "%s brings back a ball thrown to %d of 16: in %.1f s, from %.1f to %.2f cells" % [kind, i, taken, was_far[0], place(hands, id).distance_to(from)])
			check.same(hearts[0] < 1, kind == "shepherd", "a heart pops up over the shepherd alone")
			check.same(hands.layout.walkers[dog].bow, 0.0, "and the dog has got up")

func _only_put_down() -> void:
	var hands := Hands.new()
	var dog := animal(hands, "shepherd", Vector2(3.5, 2.5))
	hands.bring(1, "ball", Vector2(6.5, 2.5))
	for i in 30:
		tick(hands)
	hands.up(1, Vector2(6.5, 2.5))
	var id: int = of(hands, "ball")[0]
	check.same(place(hands, id), Vector2(6.5, 2.5), "a ball that is put down lies there")
	until(hands, func(): return false, 6)
	check.same([hands.ball.errands, hands.ball.thrown], [[] as Array[Ball.Errand], {}], "and nobody fetches it")
	# Another finger moves the floor below the one that holds it.
	hands.bring(1, "ball", Vector2(6.5, 4.5))
	for i in 20:
		hands.floor_moved(1, Vector2(6.5 + 0.1 * i, 4.5))
		tick(hands)
	hands.up(1, Vector2(8.4, 4.5))
	check.same(hands.ball.thrown, {}, "nor does a floor that moves below a finger throw it")
	check.same(hands.layout.walkers.has(dog), true, "the shepherd is still there")

func _who_goes() -> void:
	var hands := Hands.new()
	var shepherd := animal(hands, "shepherd", Vector2(-4.5, 2.5))
	var dog := animal(hands, "dog", Vector2(3.5, 2.5))
	throw(hands, Vector2(0.5, 0.5), Vector2(4, 0))
	until(hands, func(): return hands.ball.errands.size() > 0, 2)
	check.same(hands.ball.errands.map(func(errand): return errand.dog), [shepherd], "the shepherd is asked first, also if the other one is nearer")
	hands = Hands.new()
	for kind in ["cow", "sheep", "pig", "horse", "duck", "girl"]:
		animal(hands, kind, Vector2(1.5 + hands.layout.pieces.size() * 2, 3.5))
	var id := throw(hands, Vector2(0.5, 0.5), Vector2(4, 0))
	until(hands, func(): return false, 5)
	check.same([hands.ball.errands.size(), hands.ball.thrown.keys()], [0, [id]], "no other animal fetches, and the ball waits")
	dog = animal(hands, "dog", Vector2(3.5, 8.5))
	check.yes(until(hands, func(): return is_back(hands, id)) < 25, "until a dog comes onto the table")

func _ends_a_visit() -> void:
	var hands := Hands.new()
	var shepherd := animal(hands, "shepherd", Vector2(3.5, 2.5))
	animal(hands, "girl", Vector2(5.5, 2.5))
	check.yes(until(hands, func(): return hands.layout.walkers[shepherd].bow == 1, 20) < 20, "the shepherd visits the girl")
	var id := throw(hands, Vector2(0.5, 0.5), Vector2(0, 4))
	until(hands, func(): return hands.ball.errands.size() > 0, 1)
	tick(hands)
	check.same([hands.visits.partner, hands.ball.errands.size()], [null, 1], "she ends the visit for the ball")
	check.yes(until(hands, func(): return is_back(hands, id)) < 25, "and brings it")
	check.yes(until(hands, func(): return hands.visits.partner != null, 60) < 60, "later she visits again")

func _field(hands: Hands, is_open: bool) -> void:
	Fences.draw(hands, [Vector2(8.5, 3.5), Vector2(15.5, 3.5), Vector2(15.5, 8.5), Vector2(8.5, 8.5), Vector2(8.5, 3.5)])
	Fences.bring(hands, GATE)
	if is_open:
		_open(hands)

func _is_in(hands: Hands, id: int) -> bool:
	return FIELD.has_point(place(hands, id))

func _flock(hands: Hands) -> Array:
	return [Vector2(5.5, 2.5), Vector2(4.5, 6.5), Vector2(6.5, 9.5)].map(func(at): return animal(hands, "sheep", at))

func _open(hands: Hands) -> void:
	Fences.tap(hands, GATE)

func _with_the_sheep() -> void:
	for i in 4:
		var hands := Hands.new()
		_field(hands, false)
		animal(hands, "shepherd", Vector2(2.5, 4.5))
		var sheep := _flock(hands)
		until(hands, func(): return false, 2)
		var id := throw(hands, Vector2(1.5, 8.5), Vector2.from_angle(i * 1.5) * 4)
		_open(hands)
		var back := until(hands, func(): return not hands.ball.thrown.has(id), 30)
		check.yes(back < 25 and hands.herding.state <= hands.herding.ASKS, "ball and gate at once, %d: the ball comes back first" % i)
		check.yes(until(hands, func(): return sheep.all(func(one): return _is_in(hands, one)), 90) < 90, "and then all sheep are in the field")
		check.yes(of(hands, "ball") == [id] and place(hands, id).distance_to(Vector2(1.5, 8.5)) < 3, "and the ball is still there")

## A child that never stops must not keep the sheep outside.
func _again_and_again() -> void:
	for count in [1, 2]:
		var hands := Hands.new()
		_field(hands, false)
		animal(hands, "shepherd", Vector2(2.5, 4.5))
		var sheep := _flock(hands)
		until(hands, func(): return false, 2)
		var thrown := [1, 1]
		var balls := range(2).map(func(i): return throw(hands, Vector2(1.5, 8.5 - 7 * i), Vector2(-3, 0)) if i < count else 0)
		until(hands, func(): return hands.ball.errands.size() > 0, 5)
		_open(hands)
		var taken := until(hands, func():
			for i in count:
				if lies(hands, balls[i]) and not hands.ball.thrown.has(balls[i]):
					hands.erase(balls[i])
					balls[i] = throw(hands, Vector2(1.5, 8.5 - 7 * i), Vector2.from_angle(thrown[i]) * 3)
					thrown[i] += 1
			return sheep.all(func(one): return _is_in(hands, one)), 150)
		check.yes(taken < 150, "with %d balls that are thrown again and again, the sheep are in after %.0f s and %s throws" % [count, taken, thrown])
		check.yes(until(hands, func(): return balls.slice(0, count).all(func(id): return not hands.ball.thrown.has(id)), 60) < 60, "and then the balls come back")

func _while_she_herds() -> void:
	for has_other in [false, true]:
		var hands := Hands.new()
		_field(hands, true)
		var shepherd := animal(hands, "shepherd", Vector2(2.5, 4.5))
		var sheep := _flock(hands)
		if has_other:
			animal(hands, "dog", Vector2(-1.5, 8.5))
		check.yes(until(hands, func(): return hands.herding.state == hands.herding.DRIVES) < 30, "she herds")
		var id := throw(hands, Vector2(0.5, 10.5), Vector2(-3, 0))
		var who := {}
		var order := []
		until(hands, func():
			for errand in hands.ball.errands:
				who[errand.dog] = true
			if "in" not in order and sheep.all(func(one): return _is_in(hands, one)):
				order.append("in")
			if "back" not in order and not hands.ball.thrown.has(id):
				order.append("back")
			return order.size() == 2, 120)
		check.same(order, ["back", "in"] if has_other else ["in", "back"], "a ball while she herds, another dog %s" % has_other)
		check.same(who.has(shepherd), not has_other, "and the shepherd fetches it only if nobody else can")

func _while_she_asks() -> void:
	var hands := Hands.new()
	_field(hands, true)
	var shepherd := animal(hands, "shepherd", Vector2(2.5, 4.5))
	var sheep := _flock(hands)
	var id := hands.layout.put("ball", Vector2i(-2, 8), 0)
	check.yes(until(hands, func(): return hands.herding.state == hands.herding.ASKS) < 10, "she asks the sheep")
	hands.ball.thrown[id] = Vector2(1.5, 8.5)
	tick(hands)
	check.same([hands.ball.errands.map(func(errand): return errand.dog), hands.herding.state, hands.herding.members.size()], [[shepherd], hands.herding.RESTS, 0], "then the ball is first, and no sheep stands and waits")
	check.yes(until(hands, func(): return not hands.ball.thrown.has(id) and sheep.all(func(one): return _is_in(hands, one)), 120) < 120, "ball and sheep are done")

func _no_way() -> void:
	var hands := Hands.new()
	_field(hands, false)
	var shepherd := animal(hands, "shepherd", Vector2(2.5, 4.5))
	var id := throw(hands, Vector2(11.5, 6.5), Vector2(2.5, 0))
	check.yes(until(hands, func(): return hands.ball._blocked.size() > 0, 20) < 20, "no way leads to a ball behind a shut gate")
	check.same([hands.ball.errands.size(), hands.ball.thrown.keys()], [0, [id]], "so the shepherd does something else")
	var asked := [0]
	until(hands, func():
		asked[0] += hands.ball.errands.size()
		return false, 20)
	check.same(asked[0], 0, "and does not look again while the table is the same")
	_open(hands)
	check.yes(until(hands, func(): return not hands.ball.thrown.has(id)) < 25, "when the gate opens, she fetches it")
	check.yes(hands.layout.walkers.has(shepherd) and _is_in(hands, id), "and puts it down in the field")

func _gate_opens_soon() -> void:
	for after in [1, 5, 11]:
		var hands := Hands.new()
		_field(hands, false)
		animal(hands, "shepherd", Vector2(2.5, 4.5))
		var id := throw(hands, Vector2(11.5, 6.5), Vector2(2.5, 0))
		check.yes(until(hands, func(): return hands.ball._blocked.size() > 0, 20) < 4, "she soon sees that no way leads into a small field")
		until(hands, func(): return false, after)
		_open(hands)
		check.yes(until(hands, func(): return is_back(hands, id)) < 30, "a gate that opens %d seconds after she gave up is enough" % after)

## This field is so large that she has to look for a way.
func _gate_opens_while_she_looks() -> void:
	var hands := Hands.new()
	Fences.draw(hands, [Vector2(8.5, -4.5), Vector2(24.5, -4.5), Vector2(24.5, 9.5), Vector2(8.5, 9.5), Vector2(8.5, -4.5)])
	Fences.bring(hands, GATE)
	animal(hands, "shepherd", Vector2(5.5, 6.5))
	var id := throw(hands, Vector2(12.5, 6.5), Vector2(2.5, 0))
	check.yes(until(hands, func(): return hands.ball.errands.any(func(errand): return errand.search != null and errand.search._closed.size() > 60), 20) < 20, "she looks for a way into a large field")
	_open(hands)
	check.yes(until(hands, func(): return is_back(hands, id), 90) < 60, "a gate that opens meanwhile is not forgotten")

func _many_without_a_way() -> void:
	var hands := Hands.new()
	_field(hands, false)
	var shepherd := animal(hands, "shepherd", Vector2(2.5, 4.5))
	animal(hands, "cow", Vector2(5.5, 10.5))
	for cell in [Vector2i(10, 5), Vector2i(12, 5), Vector2i(10, 7), Vector2i(13, 7)]:
		var id := hands.layout.put("ball", cell, 0)
		hands.ball.thrown[id] = Vector2(3.5, 4.5)
	var busy := 0
	var way := 0.0
	for i in 120 * 60:
		if i % (15 * 60) == 0:
			hands.layout.put("tree", Vector2i(-10, i / (15 * 60)), 0)
		var at := place(hands, shepherd)
		tick(hands)
		way += at.distance_to(place(hands, shepherd))
		busy += int(not hands.ball.errands.is_empty())
	check.yes(busy < 360 and way > 10, "with four balls where no way leads, the shepherd goes on with her day, busy in %d of 7200 frames, and walks %.1f cells" % [busy, way])

func _let_go(places: Array) -> bool:
	var hands := Hands.new()
	hands.bring(1, "ball", places[0])
	for at in places:
		hands.move(1, at)
		tick(hands)
	hands.up(1, places[-1])
	return not hands.ball.thrown.is_empty()

func _still_before_it_lifts() -> void:
	var quick := range(20).map(func(i): return Vector2(i * 4.0 / 60, 0.5))
	for still in [0, 2, 5, 8]:
		check.same(_let_go(quick + range(still).map(func(_i): return quick[-1])), still < 8, "whether a quick finger throws that is still for %d frames before it lifts" % still)
	# Board can report a finger in every second frame only.
	check.same(_let_go(range(40).map(func(i): return Vector2(i / 2 * 2 * 1.6 / 60, 0.5))), false, "a slow finger that is seen in every second frame puts the ball down")
	# Five cells in 0.6 seconds, as a hand moves that wants to stop there.
	var gentle := range(37).map(func(i): return Vector2(5 * (10 * (i / 36.0) ** 3 - 15 * (i / 36.0) ** 4 + 6 * (i / 36.0) ** 5), 0.5))
	for still in [0, 2, 5]:
		check.same(_let_go(gentle + range(still).map(func(_i): return gentle[-1])), false, "a hand that slows down puts it down, also if it lifts after %d frames" % still)

## Thrown out of a field whose gate is open, and into it.
func _a_field() -> void:
	for from in [Vector2(6.5, 6.5), Vector2(10.5, 6.5)]:
		var hands := Hands.new()
		_field(hands, true)
		animal(hands, "shepherd", Vector2(4.5, 2.5))
		var id := throw(hands, from, Vector2(4, 0) if from.x < 8 else Vector2(-4, 0))
		until(hands, func(): return lies(hands, id))
		check.same(_is_in(hands, id), from.x < 8, "it rolls through the gate")
		check.yes(until(hands, func(): return is_back(hands, id)) < 25 and place(hands, id).distance_to(from) <= 1, "and comes back through it")

func _place_is_built_over() -> void:
	var hands := Hands.new()
	animal(hands, "shepherd", Vector2(4.5, 2.5))
	var id := throw(hands, Vector2(1.5, 0.5), Vector2(5, 0))
	until(hands, func(): return hands.layout.walkers[id].carrier != 0)
	for x in range(-2, 4):
		for y in range(-2, 4):
			hands.layout.put("tree", Vector2i(x, y), 0)
	check.yes(until(hands, func(): return is_back(hands, id)) < 30, "she puts it down elsewhere if the place has gone")
	check.yes(hands.layout.is_open("ball", place(hands, id)), "where it has room")

func _two_balls() -> void:
	var hands := Hands.new()
	animal(hands, "shepherd", Vector2(4.5, 2.5))
	animal(hands, "dog", Vector2(-4.5, 2.5))
	var first := throw(hands, Vector2(0.5, 0.5), Vector2(4, 0))
	var second := throw(hands, Vector2(0.5, 6.5), Vector2(-4, 0))
	until(hands, func(): return hands.ball.errands.size() == 2, 2)
	check.same(hands.ball.errands.size(), 2, "two dogs for two balls")
	check.yes(until(hands, func(): return is_back(hands, first) and is_back(hands, second)) < 25, "both come back")
	check.yes(place(hands, first).distance_to(Vector2(0.5, 0.5)) <= 1 and place(hands, second).distance_to(Vector2(0.5, 6.5)) <= 1, "each to its own place")

func _heads(hands: Hands) -> Dictionary:
	var found := {}
	for piece in hands.layout.pieces.values() + hands.held.values().map(func(it): return it.piece):
		found[piece.kind] = found.get(piece.kind, 0) + 1
	for train in hands.trains.all + hands.trains.loose:
		for load in train.loads.values():
			found[load.kind] = found.get(load.kind, 0) + 1
	return found

func _saved_at_any_time() -> void:
	var hands := Hands.new()
	animal(hands, "shepherd", Vector2(4.5, 2.5))
	animal(hands, "cow", Vector2(6.5, 6.5))
	var id := throw(hands, Vector2(1.5, 0.5), Vector2(4, 1))
	var carried := 0
	var states := {}
	while not is_back(hands, id) and states.size() < 2000:
		states[states.size()] = true
		if states.size() % 20 == 0:
			carried += int(hands.layout.walkers[id].carrier != 0)
			var again := Saved.from_text(Saved.to_text(hands))
			if _heads(again) != {"shepherd": 1, "cow": 1, "ball": 1}:
				check.same(_heads(again), {"shepherd": 1, "cow": 1, "ball": 1}, "after %d frames all are in the file" % states.size())
				break
			until(again, func(): return false, 1)
			var ball: int = of(again, "ball")[0]
			if not again.layout.is_open("ball", place(again, ball)) or again.layout.walkers[ball].carrier or place(again, ball).distance_to(place(hands, id)) > 1.2:
				check.yes(false, "after %d frames it lies at %s in a table that opens, and was at %s" % [states.size(), place(again, ball), place(hands, id)])
				break
		tick(hands)
	check.yes(carried > 3, "a table was saved with the ball in her mouth")
	hands.erase(id)
	id = throw(hands, Vector2(1.5, 0.5), Vector2(4, 1))
	until(hands, func(): return hands.layout.walkers[id].carrier != 0)
	var before := Saved.to_text(hands)
	hands.clear()
	tick(hands)
	check.same([_heads(hands), hands.ball.busy(), hands.ball.errands.size()], [{}, [], 0], "a table that is cleared while she brings the ball is empty")
	check.same(_heads(Saved.from_text(before)), {"shepherd": 1, "cow": 1, "ball": 1}, "and the one from before has all of them")
	animal(hands, "shepherd", Vector2(4.5, 2.5))
	id = throw(hands, Vector2(1.5, 0.5), Vector2(4, 1))
	check.yes(until(hands, func(): return is_back(hands, id)) < 30, "on the empty one she brings the next ball")

func _taken_from_her() -> void:
	for how in ["ball", "dog", "erase", "erase ball", "train"]:
		var hands := Hands.new()
		var shepherd := animal(hands, "shepherd", Vector2(4.5, 2.5))
		var id := throw(hands, Vector2(1.5, 0.5), Vector2(5, 0))
		until(hands, func(): return hands.layout.walkers[id].carrier == shepherd and hands.layout.walkers[id].jumps == 0)
		var at := place(hands, id)
		var who := id if how.ends_with("ball") else shepherd
		match how:
			"ball", "dog":
				hands._pick_up(1, who, place(hands, who))
			"erase", "erase ball":
				hands.erase(who)
			"train":
				hands.layout.leave(shepherd)
		until(hands, func(): return false, 1)
		check.same(hands.ball.errands.size(), 0, "%s: she does not go on" % how)
		if how.ends_with("ball"):
			check.same([of(hands, "ball").size(), hands.layout.walkers.has(shepherd)], [0, true], "%s: only the ball has gone" % how)
			if how == "ball":
				hands.cancel(1)
			else:
				hands.take_back()
			tick(hands)
			check.same(of(hands, "ball").size(), 1, "%s: and it comes back" % how)
		else:
			check.yes(lies(hands, id) and place(hands, id).distance_to(at) < 0.6, "%s: it falls down there" % how)

## She comes to a hand that lies where the ball was thrown.
func _finger_beside() -> void:
	var hands := Hands.new()
	animal(hands, "shepherd", Vector2(4.5, 2.5))
	var id := throw(hands, Vector2(1.5, 0.5), Vector2(5, 0))
	for i in 1500:
		if is_back(hands, id):
			break
		tick(hands, [Vector2(1.5, 0.5)])
	check.yes(is_back(hands, id) and place(hands, id).distance_to(Vector2(1.5, 0.5)) <= 1, "a finger that stays there does not stop her")

func _woofs() -> void:
	var hands := Hands.new()
	animal(hands, "shepherd", Vector2(4.5, 2.5))
	var id := throw(hands, Vector2(1.5, 0.5), Vector2(6, 0))
	until(hands, func(): return hands.layout.walkers[id].carrier != 0)
	hands.woofs._rest = 0.05
	var silent := until(hands, func(): return hands.woofs.count > 0, 20)
	check.yes(hands.layout.walkers[id].carrier == 0 and silent > 0.5 and silent < 15, "she does not woof with the ball in her mouth, but after it")

func _crane() -> void:
	for is_thrown in [false, true]:
		var hands := Hands.new()
		for x in range(0, 30):
			if x not in [10, 11, 12]:
				hands.layout.put("straight", Vector2i(x, 5), 0)
		hands.layout.put("crane", Vector2i(10, 5), 0)
		var like := Trains.Train.new()
		like.kinds.assign([Trains.Stock.FLAT, Trains.Stock.FLAT])
		var train := hands.trains.landing(Vector2(4, 5.5), like)
		train.color = 1
		hands.trains.add(train)
		var id := hands.layout.put("ball", Vector2i(11, 3), 0)
		if is_thrown:
			hands.ball.thrown[id] = place(hands, id)
		train.goes = true
		var taken := until(hands, func(): return train.loads.values().any(func(load): return load.kind == "ball"), 60)
		check.same(taken < 60, not is_thrown, "a crane puts a ball on a flat wagon, but not one for which a dog will come, thrown %s" % is_thrown)
		check.same(_heads(hands), {"straight": 27, "crane": 1, "ball": 1}, "and there is still one")

## In the largest size, she reaches over a shut gate with the ball.
func _falls_into_a_gate() -> void:
	Sizes.show("big")
	var hands := Hands.new()
	_field(hands, false)
	var shepherd := animal(hands, "shepherd", Vector2(5.5, 6.5))
	var id := hands.layout.put("ball", Vector2i(4, 6), 0)
	hands.ball.thrown[id] = Vector2(3.5, 6.5)
	until(hands, func(): return hands.layout.walkers[id].carrier != 0 and hands.layout.walkers[id].jumps == 0)
	hands.layout.stand(shepherd, Vector2(8.01, 6.5), 0)
	hands.ball.errands[0].it = hands.layout.walkers[shepherd]
	hands.ball._carry(hands.ball.errands[0], hands.layout.walkers[id])
	check.yes(not hands.layout.is_open("ball", place(hands, id)), "the ball is in the gate")
	hands.layout.leave(shepherd)
	until(hands, func(): return false, 1)
	check.yes(lies(hands, id) and hands.layout.is_open("ball", place(hands, id)), "it falls down beside the gate")
	Sizes.show(Sizes.USUAL)

## How many cells all searches have tried.
static func _tried(hands: Hands, known: Dictionary) -> int:
	var now := {}
	var all: Array = hands.ball.errands.map(func(errand): return errand.search) + hands.herding.members.map(func(one): return one.search) + [hands.herding._search]
	for search in all.filter(func(search): return search != null):
		now[search] = search._closed.size()
	var found := 0
	for search in now:
		found += now[search] - known.get(search, 0)
	known.clear()
	known.merge(now)
	return found

## Two dogs look for balls while the sheep look for their ways. In each frame the herding alone tries six cells at most.
func _cost() -> void:
	var hands := Hands.new()
	_field(hands, true)
	# She has a long way around the trees.
	for x in range(-8, 8):
		hands.layout.put("tree", Vector2i(x, 0), 0)
	animal(hands, "shepherd", Vector2(0.5, -3.5))
	animal(hands, "dog", Vector2(-1.5, 8.5))
	_flock(hands)
	var most := [0]
	var together := [0]
	var known := {}
	var id := hands.layout.put("ball", Vector2i(3, 11), 0)
	until(hands, func():
		_tried(hands, known)
		return hands.herding.state == hands.herding.RUNS and hands.herding._search != null)
	hands.ball.thrown[id] = Vector2(-4.5, 10.5)
	until(hands, func():
		most[0] = maxi(most[0], _tried(hands, known))
		together[0] += int(hands.herding.is_searching() and hands.ball.errands.any(func(errand): return errand.search != null))
		return false, 4)
	check.yes(until(hands, func(): return is_back(hands, id)) < 30, "the other dog fetches it meanwhile")
	check.yes(together[0] > 0 and most[0] > 0 and most[0] <= 6, "no frame tries more than six cells, found %d, with both at work in %d" % [most[0], together[0]])

func _by_chance() -> void:
	var hands := Hands.new()
	_field(hands, true)
	hands.trains.seen_floor = func(): return [Rect2(-6, -4, 26, 16), [Rect2(-6, 0, 1.2, 8)]]
	for cell in [Vector2i(2, -2), Vector2i(-3, 7), Vector2i(5, 9), Vector2i(17, 2)]:
		hands.layout.put("tree", cell, 0)
	for x in range(-5, 19):
		hands.layout.put("street", Vector2i(x, 11), 0, hands.layout._last_id + 1, 5)
	hands.layout.put("car", Vector2i(0, 11), 0)
	animal(hands, "shepherd", Vector2(2.5, 4.5))
	animal(hands, "dog", Vector2(0.5, 1.5))
	for at in [Vector2(5.5, 2.5), Vector2(4.5, 6.5)]:
		animal(hands, "sheep", at)
	animal(hands, "girl", Vector2(-1.5, 3.5))
	animal(hands, "cow", Vector2(12.5, 5.5))
	hands.bring(3, "ball", Vector2(1.5, 1.5))
	hands.up(3, Vector2(1.5, 1.5))
	hands.bring(3, "ball", Vector2(3.5, 1.5))
	hands.up(3, Vector2(3.5, 1.5))
	var wanted := _heads(hands)
	var brought := 0
	for i in 200:
		var balls := of(hands, "ball")
		var id: int = balls[randi() % 2]
		var from: Vector2 = [place(hands, id), place(hands, of(hands, "shepherd")[0]), Vector2(randf_range(-4, 18), randf_range(-3, 10))][randi() % 3]
		if not hands.held:
			hands._pick_up(9, id, place(hands, id))
			for step in 10:
				hands.move(9, from + Vector2.from_angle(i) * step * 0.08)
				tick(hands)
				_look_over(hands, wanted)
			hands.up(9, from + Vector2.from_angle(i) * 0.72)
		match randi() % 6:
			0:
				var who: int = of(hands, ["shepherd", "dog"][i % 2])[0]
				hands._pick_up(8, who, place(hands, who))
				until(hands, func(): return false, 0.3)
				hands.move(8, Vector2(randf_range(-3, 7), randf_range(-3, 9)))
				hands.up(8, hands.held[8].at)
			1:
				_open(hands)
			2:
				hands.erase(of(hands, "ball")[0])
				hands.take_back()
			3:
				hands = Saved.from_text(Saved.to_text(hands))
				hands.trains.seen_floor = func(): return [Rect2(-6, -4, 26, 16), [Rect2(-6, 0, 1.2, 8)]]
		var was := hands.ball.thrown.size()
		for step in randi_range(20, 700):
			tick(hands)
			_look_over(hands, wanted)
		brought += maxi(0, was - hands.ball.thrown.size())
	check.same(wrong, {}, "200 throws by chance")
	check.yes(brought > 40, "after which a dog brought back %d" % brought)

func _look_over(hands: Hands, wanted: Dictionary) -> void:
	if _heads(hands) != wanted:
		wrong["heads %s" % _heads(hands)] = true
	for id in of(hands, "ball"):
		var it: Layout.Walker = hands.layout.walkers[id]
		if it.jumps > 0:
			continue
		if not it.carrier and not hands.layout.is_open("ball", it.at):
			wrong["a ball in something"] = true
		if it.carrier and (not hands.layout.walkers.has(it.carrier) or hands.layout.walkers[it.carrier].at.distance_to(it.at) > 0.6):
			wrong["a ball in no mouth"] = true
	for errand in hands.ball.errands:
		if errand.left < -4:
			wrong["a fetch without an end"] = true

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _touches() -> void:
	var layout: Layout = main.hands.layout
	main.view.camera.look_at_floor(Vector2(6, 5), 104)
	var shepherd := animal(main.hands, "shepherd", Vector2(8.5, 3.5))
	_frame()
	var from := Fixture.slot(main.drawers, "ball")
	var to: Vector2 = main.view.camera.ground_to_screen(Vector2(5.5, 6.5))
	_frame([[1, 1, from.x, from.y]])
	_frame([[1, 2, from.x + 200, from.y]])
	Fixture.shut(main.drawers)
	for i in 12:
		var at := to + Vector2(i - 12, 0) * 8
		_frame([[1, 2, at.x, at.y]])
	_frame([[1, 3, to.x, to.y]])
	check.same([of(main.hands, "ball").size(), main.hands.ball.thrown.size()], [1, 1], "a finger throws a ball out of the drawer")
	var id: int = of(main.hands, "ball")[0]
	for i in 1500:
		_frame()
		if is_back(main.hands, id):
			break
	check.yes(is_back(main.hands, id) and place(main.hands, id).distance_to(Vector2(5.5, 6.5)) <= 1.1, "and the shepherd brings it back")
	var at: Vector2 = main.view.camera.ground_to_screen(place(main.hands, id))
	_frame([[2, 1, at.x, at.y]])
	for i in 60:
		_frame([[2, 2, at.x + minf(i, 20) * 8, at.y]])
	_frame([[2, 3, at.x + 160, at.y]])
	check.same([main.hands.ball.thrown.size(), of(main.hands, "ball").size()], [0, 1], "a finger that stops before it lifts puts it down")
	check.yes(layout.walkers.has(shepherd), "the shepherd is there")

## On a bare table, a finger moves a ball that lies there by so many pixels in each frame, and lifts. Returns whether that throws it, and how
## far it then is.
func _push(pixels: float, frames: int) -> Array:
	main.hands.clear()
	main.view.camera.look_at_floor(Vector2(6, 5), 104)
	var id := animal(main.hands, "ball", Vector2(5.5, 6.5))
	_frame()
	var at: Vector2 = main.view.camera.ground_to_screen(Vector2(5.5, 6.5))
	_frame([[3, 1, at.x, at.y]])
	for i in frames:
		at.x += pixels
		_frame([[3, 2, at.x, at.y]])
	_frame([[3, 3, at.x, at.y]])
	id = of(main.hands, "ball")[0]
	var is_thrown: bool = main.hands.ball.thrown.has(id)
	for i in 300:
		_frame()
	return [is_thrown, place(main.hands, id).x - 5.5]

func _slow_push() -> void:
	for push in [[1, 38], [1, 42], [1.2, 32], [2, 20]]:
		var found := _push(push[0], push[1])
		check.yes(not found[0] and found[1] < 0.9, "a push of %d frames with %.1f pixels in each puts the ball down, thrown %s, %.2f cells away" % [push[1], push[0], found[0], found[1]])
	for push in [[20, 4], [20, 10], [20, 16], [6, 13]]:
		var found := _push(push[0], push[1])
		check.yes(found[0] and found[1] > 2, "a quick one of %d frames with %d pixels in each throws it, %.2f cells away" % [push[1], push[0], found[1]])

## The hook that a finger leads comes to rest right behind the head of a dog that brings a ball.
func _hook_takes_the_dog() -> void:
	main.hands.clear()
	var hands: Hands = main.hands
	hands.layout.put("crane", Vector2i(5, 5), 0)
	var dog := animal(hands, "dog", Vector2(3.5, 2.5))
	var id := animal(hands, "ball", Vector2(5.1, 2.5))
	hands.ball.thrown[id] = Vector2(10.5, 2.5)
	_frame()
	var crane: RefCounted = hands.cranes.all.values()[0]
	hands.down(1, crane.at - Layout.lean * crane.up)
	hands.move(1, Vector2(6.5, 2.5))
	for i in 600:
		_frame()
		if hands.layout.walkers[id].carrier == dog and hands.layout.walkers[id].jumps == 0:
			break
	crane.at = place(hands, dog)
	crane.rests = Feel.HOOK_RESTS
	_frame()
	check.yes(hands.held.has(1) and hands.held[1].piece.kind == "dog", "the hook takes it")
	check.same([hands.layout.walkers.has(dog), View._ball_pose(hands, id).origin.x > 3], [false, true], "and the ball is drawn in that very frame")
	_frame()
	check.same([hands.layout.walkers[id].carrier, hands.ball.errands.size()], [0, 0], "then it falls down")
	hands.cancel(1)
	check.same([of(hands, "dog").size(), of(hands, "ball").size()], [1, 1], "and both are still there")

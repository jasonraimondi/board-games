extends SceneTree

## The merry-go-round: who rides, what fingers do with it, and that nobody is ever missing. All is judged by where things are.

const Carousel := preload("res://carousel.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const FRAME := 16
const BEGAN := 1
const MOVED := 2
const ENDED := 3
## The middle of the merry-go-round in most tests.
const MIDDLE := Vector2(6, 5)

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
	_a_ride()
	_more_than_seats()
	_who_goes()
	_busy_ones()
	_left_alone()
	_no_way()
	_built_in()
	_saved_at_any_time()
	_cleared()
	_it_goes_away()
	_taken_off()
	_spins()
	_together()
	_slow_and_short()
	_spun_without_end()
	_directions()
	_round_from_anywhere()
	_floor_moves()
	_goes_on_from_there()
	_cost()
	_searches_take_turns()
	_by_chance()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://carousel-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_touches()
	_first_goes_inward()
	_follows_a_train()
	_shown_while_riding()
	_drawn()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Carousel")

static func tick(hands: Hands, pointers := [], step := STEP) -> void:
	hands.trains.advance(step)
	hands.rescue.advance(step, pointers)
	hands.walkers.advance(step, pointers)
	hands.measure(step)
	hands.ball.advance(step, hands.waiting())
	hands.carousel.advance(step, hands.waiting())
	hands.visits.advance(step)
	hands.herding.advance(step, hands.waiting())
	hands.feeding.advance(step, hands.waiting())
	hands.riders.advance(step, hands.waiting(), hands.touched_places())
	hands.work_cranes(step)
	hands.cars.advance(step, hands.waiting())
	hands.boats.advance(step, hands.waiting())
	hands.woofs.advance(step)

## The seconds until this is so, or INF.
static func until(hands: Hands, done: Callable, most := 60.0) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		tick(hands)
	return INF

static func stand(hands: Hands, kind: String, at: Vector2) -> int:
	var id := hands.layout.put(kind, Vector2i(at.floor()), 0)
	hands.layout.stand(id, at, 0)
	return id

## Around MIDDLE, unless another cell is given.
static func put(hands: Hands, cell := Vector2i(5, 4)) -> int:
	return hands.layout.put("carousel", cell, 0)

static func riding(hands: Hands) -> Array:
	return hands.layout.walkers.keys().filter(func(id): return hands.layout.walkers[id].carrier != 0)

static func speed(hands: Hands, id: int) -> float:
	return hands.carousel.all[id].speed

static func heads(hands: Hands) -> Dictionary:
	var found := {}
	for piece in hands.layout.pieces.values() + hands.held.values().map(func(it): return it.piece):
		found[piece.kind] = found.get(piece.kind, 0) + 1
	for train in hands.trains.all + hands.trains.loose:
		for load in train.loads.values():
			found[load.kind] = found.get(load.kind, 0) + 1
	return found

## On the floor, where that one has room.
static func is_down(hands: Hands, id: int) -> bool:
	var it: Layout.Walker = hands.layout.walkers[id]
	return it.carrier == 0 and hands.layout.is_open(hands.layout.pieces[id].kind, it.at)

## A table on which two ride.
func _two_ride() -> Array:
	var hands := Hands.new()
	var id := put(hands)
	var girl := stand(hands, "girl", Vector2(3.5, 4.5))
	var boy := stand(hands, "boy", Vector2(8.5, 6.5))
	until(hands, func(): return riding(hands).size() == 2 and riding(hands).all(func(who): return hands.layout.walkers[who].jumps == 0))
	return [hands, id, girl, boy]

func _a_ride() -> void:
	var hands := Hands.new()
	var id := put(hands)
	var girl := stand(hands, "girl", Vector2(2.5, 3.5))
	stand(hands, "cow", Vector2(8.5, 8.5))
	stand(hands, "farmer", Vector2(8.5, 3.5))
	check.yes(until(hands, func(): return hands.layout.walkers[girl].carrier == id, 15) < 15, "a girl nearby comes and gets on")
	var turned := 0.0
	var before: float = hands.carousel.angles[id]
	var highest := 0.0
	var lowest := 1.0
	var off := 0.0
	while hands.layout.walkers[girl].carrier and off < 60:
		tick(hands)
		off += STEP
		turned += angle_difference(before, hands.carousel.angles[id])
		before = hands.carousel.angles[id]
		var it: Layout.Walker = hands.layout.walkers[girl]
		if it.carrier and it.jumps == 0:
			highest = maxf(highest, it.up)
			lowest = minf(lowest, it.up)
			if absf(it.at.distance_to(MIDDLE) - 0.63) > 0.001:
				wrong["not on a pony"] = true
	check.yes(off > 13 and off < 25, "she rides for 14 to 24 seconds, found %.1f" % off)
	check.yes(turned > TAU * 1.5 and turned < TAU * 4, "and goes round some times meanwhile, found %.1f" % (turned / TAU))
	check.yes(lowest > 0.25 and lowest < 0.35 and highest - lowest > 0.07, "up and down, from %.2f to %.2f" % [lowest, highest])
	check.same([wrong, riding(hands)], [{}, []], "on a pony all the time, and no cow or farmer rides")
	until(hands, func(): return false, 0.5)
	check.yes(is_down(hands, girl) and hands.layout.walkers[girl].at.distance_to(MIDDLE) < 2.5 and hands.layout.walkers[girl].up == 0, "then she stands on free floor beside it")
	check.yes(until(hands, func(): return speed(hands, id) == 0, 3) < 3, "and it stops")
	check.yes(until(hands, func(): return riding(hands) == [girl]) > 10, "she does not ride again at once")
	wrong.clear()

func _more_than_seats() -> void:
	var hands := Hands.new()
	put(hands)
	for at in [Vector2(2.5, 2.5), Vector2(2.5, 4.5), Vector2(2.5, 6.5), Vector2(9.5, 2.5), Vector2(9.5, 4.5), Vector2(9.5, 6.5), Vector2(5.5, 8.5), Vector2(7.5, 8.5), Vector2(5.5, 1.5)]:
		stand(hands, "traveler", at)
	var most := 0
	for i in 6000:
		tick(hands)
		var on := riding(hands)
		most = maxi(most, on.size())
		for who in on:
			if on.any(func(other): return other != who and hands.layout.walkers[other].at.distance_to(hands.layout.walkers[who].at) < 0.5):
				wrong["two on a pony"] = true
	check.same([most >= 5 and most <= 6, wrong, heads(hands)], [true, {}, {"carousel": 1, "traveler": 9}], "of nine people at most six ride, each on a pony of their own, found %d" % most)

func _who_goes() -> void:
	var hands := Hands.new()
	put(hands)
	stand(hands, "girl", Vector2(18.5, 4.5))
	check.same(until(hands, func(): return riding(hands).size() > 0, 15), INF, "nobody comes from far away")

## The shepherd visits a girl, and a boy waits for a train.
func _busy_ones() -> void:
	var hands := Hands.new()
	stand(hands, "shepherd", Vector2(4.5, 2.5))
	var girl := stand(hands, "girl", Vector2(2.5, 2.5))
	until(hands, func(): return hands.visits.partner != null and hands.visits._state == hands.visits.BOWS)
	put(hands)
	var is_visited := func(): return hands.visits.partner == hands.layout.walkers[girl]
	check.yes(is_visited.call(), "the shepherd visits a girl")
	var left_early := false
	while is_visited.call():
		tick(hands)
		left_early = left_early or hands.carousel._guests.has(girl)
	check.yes(not left_early and hands.visits.heart < 5, "the girl stays until the end of the visit")
	check.yes(until(hands, func(): return riding(hands) == [girl], 20) < 20, "and then she rides")
	hands = Hands.new()
	for x in 30:
		if x not in [10, 11, 12]:
			hands.layout.put("straight", Vector2i(x, 9), 0)
	hands.layout.put("station", Vector2i(10, 9), 0)
	var boy := stand(hands, "boy", Vector2(10.5, 6.5))
	var train := hands.trains.landing(Vector2(3, 9.5))
	train.color = 1
	train.engine = Trains.Stock.STEAM
	train.kinds.assign([Trains.Stock.COACH])
	train.wagons = 1
	hands.trains.add(train)
	train.goes = true
	until(hands, func(): return hands.riders.is_going(boy), 5)
	check.yes(hands.riders.is_going(boy), "a boy goes to a train")
	put(hands, Vector2i(8, 5))
	var asked := false
	while hands.riders.is_going(boy):
		tick(hands)
		asked = asked or hands.carousel._guests.has(boy)
	check.yes(not asked and not hands.layout.walkers.has(boy), "he gets on the train and not on a pony")

## A table with a station below the merry-go-round and a train that comes there again and again.
static func _put_station(hands: Hands) -> void:
	for x in range(-6, 24):
		if x not in [6, 7, 8]:
			hands.layout.put("straight", Vector2i(x, 9), 0)
	hands.layout.put("station", Vector2i(6, 9), 0)
	var train := hands.trains.landing(Vector2(-3, 9.5))
	train.color = 1
	train.engine = Trains.Stock.STEAM
	train.kinds.assign([Trains.Stock.COACH, Trains.Stock.COACH])
	train.wagons = 2
	hands.trains.add(train)
	train.goes = true

## Neither the shepherd nor a train takes anybody who rides or is on the way.
func _left_alone() -> void:
	var at_station := _two_ride()
	_put_station(at_station[0])
	var both := 0
	var called := false
	for i in 1200:
		tick(at_station[0])
		for id in [at_station[2], at_station[3]]:
			if at_station[0].walkers.rides.has(id):
				both += 1
				called = called or at_station[0].riders.is_going(id)
	check.same([both > 500, called], [true, false], "a train calls nobody who rides or is on the way to a pony")
	check.yes(until(at_station[0], func(): return at_station[0].riders.is_going(at_station[2]) or at_station[0].riders.is_going(at_station[3]), 60) < 60, "but one of them after the ride")
	var all := _two_ride()
	var hands: Hands = all[0]
	stand(hands, "shepherd", Vector2(3.5, 6.5))
	var met := [false]
	until(hands, func():
		met[0] = met[0] or hands.visits.partner and hands.visits.partner.carrier
		return riding(hands).is_empty(), 40)
	check.yes(not met[0], "the shepherd visits nobody on a pony")
	check.yes(until(hands, func(): return hands.visits.partner != null, 20) < 20, "but both of them after the ride")

func _no_way() -> void:
	var hands := Hands.new()
	var id := put(hands)
	for x in range(3, 9):
		for y in range(2, 8):
			if x in [3, 8] or y in [2, 7]:
				hands.layout.put("tree", Vector2i(x, y), 0)
	var girl := stand(hands, "girl", Vector2(1.5, 4.5))
	check.same(until(hands, func(): return riding(hands).size() > 0, 20), INF, "nobody comes through a wall of trees")
	check.yes(is_down(hands, girl), "she walks around as before")
	hands.layout.take(hands.layout.owner_of(Vector2i(3, 4)))
	check.yes(until(hands, func(): return hands.layout.walkers[girl].carrier == id, 30) < 30, "and comes once there is a gap")
	hands = Hands.new()
	put(hands)
	for x in range(4, 8):
		for y in range(3, 7):
			if x in [4, 7] or y in [3, 6]:
				hands.layout.put("fence", Vector2i(x, y), 0, hands.layout._last_id + 1, {Vector2i(4, 3): 3, Vector2i(7, 3): 6, Vector2i(7, 6): 12, Vector2i(4, 6): 9}.get(Vector2i(x, y), 5 if y in [3, 6] else 10))
	stand(hands, "girl", Vector2(2.5, 4.5))
	check.same(until(hands, func(): return riding(hands).size() > 0, 20), INF, "nor does anybody hop over a fence")

func _built_in() -> void:
	var all := _two_ride()
	var hands: Hands = all[0]
	for x in range(4, 8):
		for y in range(3, 7):
			if x in [4, 7] or y in [3, 6]:
				hands.layout.put("tree", Vector2i(x, y), 0)
	until(hands, func(): return false, 40)
	check.same(riding(hands).size(), 2, "with trees all around, both ride on")
	hands.layout.take(hands.layout.owner_of(Vector2i(7, 4)))
	check.yes(until(hands, func(): return riding(hands).size() == 1, 10) < 10, "and one gets off where a place is free")
	check.yes(until(hands, func(): return riding(hands).is_empty(), 30) < 30, "then the other")
	check.yes(is_down(hands, all[2]) and is_down(hands, all[3]), "both on free floor")

func _saved_at_any_time() -> void:
	var hands := Hands.new()
	put(hands)
	stand(hands, "girl", Vector2(3.5, 4.5))
	stand(hands, "red_haired_girl", Vector2(8.5, 6.5))
	stand(hands, "boy", Vector2(6.5, 8.5))
	var wanted := {"carousel": 1, "girl": 1, "red_haired_girl": 1, "boy": 1}
	var with_riders := 0
	var in_the_air := 0
	for i in 2400:
		tick(hands)
		if i % 12:
			continue
		var on := riding(hands)
		with_riders += int(on.size() > 0)
		in_the_air += int(hands.layout.walkers.values().any(func(it): return it.jumps > 0))
		var again := Saved.from_text(Saved.to_text(hands))
		if heads(again) != wanted:
			check.same(heads(again), wanted, "after %d frames all are in the file" % i)
			break
		until(again, func(): return false, 0.5)
		if heads(again) != wanted or not again.layout.walkers.keys().all(func(id): return is_down(again, id) or again.layout.walkers[id].carrier):
			check.yes(false, "after %d frames all have room in a table that opens" % i)
			break
	check.yes(with_riders > 50 and in_the_air > 3, "tables were saved with people on ponies and in the middle of a hop, found %d and %d" % [with_riders, in_the_air])

func _cleared() -> void:
	var all := _two_ride()
	var hands: Hands = all[0]
	var before := Saved.to_text(hands)
	hands.clear()
	tick(hands)
	check.same([heads(hands), hands.carousel.all, hands.walkers.rides], [{}, {}, {}], "a table that is cleared during a ride is empty")
	var again := Saved.from_text(before)
	check.same(heads(again), {"carousel": 1, "girl": 1, "boy": 1}, "and the one from before has both of them")
	until(again, func(): return false, 1)
	check.yes(again.layout.walkers.keys().all(func(id): return is_down(again, id) or again.layout.walkers[id].carrier), "on free floor or a pony again")
	check.yes(until(again, func(): return riding(again).size() == 2, 30) < 30, "from where they ride again")

func _it_goes_away() -> void:
	for how in ["erase", "lift", "throw away"]:
		var all := _two_ride()
		var hands: Hands = all[0]
		if how == "erase":
			hands.erase(all[1])
		else:
			hands._pick_up(1, all[1], MIDDLE)
			if how == "throw away":
				hands.throw_away(1)
		tick(hands)
		check.same([riding(hands), hands.layout.walkers.size()], [[], 2], "%s: both get down at once" % how)
		until(hands, func(): return false, 0.6)
		check.yes(is_down(hands, all[2]) and is_down(hands, all[3]), "%s: and stand on free floor" % how)
		if how == "lift":
			hands.cancel(1)
		else:
			hands.take_back()
		until(hands, func(): return false, 0.6)
		check.same([heads(hands), is_down(hands, all[2]) and is_down(hands, all[3])], [{"carousel": 1, "girl": 1, "boy": 1}, true], "%s: when it comes back, both are still there" % how)

func _taken_off() -> void:
	for how in ["lift", "erase"]:
		var all := _two_ride()
		var hands: Hands = all[0]
		if how == "lift":
			hands._pick_up(1, all[2], hands.layout.walkers[all[2]].at)
		else:
			hands.erase(all[2])
		tick(hands)
		check.same([riding(hands), hands.carousel.all[all[1]].riders.size()], [[all[3]], 1], "%s: only the girl is off her pony" % how)
		if how == "lift":
			hands.cancel(1)
		else:
			hands.take_back()
		until(hands, func(): return false, 1)
		check.same(heads(hands), {"carousel": 1, "girl": 1, "boy": 1}, "%s: and she is there again" % how)

static func around(angle: float, out := 0.8) -> Vector2:
	return MIDDLE + Vector2.from_angle(angle) * out

## Leads fingers round from these angles by another one, in this many frames, and returns how far the deck turned.
func _lead(hands: Hands, id: int, starts: Array, by: float, frames: int, step := STEP) -> float:
	for i in starts.size():
		hands.down(i + 1, around(starts[i]), around(starts[i]), false)
	var turned := 0.0
	for frame in frames:
		for i in starts.size():
			hands.move(i + 1, around(starts[i] + by * (frame + 1) / frames))
		var before: float = hands.carousel.angles.get(id, 0.0)
		tick(hands, [], step)
		turned += angle_difference(before, hands.carousel.angles[id])
	return turned

## A finger goes START, 0.35 cells, before anything is decided, which is 0.44 of a circle with this radius.
func _spins() -> void:
	for way in [1, -1]:
		for frames in [120, 30, 6]:
			var hands := Hands.new()
			var id := put(hands)
			tick(hands)
			var turned := _lead(hands, id, [0.3], 3.0 * way, frames, 1 / 15.0 if frames == 6 else STEP)
			check.yes(absf(turned * way - 3.0) < 0.5 and turned * way <= 3.0, "the deck follows a finger that goes round by 3 in %d frames, found %.2f" % [frames, turned])
			var fast: float = speed(hands, id) * way
			hands.up(1, around(0.3 + 3.0 * way))
			tick(hands)
			check.yes(fast > 1 and fast <= 9, "%d frames: it has the speed of the finger, at most 9, found %.1f" % [frames, fast])
			var left := until(hands, func(): return speed(hands, id) == 0, 15)
			check.yes(left > 0.8 and left < 9, "%d frames: it runs on and stops after %.1f seconds" % [frames, left])
			check.same([heads(hands), hands.held, hands.carousel.fingers, hands.layout.pieces[id].cell], [{"carousel": 1}, {}, {}, Vector2i(5, 4)], "and it stays where it is")
	var hands := Hands.new()
	var id := put(hands)
	tick(hands)
	_lead(hands, id, [0.3], 3.0, 30)
	until(hands, func(): return false, 0.3)
	check.yes(absf(speed(hands, id)) < 0.01, "a finger that stays still holds the deck")
	hands.hold(1, around(3.3))
	check.same(hands.held, {}, "and does not lift it")
	# Down, far round and up between two frames.
	hands = Hands.new()
	id = put(hands)
	tick(hands)
	hands.down(1, around(0), around(0), false)
	hands.up(1, around(1.5))
	tick(hands)
	check.yes(speed(hands, id) > 1, "a flick within one frame turns it too, found %.1f" % speed(hands, id))

func _together() -> void:
	var hands := Hands.new()
	var id := put(hands)
	tick(hands)
	var turned := _lead(hands, id, [0.3, 3.4], 3.0, 60)
	check.yes(absf(turned - 3.0) < 0.5, "two fingers turn it as far as one, found %.2f" % turned)
	hands.up(1, around(3.3))
	tick(hands)
	check.same(hands.carousel.fingers.keys(), [2], "one of them goes on alone")

func _slow_and_short() -> void:
	var hands := Hands.new()
	var id := put(hands)
	tick(hands)
	_lead(hands, id, [0.3], 0.6, 45)
	hands.up(1, around(0.9))
	tick(hands)
	check.yes(speed(hands, id) < 1, "after a short slow way round it does not run off, found %.2f" % speed(hands, id))

func _spun_without_end() -> void:
	var all := _two_ride()
	var hands: Hands = all[0]
	hands.down(1, around(0), around(0), false)
	var least := 2
	for i in 2400:
		hands.move(1, around(i * 0.08))
		tick(hands)
		least = mini(least, riding(hands).size())
	check.same(least, 2, "nobody gets off for 40 seconds while a finger turns it")
	hands.up(1, around(2399 * 0.08))
	var fastest := [0.0]
	var before := [2]
	check.yes(until(hands, func():
		if riding(hands).size() < before[0]:
			before[0] = riding(hands).size()
			fastest[0] = maxf(fastest[0], absf(speed(hands, all[1])))
		return before[0] == 0, 15) < 15, "and both do after that")
	check.yes(fastest[0] < 1.6, "but not before it is slow, found %.1f" % fastest[0])
	all = _two_ride()
	hands = all[0]
	_lead(hands, all[1], [0.3], 1.0, 30)
	until(hands, func(): return false, 40)
	check.same(riding(hands).size(), 2, "a finger that holds it still keeps them on")

## Across the deck a finger takes what it came down on.
func _directions() -> void:
	for start in [0.0, 1.0, 2.5, 4.0]:
		for toward in [0.2, 1.4]:
			var hands := Hands.new()
			var id := put(hands)
			tick(hands)
			hands.down(1, around(start), around(start), false)
			hands.move(1, around(start, toward))
			check.same([hands.held.size(), hands.held.values().map(func(it): return it.id), hands.carousel.fingers], [1, [id], {}], "a finger that leaves from %.1f toward %.1f takes it along" % [start, toward])
			hands.up(1, around(start, toward))
	var all := _two_ride()
	var hands: Hands = all[0]
	Layout.lean = Vector2(0, 0.45)
	var girl := _seen_body(hands, all[2])
	check.same(hands.layout.piece_at(girl), all[2], "a finger finds a girl on a pony")
	hands.down(1, girl, girl, false)
	var was: float = speed(hands, all[1])
	hands.up(1, girl)
	check.same([speed(hands, all[1]) > was + 2, hands.layout.walkers[all[2]].carrier], [true, all[1]], "a tap on her gives it a push, and she stays on")
	girl = _seen_body(hands, all[2])
	hands.down(1, girl, girl, false)
	hands.move(1, MIDDLE + (girl - MIDDLE).rotated(0.9))
	check.same([hands.held, hands.carousel.fingers.size()], [{}, 1], "a finger that goes round from her turns it")
	hands.cancel(1)
	tick(hands)
	girl = _seen_body(hands, all[2])
	hands.down(1, girl, girl, false)
	hands.move(1, MIDDLE + (girl - MIDDLE) * 2)
	check.same(hands.held.values().map(func(it): return it.piece.kind), ["girl"], "and one that goes outward takes her")
	hands.cancel(1)
	all = _two_ride()
	hands = all[0]
	girl = _seen_body(hands, all[2])
	hands.down(1, girl, girl, false)
	until(hands, func(): return false, 0.5)
	check.yes(hands.layout.piece_at(girl) != all[2], "the deck carries her away from a finger that rests")
	hands.hold(1, girl)
	check.same(hands.held.values().map(func(it): return it.piece.kind), ["girl"], "which still takes her")
	hands.down(2, around(0), around(0), true, "track")
	hands.move(2, around(1))
	check.same([hands.carousel.fingers.size(), hands.strokes], [1, {}], "a finger with the track piece turns it and lays nothing")
	Layout.lean = Vector2.ZERO

## With the lean of the real camera. What stands up is seen further up than the floor below it, and so is the circle on which it goes.
func _round_from_anywhere() -> void:
	Layout.lean = Vector2(0, 0.839)
	var found := {}
	for way in [1, -1]:
		for moment in 12:
			var all := _two_ride()
			var hands: Hands = all[0]
			until(hands, func(): return false, moment * 0.3)
			var up: float = hands.layout.walkers[all[2]].up + 0.25
			var name := _go_round(hands, _seen_body(hands, all[2]), up, way)
			found["rider: " + name] = found.get("rider: " + name, 0) + 1
			all = _two_ride()
			hands = all[0]
			until(hands, func(): return false, moment * 0.3)
			var girl := _seen_body(hands, all[2])
			hands.down(1, girl, girl, false)
			hands.move(1, girl + (hands.layout.walkers[all[2]].at - MIDDLE) * 1.5)
			name = str(hands.held.values().map(func(it): return it.piece.kind))
			found["outward: " + name] = found.get("outward: " + name, 0) + 1
		for place in [["rim", 0.0, 0.65], ["rim", 0.0, 0.9], ["pony", 0.3, 0.65]]:
			for i in 16:
				var hands := Hands.new()
				put(hands)
				tick(hands)
				var name: String = place[0] + ": " + _go_round(hands, around(i * TAU / 16, place[2]) - Layout.lean * place[1], place[1], way)
				found[name] = found.get(name, 0) + 1
	check.same(found, {"rider: turns": 24, 'outward: ["girl"]': 24, "rim: turns": 64, "pony: turns": 32}, "a finger that goes round turns it, wherever it came down, and one that goes outward from a girl takes her")
	Layout.lean = Vector2.ZERO

## Leads a finger from here round the middle, as that is seen at this height.
static func _go_round(hands: Hands, from: Vector2, height: float, way: int) -> String:
	var middle := MIDDLE - Layout.lean * height
	hands.down(1, from, from, false)
	for i in 20:
		hands.move(1, middle + (from - middle).rotated(way * i * 0.05))
	return "turns" if hands.held.is_empty() and hands.carousel.fingers.has(1) else "takes"

## The place on the floor behind the middle of this person, as the players see it.
static func _seen_body(hands: Hands, id: int) -> Vector2:
	var it: Layout.Walker = hands.layout.walkers[id]
	return it.at - Layout.lean * (it.up + 0.25)

func _floor_moves() -> void:
	var hands := Hands.new()
	var id := put(hands)
	tick(hands)
	_lead(hands, id, [0.3], 1.0, 30)
	until(hands, func(): return false, 0.5)
	var before: float = hands.carousel.angles[id]
	for i in 20:
		hands.floor_moved(1, around(1.3) + Vector2(0, i * 0.04))
		tick(hands)
	check.yes(absf(angle_difference(before, hands.carousel.angles[id])) < 0.001, "a floor that moves below a finger does not turn it")

func _goes_on_from_there() -> void:
	var hands := Hands.new()
	var id := put(hands)
	tick(hands)
	_lead(hands, id, [0.3], 2.0, 30)
	hands.up(1, around(2.3))
	until(hands, func(): return speed(hands, id) == 0)
	var angle: float = hands.carousel.angles[id]
	hands._pick_up(1, id, MIDDLE)
	tick(hands)
	hands.move(1, MIDDLE + Vector2(5, 0))
	hands.up(1, MIDDLE + Vector2(5, 0))
	tick(hands)
	var now: int = hands.carousel.all.keys()[0]
	check.same([hands.carousel.all.size(), hands.carousel.angles[now]], [1, angle], "one that is put down elsewhere stands as it did")

## Three merry-go-rounds call ten people, who must go around trees.
func _cost() -> void:
	var hands := Hands.new()
	for x in 3:
		put(hands, Vector2i(x * 6, 4))
	for x in range(-2, 18):
		if x % 5:
			hands.layout.put("tree", Vector2i(x, 2), 0)
	for i in 10:
		stand(hands, "boy", Vector2(i * 1.5 - 1.5, 0.5))
	var most := 0
	var known := {}
	for i in 1200:
		tick(hands)
		var tried := 0
		for guest in hands.carousel._guests.values():
			if guest.search:
				tried += guest.search._closed.size() - known.get(guest.search, 0)
				known[guest.search] = guest.search._closed.size()
		most = maxi(most, tried)
	check.yes(most > 0 and most <= 3, "no frame tries more than three cells, found %d" % most)
	check.yes(riding(hands).size() > 3, "and many ride, found %d" % riding(hands).size())

## A dog looks for her way to a ball while a boy looks for his.
func _searches_take_turns() -> void:
	var hands := Hands.new()
	put(hands)
	for y in range(-3, 13):
		hands.layout.put("tree", Vector2i(3, y), 0)
	stand(hands, "boy", Vector2(1.5, 5.5))
	stand(hands, "shepherd", Vector2(1.5, 8.5))
	var ball := hands.layout.put("ball", Vector2i(9, 9), 0)
	until(hands, func(): return hands.carousel._guests.values().any(func(guest): return guest.search != null))
	hands.ball.thrown[ball] = Vector2(1.5, 9.5)
	var known := {}
	var most := 0
	var both := 0
	for i in 600:
		tick(hands)
		var all: Array = (hands.carousel._guests.values() + hands.ball.errands).map(func(one): return one.search).filter(func(search): return search != null)
		both += int(all.size() > 1)
		var tried := 0
		for search in all:
			tried += search._closed.size() - known.get(search, 0)
			known[search] = search._closed.size()
		most = maxi(most, tried)
	check.yes(both > 0 and most > 0 and most <= 3, "with both at work in %d frames, none tries more than three cells, found %d" % [both, most])

func _by_chance() -> void:
	var hands := Hands.new()
	put(hands)
	put(hands, Vector2i(11, 4))
	for x in range(-4, 20):
		hands.layout.put("street", Vector2i(x, 9), 0, hands.layout._last_id + 1, 5)
		hands.layout.put("straight", Vector2i(x, 1), 0)
	hands.layout.put("car", Vector2i(0, 9), 0)
	hands.layout.put("house", Vector2i(8, 7), 0)
	hands.layout.put("pond", Vector2i(2, 7), 0)
	for it in [["girl", Vector2(3.5, 3.5)], ["boy", Vector2(8.5, 3.5)], ["red_haired_girl", Vector2(14.5, 5.5)], ["grandmother", Vector2(9.5, 5.5)], ["shepherd", Vector2(1.5, 4.5)], ["cow", Vector2(15.5, 7.5)]]:
		stand(hands, it[0], it[1])
	var wanted := heads(hands)
	var rode := {}
	wrong.clear()
	for i in 250:
		var carousels: Array = hands.carousel.all.keys()
		var on := riding(hands)
		match randi() % 9:
			0:
				hands = Saved.from_text(Saved.to_text(hands))
			1:
				if carousels:
					hands.erase(carousels[0])
					_ticks(hands, randi_range(0, 30), wanted, rode, -1)
					hands.take_back()
			2, 3:
				if carousels:
					var id: int = carousels[randi() % carousels.size()]
					var middle := hands.carousel.middle_of(id)
					hands.down(4, middle + Vector2(0.8, 0), middle + Vector2(0.8, 0), false)
					for step in randi_range(5, 80):
						hands.move(4, middle + Vector2.from_angle(step * 0.15) * 0.8)
						_ticks(hands, 1, wanted, rode)
					hands.up(4, middle + Vector2(0, 0.8))
			4:
				if carousels:
					hands._pick_up(5, carousels.back(), hands.carousel.middle_of(carousels.back()))
					_ticks(hands, randi_range(0, 60), wanted, rode)
					hands.move(5, Vector2(randf_range(3, 15), randf_range(3, 7)))
					hands.up(5, hands.held[5].at)
			5, 6:
				var all: Array = on if on else hands.layout.walkers.keys()
				var who: int = all[randi() % all.size()]
				hands._pick_up(6, who, hands.layout.walkers[who].at)
				_ticks(hands, randi_range(0, 60), wanted, rode)
				hands.move(6, Vector2(randf_range(0, 17), randf_range(2, 9)))
				hands.up(6, hands.held[6].at)
			7:
				if on:
					hands.erase(on[0])
					_ticks(hands, randi_range(0, 30), wanted, rode, -1)
					hands.take_back()
		_ticks(hands, randi_range(1, 600), wanted, rode)
	check.same(wrong, {}, "250 rough hands by chance")
	check.yes(rode.size() > 60, "in which people rode %d times" % rode.size())

## `missing` is -1 while an erased thing is away, so that only the others are counted.
func _ticks(hands: Hands, count: int, wanted: Dictionary, rode: Dictionary, missing := 0) -> void:
	for i in count:
		tick(hands)
		var now := heads(hands)
		if missing == 0 and now != wanted:
			wrong["heads %s" % now] = true
		for id in hands.layout.walkers:
			var it: Layout.Walker = hands.layout.walkers[id]
			if it.carrier:
				rode[it] = true
				if not hands.layout.pieces.has(it.carrier) or it.at.distance_to(hands.carousel.middle_of(it.carrier)) > 0.64:
					wrong["someone rides on nothing"] = true
			elif it.jumps == 0 and not hands.layout.is_open(hands.layout.pieces[id].kind, it.at):
				wrong["%s in something" % hands.layout.pieces[id].kind] = true

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

func _contact(finger: int, phase: int, place: Vector2) -> Array:
	return [finger, phase, _seen(place).x, _seen(place).y]

func _touches() -> void:
	var camera: Camera3D = main.view.camera
	camera.look_at_floor(Vector2(6, 5), 104)
	_frame()
	var from := Fixture.slot(main.drawers, "carousel")
	var to := _seen(MIDDLE)
	_frame([[1, BEGAN, from.x, from.y]])
	_frame([[1, MOVED, from.x + 200, from.y]])
	_frame([[1, MOVED, to.x, to.y]])
	_frame([[1, ENDED, to.x, to.y]])
	Fixture.shut(main.drawers)
	var hands: Hands = main.hands
	_frame()
	check.same(hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell]), [["carousel", Vector2i(5, 4)]], "a finger brings one from the green drawer")
	var id: int = hands.carousel.all.keys()[0]
	for apart in [0, 1, 6]:
		var before := [camera.middle, camera.cell]
		var angle: float = hands.carousel.angles[id]
		var turned := 0.0
		for i in 60:
			var contacts := []
			for finger in 2:
				var age: int = i - finger * apart
				if age >= 0:
					contacts.append(_contact(10 + finger, BEGAN if age == 0 else MOVED, around(finger * PI + age * 0.05)))
			_frame(contacts)
			turned += angle_difference(angle, hands.carousel.angles[id])
			angle = hands.carousel.angles[id]
		check.yes(turned > 2 and turned < 3, "two fingers that land %d frames apart turn it, found %.2f" % [apart, turned])
		check.same([camera.middle, camera.cell, main.pair, hands.layout.pieces[id].cell], before + [[], Vector2i(5, 4)], "and the floor stays as it is")
		_frame([_contact(10, ENDED, around(59 * 0.05)), _contact(11, ENDED, around(PI + 59 * 0.05))])
		for i in 600:
			_frame()
	_frame([_contact(20, BEGAN, around(0))])
	for i in 4:
		_frame()
	_frame([_contact(20, ENDED, around(0))])
	check.same([snappedf(speed(hands, id), 0.1), hands.layout.pieces[id].turn, hands.held], [3.0, 0, {}], "a tap gives it a push and does not turn the piece")
	for i in 400:
		_frame()
	# Six frames are less than the 150 ms in which a second finger can make it a hand.
	for i in 6:
		_frame([_contact(21, BEGAN if i == 0 else MOVED, around(i * 0.2))])
	_frame([_contact(21, ENDED, around(1.2))])
	check.yes(speed(hands, id) > 3, "a short fast flick spins it, found %.1f" % speed(hands, id))
	for i in 600:
		_frame()
	var cell: float = camera.cell
	_frame([_contact(30, BEGAN, around(0)), _contact(31, BEGAN, Vector2(8.5, 5))])
	for i in 20:
		_frame([_contact(30, MOVED, around(0, 0.8 - i * 0.03)), _contact(31, MOVED, Vector2(8.5 + i * 0.05, 5))])
	check.yes(camera.cell > cell + 5 and hands.held.is_empty(), "one finger on it and one beside it still zoom the floor")
	_frame([_contact(30, ENDED, MIDDLE), _contact(31, ENDED, Vector2(9.5, 5))])
	camera.look_at_floor(Vector2(6, 5), 104)
	_frame([_contact(40, BEGAN, around(0))])
	for i in 30:
		_frame()
	check.same(hands.held.values().map(func(it): return it.piece.kind), ["carousel"], "a finger that rests on it lifts it")
	_frame([_contact(40, ENDED, around(0))])
	check.same(heads(hands), {"carousel": 1}, "and it goes back")

## A hand whose second finger lands a little after the first one has gone toward the middle.
func _first_goes_inward() -> void:
	var camera: Camera3D = main.view.camera
	var hands: Hands = main.hands
	for later in [3, 6, 8]:
		camera.look_at_floor(Vector2(6, 5), 104)
		var id: int = hands.carousel.all.keys()[0]
		var girl := stand(hands, "girl", Vector2(3.5, 4.5))
		until(hands, func(): return hands.layout.walkers[girl].carrier == id and hands.layout.walkers[girl].jumps == 0)
		var stays := true
		for i in later + 1:
			var contacts := [_contact(50, BEGAN if i == 0 else MOVED, around(0, 0.8 - i * 0.15))]
			if i == later:
				contacts.append(_contact(51, BEGAN, around(PI)))
			_frame(contacts)
			stays = stays and hands.layout.walkers[girl].carrier == id
		check.same([stays, main.pair, camera.cell], [true, [], 104.0], "%d frames later: until then she rides on, and the two are no pinch" % later)
		_frame([_contact(50, ENDED, around(0, 0.0)), _contact(51, ENDED, around(PI))])
		for i in 60:
			_frame()
		check.same(heads(hands), {"carousel": 1, "girl": 1}, "%d frames later: and all are there after that" % later)
		hands.layout.take(hands.layout.find("girl"))
		for i in 600:
			_frame()

func _follows_a_train() -> void:
	var hands: Hands = main.hands
	for x in range(-10, 40):
		hands.layout.put("straight", Vector2i(x, 8), 0)
	var train := hands.trains.landing(Vector2(3, 8.5))
	train.color = 1
	train.engine = Trains.Stock.STEAM
	hands.trains.add(train)
	main._press_follow(1)
	var id: int = hands.carousel.all.keys()[0]
	for i in 90:
		_frame()
	var start: float = hands.carousel.angles[id]
	for i in 41:
		_frame([_contact(61, BEGAN if i == 0 else MOVED, around(1.0 - absf(i - 20) * 0.05))])
	# All but the first 0.35 cells.
	var back := angle_difference(start, hands.carousel.angles[id])
	check.yes(absf(back + 0.44) < 0.05, "a finger that goes and comes back to where it landed brings the deck back, found %.2f" % back)
	_frame([_contact(61, ENDED, around(0))])
	for goes in [false, true]:
		for i in 90:
			_frame()
		train.goes = goes
		var middle: Vector2 = main.view.camera.middle
		for it in [[1, 0.0], [-1, 0.0], [1, 3.9], [-1, 2.4]]:
			var way: int = it[0]
			var turned := 0.0
			var angle: float = hands.carousel.angles[id]
			for i in 60:
				_frame([_contact(60, BEGAN if i == 0 else MOVED, around(it[1] + way * i * 0.05))])
				turned += angle_difference(angle, hands.carousel.angles[id]) * way
				angle = hands.carousel.angles[id]
			check.yes(turned > 2 and turned < 3, "train goes %s: the deck turns as far as the finger, found %.2f" % [goes, turned])
			if not goes:
				for i in 60:
					_frame()
				check.yes(absf(angle_difference(angle, hands.carousel.angles[id])) < 0.001, "and stands still with it")
			_frame([_contact(60, ENDED, around(it[1] + way * 59 * 0.05))])
			check.same([main.follow.train, hands.held], [train, {}], "the floor still follows the train")
		check.same(main.view.camera.middle != middle, goes, "which moves the floor if it drives")
	main._deselect()
	hands.clear()
	put(hands)
	_frame()

## A second one from the drawer only shows where she is.
func _shown_while_riding() -> void:
	var hands: Hands = main.hands
	var id: int = hands.carousel.all.keys()[0]
	var girl := stand(hands, "red_haired_girl", Vector2(3.5, 4.5))
	var it: Layout.Walker = hands.layout.walkers[girl]
	until(hands, func(): return it.carrier == id and it.jumps == 0)
	main._seek("red_haired_girl")
	var hops := false
	var lowest := 1.0
	for i in 120:
		_frame()
		hops = hops or it.jumps > 0
		lowest = minf(lowest, it.up)
	check.same([hops, lowest > 0.3], [true, true], "she hops on her pony and does not sink into it, lowest at %.2f" % lowest)
	hands.layout.take(girl)

## By seat, the color of the pony there in this mesh. Its body has the most corners of one color.
static func _pony_colors(mesh: Mesh, seats: Array) -> Array:
	var corners: Array = mesh.surface_get_arrays(0)
	return seats.map(func(seat):
		var middle := Vector2.from_angle(seat * TAU / 6) * 0.63
		var counts := {}
		for i in corners[Mesh.ARRAY_VERTEX].size():
			var at: Vector3 = corners[Mesh.ARRAY_VERTEX][i]
			if absf(at.y - 0.33) < 0.04 and Vector2(at.x, at.z).distance_to(middle) < 0.2:
				var color: String = corners[Mesh.ARRAY_COLOR][i].to_html(false)
				counts[color] = counts.get(color, 0) + 1
		return counts.keys().reduce(func(best, other): return other if counts[other] > counts[best] else best))

## The deck and both groups of ponies are drawn on the table, also of a table that only waits to be seen.
func _drawn() -> void:
	var shapes: Dictionary = main.view._rails_view.shapes
	_frame()
	check.same([shapes.carousel_deck.multimesh.visible_instance_count, shapes.carousel_ponies.multimesh.visible_instance_count, main.view._track.carousel.multimesh.visible_instance_count], [1, 2, 1], "a base, a deck and two times three ponies are drawn")
	check.same([_pony_colors(Shapes.piece("carousel_ponies"), [0, 2, 4]), _pony_colors(Shapes.piece("carousel"), range(6))], [["c8322c", "2f66b0", "f0b31f"], ["c8322c", "c8322c", "2f66b0", "2f66b0", "f0b31f", "f0b31f"]], "the ponies have the same colors in a hand, where the second of each group is the next one")
	var fresh := Saved.from_text(Saved.to_text(main.hands))
	check.yes(fresh.carousel.all.is_empty() and main.view._rails_view.poses(fresh, main.view._buildings, Basis.IDENTITY).has("carousel_deck"), "also in the picture of a saved table")

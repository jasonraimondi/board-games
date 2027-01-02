extends SceneTree

## The shepherd brings the sheep into a field whose gate is open: who comes, in which order, and what ends it. All is judged by where the
## animals stand.

const Fences := preload("res://tests/fences.gd")
const Hands := preload("res://hands.gd")
const Herding := preload("res://herding.gd")
const Layout := preload("res://layout.gd")
const Roads := preload("res://tests/roads.gd")
const Riders := preload("res://riders.gd")
const Saved := preload("res://saved.gd")
const Trains := preload("res://trains.gd")
const Ways := preload("res://ways.gd")
const STEP := 1 / 60.0
## The usual field of these tests, with a gate in its left side.
const FIELD := Rect2(8.5, 3.5, 7, 5)
const GATE := Vector2(8.5, 6.5)
const REACH := {"cow": 0.49, "horse": 0.49, "sheep": 0.43, "pig": 0.46, "dog": 0.44, "shepherd": 0.48, "duck": 0.36}

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_as_before()
	_ways()
	_rooms()
	_herds(60, false)
	_herds(40, true)
	_order()
	_only_sheep()
	_cow_in_the_gate()
	_waits_for_a_pony()
	_behind_track()
	_no_way_in()
	_shut_in_between()
	_fence_taken()
	_stay()
	_finger()
	_in_a_hand()
	_she_is_taken()
	_visit_first()
	_up_after_a_visit()
	_one_more()
	_full_field()
	_put_into_the_gate()
	_walks_inside()
	_woof_inside()
	_two_fields()
	_two_gates()
	_gate_before_a_tree()
	_waits_for_a_train()
	_on_a_hook_and_a_wagon()
	_crane_takes()
	_wreck()
	_saved()
	_cleared()
	_dropped()
	check.finish(self, "Herding")

## As the game does it in each frame.
static func tick(hands: Hands, pointers := []) -> void:
	hands.trains.advance(STEP)
	hands.rescue.advance(STEP, pointers)
	hands.walkers.advance(STEP, pointers)
	hands.visits.advance(STEP)
	hands.herding.advance(STEP, hands.waiting())
	hands.feeding.advance(STEP, hands.waiting())
	hands.riders.advance(STEP, hands.waiting(), hands.touched_places())
	hands.work_cranes(STEP)
	hands.cars.advance(STEP, hands.waiting())
	hands.boats.advance(STEP, hands.waiting())
	hands.woofs.advance(STEP)

static func play(hands: Hands, seconds: float, each := Callable(), pointers := []) -> void:
	for i in roundi(seconds / STEP):
		tick(hands, pointers)
		if each:
			each.call()

## The seconds until this is so, or INF.
static func until(hands: Hands, done: Callable, most := 90.0) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		tick(hands)
	return INF

static func fence(hands: Hands, field: Rect2, gate: Vector2) -> int:
	var right := Vector2(field.end.x, field.position.y)
	var left := Vector2(field.position.x, field.end.y)
	Fences.draw(hands, [field.position, right, field.end, left, field.position + Vector2.DOWN])
	hands.layout.take(hands.layout.fence_at(Vector2i(gate.floor())))
	return hands.layout.put("gate", Vector2i(gate.floor()), 1 if gate.x in [field.position.x, field.end.x] else 0)

## The usual field, its gate shut, and toys as [kind, x, y].
static func farm(toys: Array) -> Hands:
	var hands := Hands.new()
	fence(hands, FIELD, GATE)
	for toy in toys:
		put(hands, toy[0], toy[1], toy[2])
	return hands

static func put(hands: Hands, kind: String, x: float, y: float) -> int:
	var id := hands.layout.put(kind, Vector2i(floori(x), floori(y)), 0)
	hands.layout.stand(id, Vector2(x, y), 0)
	return id

static func all(hands: Hands, kind: String) -> Array:
	return hands.layout.walkers.keys().filter(func(id): return hands.layout.pieces[id].kind == kind).map(func(id): return hands.layout.walkers[id])

static func inside(hands: Hands, kind := "sheep", field := FIELD) -> int:
	return all(hands, kind).filter(func(it): return field.has_point(it.at)).size()

static func kinds(hands: Hands) -> Array:
	var found := hands.layout.walkers.keys().map(func(id): return hands.layout.pieces[id].kind)
	found.sort()
	return found

## Those that stand nearer to a fence or a shut gate than they have room, or in another thing.
static func in_things(hands: Hands) -> Array:
	return hands.layout.walkers.keys().filter(func(id):
		var it: Layout.Walker = hands.layout.walkers[id]
		var kind: String = hands.layout.pieces[id].kind
		return it.jumps == 0 and (Fences.away(hands.layout, it.at) < REACH.get(kind, 0.25) - 0.001 or not hands.layout.is_open(kind, it.at))).map(func(id): return [hands.layout.pieces[id].kind, hands.layout.walkers[id].at])

const FIVE := [["shepherd", 2, 9], ["sheep", 2, 3], ["sheep", 4.5, 8], ["sheep", 5, 2], ["sheep", 1, 6], ["sheep", 12, 11]]

## The places are those of a game that knew neither herds nor meals.
func _as_before() -> void:
	seed(11)
	var hands := Hands.new()
	Fences.draw(hands, [Vector2(8.5, 3.5), Vector2(15.5, 3.5), Vector2(15.5, 8.5), Vector2(8.5, 8.5), Vector2(8.5, 4.5)])
	Fences.bring(hands, Vector2(8.5, 6.5))
	for toy in [["shepherd", 4, 6], ["sheep", 2, 3], ["sheep", 6, 9], ["sheep", 11, 6], ["cow", 13, 5], ["dog", 3, 9], ["girl", 6, 5], ["boy", 1, 7]]:
		hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)
	play(hands, 60)
	check.same(hands.layout.walkers.values().map(func(it): return Vector2i((it.at * 100).round())), [Vector2i(480, 778), Vector2i(301, 310), Vector2i(530, 1051), Vector2i(1024, 681), Vector2i(1359, 469), Vector2i(307, 854), Vector2i(747, 463), Vector2i(186, 647)], "without an open gate and a farmer all walk as before")

func _way(hands: Hands, id: int, to: Vector2) -> Array[Vector2]:
	var way := Ways.begin(hands.layout, id, func(at): return at == to, func(at): return Ways.length(at, to), 24.0)
	for i in 3000:
		if way.is_done:
			break
		way.step(1)
	check.yes(way.is_done, "a search to %s ends" % to)
	return way.route

## Whether an animal could walk it without coming near to a fence or onto track.
func _is_good(hands: Hands, from: Vector2, route: Array[Vector2]) -> bool:
	for to in route:
		for i in 21:
			if Fences.away(hands.layout, from.lerp(to, i / 20.0)) < 0.43 - 0.001:
				return false
		from = to
	return true

func _ways() -> void:
	var hands := farm([["sheep", 6.5, 6.5]])
	var sheep: int = hands.layout.find("sheep")
	var route := _way(hands, sheep, Vector2(17.5, 6.5))
	check.same([route.back(), _is_good(hands, Vector2(6.5, 6.5), route)], [Vector2(17.5, 6.5), true], "a way leads round a field")
	check.same(_way(hands, sheep, Vector2(12.5, 6.5)), [] as Array[Vector2], "none leads into a shut field")
	Fences.tap(hands, GATE)
	route = _way(hands, sheep, Vector2(12.5, 6.5))
	check.same([route.back(), _is_good(hands, Vector2(6.5, 6.5), route)], [Vector2(12.5, 6.5), true], "one leads through an open gate")
	put(hands, "cow", 8.5, 6.5)
	check.same(_way(hands, sheep, Vector2(12.5, 6.5)).back(), Vector2(12.5, 6.5), "also while a cow stands in it")
	hands = Hands.new()
	sheep = put(hands, "sheep", 2.5, 5.5)
	Roads.draw(hands, [Vector2i(5, -20), Vector2i(5, 30)])
	route = _way(hands, sheep, Vector2(8.5, 5.5))
	check.same([route.back(), route.any(func(at): return at.x > 4.57 and at.x < 6.43)], [Vector2(8.5, 5.5), false], "one leads over a road, and nobody stops on it")
	for y in range(-25, 35):
		hands.layout.put("straight", Vector2i(7, y), 1)
	check.same(_way(hands, sheep, Vector2(9.5, 5.5)), [] as Array[Vector2], "none leads over track")

func _rooms() -> void:
	var hands := farm([])
	check.same(Ways.room(hands.layout, "sheep", Vector2i(12, 6), 150).size(), 24, "a field of 7 times 5 has 24 cells inside its fence")
	Fences.tap(hands, GATE)
	var cells := Ways.room(hands.layout, "sheep", Vector2i(12, 6), 150)
	check.same([cells.size(), Ways.room(hands.layout, "sheep", Vector2i(5, 6), 150).size()], [24, 151], "also with an open gate, and outside there is no end")
	check.same([Vector2(8.95, 3.95), Vector2(12, 3.95), Vector2(8.95, 6.5), Vector2(15.05, 8.05)].map(func(at): return Ways.is_in(hands.layout, cells, at)), [true, true, true, true], "who stands close to the fence or in the inner half of the gate is inside")
	check.same([Vector2(8.05, 3.05), Vector2(12, 3.05), Vector2(8.3, 6.5), Vector2(15.95, 8.95), Vector2(8.05, 5.5)].map(func(at): return Ways.is_in(hands.layout, cells, at)), [false, false, false, false, false], "and who stands on the outer side is not")

## A field of any size with a gate at any side, five sheep outside and others around: {hands, gate, field}.
static func random_farm(number: int, has_things: bool, with_farmer := false) -> Dictionary:
	seed(number)
	var hands := Hands.new()
	var field := Rect2(8.5, 3.5, randi_range(4, 8), randi_range(4, 6))
	var along := Vector2(randi_range(1, int(field.size.x) - 1), randi_range(1, int(field.size.y) - 1))
	var gate: Vector2 = field.position + [Vector2(along.x, 0), Vector2(field.size.x, along.y), Vector2(along.x, field.size.y), Vector2(0, along.y)][number % 4]
	var id := fence(hands, field, gate)
	if has_things:
		for i in 14:
			hands.layout.put(["tree", "bush", "round_tree", "house", "pond", "fence"].pick_random(), Vector2i(randi_range(0, 21), randi_range(-3, 13)), randi() % 4)
		for x in range(-2, 24):
			hands.layout.put("straight", Vector2i(x, 12), 0)
	for kind in ["shepherd", "sheep", "sheep", "sheep", "sheep", "sheep", "cow", "horse", "pig", "girl"] + (["farmer"] if with_farmer else []):
		for i in 200:
			var cell := Vector2i(randi_range(0, 21), randi_range(-3, 13))
			if not field.has_point(Vector2(cell) + Vector2(0.5, 0.5)) and hands.layout.put(kind, cell, randi() % 4):
				break
	return {"hands": hands, "gate": id, "field": field}

func _herds(tables: int, has_things: bool) -> void:
	var came := 0
	var wanted := 0
	var wrong := []
	var times := []
	var went_in := [0]
	for number in tables:
		var it := random_farm(number, has_things)
		var hands: Hands = it.hands
		play(hands, 2)
		var before := kinds(hands)
		hands.layout.change_way(it.gate)
		play(hands, STEP)
		if hands.herding.fields.is_empty():
			check.yes(has_things, "an open gate in a closed fence is known")
			continue
		times.append(until(hands, func():
			went_in[0] += int(hands.herding.state == Herding.DRIVES and inside(hands, "shepherd", it.field) == 1)
			return inside(hands, "sheep", it.field) == 5))
		play(hands, maxf(0, 90 - times.back()))
		came += inside(hands, "sheep", it.field)
		wanted += 5
		if kinds(hands) != before or in_things(hands):
			wrong.append([number, kinds(hands), in_things(hands)])
	times.sort()
	print("%d of %d sheep are in after 90 s, on %d tables; all after %.0f s in the middle" % [came, wanted, times.size(), times[times.size() / 2]])
	if has_things:
		check.yes(times.size() >= 30 and came >= wanted * 0.9, "between trees, houses and track %d of %d come in on %d tables" % [came, wanted, times.size()])
	else:
		check.yes(wanted == 300 and came >= 297, "with nothing in the way %d of %d come in" % [came, wanted])
	check.same(wrong, [], "nobody is lost or stands in a thing")
	check.same(went_in[0], 0, "and she stays outside")

func _order() -> void:
	seed(1)
	var hands := farm(FIVE)
	# The usual woof has its own times.
	hands.woofs._rest = 1000
	play(hands, 1)
	var stood := all(hands, "sheep").map(func(it): return it.at)
	Fences.tap(hands, GATE)
	var her: Layout.Walker = all(hands, "shepherd")[0]
	var ran := [0.0, her.at]
	var woof := until(hands, func():
		ran[0] += her.at.distance_to(ran[1])
		ran[1] = her.at
		return hands.woofs.count == 1)
	check.yes(woof < 15, "she woofs, found after %.1f s" % woof)
	check.yes(ran[0] > 3, "after she has run to them, found %.1f cells" % ran[0])
	var moved: Array = range(5).map(func(i): return all(hands, "sheep")[i].at.distance_to(stood[i]))
	check.yes(moved.max() < 3.7 and inside(hands) == 0, "before that no sheep has gone further than on a walk of its own, found %.1f" % moved.max())
	var gone := all(hands, "sheep").map(func(it): return it.at)
	play(hands, 0.25)
	check.same(all(hands, "sheep").map(func(it): return it.at), gone, "and all stand still when she woofs")
	var hopped := {}
	var nearest := [INF]
	var all_in := until(hands, func():
		for it in all(hands, "sheep"):
			if it.jumps > 0:
				hopped[it] = true
		nearest[0] = minf(nearest[0], her.at.distance_to(GATE))
		return hands.visits.heart < 1)
	check.yes(all_in < 60, "her heart pops up, found after %.1f s" % all_in)
	check.same([inside(hands), hopped.size(), hands.woofs.count, her.bow], [5, 5, 1, 1.0], "then all five are in, each has hopped, she woofed once and is stretched down")
	check.yes(nearest[0] > 1.0, "she never stands in the gate, found %.2f" % nearest[0])
	play(hands, 8)
	check.same([hands.herding.state, her.bow], [Herding.RESTS, 0.0], "then she gets up, and the herd is over")

func _only_sheep() -> void:
	seed(2)
	var hands := farm(FIVE + [["cow", 6, 6], ["pig", 6, 4], ["girl", 6, 8]])
	Fences.tap(hands, GATE)
	var herded := {}
	until(hands, func():
		for id in hands.walkers.herded:
			herded[hands.layout.pieces[id].kind] = true
		return inside(hands) == 5)
	check.same([inside(hands), herded.keys().size(), herded.has("sheep"), herded.has("shepherd")], [5, 2, true, true], "she brings the sheep and nobody else")

func _cow_in_the_gate() -> void:
	seed(3)
	var hands := farm(FIVE)
	Fences.tap(hands, GATE)
	var it: Layout.Walker = hands.layout.walkers[put(hands, "cow", 8.5, 6.5)]
	play(hands, 90, func():
		# It would stay there for good if nobody made it go.
		if it.at == it.goal:
			it.rest = maxf(it.rest, 1.0))
	check.yes(it.at.distance_to(GATE) > 0.9, "a cow that rests in the gate goes aside, found %.2f cells" % it.at.distance_to(GATE))
	check.same(inside(hands), 5, "and all sheep go in")

## She stands still beside a merry-go-round until that is slow enough, or looks for her way to it.
func _waits_for_a_pony() -> void:
	seed(3)
	var hands := farm(FIVE)
	Fences.tap(hands, GATE)
	var girl := put(hands, "girl", 8.5, 6.5)
	hands.walkers.rides[girl] = true
	var it: Layout.Walker = hands.layout.walkers[girl]
	var is_sent := [false]
	play(hands, 60, func():
		is_sent[0] = is_sent[0] or it.goal != it.at
		if it.at == it.goal:
			it.rest = maxf(it.rest, 1.0))
	check.yes(not is_sent[0], "the sheep push nobody aside who goes to a merry-go-round")
	hands.walkers.rides.clear()
	check.yes(until(hands, func(): return it.at.distance_to(GATE) > 0.9) < 90, "but they do after that")

func _behind_track() -> void:
	seed(4)
	var hands := farm(FIVE.slice(1))
	for x in range(-3, 4):
		for y in [12, 16]:
			hands.layout.put("straight", Vector2i(x, y), 0)
	for y in range(12, 17):
		for x in [-3, 3]:
			hands.layout.put("straight", Vector2i(x, y), 1)
	put(hands, "shepherd", 0.5, 14.5)
	Fences.tap(hands, GATE)
	var far := [0]
	until(hands, func():
		far[0] += int(not Rect2(-3, 12, 7, 5).has_point(all(hands, "shepherd")[0].at))
		return inside(hands) == 5)
	check.same([inside(hands), far[0], hands.woofs.count > 0], [5, 0, true], "behind track she woofs from there, and the sheep go in")

func _no_way_in() -> void:
	seed(5)
	var hands := farm(FIVE)
	for x in range(-2, 24):
		hands.layout.put("straight", Vector2i(x, 13), 0)
	for y in range(13, 20):
		for x in [-2, 23]:
			hands.layout.put("straight", Vector2i(x, y), 1)
	for x in range(-2, 24):
		hands.layout.put("straight", Vector2i(x, 19), 0)
	var id := put(hands, "sheep", 10.5, 16.5)
	Fences.tap(hands, GATE)
	var lone: Layout.Walker = hands.layout.walkers[id]
	var walked := [0.0, lone.at]
	var herded := [false]
	var took := until(hands, func():
		herded[0] = herded[0] or hands.walkers.herded.has(id)
		return inside(hands) == 5)
	check.same(herded[0], false, "a sheep without a way never stops for her")
	check.yes(took < 90, "five come in while one has no way, found after %.0f s" % took)
	var still := [0.0, 0.0]
	play(hands, 60, func():
		walked[0] += lone.at.distance_to(walked[1])
		walked[1] = lone.at
		still[0] = 0.0 if lone.at != lone.goal else still[0] + STEP
		still[1] = maxf(still[1], still[0]))
	check.yes(walked[0] > 5 and still[1] < 15, "that one goes on with its own walks, found %.1f cells in a minute and %.1f s at one place" % [walked[0], still[1]])
	put(hands, "girl", 4.5, 10.5)
	check.yes(until(hands, func(): return hands.visits.partner != null, 30) < 30, "and she visits people again")
	until(hands, func(): return hands.herding._again.get(id, 0.0) > hands.herding._clock + 5)
	for x in [10, 11]:
		hands.layout.take(hands.layout.piece_at(Vector2(x + 0.5, 13.5)))
	check.yes(until(hands, func(): return hands.walkers.herded.has(id)) < 5, "when two pieces of track are gone, she soon comes for that one")
	check.yes(until(hands, func(): return inside(hands) == 6) < 90, "and brings it in")

func _shut_in_between() -> void:
	seed(6)
	var hands := farm(FIVE)
	Fences.tap(hands, GATE)
	until(hands, func(): return inside(hands) == 2)
	hands.layout.change_way(hands.layout.fence_at(Vector2i(GATE)))
	play(hands, 1)
	check.same([hands.herding.state, in_things(hands)], [Herding.RESTS, []], "a shut gate ends the herding, and nobody is in it")
	var most := [inside(hands), inside(hands)]
	var her: Vector2 = all(hands, "shepherd")[0].at
	for beside in [Vector2(-2, 0), Vector2(-2, 2), Vector2(-2, -2), Vector2(-3, 0)]:
		if hands.layout.put("girl", Vector2i((her + beside).floor()), 0):
			break
	var visited := [false]
	play(hands, 60, func():
		most[0] = mini(most[0], inside(hands))
		most[1] = maxi(most[1], inside(hands))
		visited[0] = visited[0] or hands.visits.partner != null)
	check.same([most[1] - most[0], visited[0], in_things(hands)], [0, true, []], "nobody goes in or out after that, and she visits the girl")

func _fence_taken() -> void:
	for cell in [Vector2i(12, 3), Vector2i(8, 6)]:
		seed(7)
		var hands := farm(FIVE)
		Fences.tap(hands, GATE)
		until(hands, func(): return inside(hands) == 1)
		hands.erase(hands.layout.fence_at(cell))
		play(hands, 2)
		check.same([hands.herding.state, hands.herding.fields.size(), in_things(hands), all(hands, "sheep").size()], [Herding.RESTS, 0, [], 5], "a field without its piece at %s calls nobody" % cell)
		hands.take_back()
		check.yes(until(hands, func(): return inside(hands) == 5) < 90, "and it does again with it")

func _stay() -> void:
	var left := {}
	for has_her in [true, false]:
		seed(8)
		var hands := farm([["sheep", 10, 5], ["sheep", 12, 5], ["sheep", 14, 5], ["sheep", 10, 7], ["sheep", 12, 7]] + ([["shepherd", 5, 6]] if has_her else []))
		Fences.tap(hands, GATE)
		var outside := [0]
		play(hands, 600, func(): outside[0] = maxi(outside[0], 5 - inside(hands)))
		left[has_her] = outside[0]
	check.same([left[true], left[false] > 0], [0, true], "in ten minutes no sheep leaves the open field while she is there, and without her some do")

func _finger() -> void:
	seed(9)
	var hands := farm([["shepherd", 2, 9], ["sheep", 2, 4]])
	Fences.tap(hands, GATE)
	var it: Layout.Walker = all(hands, "sheep")[0]
	until(hands, func(): return hands.herding.state == Herding.DRIVES and it.at.x > 4)
	var beside := [it.at + Vector2(0, 0.8)]
	play(hands, STEP, Callable(), beside)
	var at := it.at
	play(hands, 15, Callable(), beside)
	check.same(it.at, at, "a sheep on its way does not move at all beside a finger")
	check.yes(until(hands, func(): return it.at != at) < 2.5, "and goes on soon after it")
	hands.down(1, it.at, Vector2(-99, -99), false)
	tick(hands)
	at = it.at
	play(hands, 3)
	check.same(it.at, at, "nor below one that has not moved yet")
	hands.cancel(1)
	check.yes(until(hands, func(): return inside(hands) == 1) < 40, "then it goes into the field")

func _in_a_hand() -> void:
	seed(10)
	var hands := farm(FIVE)
	Fences.tap(hands, GATE)
	until(hands, func(): return inside(hands) == 1)
	var id: int = hands.layout.walkers.keys().filter(func(one): return hands.walkers.herded.has(one) and hands.layout.pieces[one].kind == "sheep" and not FIELD.has_point(hands.layout.walkers[one].at))[0]
	var at: Vector2 = hands.layout.walkers[id].at
	hands.down(1, at, Vector2(-99, -99), false)
	hands.move(1, Vector2(1.5, 1.5))
	tick(hands)
	check.same([hands.held.has(1), all(hands, "sheep").size(), hands.walkers.herded.has(id)], [true, 4, false], "a finger takes a sheep on its way at once")
	check.yes(until(hands, func(): return inside(hands) == 4) < 60, "and the others go on")
	hands.up(1, Vector2(1.5, 1.5))
	check.yes(until(hands, func(): return inside(hands) == 5) < 60, "it is fetched after it was put down")

func _she_is_taken() -> void:
	for waits in [true, false]:
		seed(12)
		var hands := farm(FIVE)
		Fences.tap(hands, GATE)
		until(hands, func(): return hands.herding.state == (Herding.RUNS if waits else Herding.DRIVES))
		var her: Vector2 = all(hands, "shepherd")[0].at
		hands.down(1, her, Vector2(-99, -99), false)
		hands.move(1, Vector2(3.5, 1.5))
		tick(hands)
		check.same([hands.held.has(1), hands.herding.state, hands.walkers.herded], [true, Herding.RESTS, {}], "without her the herding ends at once")
		play(hands, 3)
		hands.up(1, Vector2(3.5, 1.5))
		check.yes(until(hands, func(): return inside(hands) == 5) < 90, "and begins again when she is back")

func _visit_first() -> void:
	seed(13)
	var hands := farm(FIVE + [["girl", 3, 11], ["boy", 5.5, 6.5], ["conductor", 6, 9.5]])
	until(hands, func(): return hands.visits._state == hands.visits.BOWS)
	Fences.tap(hands, GATE)
	hands.visits.heart = INF
	var stopped := [0]
	until(hands, func():
		stopped[0] += hands.walkers.herded.size()
		return not hands.visits.partner)
	check.same(stopped[0], 0, "sheep do not wait while she visits someone")
	check.yes(hands.visits.heart < 5, "a visit ends with its heart before she herds")
	var visited := [0]
	until(hands, func(): return hands.herding.state == Herding.RUNS)
	until(hands, func():
		visited[0] += int(hands.visits.partner != null)
		return hands.herding.state == Herding.RESTS)
	check.same([visited[0], inside(hands)], [0, 5], "and while she herds she visits nobody")

## The gate is opened at any moment of a visit, or the visit begins when she has just been called.
func _up_after_a_visit() -> void:
	for is_called_first in [false, true]:
		var longest := 0.0
		for number in 30:
			seed(number)
			var hands := farm([["shepherd", 2, 9], ["girl", 3, 11], ["sheep", 5, 8], ["sheep", 6, 4], ["sheep", 3, 3]])
			if is_called_first:
				Fences.tap(hands, GATE)
				until(hands, func(): return hands.herding.state == Herding.ASKS)
				hands.visits._left = 0
			until(hands, func(): return hands.visits._state == hands.visits.BOWS)
			if not is_called_first:
				play(hands, number * 0.12)
				Fences.tap(hands, GATE)
			until(hands, func(): return hands.visits.partner == null)
			longest = maxf(longest, until(hands, func(): return all(hands, "shepherd")[0].bow == 0))
		check.yes(longest < 1, "after a visit she gets up at once, %s, found %.1f s" % ["which began as she was called" if is_called_first else "also when the gate was opened during it", longest])

func _one_more() -> void:
	seed(14)
	var hands := farm(FIVE)
	Fences.tap(hands, GATE)
	until(hands, func(): return inside(hands) == 5 and hands.herding.state == Herding.RESTS)
	put(hands, "sheep", 3, 4)
	var woofs := hands.woofs.count
	hands.woofs._rest = 1000
	var sets_off := until(hands, func(): return hands.herding.state == Herding.RUNS)
	check.yes(sets_off < 5, "she soon sets off for one more, found %.1f s" % sets_off)
	check.yes(until(hands, func(): return inside(hands) == 6) < 60 and hands.woofs.count == woofs + 1, "and brings it")

func _full_field() -> void:
	seed(15)
	var hands := Hands.new()
	var field := Rect2(8.5, 3.5, 3, 3)
	fence(hands, field, Vector2(8.5, 5.5))
	for toy in FIVE + [["sheep", 3, 5], ["sheep", 5.5, 5.5]]:
		put(hands, toy[0], toy[1], toy[2])
	Fences.tap(hands, Vector2(8.5, 5.5))
	play(hands, 150)
	var flock := all(hands, "sheep")
	var apart := flock.map(func(it): return flock.filter(func(other): return other != it).map(func(other): return other.at.distance_to(it.at)).min())
	check.yes(inside(hands, "sheep", field) in [3, 4, 5] and apart.min() > 0.85, "a field of four cells takes in no more than it has room for, found %d and %.2f cells between two" % [inside(hands, "sheep", field), apart.min()])
	check.same([all(hands, "sheep").size(), in_things(hands)], [7, []], "and the others are outside")

func _put_into_the_gate() -> void:
	var longest := 0.0
	for number in 30:
		seed(number)
		var hands := Hands.new()
		var field := Rect2(8.5, 3.5, 3, 3)
		var gate := Vector2(8.5, 5.5)
		fence(hands, field, gate)
		for toy in [["shepherd", 4, 8], ["sheep", 9.5, 4.5], ["sheep", 10.5, 4.5], ["sheep", 9.5, 5.5], ["sheep", 10.5, 5.5]]:
			put(hands, toy[0], toy[1], toy[2])
		Fences.tap(hands, gate)
		play(hands, 1)
		var it: Layout.Walker = hands.layout.walkers[put(hands, "sheep", gate.x, gate.y)]
		longest = maxf(longest, until(hands, func(): return it.at.distance_to(gate) > 0.85, 120))
	check.yes(longest < 40, "a sheep put into the open gate of a full field leaves it, after %.0f s at most" % longest)

func _walks_inside() -> void:
	var nearest := INF
	for number in 10:
		seed(number)
		var hands := farm([["shepherd", 2, 9], ["sheep", 9.5, 6.5]])
		Fences.tap(hands, GATE)
		var it: Layout.Walker = all(hands, "sheep")[0]
		it.rest = 0.1
		play(hands, 0.05)
		var found := [INF]
		play(hands, 60, func():
			it.rest = minf(it.rest, 0.05)
			found[0] = minf(found[0], it.at.x))
		nearest = minf(nearest, found[0])
	check.yes(nearest > 8.9, "a sheep that lives right behind an open gate never walks into it, found %.2f" % nearest)

func _woof_inside() -> void:
	var outside := 0
	var moved := 0
	for number in 10:
		seed(number)
		var hands := farm([["sheep", 9.5, 6.5], ["shepherd", 11.5, 6.1 + number * 0.08]])
		Fences.tap(hands, GATE)
		var it: Layout.Walker = all(hands, "sheep")[0]
		it.rest = 3
		play(hands, 0.1)
		var stood := it.at
		hands.woofs._rest = 0
		play(hands, 4)
		moved += int(it.at != stood)
		outside += int(it.at.x < 8.9)
	check.same([moved > 0, outside], [true, 0], "a woof from behind drives no sheep out through the open gate")

func _two_fields() -> void:
	seed(16)
	var hands := farm(FIVE + [["sheep", 27, 4], ["sheep", 26, 9]])
	var other := Rect2(18.5, 3.5, 5, 5)
	fence(hands, other, Vector2(23.5, 6.5))
	Fences.tap(hands, GATE)
	Fences.tap(hands, Vector2(23.5, 6.5))
	var took := until(hands, func(): return inside(hands) + inside(hands, "sheep", other) == 7, 150)
	check.yes(took < 150 and inside(hands) >= 4, "with two open fields all sheep come into one of them, found %d and %d" % [inside(hands), inside(hands, "sheep", other)])
	var was := inside(hands)
	play(hands, 60)
	check.same([inside(hands), inside(hands, "sheep", other)], [was, 7 - was], "and nobody brings them from one to the other")

func _two_gates() -> void:
	seed(17)
	var hands := farm(FIVE)
	hands.layout.take(hands.layout.fence_at(Vector2i(12, 8)))
	hands.layout.put("gate", Vector2i(12, 8), 0)
	Fences.tap(hands, GATE)
	Fences.tap(hands, Vector2(12.5, 8.5))
	check.yes(until(hands, func(): return inside(hands) == 5) < 90, "a field with two open gates calls her too")
	var outside := [0]
	play(hands, 120, func(): outside[0] = maxi(outside[0], 5 - inside(hands)))
	check.same(outside[0], 0, "and nobody leaves it")

func _gate_before_a_tree() -> void:
	seed(18)
	var hands := farm(FIVE)
	hands.layout.put("tree", Vector2i(7, 6), 0)
	Fences.tap(hands, GATE)
	play(hands, 30)
	check.same([hands.herding.fields.size(), inside(hands)], [0, 0], "a gate before a tree calls nobody")

func _waits_for_a_train() -> void:
	seed(22)
	var hands := farm(FIVE)
	var station := hands.layout.put("station", Vector2i(6, 7), 1)
	check.yes(station > 0, "a station stands beside the field")
	var girl := put(hands, "girl", 7.5, 6.5)
	var it: Layout.Walker = hands.layout.walkers[girl]
	var guest := Riders.Guest.new()
	guest.it = it
	guest.station = station
	guest.route = [it.at]
	guest.is_seeking = false
	guest.is_there = true
	hands.riders._guests[girl] = guest
	play(hands, 5)
	check.same([it.at, hands.riders._guests.has(girl)], [Vector2(7.5, 6.5), true], "a girl waits for a train before the gate")
	Fences.tap(hands, GATE)
	var took := until(hands, func(): return inside(hands) == 5)
	check.yes(took < 50, "she goes aside for the sheep, which are all in after %.0f s" % took)

func _on_a_hook_and_a_wagon() -> void:
	seed(19)
	var hands := farm(FIVE)
	hands.layout.put("crane", Vector2i(4, 12), 0)
	for x in range(-4, 24):
		hands.layout.put("straight", Vector2i(x, 12), 0)
	var train := hands.trains.landing(Vector2(14, 12.5), Hands.new_train(Trains.Stock.STEAM))
	train.color = 1
	hands.trains.add(train)
	hands.trains.put_on(train, Vector2i(2, 0), {"kind": "sheep"})
	Fences.tap(hands, GATE)
	until(hands, func(): return inside(hands) == 1)
	var id: int = hands.layout.walkers.keys().filter(func(one): return hands.walkers.herded.has(one) and hands.layout.pieces[one].kind == "sheep" and not FIELD.has_point(hands.layout.walkers[one].at))[0]
	var crane: int = hands.cranes.all.keys()[0]
	hands.down(1, hands.cranes.all[crane].at)
	hands._take_over(1)
	hands._hang(1, [id])
	check.same([hands.held[1].id, all(hands, "sheep").size(), hands.layout.walkers.has(id)], [id, 4, false], "a sheep hangs on the hook")
	check.yes(until(hands, func(): return inside(hands) == 4) < 60, "and the others go in")
	play(hands, 20)
	check.same([train.loads.values().map(func(load): return load.kind), hands.held.size(), hands.herding.state], [["sheep"], 1, Herding.RESTS], "she waits neither for that one nor for one on a wagon")
	hands.cancel(1)
	check.yes(until(hands, func(): return inside(hands) == 5) < 90, "back on the floor, it is brought too")

## A crane loads sheep onto a train by itself while she brings them.
func _crane_takes() -> void:
	var taken := [0]
	var wrong := []
	for number in 12:
		seed(number)
		var hands := farm([["shepherd", 1, 9], ["sheep", 3.5, 9.5], ["sheep", 5, 10], ["sheep", 6, 9], ["sheep", 4.5, 8], ["sheep", 2, 7]])
		hands.layout.put("crane", Vector2i(4, 12), 0)
		for x in range(-16, 24):
			hands.layout.put("straight", Vector2i(x, 12), 0)
		var train := hands.trains.landing(Vector2(-4 + number * 0.3, 12.5), Hands.new_train(Trains.Stock.STEAM))
		train.kinds.assign([Trains.Stock.FLAT, Trains.Stock.FLAT])
		train.wagons = 2
		train.goes = true
		hands.trains.add(train)
		Fences.tap(hands, GATE)
		var herded := {}
		play(hands, 100, func():
			taken[0] += herded.keys().filter(func(id): return not hands.layout.walkers.has(id)).size()
			herded.clear()
			for id in hands.walkers.herded:
				if hands.layout.walkers.has(id):
					herded[id] = true
			var on_wagons := 0
			for one in hands.trains.all:
				on_wagons += one.loads.size()
			if hands.layout.walkers.size() + on_wagons != 6 or in_things(hands):
				wrong.append(number))
		if inside(hands) != all(hands, "sheep").size() or hands.herding.state != Herding.RESTS:
			wrong.append("%d is stuck" % number)
	check.same([taken[0] >= 10, wrong], [true, []], "a crane took %d sheep on their way, and nobody is lost, doubled or stuck" % taken[0])

func _wreck() -> void:
	var came := 0
	var wanted := 0
	for number in 8:
		seed(20 + number)
		var hands := farm(FIVE)
		for y in range(-8, 20):
			hands.layout.put("straight", Vector2i(6, y), 1)
		# All stand on the side of the gate, for which the track would be a wall.
		for it in all(hands, "sheep") + all(hands, "shepherd"):
			var id: int = hands.layout.walkers.find_key(it)
			hands.layout.leave(id)
		for toy in [["shepherd", 10, 1], ["sheep", 8.5, 0.5], ["sheep", 11, 11], ["sheep", 14, 1], ["sheep", 17, 5], ["sheep", 18, 9]]:
			put(hands, toy[0], toy[1], toy[2])
		var train := hands.trains.landing(Vector2(6.5, 5 + number * 0.5))
		hands.trains.add(train)
		Fences.tap(hands, GATE)
		until(hands, func(): return inside(hands) == 1)
		hands.trains._throw_off([train] as Array[Trains.Train])
		var wrong := [0]
		play(hands, 90, func(): wrong[0] += in_things(hands).size())
		check.same([hands.trains.loose.size(), all(hands, "sheep").size(), wrong[0]], [1, 5, 0], "a train that falls on their way hits no sheep and loses none")
		if hands.herding.fields:
			came += inside(hands)
			wanted += 5
	check.yes(wanted >= 15 and came >= wanted * 0.9, "and they go in round it unless it lies before the gate, found %d of %d" % [came, wanted])

func _saved() -> void:
	seed(21)
	var hands := farm(FIVE + [["farmer", 17.5, 6.5], ["cow", 13, 6]])
	var before: Dictionary = JSON.parse_string(Saved.to_text(hands))
	Fences.tap(hands, GATE)
	until(hands, func(): return inside(hands) == 2)
	check.same(hands.herding.state, Herding.DRIVES, "the table is saved in the middle of a herd")
	var text := Saved.to_text(hands)
	var now: Dictionary = JSON.parse_string(text)
	var keys := func(table): return [table.keys(), table.pieces.map(func(piece): return piece.keys())]
	check.same(keys.call(now), keys.call(before), "the file knows nothing of it")
	var again := Saved.from_text(text)
	check.same([kinds(again), in_things(again)], [kinds(hands), []], "all are there")
	var apart := hands.layout.walkers.keys().map(func(id): return again.layout.walkers[id].at.distance_to(hands.layout.walkers[id].at))
	check.yes(apart.max() < 0.01, "where they stood, found %.3f" % apart.max())
	check.yes(until(again, func(): return inside(again) == 5) < 90, "and the sheep come in on the loaded table too")

func _cleared() -> void:
	for state in [Herding.ASKS, Herding.RUNS, Herding.DRIVES, Herding.PRAISES]:
		seed(23)
		var hands := farm(FIVE)
		Fences.tap(hands, GATE)
		until(hands, func(): return hands.herding.state == state)
		var before := kinds(hands)
		var text := Saved.to_text(hands)
		hands.clear()
		tick(hands)
		check.same([hands.layout.walkers.size(), hands.herding.state, hands.herding.members.size(), hands.walkers.herded, hands.walkers.stays], [0, Herding.RESTS, 0, {}, []], "a table that is cleared in the middle of a herd, in state %d, forgets it" % state)
		play(hands, 2)
		fence(hands, FIELD, GATE)
		for toy in FIVE:
			put(hands, toy[0], toy[1], toy[2])
		Fences.tap(hands, GATE)
		check.yes(until(hands, func(): return inside(hands) == 5) < 90, "and she brings new sheep on it")
		var again := Saved.from_text(text)
		check.same(kinds(again), before, "taken back, the table has all of them")
		check.yes(until(again, func(): return inside(again) == 5) < 90, "and they go in")

func _dropped() -> void:
	seed(24)
	var hands := farm(FIVE)
	Fences.tap(hands, GATE)
	until(hands, func(): return hands.herding.members.any(func(one): return one.search != null))
	var herding: WeakRef = weakref(hands.herding)
	check.yes(herding.get_ref().members.any(func(one): return one.search != null), "a sheep looks for its way")
	hands = null
	check.same(herding.get_ref(), null, "nothing of a table that is given up in that moment stays in memory")

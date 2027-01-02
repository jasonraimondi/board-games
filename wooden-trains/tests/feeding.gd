extends "res://tests/herding.gd"

## The farmer throws corn to the animals near him, and they eat it. Then both together, with the shepherd, while things are taken, put
## down, fenced in and opened all the time.

const Feeding := preload("res://feeding.gd")
const Sizes := preload("res://sizes.gd")
const View := preload("res://view.gd")
## The tables that must not be forgotten yet.
var kept := []
## Four animals around a farmer.
const MEAL := [["farmer", 4, 4], ["cow", 7, 4], ["horse", 6, 7], ["sheep", 2, 7], ["pig", 4, 8]]

func _run() -> void:
	_meal()
	_who_eats()
	_over_the_fence()
	_on_his_own_side()
	_not_through_a_gate()
	_not_before_a_gate()
	_again()
	_two_farmers()
	_no_way_for_him()
	_finger_on_a_guest()
	_corn_apart()
	_hands()
	_something_on_the_corn()
	_from_a_pond()
	_fed_or_herded()
	_woof()
	_not_saved()
	_cleared_meal()
	_nothing_left()
	_many_tables()
	_interruptions()
	_time()
	_picture()
	check.finish(self, "Feeding")

static func _meals(hands: Hands) -> Array:
	return hands.feeding.meals.values()

static func _eating(hands: Hands) -> Array:
	return hands.layout.walkers.values().filter(func(it): return it.eats > 0)

static func _throws(hands: Hands) -> bool:
	return _meals(hands).any(func(meal): return meal.state >= Feeding.THROWS)

static func _hearts(hands: Hands) -> Array:
	var found := hands.feeding.hearts.map(func(heart): return heart.kind)
	found.sort()
	return found

func _meal() -> void:
	seed(1)
	var hands := farm(MEAL)
	var took := until(hands, func(): return not hands.feeding.hearts.is_empty())
	check.yes(took < 30, "a farmer and four animals: they have eaten after %.0f s" % took)
	check.same([_hearts(hands), hands.feeding.hearts.map(func(heart): return heart.age)], [["cow", "horse", "pig", "sheep"], [0.0, 0.0, 0.0, 0.0]], "and four hearts come at once")
	check.same([_eating(hands), hands.feeding.grains().size()], [[], 0], "when the corn is gone")
	play(hands, 2.1)
	check.same(hands.feeding.hearts, [], "two seconds later the hearts are gone")
	seed(1)
	hands = farm(MEAL)
	until(hands, _throws.bind(hands))
	check.same(hands.feeding.grains().size(), 22, "he throws 22 grains")
	var him: Layout.Walker = all(hands, "farmer")[0]
	check.yes(him.jumps > 0 and hands.feeding.grains().all(func(at): return Vector2(at.x, at.z).distance_to(him.at) < 0.1), "from his hand, with a hop")
	play(hands, 0.35)
	var highest: float = hands.feeding.grains().map(func(at): return at.y).max()
	check.yes(highest > 0.5 and highest < 0.8, "they fly in an arc, found %.2f" % highest)
	until(hands, func(): return _eating(hands).size() == 4)
	var left := hands.feeding.grains().size()
	check.yes(left > 0 and left < 22, "while they eat there is less, found %d" % left)
	var middle: Vector2 = _meals(hands)[0].at
	check.yes(hands.feeding.grains().all(func(at): return at.y == 0 and Vector2(at.x, at.z).distance_to(middle) < 0.5), "and it lies on the floor")
	check.yes(_eating(hands).all(func(it): return absf(it.at.distance_to(middle) - 0.72) < 0.01), "all stand around it")

func _who_eats() -> void:
	seed(2)
	var hands := farm([["farmer", 4, 4], ["dog", 5, 6], ["shepherd", 3, 6], ["girl", 6, 4]])
	var fed := [0]
	play(hands, 60, func(): fed[0] += hands.feeding.meals.size())
	check.same(fed[0], 0, "dogs and people get no corn")
	for kind in ["cow", "horse", "sheep", "pig", "duck"]:
		hands = farm([["farmer", 4, 4], [kind, 6, 6]])
		check.yes(until(hands, func(): return _hearts(hands) == [kind]) < 40, "a %s does" % kind)
	hands = farm([["farmer", 3, 4], ["cow", 3, 11]])
	all(hands, "cow")[0].rest = 1000
	all(hands, "farmer")[0].rest = 1000
	play(hands, 20, func(): fed[0] += hands.feeding.meals.size())
	check.same(fed[0], 0, "a cow seven cells away does not count")

func _over_the_fence() -> void:
	seed(3)
	var hands := farm([["farmer", 6, 5], ["cow", 11, 6]])
	var in_field := [0]
	check.yes(until(hands, func():
		in_field[0] += inside(hands, "farmer")
		return not hands.feeding.hearts.is_empty()) < 40, "a farmer outside feeds a cow in a shut field")
	check.same([in_field[0], inside(hands, "cow")], [0, 1], "each stays on his side")
	hands = Hands.new()
	fence(hands, Rect2(8.5, 3.5, 3, 3), Vector2(11.5, 5.5))
	put(hands, "farmer", 5, 5)
	put(hands, "cow", 9.1, 5)
	for it in hands.layout.walkers.values():
		it.rest = 1000
	check.yes(until(hands, func(): return not hands.feeding.hearts.is_empty()) < 15, "also one that stands right behind the fence")

func _on_his_own_side() -> void:
	var wrong := 0
	var thrown := 0
	for number in 20:
		seed(number)
		var hands := farm([["farmer", 6, 5], ["cow", 9.1, 4.5 + number % 4], ["sheep", 5, 8], ["pig", 11, 6]])
		var meals := {}
		play(hands, 40, func():
			for meal in _meals(hands):
				if meal.state == Feeding.EATS:
					meals[meal] = meal.guests.values() if not meals.has(meal) else meals[meal])
		for meal in meals:
			thrown += 1
			wrong += int(meals[meal].any(func(guest): return FIELD.has_point(guest.to) != FIELD.has_point(guest.it.at)))
			wrong += int(meals[meal].is_empty())
	check.yes(thrown >= 20, "twenty farmers beside a field throw corn, found %d times" % thrown)
	check.same(wrong, 0, "always for someone, and only for animals on the same side of the fence")

func _not_through_a_gate() -> void:
	seed(4)
	var hands := farm([["farmer", 3, 5], ["cow", 5, 7], ["pig", 10.5, 6.5], ["horse", 10.5, 4.5], ["cow", 12, 7]])
	Fences.tap(hands, GATE)
	var wrong := [0]
	var fed := [0]
	play(hands, 120, func():
		for meal in _meals(hands):
			for guest in meal.guests.values():
				fed[0] += 1
				wrong[0] += int(FIELD.has_point(meal.at) != FIELD.has_point(guest.to) or guest.it.eats == 0 and hands.layout.is_gate_between(guest.it.at, guest.it.goal)))
	check.same([fed[0] > 0, wrong[0]], [true, 0], "no animal goes through an open gate for corn")

func _not_before_a_gate() -> void:
	var nearest := INF
	for number in 10:
		seed(number)
		var hands := farm([["farmer", 7, 5], ["cow", 7, 7], ["pig", 10.5, 6.5]])
		Fences.tap(hands, GATE)
		var found := [INF]
		play(hands, 40, func():
			for meal in _meals(hands):
				if meal.state >= Feeding.THROWS:
					for at in [meal.at, meal.farmer.at] + meal.guests.values().map(func(guest): return guest.to):
						found[0] = minf(found[0], at.distance_to(GATE)))
		nearest = minf(nearest, found[0])
	check.yes(nearest >= 1.8 and nearest < 6, "nobody eats or throws before an open gate, found %.2f cells" % nearest)

func _again() -> void:
	seed(5)
	var hands := farm([["farmer", 4, 4], ["cow", 6, 6]])
	var times := []
	var before := [false]
	play(hands, 300, func():
		var now := not hands.feeding.hearts.is_empty()
		if now and not before[0]:
			times.append(hands.feeding._clock)
		before[0] = now)
	var gaps := range(1, times.size()).map(func(i): return times[i] - times[i - 1])
	check.yes(gaps.size() >= 3 and gaps.min() > 40 and gaps.max() < 110, "one cow eats again and again, after %s s" % [gaps.map(roundi)])

func _two_farmers() -> void:
	var at_once := [0]
	var wrong := [0]
	for number in 10:
		seed(number)
		var hands := farm(MEAL + [["farmer", 6, 1], ["cow", 3, 11], ["sheep", 1, 3], ["duck", 7, 9]])
		play(hands, 60, func():
			var thrown := _meals(hands).filter(func(meal): return meal.state >= Feeding.THROWS)
			if thrown.size() == 2:
				at_once[0] += 1
				wrong[0] += int(thrown[0].at.distance_to(thrown[1].at) < 3) + int(thrown[0].guests.keys().any(func(id): return thrown[1].guests.has(id))))
	check.same([at_once[0] > 60, wrong[0]], [true, 0], "two farmers feed at the same time at two places, and nobody eats at both")

## A dog that never goes away stands before him.
func _no_way_for_him() -> void:
	seed(6)
	var hands := farm([["farmer", 2, 4], ["cow", 6.5, 4]])
	all(hands, "farmer")[0].rest = 1000
	all(hands, "cow")[0].rest = 1000
	until(hands, func(): return _meals(hands).any(func(meal): return meal.state == Feeding.WALKS and meal.route))
	var meal: Feeding.Meal = _meals(hands)[0]
	var dog: Layout.Walker = hands.layout.walkers[put(hands, "dog", 2.8, 4)]
	play(hands, 20, func():
		dog.goal = dog.at
		dog.rest = 1)
	check.yes(meal.state == Feeding.WALKS and meal not in _meals(hands), "a farmer who cannot get on lets it be")

func _finger_on_a_guest() -> void:
	seed(7)
	var hands := farm([["farmer", 4, 4], ["cow", 7, 7]])
	var cow: Layout.Walker = all(hands, "cow")[0]
	until(hands, func(): return hands.feeding.meals.values().any(func(meal): return meal.state == Feeding.EATS))
	check.yes(cow.eats == 0 and hands.walkers.fed.size() == 2, "a cow is on its way to the corn")
	hands.down(1, cow.at, Vector2(-99, -99), false)
	tick(hands)
	check.same(hands.feeding.meals, {}, "with a finger on it, it is not called any more, and the corn is gone")

func _corn_apart() -> void:
	var nearest := INF
	var both := 0
	for number in 20:
		seed(number)
		var hands := Hands.new()
		for toy in [["farmer", 0.5, 4], ["farmer", 0.5, 6 + number * 0.2], ["cow", 6, 4], ["pig", 6, 6 + number * 0.2]]:
			put(hands, toy[0], toy[1], toy[2])
			hands.layout.walkers.values().back().rest = 1000
		var found := [INF]
		play(hands, 15, func():
			if hands.feeding.meals.size() == 2:
				found[0] = _meals(hands)[0].at.distance_to(_meals(hands)[1].at))
		both += int(found[0] < INF)
		nearest = minf(nearest, found[0])
	check.yes(nearest >= 3 and both > 0, "corn is not thrown beside other corn, found %.1f cells on %d tables" % [nearest, both])

func _hands() -> void:
	seed(7)
	var hands := farm(MEAL)
	until(hands, func(): return _meals(hands).any(func(meal): return meal.state == Feeding.WALKS) or _throws(hands))
	hands.down(1, all(hands, "farmer")[0].at, Vector2(-99, -99), false)
	hands.move(1, Vector2(5, 1))
	tick(hands)
	check.same([hands.held.has(1), hands.feeding.meals, hands.walkers.fed], [true, {}, {}], "before he throws, a finger takes him, and the meal is off")
	hands.up(1, Vector2(5, 1))
	until(hands, func(): return not hands.feeding.meals.is_empty())
	hands.feeding.advance(0, [all(hands, "farmer")[0]].map(func(it): return hands.layout.walkers.find_key(it)))
	check.same(hands.feeding.meals, {}, "a finger beside him ends it too")
	until(hands, func(): return _eating(hands).size() >= 2)
	hands.down(1, all(hands, "farmer")[0].at, Vector2(-99, -99), false)
	hands.move(1, Vector2(7, 1))
	check.yes(hands.held.has(1) and until(hands, func(): return hands.feeding.hearts.size() >= 2) < 20, "without him they eat on")
	seed(7)
	hands = farm(MEAL)
	until(hands, func(): return _eating(hands).size() >= 2)
	var it: Layout.Walker = _eating(hands)[0]
	hands.down(1, it.at, Vector2(-99, -99), false)
	hands.move(1, Vector2(1, 1))
	tick(hands)
	check.same([hands.held.has(1), it.eats, _meals(hands).any(func(meal): return meal.guests.values().any(func(guest): return guest.it == it))], [true, 0.0, false], "a finger takes an animal that eats")
	check.yes(until(hands, func(): return not hands.feeding.hearts.is_empty()) < 20, "and the others eat up")

func _something_on_the_corn() -> void:
	seed(8)
	var hands := farm(MEAL)
	until(hands, func(): return _eating(hands).size() >= 2)
	hands.layout.put("tree", Vector2i(_meals(hands)[0].at.floor()), 0)
	tick(hands)
	tick(hands)
	check.same([hands.feeding.meals, _eating(hands), hands.feeding.hearts, hands.feeding.grains().size()], [{}, [], [], 0], "a tree on the corn ends the meal")

func _from_a_pond() -> void:
	seed(9)
	var hands := Hands.new()
	hands.layout.put("pond", Vector2i(6, 5), 0)
	put(hands, "farmer", 3, 4)
	put(hands, "duck", 7, 5.5)
	all(hands, "duck")[0].rest = 1000
	check.yes(until(hands, func(): return _hearts(hands) == ["duck"]) < 60, "a duck comes out of its pond for corn")

func _fed_or_herded() -> void:
	seed(10)
	var hands := farm(FIVE + [["farmer", 3, 5], ["farmer", 5, 10], ["cow", 4, 6]])
	Fences.tap(hands, GATE)
	var both := [0]
	until(hands, func():
		both[0] += hands.walkers.herded.keys().filter(func(id): return hands.walkers.fed.has(id)).size()
		return inside(hands) == 5, 150)
	check.same([both[0], inside(hands)], [0, 5], "no sheep is herded while it eats, and in the end all are in the field")

func _woof() -> void:
	seed(11)
	var hands := farm([["farmer", 4, 4], ["shepherd", 7, 10], ["cow", 5, 7]])
	hands.woofs._rest = 1000
	until(hands, func(): return _eating(hands).size() == 1)
	hands.woofs._rest = 0
	var cow: Layout.Walker = all(hands, "cow")[0]
	var at := cow.at
	play(hands, 1)
	check.same([hands.woofs.count, cow.at], [1, at], "a cow that eats does not run from a woof")

func _not_saved() -> void:
	seed(12)
	var hands := farm(MEAL)
	var keys := func(text): return [JSON.parse_string(text).keys(), JSON.parse_string(text).pieces.map(func(piece): return piece.keys())]
	var before: Array = keys.call(Saved.to_text(hands))
	until(hands, func(): return _eating(hands).size() >= 2)
	var text := Saved.to_text(hands)
	check.same(keys.call(text), before, "the file knows nothing of a meal")
	var again := Saved.from_text(text)
	check.same([again.feeding.meals, _eating(again), kinds(again)], [{}, [], kinds(hands)], "the corn is gone in a loaded table, and all are there")
	check.yes(until(again, func(): return not again.feeding.hearts.is_empty()) < 40, "he throws again")

func _cleared_meal() -> void:
	for state in [Feeding.SEEKS, Feeding.WALKS, Feeding.THROWS, Feeding.EATS]:
		seed(14)
		var hands := farm(MEAL)
		until(hands, func(): return _meals(hands).any(func(meal): return meal.state == state) and (state != Feeding.EATS or _eating(hands).size() >= 2))
		check.yes(_meals(hands).size() == 1, "a meal is in state %d" % state)
		hands.clear()
		tick(hands)
		check.same([hands.feeding.meals, hands.feeding.hearts, hands.feeding.grains().size(), hands.walkers.fed], [{}, [], 0, {}], "a table that is cleared then has no corn")
		for toy in MEAL:
			put(hands, toy[0], toy[1], toy[2])
		check.yes(until(hands, func(): return not hands.feeding.hearts.is_empty()) < 40, "and a new farmer feeds on it")

func _nothing_left() -> void:
	for is_taken in [true, false]:
		var found := range(20).map(_interrupted_search.bind(is_taken)).filter(func(guest): return guest != null)
		var left := found.filter(func(guest): return guest.get_ref() != null).size()
		check.same([found.size() > 5, left], [true, 0], "nothing stays in memory of an animal that looked for a way to the corn when %s, on %d tables" % ["it was taken" if is_taken else "the table was given up", found.size()])

## A weak reference to the guest of a meal that ended while it looked for its way, or null. Its table is forgotten when this returns.
func _interrupted_search(number: int, is_taken: bool) -> WeakRef:
	seed(number)
	var hands := farm(MEAL + [["cow", 6, 2], ["pig", 2, 2], ["sheep", 6, 9]])
	if until(hands, func(): return _seeking(hands) > 0, 30) == INF:
		return null
	var id := _seeking(hands)
	var guest: WeakRef = weakref(_meals(hands).filter(func(meal): return meal.guests.has(id))[0].guests[id])
	if is_taken:
		kept.append(hands)
		hands.layout.leave(id)
		tick(hands)
	return guest

static func _seeking(hands: Hands) -> int:
	for meal in _meals(hands):
		for id in meal.guests:
			if meal.guests[id].search:
				return id
	return 0

func _many_tables() -> void:
	var late := []
	var called := 0
	var ate := 0
	for number in 40:
		var hands: Hands = random_farm(number, number % 2 == 1, true).hands
		if not hands.layout.find("farmer"):
			continue
		var him: Layout.Walker = all(hands, "farmer")[0]
		var waits := [0.0]
		var meals := {}
		play(hands, 120, func():
			for meal in _meals(hands):
				if meal.state == Feeding.EATS:
					for guest in meal.guests.values():
						meals[guest] = meals.get(guest, false) or guest.it.eats > 0
			if _throws(hands):
				waits[0] = -INF
			elif hands.layout.walkers.values().any(func(it): return hands.layout.pieces[hands.layout.walkers.find_key(it)].kind in Feeding.ANIMALS and it.at.distance_to(him.at) < 5 and not hands.layout.is_fence_between(it.at, him.at)):
				waits[0] += STEP)
		if waits[0] > 40:
			late.append([number, waits[0]])
		called += meals.size()
		ate += meals.values().count(true)
	check.same(late, [], "a farmer with an animal near him throws corn within 40 s")
	print("%d of %d animals that were called have eaten" % [ate, called])
	check.yes(called > 100 and ate >= called * 0.9, "nine of ten that are called find a place at the corn, found %d of %d" % [ate, called])

## Forty tables for two minutes each.
func _interruptions() -> void:
	var wrong := []
	var still := 0.0
	var count := 0
	for number in 40:
		var it := random_farm(100 + number, number % 2 == 1, true)
		var hands: Hands = it.hands
		for kind in ["farmer", "duck", "sheep"]:
			hands.layout.put(kind, Vector2i(randi_range(0, 21), randi_range(14, 18)), 0)
		if number % 4 == 1:
			hands.layout.put("crane", Vector2i(10, 12), 0)
			var train := hands.trains.landing(Vector2(3, 12.5), Hands.new_train(Trains.Stock.STEAM))
			if train:
				train.goes = true
				hands.trains.add(train)
		var before := _everyone(hands)
		var rests := {}
		for i in 120 * 60:
			if randf() < 0.01:
				count += 1
				_interrupt(hands, it.gate)
			var fingers := [Vector2(randi_range(0, 20), randi_range(-3, 12))] if i % 600 < 120 else []
			tick(hands, fingers)
			for id in hands.layout.walkers:
				var one: Layout.Walker = hands.layout.walkers[id]
				var last: Array = rests.get(id, [one.at, one.heading, 0.0])
				rests[id] = [one.at, one.heading, last[2] + STEP if last[0] == one.at and last[1] == one.heading else 0.0]
				still = maxf(still, rests[id][2])
			if i % 20 == 0 and in_things(hands):
				wrong.append([number, i, in_things(hands)])
		if _everyone(hands) != before:
			wrong.append([number, before, _everyone(hands)])
		hands.trains.clear()
	print("%d interruptions; the longest that anyone stood still was %.0f s" % [count, still])
	check.same(wrong.slice(0, 4), [], "whatever is taken, put down, fenced in, opened or shut, nobody is lost or doubled or in a thing")
	check.yes(count > 2000, "found %d interruptions" % count)
	check.yes(still < 40, "and nobody stands still for long, found %.0f s" % still)

## On the floor, on wagons and on hooks.
static func _everyone(hands: Hands) -> Array:
	var found := kinds(hands)
	for train in hands.trains.all + hands.trains.loose:
		found.append_array(train.loads.values().map(func(load): return load.kind))
	found.sort()
	return found

func _interrupt(hands: Hands, gate: int) -> void:
	var at := Vector2(randi_range(0, 20) + 0.5, randi_range(-3, 11) + 0.5)
	match randi() % 5:
		0, 1:
			var busy: Array = hands.walkers.herded.keys() + hands.walkers.fed.keys()
			busy = busy.filter(func(id): return hands.layout.walkers.has(id))
			if busy.is_empty() or randf() < 0.5:
				busy = hands.layout.walkers.keys()
			hands._pick_up(1, busy.pick_random(), at)
			play(hands, randf_range(0, 1))
			if hands.held.has(1):
				hands.up(1, at)
		2, 3:
			if hands.layout.pieces.has(gate):
				hands.layout.change_way(gate)
		4:
			Fences.draw(hands, [at, at + Vector2(randi_range(1, 4), 0)])

func _time() -> void:
	var times := []
	for number in 6:
		var it := random_farm(number, true, true)
		var hands: Hands = it.hands
		for kind in ["farmer", "farmer", "farmer", "sheep", "cow", "pig", "duck", "horse", "sheep", "cow", "pig", "duck", "horse", "girl", "boy"]:
			for i in 50:
				if hands.layout.put(kind, Vector2i(randi_range(0, 21), randi_range(-3, 18)), 0):
					break
		hands.layout.change_way(it.gate)
		for i in 60 * 60:
			hands.walkers.advance(STEP)
			hands.visits.advance(STEP)
			var start := Time.get_ticks_usec()
			hands.herding.advance(STEP)
			hands.feeding.advance(STEP)
			times.append((Time.get_ticks_usec() - start) / 1000.0)
			hands.riders.advance(STEP)
			hands.woofs.advance(STEP)
	times.sort()
	check.yes(times[times.size() * 99 / 100] < 1.0, "herding and feeding take less than 1 ms in 99% of the frames")
	print("herding and feeding take %.2f ms in the middle, %.2f ms in 99%% of the frames and at most %.1f ms" % [times[times.size() / 2], times[times.size() * 99 / 100], times.back()])

func _picture() -> void:
	var view := View.new()
	root.add_child(view)
	seed(13)
	var hands := farm(MEAL)
	until(hands, _throws.bind(hands))
	view.present(hands)
	check.same([view._grains.visible, view._grains.multimesh.visible_instance_count, view._small_hearts.visible], [true, 22, false], "22 grains are drawn")
	until(hands, func(): return _eating(hands).size() == 4)
	play(hands, 0.5)
	var cow: Layout.Walker = all(hands, "cow")[0]
	var nods := []
	for i in 60:
		tick(hands)
		if cow.eats > 0:
			nods.append(rad_to_deg(asin(-View._walker_pose(hands.layout, cow, "cow").basis.x.normalized().y)))
	check.yes(nods.size() > 40 and nods.min() > 2 and nods.max() < 17 and nods.max() - nods.min() > 5, "a cow that eats nods with its head down, by %.0f to %.0f degrees" % [nods.min(), nods.max()])
	until(hands, func(): return not hands.feeding.hearts.is_empty())
	play(hands, 1)
	var heights := []
	for scale in Sizes.SCALES:
		Sizes.show(scale)
		view.present(hands)
		check.same([view._grains.visible, view._small_hearts.multimesh.visible_instance_count], [false, 4], "then four hearts, %s" % scale)
		for heart in hands.feeding.hearts:
			var at := View._small_heart_at(heart)
			check.yes(Vector2(at.x, at.z) == heart.it.at, "right over the %s" % heart.kind)
			if heart.kind == "cow":
				heights.append(roundi(at.y * 100))
	check.same(heights, [59, 55, 95], "above the back of a cow in each size")
	Sizes.show(Sizes.USUAL)
	play(hands, 2)
	view.present(hands)
	check.same(view._small_hearts.visible, false, "and none after that")
	view.free()

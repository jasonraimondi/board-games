extends SceneTree

## The turntable, the drawbridge and the long bridge, with trains on them, before them and below them.

const Boxes := preload("res://boxes.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Follow := preload("res://follow.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
## The middle of the turntable and of the drawbridge in the tables below, and a place on each beside its track.
const MIDDLE := Vector2(7.5, 5.5)
const BESIDE := Vector2(6.5, 6.5)
const WATER := Vector2(7.5, 5.9)

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_deck_turns()
	_train_turns_with_it()
	_driving_train()
	_partly_on_it()
	_closed_deck()
	_two_trains_and_a_turntable()
	_reversing_on_the_turntable()
	_reversing_on_each()
	_followed_on_the_deck()
	_lifted_and_erased()
	_deck_points_to_the_track()
	_opens_and_closes()
	_stops_before_the_gap()
	_not_below_a_train()
	_two_trains_and_a_drawbridge()
	_open_halves_are_found()
	_gates_and_lamps()
	_long_bridge()
	_long_bridge_lifted()
	_with_crashes()
	_animals_keep_off()
	_saved()
	check.finish(self, "Moving")

## A line along y 5 from x 0 to 14 with this piece in cells 6 to 8.
func _table(kind: String) -> Hands:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(5, 5))
	_line(hands, Vector2i(9, 5), Vector2i(14, 5))
	hands.layout.put(kind, Vector2i(6, 5), 0, 100)
	return hands

## The turntable with track on all four sides.
func _star() -> Hands:
	var hands := _table("turntable")
	_line(hands, Vector2i(7, -2), Vector2i(7, 3))
	_line(hands, Vector2i(7, 7), Vector2i(7, 12))
	return hands

func _line(hands: Hands, from: Vector2i, to: Vector2i) -> void:
	var step := (to - from).sign()
	while from != to + step:
		if not hands.layout.put("straight", from, 0 if step.x else 1):
			check.yes(false, "a straight fits at %s" % from)
		from += step

func _train(hands: Hands, at: Vector2, goes := true, way := 1) -> Trains.Train:
	var train := hands.trains.landing(at)
	train.color = hands.next_color()
	train.goes = goes
	train.way = way
	hands.trains.add(train)
	return train

func _tap(hands: Hands, at: Vector2) -> void:
	hands.down(1, at)
	hands.up(1, at)

func _run(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		hands.trains.advance(STEP)

## Runs until this holds, and returns whether it came to that.
func _until(hands: Hands, holds: Callable, seconds := 20.0) -> bool:
	for i in roundi(seconds / STEP):
		if holds.call():
			return true
		hands.trains.advance(STEP)
	return false

func _engine(hands: Hands, train: Trains.Train) -> Vector2:
	return hands.trains.cars(train)[0].origin

## The turntable or the drawbridge. One that was lifted has a new id.
func _piece(hands: Hands) -> int:
	return hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind in Kinds.MOVING)[0]

func _way(hands: Hands) -> int:
	return hands.layout.pieces[_piece(hands)].way

func _moves(hands: Hands) -> bool:
	return hands.layout.moves.has(_piece(hands))

func _deck_turns() -> void:
	var hands := _star()
	var version := hands.layout.version
	_tap(hands, BESIDE)
	_run(hands, STEP)
	check.same([_way(hands), _moves(hands), hands.layout.version > version], [1, true, true], "a tap turns the deck, and the table is saved")
	var last := hands.layout.left_to_move(100)
	var most := 0.0
	while _moves(hands):
		hands.trains.advance(STEP)
		most = maxf(most, last - hands.layout.left_to_move(100))
		last = hands.layout.left_to_move(100)
	check.yes(last == 0 and most < 0.02, "smoothly, found a step of %.3f" % most)
	_tap(hands, BESIDE)
	_run(hands, 0.5)
	_tap(hands, BESIDE)
	_run(hands, 4)
	check.same([_way(hands), hands.layout.wishes, hands.layout.moves], [1, {}, {}], "a tap while it turns gives one more quarter after it")
	hands = Hands.new()
	hands.layout.put("turntable", Vector2i(6, 5), 0, 100)
	_tap(hands, BESIDE)
	_run(hands, 2)
	check.same([_way(hands), hands.layout.pieces[100].turn, hands.layout.pieces[100].cell], [1, 0, Vector2i(6, 5)], "also on one that is joined to nothing")

func _train_turns_with_it() -> void:
	var hands := _star()
	var train := _train(hands, MIDDLE + Vector2(0.9, 0), false)
	check.same([train.track.size(), _engine(hands, train).is_equal_approx(Vector2(8.44, 5.5))], [1, true], "a train that is dropped on the deck stands completely on it")
	var headings := []
	for i in 4:
		_tap(hands, BESIDE)
		var start := hands.trains.cars(train)
		var jump := 0.0
		var off := 0.0
		for frame in 100:
			hands.trains.advance(STEP)
			var now := hands.trains.cars(train)
			for car in 3:
				jump = maxf(jump, now[car].origin.distance_to(start[car].origin))
				off = maxf(off, absf(now[car].origin.distance_to(MIDDLE) - [0.94, 0.0, 0.94][car]))
				off = maxf(off, absf(angle_difference(now[car].get_rotation(), now[0].get_rotation())))
			start = now
		check.yes(jump < 0.03 and off < 0.001, "it turns with the deck around the middle, as one, found %.3f and %.4f" % [jump, off])
		headings.append(Vector2i(start[0].x.round()))
	check.same(headings, [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)], "clockwise by a quarter with each tap")
	var goals := []
	for turns in 4:
		hands = _star()
		train = _train(hands, MIDDLE, false)
		for i in turns:
			_tap(hands, BESIDE)
			_run(hands, 2)
		_tap(hands, _engine(hands, train))
		_run(hands, 2)
		goals.append(Vector2i((_engine(hands, train) - MIDDLE).sign()))
	check.same(goals, [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)], "after a tap it leaves by each of the four sides")

func _driving_train() -> void:
	for way in [1, -1]:
		for wait in [0.0, 0.4, 0.8, 1.2, 1.4]:
			var hands := _star()
			var train := _train(hands, Vector2(2.5 if way > 0 else 12.5, 5.5), true, way)
			_until(hands, func(): return hands.layout.busy.has(100))
			_run(hands, wait)
			var is_early := hands.trains._to_joint(train) > 0.7 or train.track.all(func(entry): return entry.x != 100)
			_tap(hands, BESIDE)
			var turned_below := 0
			var been := {}
			for i in 900:
				hands.trains.advance(STEP)
				turned_below += int(_moves(hands) and train.track.any(func(entry): return entry.x == 100) and train.track.size() > 1)
				been[Vector2i(_engine(hands, train).floor())] = true
			var is_across := been.has(Vector2i(7, 9)) or been.has(Vector2i(7, 1))
			check.same([is_across, _way(hands), turned_below, train.goes], [is_early, 1, 0, true], "way %d: a tap %.1f s after a train claims the deck %s" % [way, wait, "stops it there, turns it, and it drives on" if is_early else "waits until the train is off"])

func _partly_on_it() -> void:
	for case in [[5.5, 1], [9.6, 1], [5.5, -1], [9.6, -1]]:
		var hands := _star()
		var train := _train(hands, Vector2(case[0], 5.5), false, case[1])
		check.yes(train.track.size() > 1 and train.track.any(func(entry): return entry.x == 100), "a train at %.1f stands on the deck only in part" % case[0])
		_tap(hands, BESIDE)
		var wrong := 0
		for i in 400:
			hands.trains.advance(STEP)
			wrong += int(_moves(hands) and train.track.size() > 1)
		check.same([wrong, _way(hands), train.track.size(), train.goes, train.speed, _engine(hands, train).x], [0, 1, 1, false, 0.0, 7.5], "the deck does not turn below it: the train goes onto it first, turns with it, and stands")

func _closed_deck() -> void:
	var hands := _star()
	hands.layout.change_way(100)
	var train := _train(hands, Vector2(2.5, 5.5))
	var front := 0.0
	_until(hands, func(): return train.waits > 0)
	for i in roundi((Feel.WAIT_AT_GATE - 0.1) / STEP):
		hands.trains.advance(STEP)
		front = maxf(front, _engine(hands, train).x + 0.41)
	check.yes(front > 5.85 and front < 5.95 and train.way == 1, "a train waits before a deck that lies across, found %.2f" % front)
	_run(hands, 1)
	check.same([train.way, _way(hands)], [-1, 1], "and then goes back")
	hands = _star()
	hands.layout.change_way(100)
	train = _train(hands, Vector2(2.5, 5.5))
	_until(hands, func(): return train.waits > 0)
	_tap(hands, BESIDE)
	check.yes(_until(hands, func(): return _engine(hands, train).x > 9, 6), "if someone turns the deck in time, it drives on over it")
	var before := hands.trains.all.size()
	hands = _star()
	hands.layout.change_way(100)
	check.same([hands.trains.landing(Vector2(5.6, 5.5)) != null, hands.trains.landing(Vector2(5.6, 5.5)).track.any(func(entry): return entry.x == 100)], [true, false], "a train that is dropped before it stands wholly on the line")
	train = _train(hands, MIDDLE, false)
	check.same([before, _engine(hands, train).x, train.track[0].x], [1, 7.5, 100], "and one that is dropped on it lies as the deck does")

func _two_trains_and_a_turntable() -> void:
	var hands := _star()
	var one := _train(hands, Vector2(2.5, 5.5))
	var other := _train(hands, Vector2(7.5, 10), true, -1)
	seed(3)
	var both := 0
	var closest := INF
	var been := {}
	for i in 20000:
		if i % 97 == 0 and randf() < 0.4:
			hands._tap(100)
		hands.trains.advance(STEP)
		both += int(hands.trains._trains_on(100).size() > 1)
		for car in hands.trains.cars(one):
			for car_of_other in hands.trains.cars(other):
				closest = minf(closest, car.origin.distance_to(car_of_other.origin))
		for train in [one, other]:
			if train.track.size() == 1 and train.track[0].x == 100:
				been[[train.color, train.track[0].y]] = true
	check.same([both, closest > 0.5, been.size()], [0, true, 8], "two trains use a turntable one after the other, each in all four directions, however people tap, found %.2f" % closest)

func _reversing_on_the_turntable() -> void:
	var hands := _star()
	var train := _train(hands, MIDDLE, false)
	hands.trains.reverse(train)
	_tap(hands, BESIDE)
	_run(hands, 0.7)
	hands.trains.reverse(train)
	hands.trains.reverse(train)
	_run(hands, 1.5)
	check.same([train.way, train.track], [-1, [Vector2i(100, 2)] as Array[Vector2i]], "a train that is sent back while the deck turns still turns with it")
	train.goes = true
	_run(hands, 2)
	check.yes(_engine(hands, train).y < 5, "and then the wagons go ahead")
	hands = _star()
	train = _train(hands, Vector2(2.5, 5.5))
	_until(hands, func(): return _engine(hands, train).x > 6.5)
	_tap(hands, BESIDE)
	hands.trains.reverse(train)
	_run(hands, 3)
	check.same([_way(hands), train.way, _engine(hands, train).x < 5], [1, -1, true], "one that is sent back before it is on the deck leaves it, and then the deck turns")

## A train is sent back at each moment of its way over the three pieces.
func _reversing_on_each() -> void:
	var jump := 0.0
	var back := {}
	var stuck := 0
	for i in 90:
		var hands := Hands.new()
		_line(hands, Vector2i(0, 5), Vector2i(2, 5))
		_line(hands, Vector2i(16, 5), Vector2i(19, 5))
		hands.layout.put("turntable", Vector2i(3, 5), 0)
		hands.layout.put("drawbridge", Vector2i(6, 5), 0)
		hands.layout.put("long_bridge", Vector2i(9, 5), 0)
		var train := _train(hands, Vector2(1.5, 5.5))
		_run(hands, 0.5 + i * 0.1)
		var from := _engine(hands, train).x
		hands.trains.reverse(train)
		for entry in train.track:
			back[hands.layout.pieces[entry.x].kind] = true
		var last := hands.trains.cars(train)
		for frame in 150:
			hands.trains.advance(STEP)
			var now := hands.trains.cars(train)
			for car in 3:
				jump = maxf(jump, now[car].origin.distance_to(last[car].origin))
			last = now
		stuck += int(from > 3.5 and _engine(hands, train).x > from - 0.5)
	check.yes(back.has_all(["turntable", "drawbridge", "long_bridge"]) and stuck == 0 and jump < Feel.CRUISE * STEP * 1.05, "on each piece a train goes back without a jump, found %d stuck and %.3f" % [stuck, jump])

func _followed_on_the_deck() -> void:
	var hands := _star()
	var train := _train(hands, Vector2(5.0, 5.5))
	var camera := TableCamera.new()
	var follow := Follow.new()
	follow.start(train, hands.trains, camera)
	hands._tap(100)
	for i in 120:
		hands.trains.advance(STEP)
		follow.advance(hands.trains, camera, STEP)
	var before := camera.middle
	var jump := 0.0
	for i in 300:
		hands.trains.advance(STEP)
		follow.advance(hands.trains, camera, STEP)
		jump = maxf(jump, camera.middle.distance_to(before))
		before = camera.middle
	check.yes(_way(hands) == 1 and jump < Feel.CRUISE * STEP * 1.05 and camera.middle.distance_to(hands.trains.cars(train)[1].origin) < 0.001 and absf(camera.middle.x - MIDDLE.x) < 0.001, "the screen follows a train onto the deck and off to the side without a jump, found %.3f" % jump)
	camera.free()

func _hold(hands: Hands, at: Vector2) -> void:
	hands.down(1, at)
	hands.hold(1, at)

func _lifted_and_erased() -> void:
	for kind in Kinds.MOVING:
		var hands := _table(kind)
		_tap(hands, WATER)
		_run(hands, 0.3)
		_tap(hands, WATER)
		var place := WATER + Vector2(0, 0.05)
		_hold(hands, place)
		check.same([hands.held.has(1), hands.layout.moves, hands.layout.wishes], [true, {}, {}], "a %s can be lifted while it moves" % kind)
		_run(hands, 1)
		hands.cancel(1)
		check.same(_way(hands), 1, "and comes back as it was going to be")
		hands.erase(_piece(hands))
		check.same([hands.layout.owners_of(Vector2i(7, 5)), hands.can_take_back()], [[], true], "it can be erased")
		hands.take_back()
		var id := hands.layout.owner_of(Vector2i(7, 5))
		check.same([hands.layout.pieces[id].kind, hands.layout.pieces[id].way], [kind, 1], "and the arrow brings it back with its way")
	var hands := _star()
	var train := _train(hands, MIDDLE, false)
	check.same(hands.may_erase(100), false, "a turntable with a train on it is not erased")
	_tap(hands, BESIDE)
	_run(hands, 0.75)
	var stood := hands.trains.cars(train)
	_hold(hands, BESIDE)
	check.same([hands.trains.loose, train.stands], [[train] as Array[Trains.Train], stood], "if someone lifts it in the middle of a turn, the train stands loose where it is")
	hands.cancel(1)
	_tap(hands, BESIDE)
	_run(hands, 1)
	check.same([_way(hands), hands.layout.wishes], [1, {}], "and the deck does not turn below a loose train")

## A turntable from the box lies so that a train can go onto it.
func _deck_points_to_the_track() -> void:
	for case in [[Vector2i(0, 5), Vector2i(5, 5), Vector2(7.4, 5.7), 0], [Vector2i(7, 0), Vector2i(7, 5), Vector2(7.6, 7.4), 1]]:
		var hands := Hands.new()
		_line(hands, case[0], case[1])
		hands.bring(1, "turntable", Vector2(40, 40))
		hands.up(1, case[2])
		var id: int = hands.layout.pieces.keys().max()
		check.same([hands.layout.pieces[id].kind, hands.layout.pieces[id].way, hands.layout.is_joined(id)], ["turntable", case[3], true], "at the end of a line the deck points to it")
	for turn in 2:
		var hands := Hands.new()
		_line(hands, Vector2i(0, 0), Vector2i(0, 12) if turn else Vector2i(12, 0))
		hands.bring(1, "turntable", Vector2(40, 40))
		hands.up(1, Vector2(0.8, 6.4) if turn else Vector2(6.4, 0.8))
		var id: int = hands.layout.pieces.keys().max()
		check.same([hands.layout.pieces.size(), hands.layout.pieces[id].way], [11, turn], "in a line the deck lies along it")
	var hands := Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(5, 5))
	hands.layout.put("turntable", Vector2i(6, 5), 0, 100)
	hands.down(1, Vector2(4.5, 5.5))
	hands.move(1, Vector2(12.5, 5.5))
	hands.up(1, Vector2(12.5, 5.5))
	hands.down(1, Vector2(9.7, 5.5))
	hands.move(1, Vector2(13.5, 5.5))
	hands.up(1, Vector2(13.5, 5.5))
	check.yes(hands.layout.next(Vector3i(18, 11, 0)) != Vector2i.ZERO, "a line can be drawn on behind it")

func _opens_and_closes() -> void:
	var hands := _table("drawbridge")
	var ways := []
	for i in 2:
		_tap(hands, WATER)
		_run(hands, 2)
		ways.append(_way(hands))
	check.same(ways, [1, 0], "a tap raises the deck and another lowers it")
	_tap(hands, WATER)
	_run(hands, 0.6)
	var left := hands.layout.left_to_move(100)
	_tap(hands, WATER)
	_run(hands, STEP)
	check.yes(_way(hands) == 0 and absf(hands.layout.left_to_move(100) - (1 - left)) < 0.03, "a tap while it rises lowers it from there, without a jump")

func _stops_before_the_gap() -> void:
	for way in [1, -1]:
		var hands := _table("drawbridge")
		_tap(hands, WATER)
		_run(hands, 2)
		var train := _train(hands, Vector2(2.5 if way > 0 else 12.5, 5.5), true, way)
		var fell := 0
		_until(hands, func(): return train.waits > 0)
		for i in 280:
			hands.trains.advance(STEP)
			fell += int(train.track.any(func(entry): return entry.x == 100))
		check.same([fell, train.waits > 0, train.speed], [0, true, 0.0], "way %d: a train waits before an open bridge" % way)
		_run(hands, 2)
		check.same(train.way, -way, "and goes back after a while")
		_until(hands, func(): return train.way == way)
		_until(hands, func(): return train.waits > 0 and train.is_at_gate)
		_tap(hands, WATER)
		var early := 0
		for i in 60:
			hands.trains.advance(STEP)
			early += int(train.track.any(func(entry): return entry.x == 100))
		check.same(early, 0, "it does not start before the deck lies flat")
		check.yes(_until(hands, func(): return absf(_engine(hands, train).x - 7.5) > 3 and signf(_engine(hands, train).x - 7.5) == way, 5), "and then goes over it")
	var hands := _table("drawbridge")
	_tap(hands, WATER)
	_run(hands, 2)
	check.same(hands.trains.landing(MIDDLE), null, "no train can be dropped on an open bridge")
	check.same(hands.trains.landing(Vector2(5.4, 5.5)).track.any(func(entry): return entry.x == 100), false, "or reach onto it")

func _not_below_a_train() -> void:
	var tried := 0
	for part in 40:
		var hands := _table("drawbridge")
		var train := _train(hands, Vector2(1.5, 5.5))
		_run(hands, part * 0.1 + 0.3)
		hands._tap(100)
		var wrong := 0
		for i in 600:
			hands.trains.advance(STEP)
			var is_on := train.track.any(func(entry): return entry.x == 100)
			tried += int(is_on and _way(hands) == 0)
			wrong += int(is_on and (_moves(hands) or _way(hands) == 1))
		check.same([wrong, _way(hands)], [0, 1], "a tap %.1f s after the start opens it only when no train is on it" % (part * 0.1 + 0.3))
	check.yes(tried > 200, "and many taps came while a train was on it")
	var hands := _table("drawbridge")
	_train(hands, MIDDLE, false)
	hands._tap(100)
	_run(hands, 1)
	check.same([_way(hands), hands.layout.wishes], [0, {}], "below a train that stands on it, a tap does nothing, also not later")

func _two_trains_and_a_drawbridge() -> void:
	var hands := _table("drawbridge")
	var one := _train(hands, Vector2(1.5, 5.5))
	var other := _train(hands, Vector2(13.5, 5.5), true, -1)
	seed(4)
	var wrong := 0
	var over := {}
	for i in 30000:
		if i % 60 == 0 and randf() < 0.2:
			hands._tap(100)
		if i % 700 == 0:
			hands.trains.reverse([one, other].pick_random())
		hands.trains.advance(STEP)
		var on := hands.trains._trains_on(100)
		wrong += int(on.size() > 1 or on and (_moves(hands) or _way(hands) == 1))
		for train in on:
			over[train.color] = true
	check.same([wrong, over.size()], [0, 2], "two trains go over a drawbridge one after the other, and never over the gap, however people tap and turn them")

func _open_halves_are_found() -> void:
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	var hands := Hands.new()
	hands.layout.put("drawbridge", Vector2i(6, 5), 0, 100)
	var top := Vector2(6.9, 5.5) - Layout.lean * 0.8
	check.same(hands.layout.piece_at(top), 0, "above a closed drawbridge a finger finds the floor")
	hands.layout.change_way(100)
	check.same(hands.layout.piece_at(top), 100, "and above an open one its raised half")
	Layout.lean = Vector2.ZERO

## What the parts of the drawbridge show, from closed to open.
func _gates_and_lamps() -> void:
	var tops := []
	for left in [1.0, 0.65, 0.0]:
		var parts := Shapes.parts("drawbridge", 1, left)
		tops.append(["leaf", "arm"].map(func(name): return snappedf(parts.filter(func(part): return part[0] == name)[0][1].basis.y.y, 0.01)))
	check.yes(tops[0] == [1.0, 1.0] and tops[1][0] > 0.98 and tops[1][1] < 0.3 and tops[2][0] < 0.5 and tops[2][1] == 0.0, "the gates close before the halves rise, found %s" % [tops])
	check.same([Shapes.parts("drawbridge", 0, 0)[0][0], Shapes.parts("drawbridge", 1, 1)[0][0]], ["banks", "banks 1"], "the lamps change at once")
	var colors := func(name): return Shapes.piece(name).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var has := func(all, color): return Array(all).any(func(found): return found.is_equal_approx(color))
	check.same([has.call(colors.call("banks"), Shapes.SIGNAL_GO), has.call(colors.call("banks"), Shapes.SIGNAL_STOP), has.call(colors.call("banks 1"), Shapes.SIGNAL_GO), has.call(colors.call("banks 1"), Shapes.SIGNAL_STOP)],
		[true, false, false, true], "green while trains can go, and red otherwise")

func _bridge_over_three() -> Hands:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(3, 5))
	for x in [6, 7, 8]:
		_line(hands, Vector2i(x, -1), Vector2i(x, 11))
	hands.bring(1, "long_bridge", Vector2(40, 40))
	hands.up(1, Vector2(7.6, 5.7))
	_line(hands, Vector2i(11, 5), Vector2i(14, 5))
	return hands

func _long_bridge() -> void:
	var hands := _bridge_over_three()
	var id := hands.layout.owner_of(Vector2i(7, 5))
	check.same([hands.layout.pieces[id].kind, hands.layout.pieces[id].cell, hands.layout.below(id).size(), hands.layout.pieces.size()], ["long_bridge", Vector2i(4, 5), 3, 48], "a long bridge from the box goes over three tracks side by side, and all stay")
	var above := _train(hands, Vector2(2, 5.5))
	var below: Array = [6.5, 7.5, 8.5].map(func(x): return _train(hands, Vector2(x, 1.5)))
	var waits := 0
	var worst := 0.0
	var last := hands.trains.heights(above)
	var highest := 0.0
	var passed := {}
	for i in 210:
		hands.trains.advance(STEP)
		var now := hands.trains.heights(above)
		for car in 3:
			worst = maxf(worst, (now[car] - last[car]).abs().x)
			highest = maxf(highest, now[car].x)
		last = now
		waits += ([above] + below).filter(func(train): return train.waits > 0).size()
		for train in below:
			if _engine(hands, train).y > 6:
				passed[train.color] = true
	check.yes(waits == 0 and passed.size() == 3 and worst < 0.02 and is_equal_approx(highest, Kinds.BRIDGE_HEIGHT), "three trains pass below while one climbs over them, and none waits, found %d, %d, %.3f and %.2f" % [waits, passed.size(), worst, highest])
	check.yes(_until(hands, func(): return _engine(hands, above).x > 12), "it comes down on the other side")
	hands = _bridge_over_three()
	_tap(hands, Vector2(5, 5.5))
	check.same(hands.layout.pieces[id].turn, 0, "a tap does not turn a joined one")
	hands = Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(12, 5))
	hands.bring(1, "long_bridge", Vector2(40, 40))
	hands.up(1, Vector2(6.4, 5.8))
	check.same(hands.layout.pieces.values().map(func(piece): return piece.kind).count("straight"), 6, "it goes into a line that runs its own way")
	hands.down(1, Vector2(7.5, 2.5))
	hands.move(1, Vector2(7.5, 8.5))
	hands.up(1, Vector2(7.5, 8.5))
	check.same(hands.layout.below(hands.layout.owner_of(Vector2i(7, 5))).size(), 1, "and track can be drawn through below it")
	for number in 7:
		var under := hands.layout.fits("straight", Vector2i(3 + number, 5), 1)
		check.same(under, number in [2, 3] and not hands.layout.owners_of(Vector2i(3 + number, 5)).size() == 2 or number == 4 and hands.layout.owners_of(Vector2i(7, 5)).size() == 1, "only below its deck, at cell %d" % number)

func _long_bridge_lifted() -> void:
	var hands := _bridge_over_three()
	var id := hands.layout.owner_of(Vector2i(7, 5))
	var above := _train(hands, MIDDLE, false)
	check.same([above.track.size(), is_equal_approx(hands.trains.heights(above)[0].x, Kinds.BRIDGE_HEIGHT)], [1, true], "a train stands on the deck")
	var again := Saved.from_text(Saved.to_text(hands))
	check.same([again.trains.heights(again.trains.all[0]), again.layout.pieces], [hands.trains.heights(above), hands.layout.pieces], "also after a restart")
	hands.trains.free_piece(id)
	check.same([hands.trains.loose.size(), above.decks.size(), is_equal_approx(hands.trains.heights(above)[2].x, Kinds.BRIDGE_HEIGHT)], [1, 3, true], "and stays on it when it is loose")
	again = Saved.from_text(Saved.to_text(hands))
	check.same([again.trains.loose.size(), again.trains.loose[0].decks, again.trains.heights(again.trains.loose[0])], [1, above.decks, hands.trains.heights(above)], "after a restart too")
	var below := _train(hands, Vector2(8.5, 4.6), false)
	hands.trains.free_piece(id)
	hands.layout.lift(id)
	check.same([hands.trains.all, hands.trains.loose], [[below] as Array[Trains.Train], [] as Array[Trains.Train]], "without its bridge it would fall onto the train below, so it goes back into its box")

func _with_crashes() -> void:
	seed(6)
	var wrong := 0
	var crashed := 0
	for table in 30:
		for kind in Kinds.MOVING:
			var hands := _star() if kind == "turntable" else _table(kind)
			hands.trains.let_crash(true)
			_train(hands, Vector2(2.5, 5.5))
			_train(hands, Vector2(12.5, 5.5), true, [1, -1].pick_random())
			var ways := {}
			for i in 1800:
				if randf() < 0.01:
					hands._tap(100)
				if randf() < 0.002:
					hands.trains.reverse(hands.trains.all.pick_random()) if hands.trains.all else null
				hands.trains.advance(STEP)
				var on := hands.trains._trains_on(100)
				if _moves(hands) and on:
					wrong += int(kind == "drawbridge" or on.size() > 1 or on[0].track.size() > 1)
				for train in on:
					var entry: Vector2i = train.track.filter(func(it): return it.x == 100)[0]
					wrong += int(not _moves(hands) and hands.layout.is_closed(entry))
				ways[_way(hands)] = true
			crashed += hands.trains.crashes_version
			wrong += int(ways.size() < 2 and hands.trains.loose.is_empty())
	check.same(wrong, 0, "with crashes on, no train is on a closed way either, and nothing moves below one")
	check.yes(crashed > 10, "and some crash, found %d" % crashed)

func _animals_keep_off() -> void:
	seed(8)
	var hands := _star()
	hands.layout.put("drawbridge", Vector2i(10, 8), 0)
	hands.layout.put("long_bridge", Vector2i(-1, 9), 0)
	for i in 14:
		hands.layout.lay({"kind": ["cow", "dog", "girl"][i % 3], "cell": Vector2i(5 + i % 5, 2 + i / 2), "turn": 0})
	var wrong := 0
	var went := 0.0
	hands.walkers.advance(STEP)
	for i in 12000:
		if i % 200 == 0:
			hands._tap(100)
		hands.trains.advance(STEP)
		hands.walkers.advance(STEP)
		for it in hands.layout.walkers.values():
			went += float(it.at != it.goal)
			wrong += int(it.jumps == 0 and not hands.layout.is_free(Vector2i(it.at.floor())))
	check.yes(wrong == 0 and went > 1000, "animals and people keep off all three, found %d steps on them" % wrong)

func _saved() -> void:
	for kind in Kinds.MOVING:
		var hands := _table(kind)
		if kind == "turntable":
			_train(hands, MIDDLE, false)
		_tap(hands, WATER + Vector2(0, 0.9 if kind == "turntable" else 0.0))
		_run(hands, 0.5)
		check.yes(_moves(hands), "the %s moves" % kind)
		var again := Saved.from_text(Saved.to_text(hands))
		_run(hands, 2)
		check.same([again.layout.pieces, again.layout.moves], [hands.layout.pieces, {}], "a table that is saved while the %s moves has it as it was going to be" % kind)
		check.same(again.trains.all.map(again.trains.cars), hands.trains.all.map(hands.trains.cars), "with the train on it")
		_run(again, 1)
		check.same(_way(again), 1, "and it stays so")
	var text := '{"format": 1, "pieces": [{"id": 1, "kind": "%s", "cell": [0, 0], "turn": 0, "way": %d}], "trains": [{"color": "red", "track": [[1, 0, 1]], "at": 2.8}]}'
	for kind in Kinds.MOVING:
		check.same(Saved.from_text(text % [kind, 1]).layout.pieces[1].way, 0, "a file that puts a train where the %s is closed gets it open for the train" % kind)
		check.same(Saved.from_text(text % [kind, 2]), null, "and there is no third way")

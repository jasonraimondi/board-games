extends SceneTree

## The pieces of the train set that go into track which is already there.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
## The pieces that lie along a line, and the cells that they take there.
const ALONG := {"switch_left": 2, "switch_right": 2, "switch_three": 2, "cross": 1, "bridge": 5, "long_bridge": 7, "drawbridge": 3, "turntable": 3, "tunnel": 2, "road": 1, "station": 3, "crane": 3, "shed": 3, "wash": 3, "chimes": 3}

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_into_a_line()
	_onto_a_curve()
	_not_there()
	_beside_others()
	_cross()
	_cross_in_use()
	_cross_beside_curves()
	_four_switches()
	_taps()
	_rides()
	_end_stop()
	_station()
	_saved()
	_boxes_take_all()
	_random_drops()
	check.finish(self, "Pieces")

func _line(hands: Hands, from: Vector2i, to: Vector2i) -> void:
	var step := (to - from).sign()
	while from != to + step:
		if not hands.layout.put("straight", from, 0 if step.x else 1):
			check.yes(false, "a straight fits at %s" % from)
		from += step

## A ring of four curves and straights, from cell (0, 0) to (11, 7).
func _ring() -> Hands:
	var hands := Hands.new()
	for curve in [[10, 0, 0], [11, 6, 1], [1, 7, 2], [0, 1, 3]]:
		hands.layout.put("curve", Vector2i(curve[0], curve[1]), curve[2])
	_line(hands, Vector2i(2, 0), Vector2i(9, 0))
	_line(hands, Vector2i(2, 7), Vector2i(9, 7))
	_line(hands, Vector2i(0, 2), Vector2i(0, 5))
	_line(hands, Vector2i(11, 2), Vector2i(11, 5))
	return hands

func _drop(hands: Hands, kind: String, at: Vector2) -> Dictionary:
	hands.bring(9, kind, Vector2(-50, -50))
	hands.move(9, at)
	var drop := hands.drop_of(9)
	hands.up(9, at)
	return drop

func _train(hands: Hands, at: Vector2, goes := true) -> Trains.Train:
	hands.carry(1, at)
	hands.up(1, at)
	var train: Trains.Train = hands.trains.all.back()
	train.goes = goes
	return train

func _find(hands: Hands, kind: String) -> int:
	var found := hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind == kind)
	return found[0] if found else 0

## The kinds that a train comes over in this time, and how often it turns back.
func _ride(hands: Hands, train: Trains.Train, seconds := 40) -> Dictionary:
	var kinds := {}
	var turns := 0
	for i in roundi(seconds / STEP):
		var way := train.way
		hands.trains.advance(STEP)
		turns += int(train.way != way)
		for entry in train.track:
			kinds[hands.layout.pieces[entry.x].kind] = true
	return {"kinds": kinds.keys(), "turns": turns}

func _into_a_line() -> void:
	for case in [["switch_right", Vector2(5.2, 0.8), 2], ["bridge", Vector2(5.6, 0.3), 5]]:
		var hands := _ring()
		var before := hands.layout.pieces.duplicate(true)
		hands.bring(9, case[0], Vector2(-50, -50))
		hands.move(9, case[1])
		var drop := hands.drop_of(9)
		check.same([drop.take.size(), hands.layout.pieces], [case[2], before], "a %s above a line says what it will take the place of, and changes nothing yet" % case[0])
		hands.cancel(9)
		check.same(hands.layout.pieces, before, "a canceled touch leaves the line whole")
		drop = _drop(hands, case[0], case[1])
		var id := _find(hands, case[0])
		check.same(hands.layout.ends(id).filter(func(end): return hands.layout.next(end) != Vector2i.ZERO).size(), 2, "it is joined at both sides")
		check.same(before.keys().filter(func(old): return hands.layout.pieces.get(old) != before[old]), drop.take, "and no other piece has changed")
		var ride := _ride(hands, _train(hands, Vector2(5, 7.5)))
		check.yes(case[0] in ride.kinds and ride.turns == 0, "a train still goes around, over the %s" % case[0])
	var hands := _ring()
	_line(hands, Vector2i(5, -4), Vector2i(5, 4))
	_drop(hands, "bridge", Vector2(5.5, 0.5))
	var bridge := _find(hands, "bridge")
	check.same([hands.layout.pieces[bridge].cell, hands.layout.below(bridge).size() == 1], [Vector2i(3, 0), true], "a bridge on a crossing takes one line over the other")
	for turn in 2:
		hands = Hands.new()
		_line(hands, Vector2i(6, 0), Vector2i(6, 12))
		hands.layout.put("bridge", Vector2i(20, 20), turn, 50)
		hands.down(1, Vector2(22.5, 20.5) if turn == 0 else Vector2(20.5, 22.5))
		hands.hold(1, Vector2(22.5, 20.5) if turn == 0 else Vector2(20.5, 22.5))
		hands.move(1, Vector2(6.6, 6.4))
		check.same([hands.landing(1).turn, hands.drop_of(1).take.size()], [turn, 5 * turn], "a bridge goes %s a line, as it lies in the hand" % ["over", "into"][turn])

func _onto_a_curve() -> void:
	var hands := _ring()
	var drop := _drop(hands, "switch_right", Vector2(11, 1))
	var piece: Dictionary = hands.layout.pieces[_find(hands, "switch_right")]
	check.same([drop.take.size(), piece.cell, piece.way], [1, Vector2i(10, 0), 1], "a switch takes the place of a curve, and is set along it")
	check.same(_ride(hands, _train(hands, Vector2(5, 7.5))).turns, 0, "so that trains still go around")

func _not_there() -> void:
	var hands := _ring()
	var before := hands.layout.pieces.duplicate(true)
	for kind in ["curve", "bend_right", "tree"]:
		_drop(hands, kind, Vector2(5.5, 0.6))
		check.same(before.keys().filter(func(id): return not hands.layout.pieces.has(id)), [], "a %s, which would break the line, takes no place in it" % kind)
	hands = _ring()
	var train := _train(hands, Vector2(5.5, 0.5), false)
	var below := train.track.map(func(entry): return entry.x)
	var taken := []
	for i in 40:
		hands.bring(9, "switch_right", Vector2(-50, -50))
		hands.move(9, Vector2(3 + i * 0.13, 0.7))
		taken.append_array(hands.drop_of(9).take)
		hands.cancel(9)
	check.same([taken.any(func(id): return id in below), taken.is_empty()], [false, false], "track below a train is not replaced, but that beside it")
	hands.bring(9, "cross", Vector2(-50, -50))
	hands.move(9, Vector2(5.5, 0.5))
	var offered: Array = hands.drop_of(9).take.duplicate()
	hands.trains.clear()
	check.same([offered, hands.drop_of(9).take.size()], [[], 1], "until the train has gone, also below a finger that rests")
	hands.cancel(9)
	hands = Hands.new()
	_line(hands, Vector2i(0, 0), Vector2i(5, 0))
	check.same([_drop(hands, "switch_right", Vector2(6.0, 0.6)).take, hands.layout.next(Vector3i(12, 1, 0)) != Vector2i.ZERO], [[], true], "at the end of a line a piece goes on from it")

func _beside_others() -> void:
	var hands := Hands.new()
	hands.down(1, Vector2(0.5, 0.5))
	hands.move(1, Vector2(9.5, 0.5))
	_drop(hands, "switch_right", Vector2(5, 0.9))
	check.yes(_find(hands, "switch_right") > 0, "a switch goes into a line that someone still draws")
	hands.move(1, Vector2(12.5, 0.5))
	hands.move(1, Vector2(1.5, 0.5))
	hands.up(1, Vector2(1.5, 0.5))
	check.same([_find(hands, "switch_right") > 0, hands.layout.owner_of(Vector2i(10, 0))], [true, 0], "who draws on and takes back, but only up to the switch")

func _cross() -> void:
	var hands := _ring()
	check.same(_drop(hands, "cross", Vector2(5.4, 0.7)).take.size(), 1, "a cross takes the place of one straight")
	var id := _find(hands, "cross")
	var open := hands.layout.loose_ends().duplicate()
	open.sort()
	check.same(open, [Vector3i(11, 0, 3), Vector3i(11, 2, 1)], "its two other sides are open")
	check.same(_ride(hands, _train(hands, Vector2(5, 7.5))).turns, 0, "trains still go around over it")
	hands.trains.clear()
	for side in [-1, 1]:
		hands.down(1, Vector2(5.5, 0.5))
		hands.move(1, Vector2(5.5, 0.5 + side * 3))
		hands.up(1, Vector2(5.5, 0.5 + side * 3))
		check.same(hands.layout.loose_ends().any(func(end): return Kinds.place_of(end).distance_to(Vector2(5.5, 0.5 + side * 3)) < 1.1), true, "a finger that comes down on it and goes %s draws from that side" % ("up" if side < 0 else "down"))
	var train := _train(hands, Vector2(5.5, 2.4))
	train.way = 1 if hands.trains.cars(train)[0].x.y < 0 else -1
	for i in 120:
		hands.trains.advance(STEP)
	check.yes(hands.trains.cars(train)[1].origin.y < 0 and absf(hands.trains.cars(train)[1].origin.x - 5.5) < 0.01, "a train goes straight through it")
	hands.trains.clear()
	hands.down(1, Vector2(5.9, 0.9))
	hands.hold(1, Vector2(5.9, 0.9))
	check.same([hands.held[1].id, hands.layout.is_free(Vector2i(5, 0))], [id, false], "a finger lifts it as one piece")
	hands.cancel(1)
	hands = _ring()
	_drop(hands, "cross", Vector2(5.5, 0.5))
	hands.down(1, Vector2(5.5, -4.5))
	hands.move(1, Vector2(5.5, 4.5))
	hands.up(1, Vector2(5.5, 4.5))
	check.same([hands.layout.owner_of(Vector2i(5, -1)) > 0, hands.layout.owner_of(Vector2i(5, 1)) > 0, hands.layout.loose_ends().size()], [true, true, 2], "a line that is drawn over a cross goes through it")
	hands = _ring()
	_line(hands, Vector2i(5, -3), Vector2i(5, 3))
	var before := hands.layout.loose_ends().size()
	check.same([_drop(hands, "cross", Vector2(5.5, 0.5)).take.size(), hands.layout.loose_ends().size()], [2, before], "on two straights that cross it takes the place of both")

func _cross_in_use() -> void:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 8), Vector2i(16, 8))
	_line(hands, Vector2i(8, 0), Vector2i(8, 16))
	_drop(hands, "cross", Vector2(8.5, 8.5))
	var id := _find(hands, "cross")
	_train(hands, Vector2(3, 8.5))
	_train(hands, Vector2(8.5, 3))
	var both := 0
	var crossed := {}
	for i in 7200:
		hands.trains.advance(STEP)
		var inside := hands.trains.all.filter(func(train): return train.track.any(func(entry): return entry.x == id))
		both += int(inside.size() > 1)
		for train in inside:
			crossed[train.color] = true
	check.same([both, crossed.size()], [0, 2], "two trains use a cross one after the other")
	hands = Hands.new()
	_line(hands, Vector2i(0, 8), Vector2i(16, 8))
	_line(hands, Vector2i(8, 0), Vector2i(8, 16))
	_drop(hands, "cross", Vector2(8.5, 8.5))
	hands.trains.let_crash(true)
	for at in [Vector2(5, 8.5), Vector2(8.5, 5)]:
		var train := _train(hands, at)
		train.way = 1 if hands.trains.cars(train)[0].x.x + hands.trains.cars(train)[0].x.y > 0 else -1
	for i in 240:
		hands.trains.advance(STEP)
	check.same([hands.trains.all.size(), hands.trains.loose.size()], [0, 2], "with crashes on they crash there")

## No other track can go through a curve or a bend, so a cross goes to the next straight.
func _cross_beside_curves() -> void:
	for turn in 4:
		for case in [["curve", 0.5], ["bend_right", 0.5], ["bend_left", 0.5]]:
			var hands := Hands.new()
			hands.layout.put(case[0], Vector2i.ZERO, turn)
			var ends := hands.layout.ends(1)
			for end in ends:
				_line(hands, Kinds.cell_ahead(end), Kinds.cell_ahead(end) + Kinds.STEPS[end.z] * 4)
			var at := hands.layout.spot(1, hands.layout.length(1) * case[1]).origin
			var drop := _drop(hands, "cross", at)
			check.same([drop.take.size(), hands.layout.pieces[1].kind, ends.has(drop.joins[0]) or ends.has(Kinds.opposite(drop.joins[0])) or ends.has(Kinds.opposite(drop.joins[1]))], [1, case[0], true], "a cross on a %s goes to the straight beside it" % case[0])

## The box has a left and a right switch. On which side of the line the finger is decides where the branch goes, and so which way
## along the line it leaves.
func _four_switches() -> void:
	for is_upright in [false, true]:
		var forms := {}
		for kind in ["switch_left", "switch_right"]:
			for side in [-1, 1]:
				var hands := Hands.new()
				_line(hands, Vector2i.ZERO, Vector2i(0, 12) if is_upright else Vector2i(12, 0))
				# Seen along x. A line down the table is the same after a quarter turn.
				var at := Vector2(6.2, side * 0.5)
				var drop := _drop(hands, kind, (at.rotated(PI / 2) if is_upright else at) + Vector2(0.5, 0.5))
				var ends := hands.layout.ends(_find(hands, kind))
				var turn := 1 if is_upright else 0
				forms[[kind, side]] = [drop.take.size(), "ahead" if (ends[1].z - turn + 4) % 4 == 0 else "back", "right" if (ends[2].z - turn + 4) % 4 == 1 else "left"]
		check.same(forms, {["switch_left", -1]: [2, "ahead", "left"], ["switch_left", 1]: [2, "back", "right"], ["switch_right", -1]: [2, "back", "left"], ["switch_right", 1]: [2, "ahead", "right"]},
			"both switches go into a line %s the table, each both ways, so that the branch can leave on either side and either way" % ("down" if is_upright else "across"))
	var ways := {}
	for i in 10:
		var hands := Hands.new()
		_line(hands, Vector2i.ZERO, Vector2i(12, 0))
		_drop(hands, "switch_three", Vector2(6.05 + i * 0.1, 0.5))
		ways[hands.layout.pieces[_find(hands, "switch_three")].turn] = true
	check.same(ways.keys().size(), 2, "a switch with three ways lies either way too, once the finger moves along the line by half a cell")

func _taps() -> void:
	for case in [["switch_right", [1, 0, 1]], ["switch_y", [1, 0, 1]], ["switch_three", [1, 2, 0]]]:
		var hands := Hands.new()
		_line(hands, Vector2i(-6, 0), Vector2i(-1, 0))
		var id := hands.layout.put(case[0], Vector2i.ZERO, 0)
		var ways := []
		for i in 3:
			hands.down(1, Vector2(1.5, 0.5))
			hands.up(1, Vector2(1.5, 0.5))
			ways.append(hands.layout.pieces[id].way)
		check.same(ways, case[1], "taps step through the ways of a %s" % case[0])
	for kind in ["switch_y", "switch_three"]:
		var tips := range(Kinds.ways(kind)).map(func(way): return _tip(kind if way == 0 else "%s %d" % [kind, way]))
		check.same(tips, {"switch_y": [Vector2(1, 1), Vector2(1, -1)], "switch_three": [Vector2(1, 0), Vector2(1, 1), Vector2(1, -1)]}[kind], "the arrow of a %s points along each of them" % kind)

## The cell in which the painted arrow ends.
func _tip(shape: String) -> Vector2:
	var arrays := Shapes.piece(shape).surface_get_arrays(0)
	var found := Vector3.ZERO
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if arrays[Mesh.ARRAY_COLOR][i].is_equal_approx(Shapes.WAY) and arrays[Mesh.ARRAY_VERTEX][i].length() > found.length():
			found = arrays[Mesh.ARRAY_VERTEX][i]
	return Vector2(found.x, found.z).round()

## Along every path of every piece, both ways, with a line of track at each end.
func _rides() -> void:
	for kind in Kinds.ALL:
		for path in Kinds.paths[kind].size():
			var hands := Hands.new()
			var id := hands.layout.put(kind, Vector2i.ZERO, 1, 1, path if Kinds.ways(kind) > 1 else 0)
			for end in hands.layout.ends(id):
				_line(hands, Kinds.cell_ahead(end), Kinds.cell_ahead(end) + Kinds.STEPS[end.z] * 5)
			var numbers: Array = Kinds.paths[kind][path].slice(0, 2).filter(func(number): return number < hands.layout.ends(id).size())
			for number in numbers:
				var end: Vector3i = hands.layout.ends(id)[number]
				var train := _train(hands, Kinds.place_of(end) + Vector2(Kinds.STEPS[end.z]) * 3.5)
				var toward := Vector2(-Kinds.STEPS[end.z])
				train.way = 1 if hands.trains.cars(train)[0].x.dot(toward) > 0 else -1
				var last := hands.trains.cars(train)[1].origin
				var jumps := 0
				var been := {}
				# A train stands at a station for a while, sleeps in a shed and is slow in a wash.
				for i in {"castle": 1200, "station": 720, "shed": 1380, "wash": 720}.get(kind, 420):
					hands.trains.advance(STEP)
					var at := hands.trains.cars(train)[1].origin
					jumps += int(at.distance_to(last) > 2 * STEP + 0.001)
					last = at
					been[Vector2i(at.floor())] = true
				var goal := Kinds.cell_ahead(hands.layout.ends(id)[numbers[1 - numbers.find(number)]]) if numbers.size() > 1 else Kinds.cell_ahead(end)
				check.same([jumps, been.has(goal)], [0, true], "%s: a train goes along path %d from end %d" % [kind, path, number])
				hands.trains.clear()

func _end_stop() -> void:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 0), Vector2i(7, 0))
	_line(hands, Vector2i(9, 0), Vector2i(14, 0))
	_drop(hands, "end_stop", Vector2(8.4, 0.7))
	var stop: Dictionary = hands.layout.pieces[_find(hands, "end_stop")]
	check.same([stop.cell, hands.layout.loose_ends().size()], [Vector2i(8, 0), 3], "an end stop closes the end of a line, and joins nothing behind it")
	var train := _train(hands, Vector2(4, 0.5))
	var other := _train(hands, Vector2(12, 0.5), false)
	var front := 0.0
	var turns := 0
	for i in 1500:
		var way := train.way
		hands.trains.advance(STEP)
		turns += int(way != train.way)
		for car in hands.trains.cars(train):
			front = maxf(front, car.origin.x + 0.41)
	check.yes(front > 8.6 and front < 8.7 and turns >= 2, "a train stops before its beam and goes back, found %.2f and %d turns" % [front, turns])
	check.same(hands.trains.all, [train, other] as Array[Trains.Train], "and leaves the one behind it alone")

func _station() -> void:
	for side in [-1, 1]:
		var hands := _ring()
		_drop(hands, "station", Vector2(5.5, 0.5 + side * 0.8))
		var id := _find(hands, "station")
		check.same([hands.layout.ends(id).filter(func(end): return hands.layout.next(end) != Vector2i.ZERO).size(), hands.layout.cells_of(id).has(Vector2i(5, side))], [2, true], "a station goes into the line with its platform on the side of the finger")

## Every kind on one table, with a train on each piece in turn.
func _saved() -> void:
	for kind in Kinds.ALL.keys().filter(func(kind): return Kinds.ALL[kind].ends):
		for way in Kinds.ways(kind):
			var hands := Hands.new()
			if kind == "drawbridge" and way:
				continue
			hands.layout.put(kind, Vector2i(5, 5), 3, 7, way)
			for end in hands.layout.ends(7):
				_line(hands, Kinds.cell_ahead(end), Kinds.cell_ahead(end) + Kinds.STEPS[end.z] * 3)
			var train := _train(hands, hands.layout.spot(7, 0.3, way if kind == "turntable" else 0).origin, false)
			var again := Saved.from_text(Saved.to_text(hands))
			check.same([again.layout.pieces, again.trains.all[0].track, again.trains.cars(again.trains.all[0])], [hands.layout.pieces, train.track, hands.trains.cars(train)], "a %s set to %d is saved with the train on it" % [kind, way])
	var bad := '{"format": 1, "pieces": [{"id": 1, "kind": "switch_three", "cell": [0, 0], "turn": 0, "way": 3}], "trains": []}'
	check.same([Saved.from_text(bad), Saved.from_text(bad.replace("3}", "2}")) != null], [null, true], "a switch with three ways has no fourth")
	check.same(Saved.from_text(bad.replace("switch_three", "cross").replace("3}", "1}")), null, "and a cross has none to set")
	for kind in ["switch_left", "switch_right", "switch_y", "switch_three"]:
		var hands := Hands.new()
		var id := hands.layout.put(kind, Vector2i(5, 5), 0)
		var ends := hands.layout.ends(id)
		for i in ends.size():
			if Kinds.entries[kind][i]:
				_line(hands, Kinds.cell_ahead(ends[i]), Kinds.cell_ahead(ends[i]) + Kinds.STEPS[ends[i].z] * 2)
		var middle := Vector2(5, 5) + Kinds.middle(kind, 0)
		hands.layout.take(id)
		hands.layout.put("straight", Vector2i(5, 5) + Kinds.ALL[kind].cells[0], 0)
		_drop(hands, kind, middle)
		var again := Saved.from_text(Saved.to_text(hands))
		check.same(again.layout.pieces if again else {}, hands.layout.pieces, "a %s that took the place of a straight and is joined at its far ends alone is saved" % kind)

## Whatever the box gives goes into a line as one piece, without a gap.
func _boxes_take_all() -> void:
	for kind in ALONG:
		var hands := _ring()
		check.same([_drop(hands, kind, Vector2(5.6, 7.7)).take.size(), _ride(hands, _train(hands, Vector2(5.5, 0.5))).turns], [ALONG[kind], 0], "a %s goes into a ring, and trains still go around" % kind)

## On tables that grow by random drops, none may loosen a joint of a piece that stays, or change one that it did not announce.
func _random_drops() -> void:
	seed(53)
	var kinds := Kinds.ALL.keys().filter(func(kind): return Kinds.ALL[kind].ends)
	var wrong := [0, 0, 0]
	var seen := {}
	for table in 60:
		var hands := _ring()
		_line(hands, Vector2i(5, -4), Vector2i(5, 11))
		_train(hands, Vector2(2.5, 7.5))
		for i in 40:
			hands.trains.advance(STEP * 20)
			var before := hands.layout.pieces.duplicate(true)
			var loose := hands.layout.loose_ends().duplicate()
			var on: int = before.keys().pick_random()
			var drop := _drop(hands, kinds.pick_random(), hands.layout.spot(on, 0.5).origin + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 0.6))
			var kept := before.keys().filter(func(id): return id not in drop.take)
			wrong[0] += int(kept.any(func(id): return _place(hands.layout.pieces.get(id, {})) != _place(before[id])))
			wrong[1] += hands.layout.loose_ends().filter(func(end): return end not in loose and hands.layout._ends[end].x in kept).size()
			wrong[2] += int(hands.trains.all.size() != 1 or drop.take.any(func(id): return hands.layout.pieces.has(id)))
			if drop.take:
				seen[drop.place.kind] = seen.get(drop.place.kind, 0) + 1
	print("Pieces that took the place of others: %s" % seen)
	check.same(wrong, [0, 0, 0], "a drop changes only what it says, and loosens no joint")
	check.yes(seen.size() >= 4 and seen.values().max() > 50, "often enough")

static func _place(piece: Dictionary) -> Array:
	return [piece.get("kind"), piece.get("cell"), piece.get("turn")]

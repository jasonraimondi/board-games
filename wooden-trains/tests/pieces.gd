extends SceneTree

## The pieces of the train set that go into track which is already there.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_into_a_line()
	_onto_a_curve()
	_not_there()
	_beside_others()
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
	check.same([hands.layout.pieces[bridge].cell, hands.layout.below(bridge) > 0], [Vector2i(3, 0), true], "a bridge on a crossing takes one line over the other")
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

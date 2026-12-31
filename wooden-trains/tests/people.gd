extends SceneTree

## Several people who build in the same place: single pieces that are lifted and moved, and trains that lose their track.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Traffic := preload("res://tests/traffic.gd")
const Trains := preload("res://trains.gd")
const TABLES := 5
const EVENTS := 10000
const FIELD := Vector2(13, 9)

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_landing()
	_lifting_from_a_stroke()
	_track_under_a_train()
	_four_people()
	check.finish(self, "People")

func _line(hands: Hands, y: int, from: int, to: int) -> void:
	for x in range(from, to):
		hands.layout.put("straight", Vector2i(x, y), 0)

func _lift(hands: Hands, finger: int, at: Vector2) -> void:
	hands.down(finger, at)
	hands.hold(finger, at)

func _lying(hands: Hands) -> Array:
	var all := hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])
	all.sort()
	return all

func _landing() -> void:
	var hands := Hands.new()
	for piece in [[Vector2i(4, 2), 0], [Vector2i(5, 4), 1], [Vector2i(3, 5), 2], [Vector2i(2, 3), 3]]:
		hands.layout.put("curve", piece[0], piece[1])
	var ring := _lying(hands)
	_lift(hands, 1, Vector2(4.5, 2.5))
	hands.up(1, Vector2(4.5, 2.6))
	check.same(_lying(hands), ring, "a piece that is lifted and let go stays where it was")
	_lift(hands, 1, Vector2(4.5, 2.5))
	hands.move(1, Vector2(12, 8))
	check.same(hands.landing(1), {"kind": "curve", "cell": Vector2i(11, 7), "turn": 0}, "on the bare floor it keeps its turn")
	hands.up(1, Vector2(12, 8))
	_lift(hands, 1, Vector2(11.5, 7.5))
	for corner in [Vector2(4.9, 3.2), Vector2(5.6, 2.4)]:
		hands.move(1, corner)
		check.same(hands.landing(1), {"kind": "curve", "cell": Vector2i(4, 2), "turn": 0}, "it takes the place with two joints, also if others are nearer")
	hands.up(1, Vector2(5.6, 2.4))
	check.same(_lying(hands), ring, "and the ring is whole again")
	hands = Hands.new()
	for x in 6:
		_line(hands, x, 0, 6)
	var full := _lying(hands)
	hands.layout.put("curve", Vector2i(20, 20), 2)
	_lift(hands, 1, Vector2(20.5, 20.5))
	hands.up(1, Vector2(3, 3))
	check.same([hands.layout.pieces.size(), full.size() + 1, hands.layout.owner_of(Vector2i(20, 20)) > 0], [37, 37, true], "a piece that fits nowhere goes back")
	_lift(hands, 1, Vector2(20.5, 20.5))
	hands.move(1, Vector2(30, 30))
	hands.down(2, Vector2(20.5, 23.5))
	hands.move(2, Vector2(20.5, 17))
	check.same(hands.layout.pieces.values().filter(func(piece): return piece.cell == Vector2i(20, 20)), [], "nobody lays track in the old place of a held piece")
	hands.cancel(1)
	check.same(hands.layout.pieces.values().filter(func(piece): return piece.cell == Vector2i(20, 20)).size(), 1, "so that it can go back")
	hands = Hands.new()
	hands.layout.put("straight", Vector2i(0, 0), 0)
	hands.layout.put("straight", Vector2i(9, 0), 0)
	_lift(hands, 1, Vector2(0.5, 0.5))
	_lift(hands, 2, Vector2(9.5, 0.5))
	hands.move(1, Vector2(5.5, 5.5))
	hands.move(2, Vector2(5.5, 5.4))
	check.same([hands.landing(1).cell, hands.landing(2).cell], [Vector2i(5, 5), Vector2i(5, 5)], "two people are offered one place")
	hands.up(1, Vector2(5.5, 5.5))
	check.yes(hands.landing(2).cell != Vector2i(5, 5), "the first one gets it, and the other is offered another")
	hands.up(2, Vector2(5.5, 5.4))
	check.same(hands.layout.pieces.size(), 2, "and both pieces lie")

func _lifting_from_a_stroke() -> void:
	var hands := Hands.new()
	hands.down(1, Vector2(0.5, 0.5))
	hands.move(1, Vector2(6.0, 0.5))
	var end: Vector3i = hands.strokes[1].end()
	_lift(hands, 2, Vector2(2.5, 0.5))
	check.same([hands.held.size(), hands.strokes[1].end()], [1, end], "a piece can be lifted out of a line that someone draws")
	hands.move(1, Vector2(9.0, 0.5))
	check.same(hands.layout.owner_of(Vector2i(8, 0)) > 0, true, "and the line goes on")
	check.yes(hands.strokes[1].laid.all(func(entry): return hands.layout.pieces.has(entry[0])), "without the piece that is gone")
	hands.move(1, Vector2(4.1, 0.5))
	check.same([hands.layout.owner_of(Vector2i(4, 0)), hands.layout.pieces.size()], [0, 3], "a drag back takes up the part after the gap")
	hands.drop()
	check.same([_lying(hands).has(["straight", Vector2i(2, 0), 0]), hands.held], [true, {}], "and the held piece returns when all fingers are dropped")

func _track_under_a_train() -> void:
	var hands := Hands.new()
	_line(hands, 0, 0, 20)
	hands.carry(1, Vector2(10, 0.5))
	hands.up(1, Vector2(10, 0.5))
	hands.carry(1, Vector2(3, 0.5))
	hands.up(1, Vector2(3, 0.5))
	var train: Trains.Train = hands.trains.all[0]
	var runs: Trains.Train = hands.trains.all[1]
	train.goes = true
	hands.trains.advance(0.05)
	var stood := hands.trains.cars(train)
	var whole := _lying(hands)
	_lift(hands, 1, Vector2(10.5, 5))
	check.same(hands.held, {}, "the bare floor cannot be lifted")
	hands._touched[1] = hands.layout.owner_of(Vector2i(10, 0))
	hands.hold(1, Vector2(10.5, 0.5))
	check.same([hands.trains.all, hands.trains.loose, hands.held.size()], [[runs] as Array[Trains.Train], [train] as Array[Trains.Train], 1], "track that is lifted from under a train leaves it loose")
	hands.trains.advance(1.0)
	check.same([hands.trains.cars(train), hands.next_color()], [stood, 2], "it stands where it was and is not in the box")
	hands.cancel(1)
	check.same(_lying(hands), whole, "the piece returns below it")
	runs.goes = true
	var closest := INF
	for i in 1200:
		hands.trains.advance(1 / 60.0)
		closest = minf(closest, stood[2].origin.x - hands.trains.cars(runs)[0].origin.x - 0.82)
	check.yes(closest > 0 and closest < 2, "another train turns back in front of it, found %.2f" % closest)
	hands.down(1, stood[0].origin)
	hands.up(1, stood[0].origin)
	check.same([train.goes, hands.trains.loose.size()], [true, 1], "a tap does nothing to it")
	runs.goes = false
	hands.down(1, stood[0].origin)
	hands.move(1, Vector2(15, 0.6))
	check.same([hands.trains.loose.size(), hands.carried[1].color], [0, 0], "a drag lifts it")
	hands.up(1, Vector2(15, 0.6))
	check.same([hands.trains.all.size(), hands.trains.all[1].color, hands.trains.loose.size()], [2, 0, 0], "and brings it back onto track")
	hands = Hands.new()
	_line(hands, 0, 0, 12)
	hands.carry(1, Vector2(3, 0.5))
	hands.up(1, Vector2(3, 0.5))
	runs = hands.trains.all[0]
	runs.goes = true
	while hands.layout.busy.size() == runs.track.size():
		hands.trains.advance(1 / 60.0)
	var ahead: int = hands.layout.next(hands.trains._joint_ahead(runs)).x
	_lift(hands, 1, Vector2(hands.layout.pieces[ahead].cell) + Vector2(0.95, 0.5))
	check.same([hands.held.size(), hands.trains.loose.size()], [1, 0], "track ahead of a train can be lifted")
	var furthest := 0.0
	for i in 60:
		hands.trains.advance(1 / 60.0)
		furthest = maxf(furthest, hands.trains.cars(runs)[0].origin.x + 0.41)
	check.yes(furthest <= hands.held[1].piece.cell.x + 0.01, "and it stops at the end, found %.2f" % furthest)

func _near_toys(hands: Hands) -> Vector2:
	if hands.trains.loose and randf() < 0.1:
		return hands.trains.cars(hands.trains.loose.pick_random())[1].origin
	if hands.layout.pieces and randf() < 0.6:
		return hands.layout.spot(hands.layout.pieces.keys().pick_random(), randf()).origin
	return Vector2(randf_range(0, FIELD.x), randf_range(0, FIELD.y))

func _count(pieces: Array) -> Dictionary:
	var found := {}
	for kind in Kinds.ALL:
		found[kind] = 0
	for piece in pieces:
		found[piece.kind] += 1
	return found

## What every other person has in hand.
func _others(hands: Hands, finger: int) -> Array:
	var found := []
	for other in range(1, 5):
		if other != finger:
			found.append([hands.strokes.has(other), hands.carried.get(other, {}).duplicate(), hands.held.get(other, {}).duplicate(true)])
	return found

func _four_people() -> void:
	seed(3)
	var wrong := {"cells": 0, "pieces": 0, "trains": 0, "others": 0}
	var seen := {"lifts": 0, "moves": 0, "back": 0, "away": 0, "canceled": 0, "loose": 0, "loose again on track": 0, "trains": 0, "added": 0, "replaced": 0}
	for table in TABLES:
		var hands := Hands.new()
		var at := {}
		var were_loose := {}
		for event in EVENTS:
			var finger := randi_range(1, 4)
			var pieces := hands.layout.pieces.duplicate()
			var in_hand: Array = hands.held.values().map(func(held): return held.piece)
			var before := _count(pieces.values() + in_hand)
			var others := _others(hands, finger)
			var own: Dictionary = hands.held.get(finger, {})
			var stroke: RefCounted = hands.strokes.get(finger)
			var may_go: Array = stroke.laid.map(func(entry): return entry[0]) if stroke else []
			var trains := hands.trains.all.size() + hands.trains.loose.size() + hands.carried.size()
			var loose := hands.trains.loose.size()
			var running := hands.trains.all.size()
			var is_same_count := true
			if not at.has(finger):
				at[finger] = _near_toys(hands)
				if randf() < 0.15:
					hands.carry(finger, at[finger])
				else:
					hands.down(finger, at[finger])
					if randf() < 0.5:
						hands.hold(finger, at[finger])
						seen.lifts += int(hands.held.has(finger))
						seen.loose += hands.trains.loose.size() - loose
						if hands.held.has(finger):
							may_go = pieces.keys().filter(func(id): return pieces[id] == hands.held[finger].piece)
			elif randf() < 0.12:
				var end := randf()
				if end < 0.1:
					hands.cancel(finger)
					if own:
						seen.canceled += 1
						wrong.pieces += int(own.piece not in hands.layout.pieces.values())
				elif end < 0.15 and own:
					hands.put_away(finger)
					seen.away += 1
					before[own.piece.kind] -= 1
				else:
					var place: Dictionary = hands.landing(finger) if own else {}
					var added: Array = hands.drop_of(finger).put if own else []
					# A drop onto track takes the place of pieces, and says which.
					var replaced: Array = hands.drop_of(finger).take if own else []
					may_go = may_go + replaced
					for id in replaced:
						before[pieces[id].kind] -= 1
						seen.replaced += 1
					for piece in added:
						before[piece[0]] += 1
					seen.added += added.size()
					hands.up(finger, at[finger])
					is_same_count = stroke == null
					if own:
						seen["back" if place == own.piece else "moves"] += 1
						wrong.pieces += int(place not in hands.layout.pieces.values())
					if hands.trains.all.size() > running:
						seen["loose again on track"] += int(were_loose.erase(hands.trains.all.back().color))
				at.erase(finger)
			else:
				at[finger] = (at[finger] + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 1.5)).clamp(Vector2.ZERO, FIELD)
				hands.move(finger, at[finger])
				is_same_count = stroke == null
			wrong.others += int(_others(hands, finger) != others)
			wrong.pieces += pieces.keys().filter(func(id): return id not in may_go and not hands.layout.pieces.has(id)).size()
			if is_same_count:
				wrong.pieces += int(_count(hands.layout.pieces.values() + hands.held.values().map(func(held): return held.piece)) != before)
			wrong.trains += int(hands.trains.all.size() + hands.trains.loose.size() + hands.carried.size() > Trains.MOST)
			wrong.trains += int(not at.has(finger) and hands.trains.all.size() + hands.trains.loose.size() + hands.carried.size() < trains - 1)
			for train in hands.trains.loose:
				were_loose[train.color] = true
			for train in hands.trains.all:
				train.goes = true
			hands.trains.advance(1 / 30.0)
			wrong.cells += _wrong_cells(hands)
			wrong.trains += _wrong_trains(hands)
			seen.trains = maxi(seen.trains, hands.trains.all.size())
	print("%d events by four people: %s" % [TABLES * EVENTS, seen])
	check.same(wrong, {"cells": 0, "pieces": 0, "trains": 0, "others": 0}, "one owner for each cell, no piece lost or doubled, no train on another or off the track, and nobody loses what is in the hand")
	check.yes(seen.values().all(func(count): return count >= 5), "everything happens often enough, found %s" % seen)

func _wrong_cells(hands: Hands) -> int:
	var owners := {}
	var wrong := 0
	for piece in hands.layout.pieces.values() + hands.held.values().map(func(held): return held.piece):
		for layer in Kinds.layers(piece.kind, piece.cell, piece.turn):
			wrong += int(owners.has(layer) or hands.layout.owner(layer) == 0)
			owners[layer] = true
	return wrong + int(owners.size() != hands.layout._owners.size()) + int(hands.layout._ends.size() != hands.layout.pieces.size() * 2)

func _wrong_trains(hands: Hands) -> int:
	var wrong := 0
	var owners := {}
	for train in hands.trains.all:
		for entry in train.track:
			# On the smallest ring, the front of a train follows its own end onto a piece.
			wrong += int(owners.get(entry.x, train) != train or not hands.layout.pieces.has(entry.x))
			owners[entry.x] = train
	var all := hands.trains.all + hands.trains.loose
	var cars := all.map(hands.trains.cars)
	for i in all.size():
		for j in i:
			if cars[i][1].origin.distance_squared_to(cars[j][1].origin) < 9:
				wrong += int(Traffic._touch(cars[i], cars[j]))
	return wrong

extends SceneTree

## Switches, crossings, bridges, trees and houses: each rule on its own, and then all of them on random tables with eight trains.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Laying := preload("res://laying.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Scenery := preload("res://scenery.gd")
const TableCamera := preload("res://table_camera.gd")
const Traffic := preload("res://tests/traffic.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
## So many that each kind of toy comes often enough, whatever the seed.
const LAYOUTS := 80
const MINUTES := 3
const TABLES := 500
const EVENTS := 20000
const FIELD := Vector2(16, 11)
const TRACK := ["cross", "switch_left", "switch_right", "switch_y", "switch_three", "bridge", "long_bridge", "drawbridge", "turntable", "tunnel", "road", "station", "crane", "shed", "wash", "castle", "chimes", "end_stop", "tight_curve", "wide_curve", "short_left", "short_right"]
## Roads and water have tests of their own.
static var KINDS := Kinds.ALL.keys().filter(func(kind): return kind not in ["street", "water"])
static var TOYS := TRACK + ["tree", "house"] + Scenery.ALL.keys()

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	Saved.path = "user://more-test.json"
	_switch_ways()
	_switch_taps()
	_crossing()
	_crossing_in_use()
	_bridge_places()
	_above_and_below()
	_bridge_lifted()
	_toys()
	_snapping()
	_fingers()
	_bad_files()
	var seen := {}
	for start in [23, 26, 27]:
		_people(start, seen)
	check.yes(KINDS.all(func(kind): return seen.get(kind, 0) > 100) and seen.crossing > 100 and seen.loose > 100, "with every kind")
	_saved_tables()
	_traffic()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "More")

func _line(hands: Hands, from: Vector2i, to: Vector2i) -> void:
	var step := (to - from).sign()
	while from != to + step:
		if not hands.layout.put("straight", from, 0 if step.x else 1):
			check.yes(false, "a straight fits at %s" % from)
		from += step

func _tap(hands: Hands, at: Vector2) -> void:
	hands.down(1, at)
	hands.up(1, at)

func _lift(hands: Hands, finger: int, at: Vector2) -> void:
	hands.down(finger, at)
	hands.hold(finger, at)

func _drop(hands: Hands, kind: String, at: Vector2) -> void:
	hands.bring(9, kind, Vector2(-50, -50))
	hands.up(9, at)

func _train(hands: Hands, at: Vector2, way := 0) -> Trains.Train:
	var before := hands.trains.all.size()
	hands.carry(1, at)
	hands.up(1, at)
	if hands.trains.all.size() == before:
		return null
	var train: Trains.Train = hands.trains.all.back()
	if way:
		train.goes = true
		# The way is 1 if the engine goes east or south.
		var facing := hands.trains.cars(train)[0].x
		train.way = way if facing.x + facing.y > 0.5 else -way
	return train

func _kinds(hands: Hands) -> Array:
	var all := hands.layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])
	all.sort()
	return all

## Runs until a train has left the table's cells to one side, and returns the last cell of its engine.
func _run_to(hands: Hands, train: Trains.Train, seconds: float) -> Vector2:
	for i in roundi(seconds / STEP):
		hands.trains.advance(STEP)
	return hands.trains.cars(train)[0].origin

## A stem from x 0 to 5, a switch in cell (6, 0), and a line on both ways.
func _junction(kind: String) -> Hands:
	var hands := Hands.new()
	var side := 1 if kind == "switch_right" else -1
	_line(hands, Vector2i(0, 0), Vector2i(5, 0))
	hands.layout.put(kind, Vector2i(6, 0), 0)
	_line(hands, Vector2i(8, 0), Vector2i(20, 0))
	_line(hands, Vector2i(7, 2 * side), Vector2i(7, 14 * side))
	return hands

func _switch(hands: Hands) -> int:
	return hands.layout.owner_of(Vector2i(6, 0))

func _switch_ways() -> void:
	for kind in ["switch_right", "switch_left"]:
		var side := 1 if kind == "switch_right" else -1
		for way in 2:
			var hands := _junction(kind)
			var id := _switch(hands)
			if way:
				_tap(hands, Vector2(6.5, 0.5))
			check.same(hands.layout.pieces[id].way, way, "%s: a tap changes the way" % kind)
			var train := _train(hands, Vector2(2, 0.5), 1)
			var at := _run_to(hands, train, 5)
			check.yes(at.x > 9 if way == 0 else at.y * side > 3, "%s: from the stem a train takes way %d, found %s" % [kind, way, at])
			check.same(hands.layout.pieces[id].way, way, "and leaves the switch as it is")
		for branch in 2:
			var hands := _junction(kind)
			var id := _switch(hands)
			if branch == 0:
				hands.layout.change_way(id)
			var train := _train(hands, Vector2(15, 0.5) if branch == 0 else Vector2(7.5, 0.5 + 9 * side), -1 if branch == 0 or side > 0 else 1)
			var at := _run_to(hands, train, 7)
			check.yes(at.x < 5.5 and absf(at.y - 0.5) < 0.01, "%s: from branch %d a train comes to the stem though the other way is set, found %s" % [kind, branch, at])
			check.same(hands.layout.pieces[id].way, branch, "and sets the switch to its branch")

func _switch_taps() -> void:
	var hands := _junction("switch_right")
	var id := _switch(hands)
	var version := hands.layout.version
	_tap(hands, Vector2(7.5, 1.5))
	check.same([hands.layout.pieces[id].way, hands.layout.version > version], [1, true], "a tap on the branch changes the way too, and the table is saved")
	var again := Saved.from_text(Saved.to_text(hands))
	check.same(again.layout.pieces[id], {"kind": "switch_right", "cell": Vector2i(6, 0), "turn": 0, "way": 1}, "the way is in the file")
	hands.down(1, Vector2(6.5, 0.5))
	hands.hold(1, Vector2(6.5, 0.5))
	hands.up(1, Vector2(6.5, 0.5))
	id = _switch(hands)
	check.same([hands.layout.pieces[id].way, hands.held], [1, {}], "a finger that rests on it lifts it and does not change the way")
	var train := _train(hands, Vector2(2, 0.5), 1)
	var changes := []
	for i in 600:
		hands.trains.advance(STEP)
		var is_claimed := hands.layout.busy.has(id)
		var before: int = hands.layout.pieces[id].way
		_tap(hands, Vector2(6.5, 0.5)) if hands.trains.train_at(Vector2(6.5, 0.5)) == null else hands._tap(id)
		if is_claimed != (hands.layout.pieces[id].way == before) and is_claimed not in changes:
			changes.append(is_claimed)
	check.same(changes, [], "while a train has claimed the switch, a tap does nothing, and otherwise it does")
	hands = Hands.new()
	hands.layout.put("switch_left", Vector2i(3, 3), 0)
	_tap(hands, Vector2(3.5, 3.5))
	check.same([hands.layout.pieces[1].way, hands.layout.pieces[1].turn], [0, 1], "a switch that is joined to nothing turns instead")

func _crossing() -> void:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(12, 5))
	hands.down(1, Vector2(6.5, 1.5))
	hands.move(1, Vector2(6.5, 9.5))
	hands.up(1, Vector2(6.5, 9.5))
	check.same([hands.layout.owners_of(Vector2i(6, 5)).size(), hands.layout.pieces.size(), hands.layout.loose_ends().size()], [2, 21, 4], "a line that is drawn across another one crosses it")
	var lying: int = hands.layout.owners_of(Vector2i(6, 5)).min()
	_lift(hands, 1, Vector2(6.5, 5.5))
	check.same([hands.held[1].piece.turn % 2, hands.layout.across(lying), hands.layout.pieces.has(lying)], [1, 0, true], "lifting a crossing takes up the straight that was laid last, and the other one stays")
	hands.move(1, Vector2(30, 30))
	hands.cancel(1)
	check.yes(hands.layout.across(lying) > 0, "a canceled lift makes it a crossing again")
	_lift(hands, 1, Vector2(6.5, 5.5))
	hands.put_away(1)
	_lift(hands, 1, Vector2(6.5, 5.5))
	check.same([hands.held[1].id, hands.layout.owners_of(Vector2i(6, 5))], [lying, []], "a second lift takes up the other")
	hands.cancel(1)
	hands = Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(12, 5))
	hands.layout.put("straight", Vector2i(20, 20), 0)
	_lift(hands, 1, Vector2(20.5, 20.5))
	hands.move(1, Vector2(6.5, 5.6))
	check.same(hands.landing(1), {"kind": "straight", "cell": Vector2i(6, 5), "turn": 1}, "a straight that is dropped on a line turns to cross it")
	hands.up(1, Vector2(6.5, 5.6))
	check.same(hands.layout.owners_of(Vector2i(6, 5)).size(), 2, "and makes a crossing")
	check.same([hands.layout.put("straight", Vector2i(6, 5), 0), hands.layout.put("straight", Vector2i(6, 5), 3), hands.layout.put("tree", Vector2i(3, 5), 0)], [0, 0, 0], "nothing else fits there")

func _crossing_in_use() -> void:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 8), Vector2i(16, 8))
	_line(hands, Vector2i(8, 0), Vector2i(8, 16))
	var one := _train(hands, Vector2(3, 8.5), 1)
	var other := _train(hands, Vector2(8.5, 3), 1)
	var both := 0
	var touches := 0
	var crossed := {}
	for i in 7200:
		hands.trains.advance(STEP)
		var inside := [one, other].filter(func(train): return train.track.any(func(entry): return hands.layout.pieces[entry.x].cell == Vector2i(8, 8)))
		both += int(inside.size() > 1)
		for train in inside:
			crossed[train.color] = crossed.get(train.color, 0) + 1
		touches += int(Traffic._touch(hands.trains.cars(one), hands.trains.cars(other)))
	check.same([both, touches, crossed.size()], [0, 0, 2], "two trains use a crossing one after the other")
	hands = Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(12, 5))
	var train := _train(hands, Vector2(6.5, 5.5))
	_line(hands, Vector2i(6, 1), Vector2i(6, 4))
	hands.down(2, Vector2(6.5, 4.5))
	hands.move(2, Vector2(6.5, 9.5))
	hands.up(2, Vector2(6.5, 9.5))
	check.same([hands.layout.owners_of(Vector2i(6, 5)).size(), hands.trains.all.size()], [2, 1], "track can be laid across below a train")
	hands._touched[1] = hands.layout.owner_of(Vector2i(6, 5))
	hands.hold(1, Vector2(6.5, 5.5))
	check.same([hands.held.size(), hands.trains.all, hands.trains.loose.size()], [1, [train] as Array[Trains.Train], 0], "and be lifted again without the train")

func _bridge_places() -> void:
	var hands := Hands.new()
	_line(hands, Vector2i(6, 0), Vector2i(6, 10))
	_drop(hands, "bridge", Vector2(6.6, 5.4))
	check.same(_kinds(hands)[0], ["bridge", Vector2i(4, 5), 0], "a bridge lands across a line")
	var id := hands.layout.owner_of(Vector2i(6, 5))
	check.same([hands.layout.pieces[id].kind, hands.layout.below(id).map(func(under): return hands.layout.pieces[under].cell)], ["bridge", [Vector2i(6, 5)]], "with one straight below its deck")
	var fits := func(kind, cell, turn): return hands.layout.fits(kind, cell, turn)
	check.same([fits.call("straight", Vector2i(6, 5), 0), fits.call("bridge", Vector2i(6, 3), 1), fits.call("straight", Vector2i(5, 5), 1)], [false, false, false], "and no more fits there")
	hands = Hands.new()
	hands.layout.put("bridge", Vector2i(4, 5), 0)
	check.same(["straight", "curve", "tree", "bend_left", "switch_right"].map(func(kind): return range(4).filter(func(turn): return hands.layout.fits(kind, Vector2i(6, 5), turn))),
		[[1, 3], [], [], [], []], "only a straight at a right angle fits below")
	hands.down(1, Vector2(6.5, 2.5))
	hands.move(1, Vector2(6.5, 9.5))
	hands.up(1, Vector2(6.5, 9.5))
	check.same(hands.layout.below(1).size(), 1, "a line can be drawn through below a bridge")
	hands = Hands.new()
	hands.layout.put("curve", Vector2i(6, 5), 0)
	_line(hands, Vector2i(0, 5), Vector2i(5, 5))
	check.same([[Vector2i(2, 3), 1], [Vector2i(6, 3), 1], [Vector2i(3, 5), 0], [Vector2i(2, 4), 1]].map(func(place): return hands.layout.fits("bridge", place[0], place[1])),
		[true, false, false, false], "a bridge fits across a line, but not over a curve, along a line, or with a ramp on it")
	var heights := range(51).map(func(i): return Kinds.height("bridge", i / 10.0))
	var steepest := 0.0
	for i in 50:
		steepest = maxf(steepest, absf(heights[i + 1] - heights[i]) * 10)
	check.yes(heights[0] == 0 and heights[50] == 0 and heights.slice(20, 31).all(func(height): return is_equal_approx(height, Kinds.BRIDGE_HEIGHT)) and steepest < 0.5, "a bridge begins and ends on the floor, is flat in the middle and has no step, found %.2f" % steepest)

func _above_and_below() -> void:
	var hands := Hands.new()
	_line(hands, Vector2i(0, 5), Vector2i(5, 5))
	hands.layout.put("bridge", Vector2i(6, 5), 0)
	_line(hands, Vector2i(11, 5), Vector2i(17, 5))
	_line(hands, Vector2i(8, -3), Vector2i(8, 13))
	var above := _train(hands, Vector2(8.4, 5.5), 1)
	var below := _train(hands, Vector2(8.5, 5.0 - 3.5), 1)
	check.yes(hands.trains.heights(above)[1] == Vector2.ONE * Kinds.BRIDGE_HEIGHT and hands.trains.heights(below).max() == Vector2.ZERO, "a train that is dropped on the bridge stands on the deck")
	above.goes = false
	var closest := INF
	var stops := 0
	for i in 150:
		hands.trains.advance(STEP)
		stops += int(i > 60 and below.speed < 1.9)
		closest = minf(closest, hands.trains.cars(above)[1].origin.distance_to(hands.trains.cars(below)[0].origin))
	check.yes(closest < 0.2 and stops == 0, "another one passes below it without a stop, found %.2f and %d" % [closest, stops])
	above.goes = true
	var worst := 0.0
	var last := hands.trains.heights(above)
	for i in 1200:
		hands.trains.advance(STEP)
		var now := hands.trains.heights(above)
		for car in 3:
			worst = maxf(worst, (now[car] - last[car]).abs().x)
		last = now
	check.yes(worst < 0.02, "a train climbs without a step, found %.3f" % worst)

func _bridge_lifted() -> void:
	for is_loose in [false, true]:
		var hands := Hands.new()
		_line(hands, Vector2i(0, 5), Vector2i(5, 5))
		hands.layout.put("bridge", Vector2i(6, 5), 0)
		_line(hands, Vector2i(11, 5), Vector2i(17, 5))
		_line(hands, Vector2i(8, -3), Vector2i(8, 13))
		var above := _train(hands, Vector2(8.4, 5.5))
		var stood := hands.trains.cars(above)
		_lift(hands, 1, Vector2(6.3, 5.5))
		hands.hold(1, Vector2(6.3, 5.5))
		if hands.held.is_empty():
			hands._touched[1] = hands.layout.owner_of(Vector2i(8, 5))
			hands.hold(1, Vector2(8.5, 5.5))
		check.same([hands.trains.loose, hands.trains.cars(above), hands.trains.heights(above)[1]], [[above] as Array[Trains.Train], stood, Vector2.ZERO], "a train whose bridge is lifted stands loose on the floor")
		check.same(_train(hands, Vector2(8.5, 5.5)), null, "in the way of the track below")
		hands.cancel(1)
		check.same(hands.trains.heights(above)[1], Vector2.ONE * Kinds.BRIDGE_HEIGHT, "it stands on the bridge again when that returns")
		var again := Saved.from_text(Saved.to_text(hands))
		check.same([again.trains.loose.size(), again.trains.heights(again.trains.loose[0])[1]], [1, Vector2.ONE * Kinds.BRIDGE_HEIGHT], "also after a restart")
		var below := _train(hands, Vector2(8.5, 4.6))
		check.yes(below != null, "and another train fits below")
		if is_loose:
			hands.trains.free_piece(hands.layout.below(hands.layout.owner_of(Vector2i(8, 5)))[0])
			check.same(hands.trains.loose.size(), 2, "that is loose too")
		var bridge := hands.layout.owner_of(Vector2i(8, 5))
		hands.trains.free_piece(bridge)
		hands.layout.lift(bridge)
		check.same([(hands.trains.all + hands.trains.loose).map(func(train): return train.color), hands.next_color()], [[below.color], above.color], "a train that would fall onto another one goes back into its box")

func _toys() -> void:
	var hands := Hands.new()
	hands.bring(1, "tree", Vector2(-5, 3))
	check.same([hands.held.size(), hands.has_toy(1), Saved.from_text(Saved.to_text(hands)).layout.pieces], [1, true, {}], "a piece from the box is in the hand, and not yet in the file")
	hands.cancel(1)
	check.same([hands.held, hands.layout.pieces, hands.layout.cells()], [{}, {}, []], "a canceled touch puts it back into the box")
	_drop(hands, "tree", Vector2(3.4, 3.6))
	_drop(hands, "house", Vector2(7.1, 3.4))
	check.same(_kinds(hands), [["house", Vector2i(6, 3), 0], ["tree", Vector2i(3, 3), 0]], "a tree and a house land below the finger")
	var cells := []
	for i in 4:
		_tap(hands, Vector2(6.5, 3.5))
		_tap(hands, Vector2(3.5, 3.5))
		cells.append(hands.layout.cells_of(2).map(func(cell): return cell - Vector2i(6, 3)))
	check.same(cells, [[Vector2i(0, 0), Vector2i(0, 1)], [Vector2i(0, 0), Vector2i(-1, 0)], [Vector2i(0, 0), Vector2i(0, -1)], [Vector2i(0, 0), Vector2i(1, 0)]], "a tap turns a house by a quarter")
	check.same([hands.layout.pieces[1].turn, hands.layout.pieces.size()], [0, 2], "and a tree, four times")
	_tap(hands, Vector2(3.5, 3.5))
	check.same(hands.layout.pieces[1].turn, 1, "a tree too")
	_line(hands, Vector2i(6, 4), Vector2i(6, 4))
	_tap(hands, Vector2(6.5, 3.5))
	check.same(hands.layout.cells_of(2).size() == 2 and hands.layout.pieces[2].turn != 0, true, "a house finds another turn if something is in the way")
	hands.down(1, Vector2(0.5, 3.5))
	hands.move(1, Vector2(9.5, 3.5))
	hands.up(1, Vector2(9.5, 3.5))
	check.same([hands.layout.pieces[1].kind, hands.layout.owners_of(Vector2i(3, 3))], ["tree", [1]], "track stops at a tree")
	_lift(hands, 1, Vector2(3.5, 3.5))
	hands.move(1, Vector2(20.5, 20.5))
	hands.up(1, Vector2(20.5, 20.5))
	check.same(hands.layout.pieces[hands.layout.owner_of(Vector2i(20, 20))], {"kind": "tree", "cell": Vector2i(20, 20), "turn": 1}, "it can be moved, and keeps its turn")
	_lift(hands, 1, Vector2(20.5, 20.5))
	hands.put_away(1)
	check.same(hands.layout.pieces.values().any(func(piece): return piece.kind == "tree"), false, "and be put away")
	hands = Hands.new()
	for x in 9:
		for y in 9:
			hands.layout.put("tree", Vector2i(x, y), 0)
	hands.bring(1, "house", Vector2(4.5, 4.5))
	check.same(hands.landing(1), {}, "a piece that fits nowhere has no landing place")
	hands.up(1, Vector2(4.5, 4.5))
	check.same([hands.layout.pieces.size(), hands.held], [81, {}], "and goes back into the box")

func _snapping() -> void:
	seed(41)
	var worked := {"switch_right": 0, "bridge": 0}
	for kind in worked:
		for i in 300:
			var hands := Hands.new()
			_line(hands, Vector2i(-10, 0), Vector2i(-1, 0))
			# A bridge is held by its middle, far from its ends.
			_drop(hands, kind, (Kinds.middle(kind, 0) if kind == "bridge" else Vector2(0, 0.5)) + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 1.5))
			# Over the line and away from its end, a piece goes into it instead.
			worked[kind] += int(hands.layout.next(Vector3i(0, 1, 0)) != Vector2i.ZERO or hands.layout.loose_ends().size() == 3 and hands.layout.owner_of(Vector2i(-1, 0)) == 10)
	check.same(worked, {"switch_right": 300, "bridge": 300}, "a held piece snaps to an end within 1.5 cells")
	var sides := {}
	for side in [1, -1]:
		var hands := Hands.new()
		_line(hands, Vector2i(-10, 0), Vector2i(-1, 0))
		_line(hands, Vector2i(2, 0), Vector2i(9, 0))
		_line(hands, Vector2i(1, 2 * side), Vector2i(1, 9 * side))
		_drop(hands, "switch_right", Vector2(1.2, 0.5 + 0.7 * side))
		sides[side] = hands.layout.pieces.values().filter(func(piece): return piece.has("way")).map(func(piece): return [piece.kind, hands.layout.loose_ends().size()])
	check.same(sides, {1: [["switch_right", 3]], -1: [["switch_right", 5]]}, "a switch joins on all sides where it can, and stays the one that someone took where the other would join more")
	var hands := Hands.new()
	_line(hands, Vector2i(-10, 0), Vector2i(-1, 0))
	_line(hands, Vector2i(3, 0), Vector2i(9, 0))
	_line(hands, Vector2i(1, 3), Vector2i(1, 9))
	hands.bring(1, "switch_right", Vector2(40, 40))
	hands.move(1, Vector2(1.3, 1.3))
	var drop := hands.drop_of(1)
	check.same([drop.put.size(), drop.joins.size()], [2, 3], "the game adds the missing pieces at both open ends of a switch, and marks all three")
	hands.up(1, Vector2(1.3, 1.3))
	check.same(hands.layout.loose_ends().size(), 3, "and lays them")
	hands = Hands.new()
	_line(hands, Vector2i(-10, 0), Vector2i(-1, 0))
	_line(hands, Vector2i(6, 0), Vector2i(11, 0))
	hands.bring(1, "bridge", Vector2(40, 40))
	hands.move(1, Vector2(2.4, 0.6))
	drop = hands.drop_of(1)
	check.yes(drop.put.size() > 0 and drop.joins.size() == 2, "and those behind a bridge, found %s" % drop)
	check.yes(drop.put.all(func(piece): return piece[0] in ["straight", "curve", "bend_right", "bend_left"]), "with plain track alone")
	for kind in TRACK:
		for turn in 4:
			for end in Kinds.ends(kind, Vector2i.ZERO, turn):
				hands = Hands.new()
				hands.layout.put(kind, Vector2i.ZERO, turn)
				var ahead := Vector2(Kinds.STEPS[end.z])
				hands.down(1, Kinds.place_of(end) + ahead * 0.5)
				hands.move(1, Kinds.place_of(end) + ahead * 3.2)
				hands.up(1, Kinds.place_of(end) + ahead * 3.2)
				check.same([hands.layout.next(end) != Vector2i.ZERO, hands.layout.pieces.size()], [true, 4], "a line goes on from every end of a %s" % kind)
				hands = Hands.new()
				hands.layout.put(kind, Vector2i.ZERO, turn)
				hands.down(1, Kinds.place_of(end) + ahead * 6.5)
				hands.move(1, Kinds.place_of(end) + ahead * 1.6)
				hands.up(1, Kinds.place_of(end) + ahead * 1.6)
				check.yes(hands.layout.next(end) != Vector2i.ZERO, "and a line that comes to it joins")

## Seen from the side, as on Board: a finger on the raised part of a toy finds it, and one on what lies in front finds that.
func _fingers() -> void:
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	var missed := []
	var lifted := []
	for turn in 4:
		var hands := Hands.new()
		hands.layout.put("bridge", Vector2i.ZERO, turn)
		var flat: Vector2i = hands.layout.deck_cells_of(1)[0]
		hands.layout.put("straight", flat, turn + 1 & 3)
		for part in 26:
			var along := part / 5.0
			for side in [-0.2, 0.0, 0.2]:
				var spot := Kinds.spot("bridge", Vector2i.ZERO, turn, along)
				var place: Vector2 = spot.origin + spot.y * side
				var covered: Vector2 = place - Layout.lean * (Kinds.height("bridge", along) + Kinds.TRACK_HEIGHT)
				if part in range(1, 25) and hands.layout.piece_at(covered) != 1:
					missed.append([turn, along, side])
		var spot := Kinds.spot("bridge", Vector2i.ZERO, turn, 2.5)
		var deck := spot.origin - Layout.lean * (Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT)
		hands.layout.take(2)
		_lift(hands, 1, deck)
		lifted.append(hands.held.has(1) and hands.held[1].piece.kind == "bridge")
		hands.move(1, deck + Vector2(4, 0))
		var place := hands.landing(1)
		check.same([place.cell, place.turn], [Vector2i(4, 0), turn], "a bridge that is held by its deck moves with the finger")
		hands.cancel(1)
	var hands := Hands.new()
	hands.layout.put("bridge", Vector2i.ZERO, 0)
	_line(hands, Vector2i(8, 0), Vector2i(12, 0))
	_line(hands, Vector2i(3, 9), Vector2i(3, 12))
	_lift(hands, 1, Vector2(1.0, 0.5) - Layout.lean * Kinds.height("bridge", 1.0))
	var furthest := 0.0
	var turns := {}
	for i in 200:
		hands.move(1, Vector2(randf_range(0, 10), randf_range(-3, 8)))
		var turn: int = hands.landing(1).turn
		turns[turn] = true
		var spot := Kinds.spot("bridge", Vector2i.ZERO, turn, 1.0)
		var part := hands.middle_in_hand(1, turn) + spot.origin - Kinds.middle("bridge", turn)
		furthest = maxf(furthest, part.distance_to(hands.held[1].at + Layout.lean * Kinds.height("bridge", 1.0)))
	check.yes(turns.size() == 2 and furthest < 0.6, "the part that a finger took stays below it, however the bridge turns, found %.2f after turns %s" % [furthest, turns.keys()])
	hands.cancel(1)
	check.same([missed, lifted], [[], [true, true, true, true]], "a finger finds a bridge on every part of its ramps and its deck")
	hands = Hands.new()
	_line(hands, Vector2i(-6, 0), Vector2i(-1, 0))
	hands.layout.put("bridge", Vector2i.ZERO, 0)
	_line(hands, Vector2i(5, 0), Vector2i(10, 0))
	_line(hands, Vector2i(2, -6), Vector2i(2, 6))
	check.same(hands.layout.pieces[hands.layout.piece_at(Vector2(2.5, 0.8))].kind, "straight", "a finger in front of the deck finds the straight below it")
	var train := _train(hands, Vector2(2.5, 0.5) - Layout.lean * Kinds.BRIDGE_HEIGHT)
	check.yes(train != null and is_equal_approx(hands.trains.heights(train)[1].x, Kinds.BRIDGE_HEIGHT), "a train that is dropped where the deck is seen lands on it")
	var raised := func(at): return at + Layout.lean * 0.33
	var car := hands.trains.cars(train)[0].origin - Layout.lean * (0.33 + Kinds.BRIDGE_HEIGHT)
	hands.down(1, car, raised.call(car))
	hands.up(1, car)
	check.same(train.goes, true, "a tap finds a train on the bridge")
	hands.trains.clear()
	train = _train(hands, Vector2(2.5, 0.7))
	check.yes(train != null and hands.trains.heights(train).max() == Vector2.ZERO, "a train below")
	var on_deck := Vector2(2.5, 0.5) - Layout.lean * (Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT)
	_lift(hands, 1, on_deck)
	check.same(hands.held.has(1) and hands.held[1].piece.kind == "bridge", true, "does not keep a finger from the deck above it")
	hands.cancel(1)
	hands = Hands.new()
	hands.layout.put("tree", Vector2i(3, 3), 0)
	hands.layout.put("house", Vector2i(6, 3), 0)
	_line(hands, Vector2i(0, 2), Vector2i(9, 2))
	check.same([Vector2(3.5, 3.5), Vector2(7, 3.5)].map(func(place): return hands.layout.piece_at(place - Layout.lean * 0.75)), [1, 2], "a finger on the top of a tree or a house finds it, and not the track behind")
	Layout.lean = Vector2.ZERO

func _bad_files() -> void:
	var good := '{"format": 1, "pieces": [{"id": 1, "kind": "bridge", "cell": [0, 0], "turn": 0}, {"id": 2, "kind": "straight", "cell": [2, 0], "turn": 1}, {"id": 3, "kind": "switch_left", "cell": [5, 0], "turn": 0, "way": 1}], "trains": [{"color": "red", "track": [[1, 0, 1]], "at": 4}]}'
	check.yes(Saved.from_text(good) != null, "a bridge over a straight, a switch and a train by hand are good")
	check.yes(Saved.from_text(good.replace(', "way": 1', "")).layout.pieces[3].way == 0, "a switch without a way is set straight")
	var bad := {"a straight along a bridge": good.replace('[2, 0], "turn": 1', '[2, 0], "turn": 0'), "a third way": good.replace('"way": 1', '"way": 2'),
		"a way on a bridge": good.replace('[0, 0], "turn": 0', '[0, 0], "turn": 0, "way": 1'), "a second path on a bridge": good.replace("[1, 0, 1]", "[1, 1, 1]"),
		"a tree on track": good.replace('"kind": "straight"', '"kind": "tree"'),
		"a train across another": good.replace('"kind": "bridge", "cell": [0, 0]', '"kind": "bridge", "cell": [0, 9]').replace('"at": 4}', '"at": 4}, {"color": "blue", "track": [[1, 0, 1]], "at": 4}')}
	for what in bad:
		check.yes(bad[what] != good and Saved.from_text(bad[what]) == null, "%s is refused" % what)

func _count(hands: Hands) -> Dictionary:
	var found := {"crossing": 0, "train above another": 0}
	for id in hands.layout.pieces:
		var kind: String = hands.layout.pieces[id].kind
		found[kind] = found.get(kind, 0) + 1
		found.crossing += int(hands.layout.across(id) > id)
	return found

func _add(sum: Dictionary, more: Dictionary) -> void:
	for key in more:
		sum[key] = sum.get(key, 0) + more[key]

## How many layers have no owner or two, how many animals stand on something, and how many trains stand where another one is, at the same height.
func _wrong(hands: Hands) -> Array:
	var owners := {}
	var wrong := 0
	for id in hands.layout.pieces:
		if hands.layout.pieces[id].kind in Scenery.WALKERS:
			wrong += int(not hands.layout.walkers.has(id) or not hands.layout.is_open(hands.layout.pieces[id].kind, hands.layout.walkers[id].at))
	for piece in (hands.layout.pieces.values() + hands.held.values().filter(func(held): return held.id).map(func(held): return held.piece)).filter(func(piece): return piece.kind not in Scenery.WALKERS):
		for layer in Kinds.layers(piece.kind, piece.cell, piece.turn):
			wrong += int(owners.has(layer) or hands.layout.owner(layer) == 0)
			owners[layer] = true
	wrong += int(owners.size() != hands.layout._owners.size())
	return [wrong, _overlaps(hands), _shared(hands)]

func _shared(hands: Hands) -> int:
	var wrong := 0
	var on := {}
	for train in hands.trains.all:
		for entry in train.track:
			var other: int = hands.layout.across(entry.x) if hands.layout.pieces.has(entry.x) else -1
			# In a small loop of tight curves, a train can reach a piece that its own last wagon is still on.
			wrong += int(other < 0 or on.get(entry.x, train) != train or on.get(other, train) != train)
			on[entry.x] = train
	return wrong

func _overlaps(hands: Hands) -> int:
	var found := 0
	var all := hands.trains.all + hands.trains.loose
	var cars := all.map(hands.trains.cars)
	for i in all.size():
		for j in i:
			if cars[i][1].origin.distance_squared_to(cars[j][1].origin) < 9 and Traffic._touch(cars[i], cars[j]):
				var one := hands.trains.heights(all[i])
				var other := hands.trains.heights(all[j])
				for a in 3:
					for b in 3:
						var is_apart := absf(one[a].x + one[a].y - other[b].x - other[b].y) / 2 >= 0.65
						found += int(not is_apart and Traffic._touch([cars[i][a]] as Array[Transform2D], [cars[j][b]] as Array[Transform2D]))
	return found

## Four people who draw, tap, lift, drop and put away pieces of every kind, while the trains run.
func _people(start: int, seen: Dictionary) -> void:
	seed(start)
	var wrong := [0, 0, 0]
	for table in 4:
		var hands := Hands.new()
		var at := {}
		for event in EVENTS / 4:
			var finger := randi_range(1, 4)
			if not at.has(finger):
				at[finger] = hands.layout.spot(_any_track(hands), randf()).origin if _any_track(hands) and randf() < 0.6 else Vector2(randf_range(0, FIELD.x), randf_range(0, FIELD.y))
				var what := randf()
				if what < 0.12:
					hands.carry(finger, at[finger])
				elif what < 0.3 and hands.layout.pieces.size() < 90:
					hands.bring(finger, TOYS.pick_random(), at[finger])
				else:
					hands.down(finger, at[finger])
					if randf() < 0.5:
						hands.hold(finger, at[finger])
					elif randf() < 0.4:
						hands.up(finger, at[finger])
						at.erase(finger)
			elif randf() < 0.15:
				if randf() < 0.15:
					hands.cancel(finger)
				elif randf() < 0.4:
					hands.put_away(finger)
				else:
					hands.up(finger, at[finger])
				at.erase(finger)
			else:
				at[finger] = (at[finger] + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 2)).clamp(Vector2.ZERO, FIELD)
				hands.move(finger, at[finger])
			for train in hands.trains.all:
				train.goes = true
			hands.trains.advance(1 / 30.0)
			hands.walkers.advance(1 / 30.0, at.values())
			hands.work_cranes(1 / 30.0)
			var now := _wrong(hands)
			for i in 3:
				wrong[i] += now[i]
			_add(seen, _count(hands))
			seen.loose = seen.get("loose", 0) + hands.trains.loose.size()
	print("%d events by four people; pieces that lay at each: %s" % [EVENTS, seen])
	check.same(wrong, [0, 0, 0], "every layer has one owner, every animal stands on open floor, no train is in another, and no piece is below two")

func _any_track(hands: Hands) -> int:
	var all := hands.layout.pieces.keys().filter(func(id): return Kinds.ALL[hands.layout.pieces[id].kind].ends.size() > 0)
	return all[hash(hands.layout.version) % all.size()] if all else 0

func _drawn(hands: Hands, points: Array) -> void:
	hands.down(1, points[0])
	for point in points:
		hands.move(1, point)
	hands.up(1, points.back())

func _oval() -> Array:
	var half := Vector2(randf_range(1.8, 7), randf_range(1.8, 5))
	var middle := Vector2(randf_range(4, 14), randf_range(3, 10))
	var begin := randf_range(0, TAU)
	return range(41).map(func(step): return middle + half * Vector2.from_angle(begin + step / 40.0 * TAU * 0.97))

func _wander() -> Array:
	var at := Vector2(randf_range(0, 18), randf_range(0, 13))
	var angle := randf_range(0, TAU)
	var points := []
	for step in 40:
		points.append(at)
		angle += randf_range(-0.4, 0.4)
		at += Vector2.from_angle(angle) * 0.6
	return points

## Replaces straights by a switch or a bridge where enough of them lie in a row, and then draws from their ends.
func _random_table() -> Hands:
	var hands := Hands.new()
	for stroke in randi_range(2, 4):
		_drawn(hands, _oval() if randf() < 0.6 else _wander())
	for i in 2:
		var x := randi_range(1, 17) + 0.5
		_drawn(hands, [Vector2(x, 0.5), Vector2(x, 13.5)] if i else [Vector2(0.5, x), Vector2(18.5, x)])
	for i in 40:
		var id: int = hands.layout.pieces.keys().pick_random() if hands.layout.pieces else 0
		if not id or hands.layout.pieces[id].kind != "straight":
			continue
		var piece: Dictionary = hands.layout.pieces[id].duplicate()
		var kind: String = ["switch_right", "switch_left", "cross", "bridge", "long_bridge", "drawbridge", "turntable"].pick_random()
		var row := range({"bridge": 5, "long_bridge": 7, "drawbridge": 3, "turntable": 3, "cross": 1}.get(kind, 2)).map(func(step): return hands.layout.owner(Vector3i(piece.cell.x, piece.cell.y, piece.turn % 2) + Vector3i(Kinds.STEPS[piece.turn].x, Kinds.STEPS[piece.turn].y, 0) * step))
		if not row.all(func(other): return hands.layout.pieces.has(other) and hands.layout.pieces[other].kind == "straight"):
			continue
		for other in row:
			hands.layout.take(other)
		if not hands.layout.put(kind, piece.cell, piece.turn, hands.layout._last_id + 1, randi_range(0, 1)):
			for other in row.size():
				hands.layout.put("straight", piece.cell + Kinds.STEPS[piece.turn] * other, piece.turn)
	for piece in hands.layout.pieces.values().filter(func(piece): return Kinds.DECKS.has(piece.kind)):
		var flat := Vector2(Kinds.cells(piece.kind, piece.cell, piece.turn)[Kinds.DECKS[piece.kind].pick_random()]) + Vector2(0.5, 0.5)
		var across := Vector2(Kinds.STEPS[(piece.turn + 1) % 4])
		_drawn(hands, [flat - across * 3, flat + across * 3])
	for end in hands.layout.loose_ends().slice(0, 6):
		var start := Kinds.place_of(end) + Vector2(Kinds.STEPS[end.z]) * 0.5
		var others := hands.layout.loose_ends().filter(func(other): return other != end and Kinds.place_of(other).distance_to(start) < 9)
		if others:
			_drawn(hands, [start, start + Vector2(Kinds.STEPS[end.z]) * 2, Kinds.place_of(others.pick_random())])
	for i in 16:
		_drop(hands, TRACK.pick_random(), hands.layout.spot(_track_of(hands), 0.5).origin)
	for i in 4:
		if hands.layout.loose_ends():
			_drop(hands, ["wide_curve", "short_left", "short_right"].pick_random(), Kinds.place_of(hands.layout.loose_ends().pick_random()))
	for i in 16:
		_drop(hands, (["tree", "house"] + Scenery.ALL.keys()).pick_random(), Vector2(randf_range(0, 18), randf_range(0, 13)))
	for attempt in 200:
		if hands.next_color() >= 0 and hands.layout.pieces:
			var train := _train(hands, hands.layout.spot(_track_of(hands), 0.5).origin)
			if train:
				train.goes = randf() < 0.9
				train.way = [1, -1].pick_random()
	return hands

func _track_of(hands: Hands) -> int:
	return hands.layout.pieces.keys().filter(func(id): return Kinds.ALL[hands.layout.pieces[id].kind].ends.size() > 0).pick_random()

## What lies and stands on the table, from its places alone.
func _seen(hands: Hands) -> Array:
	var pieces := hands.layout.pieces.duplicate(true)
	var trains := {}
	for train in hands.trains.all + hands.trains.loose:
		trains[train.color] = [train.stands.is_empty(), [] if train.stands else train.track, train.way, train.cells, train.decks, hands.trains.cars(train).map(func(car): return [car.origin.snappedf(0.001), snappedf(car.x.x, 0.001), snappedf(car.x.y, 0.001)]), hands.trains.heights(train).map(func(up): return up.snappedf(0.001))]
	return [pieces, hands.layout._owners, trains]

func _saved_tables() -> void:
	seed(31)
	var wrong := 0
	var seen := {}
	for table in TABLES:
		var hands := _random_table()
		for i in randi_range(0, 90):
			hands.trains.advance(1 / 30.0)
		if table % 2 == 0:
			for train in hands.trains.all.duplicate():
				if randf() < 0.6 and train in hands.trains.all:
					var id: int = train.track.pick_random().x
					hands.trains.free_piece(id)
					if randf() < 0.5:
						hands.layout.take(id)
		_add(seen, _count(hands))
		seen.loose = seen.get("loose", 0) + hands.trains.loose.size()
		seen["loose on a bridge"] = seen.get("loose on a bridge", 0) + hands.trains.loose.filter(func(train): return not train.decks.is_empty()).size()
		seen["trains"] = seen.get("trains", 0) + hands.trains.all.size()
		seen["set to the branch"] = seen.get("set to the branch", 0) + hands.layout.pieces.values().filter(func(piece): return piece.get("way", 0) == 1).size()
		Saved.write(hands)
		var loaded := Saved.read()
		wrong += int(var_to_str(_sorted(_seen(loaded))) != var_to_str(_sorted(_seen(hands))))
	print("%d tables: %s" % [TABLES, seen])
	check.same(wrong, 0, "every random table with every kind is the same after save and load")
	seen.erase("train above another")
	check.yes(KINDS.all(func(kind): return seen.has(kind)) and seen.values().all(func(count): return count >= 20), "with every kind")

func _sorted(seen: Array) -> Array:
	return seen.map(func(part):
		var keys: Array = part.keys()
		keys.sort()
		return keys.map(func(key): return [key, part[key]]))

func _has_free_way(hands: Hands, train: Trains.Train) -> bool:
	return [hands.layout.far_joint(train.track[0]), hands.trains._near(train.track.back())].any(func(joint):
		var entry := hands.layout.next(joint)
		return entry.x > 0 and not hands.trains._is_taken(entry.x, train) and not hands.layout.is_closed(entry))

## The way over a castle is long, so a train stands there for some time until the one ahead has driven off it.
func _waits_for_castle(hands: Hands, train: Trains.Train) -> bool:
	var ahead := hands.layout.next(hands.trains._joint_ahead(train)).x
	return ahead > 0 and hands.layout.pieces[ahead].kind == "castle" and hands.trains._is_left_free(ahead)

func _traffic() -> void:
	seed(39)
	var people := RandomNumberGenerator.new()
	people.seed = 37
	var wrong := [0, 0]
	var jumps := 0
	var longest := 0.0
	var longest_in_line := 0.0
	var seen := {}
	var full := 0
	var sets := 0
	var taps := 0
	var turned := 0
	for table in LAYOUTS:
		var hands := _random_table()
		full += int(hands.trains.all.size() == Trains.MOST)
		_add(seen, _count(hands))
		var rest_places := {}
		var rests := {}
		var in_line := {}
		var last := {}
		var ways := hands.layout.ways_version
		for frame in roundi(MINUTES * 60 / STEP):
			if frame % 600 == 599:
				if hands.trains.all:
					var tapped: Trains.Train = hands.trains.all.pick_random()
					tapped.goes = not tapped.goes
				for id in hands.layout.pieces:
					if hands.layout.pieces[id].has("way") and randf() < 0.5:
						var before: int = hands.layout.pieces[id].way
						hands._tap(id)
						taps += int(hands.layout.pieces[id].get("way") != before)
			if frame % 170 == 169 and hands.trains.all:
				var sent: Trains.Train = hands.trains.all[people.randi() % hands.trains.all.size()]
				hands.trains.reverse(sent)
				# Sent to a closed way again, it waits there anew.
				rest_places.erase(sent)
				turned += 1
			hands.trains.advance(STEP)
			wrong[0] += _shared(hands)
			wrong[1] += _overlaps(hands)
			for train in hands.trains.all:
				var at := hands.trains.cars(train)[0].origin
				jumps += int(last.has(train) and at.distance_to(last[train]) > 2 * STEP + 0.001)
				last[train] = at
				if not train.goes or hands.trains.is_asleep(train) or not rest_places.has(train) or at.distance_to(rest_places[train]) > 0.2 or not _has_free_way(hands, train) or _waits_for_castle(hands, train):
					rest_places[train] = at
					rests[train] = 0.0
					in_line[train] = 0.0
				if train.is_in_line:
					in_line[train] += STEP
					rests[train] = 0.0
				else:
					rests[train] += STEP
				longest = maxf(longest, rests[train])
				longest_in_line = maxf(longest_in_line, in_line[train])
				if train.track.any(func(entry): return hands.layout.below(entry.x).any(func(under): return hands.layout.busy.get(under, train) != train)):
					seen["train above another"] += 1
		sets += hands.layout.ways_version - ways
	print("%d layouts for %d minutes, %d of them with eight trains: %s; trains set switches %d times and people %d times, and people sent %d trains back; the longest wait with a free way was %.1f s, and in a line %.1f s" % [LAYOUTS, MINUTES, full, seen, sets, taps, turned, longest, longest_in_line])
	check.same([wrong, jumps], [[0, 0], 0], "no piece and no crossing with two trains, no two trains that touch, and no jump")
	check.yes(longest <= 10, "no train with a free way stands still for ten seconds, found %.1f" % longest)
	check.yes(longest_in_line <= 40, "and no line behind trains that sleep one after the other stands for ever, found %.1f" % longest_in_line)
	check.yes(full >= LAYOUTS / 2 and sets > 50 and taps > 50 and seen["train above another"] > 100 and KINDS.all(func(kind): return seen.get(kind, 0) >= 5) and seen.crossing >= 5, "with every kind, and most tables full")

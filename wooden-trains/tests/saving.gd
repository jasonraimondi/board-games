extends SceneTree

const Lanes := preload("res://lanes.gd")
const Hands := preload("res://hands.gd")
const Saved := preload("res://saved.gd")
const Trains := preload("res://trains.gd")
const TABLES := 1000
## The example in the plan, by hand.
const LOOP := """{"format": 1, "pieces": [
	{"id": 1, "kind": "curve", "cell": [4, 2], "turn": 0},
	{"id": 2, "kind": "curve", "cell": [5, 4], "turn": 1},
	{"id": 3, "kind": "curve", "cell": [3, 5], "turn": 2},
	{"id": 4, "kind": "curve", "cell": [2, 3], "turn": 3}],
	"trains": [{"color": "blue", "track": [[1, 0, 1], [4, 0, 1]], "at": 0.8}]}"""

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	Saved.path = "user://saving-test.json"
	_forget()
	_by_hand()
	_bad_files()
	_crash()
	_in_hand()
	_held_from_a_place_that_is_taken()
	_older_file()
	_tables_with_every_kind()
	_table_before_the_moving_pieces()
	_table_before_the_turns()
	_table_before_the_roads()
	_table_before_the_loads()
	_table_before_the_small_toys()
	_table_before_the_cabooses()
	_table_before_the_open_wagon()
	_table_before_the_ten_vehicles()
	_tables_with_old_fences()
	_fences_and_gates()
	_trains_in_the_shed_and_the_wash()
	_random_tables()
	_places()
	_places_of_old_tables()
	_bad_places()
	_killed_while_saving()
	_killed_while_switching()
	_killed_while_throwing_away()
	_no_room()
	_thrown_away()
	_what_counts_as_a_change()
	_forget()
	check.finish(self, "Saving")

func _bad_path() -> String:
	return "user://saving-test.bad.json"

func _forget() -> void:
	for file in [Saved.path, Saved.path + ".new", _bad_path()]:
		DirAccess.remove_absolute(file)
	for file in _files():
		DirAccess.remove_absolute(Saved.folder() + "/" + file)
	DirAccess.remove_absolute(Saved.folder())

func _store(text: String, path := Saved.path) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _read(text: String) -> Hands:
	_store(text)
	return Saved.read()

func _by_hand() -> void:
	check.same(Saved.read().layout.pieces, {}, "without a file the table is empty")
	var hands := _read(LOOP)
	check.same(hands.layout.pieces, {1: {"kind": "curve", "cell": Vector2i(4, 2), "turn": 0}, 2: {"kind": "curve", "cell": Vector2i(5, 4), "turn": 1},
		3: {"kind": "curve", "cell": Vector2i(3, 5), "turn": 2}, 4: {"kind": "curve", "cell": Vector2i(2, 3), "turn": 3}}, "the four curves, with whole numbers")
	check.same([hands.layout.loose_ends(), hands.trains.all.size(), hands.trains.all[0].color], [[], 1, 1], "a closed loop with the blue train")
	var train := hands.trains.all[0]
	var stood := hands.trains.cars(train)[0].origin
	hands.trains.advance(0.05)
	check.same(hands.trains.cars(train)[0].origin, stood, "that stands still")
	hands.down(1, stood)
	hands.up(1, stood)
	var turned := 0.0
	var last := stood - Vector2(4.5, 4.5)
	for i in 600:
		hands.trains.advance(1 / 60.0)
		var at := hands.trains.cars(train)[0].origin - Vector2(4.5, 4.5)
		turned += last.angle_to(at)
		last = at
	check.yes(turned > TAU and train.way == 1, "and after a tap goes around the loop, found %.2f" % turned)
	check.same(hands.layout.put("straight", Vector2i(20, 20), 0), 5, "a new piece gets a new id")
	var whole := _read(LOOP.replace("0.8", "1").replace('"id": 1,', '"id": 1.0,'))
	check.same([whole.layout.pieces.size(), whole.trains.all[0].at, typeof(whole.trains.all[0].at)], [4, 1.0, TYPE_FLOAT], "a number may be written either way")

func _bad_files() -> void:
	var train := '{"color": "blue", "track": [[1, 0, 1], [4, 0, 1]], "at": 0.8}'
	var loose := '{"color": "red", "loose": [[1, 2, 90], [1, 3, 90], [1, 4, 90]], "cells": [[1, 2]]}'
	check.same(_read(LOOP.replace(train, loose)).trains.loose.size(), 1, "a loose train by hand is good")
	var bad := {
		"an empty file": "",
		"no object": "[1, 2]",
		"another format": LOOP.replace('"format": 1', '"format": 2'),
		"no format": LOOP.replace('"format": 1,', ""),
		"no pieces": '{"format": 1, "trains": []}',
		"no trains": '{"format": 1, "pieces": []}',
		"an overlap": LOOP.replace("[5, 4]", "[5, 3]"),
		"an unknown kind": LOOP.replace('"kind": "curve", "cell": [3, 5]', '"kind": "switch", "cell": [3, 5]'),
		"a kind that is a number": LOOP.replace('"kind": "curve", "cell": [3, 5]', '"kind": 7, "cell": [3, 5]'),
		"a piece that is a number": LOOP.replace('"pieces": [', '"pieces": [7,'),
		"an id twice": LOOP.replace('"id": 2', '"id": 1'),
		"a turn too far": LOOP.replace('"turn": 3', '"turn": 4'),
		"half a turn": LOOP.replace('"turn": 3', '"turn": 2.5'),
		"half a cell": LOOP.replace("[2, 3]", "[2.5, 3]"),
		"a cell out of reach": LOOP.replace("[2, 3]", "[2e12, 3]"),
		"a cell with one number": LOOP.replace("[2, 3]", "[2]"),
		"a cell in words": LOOP.replace("[2, 3]", '["2", "3"]'),
		"a train on missing track": LOOP.replace("[4, 0, 1]]", "[9, 0, 1]]"),
		"a train on track that does not join": LOOP.replace("[4, 0, 1]]", "[3, 0, 1]]"),
		"a train that is too long for its track": LOOP.replace(", [4, 0, 1]]", "]"),
		"a train without track": LOOP.replace("[[1, 0, 1], [4, 0, 1]]", "[]"),
		"a train beyond its track": LOOP.replace('"at": 0.8', '"at": 2.5'),
		"a train without a place": LOOP.replace(', "at": 0.8', ""),
		"a path that no piece has": LOOP.replace("[4, 0, 1]]", "[4, 1, 1]]"),
		"an unknown color": LOOP.replace("blue", "mauve"),
		"a color that is a number": LOOP.replace('"blue"', "1"),
		"two trains in one place": LOOP.replace(train, train + "," + train.replace("blue", "red")),
		"two trains of one color": LOOP.replace(train, train + "," + loose.replace("red", "blue")),
		"a train on a loose one": LOOP.replace(train, train + "," + loose.replace("[[1, 2]]", "[[4, 2]]")),
		"a loose train with two cars": LOOP.replace(train, loose.replace(", [1, 4, 90]", "")),
		"a loose train without cells": LOOP.replace(train, loose.replace(', "cells": [[1, 2]]', "")),
	}
	for cut in range(1, LOOP.length(), 7):
		bad["a file cut off after %d letters" % cut] = LOOP.left(cut)
	for what in bad:
		check.yes(bad[what] != LOOP, "%s is a change" % what)
		DirAccess.remove_absolute(_bad_path())
		var hands := _read(bad[what])
		check.same([hands.layout.pieces.size() + hands.trains.all.size() + hands.trains.loose.size(), FileAccess.file_exists(Saved.path),
			FileAccess.file_exists(_bad_path()) and FileAccess.get_file_as_string(_bad_path()) == bad[what]], [0, false, true], "%s gives an empty table and is kept" % what)
	_forget()

func _crash() -> void:
	_store(LOOP)
	_store(LOOP.left(100), Saved.path + ".new")
	var hands := Saved.read()
	check.same([hands.layout.pieces.size(), hands.trains.all.size(), FileAccess.file_exists(_bad_path())], [4, 1, false], "a save that was cut off leaves the last table whole")
	hands.layout.put("straight", Vector2i(-7, -9), 1)
	check.same([Saved.write(hands), Saved.read().layout.pieces.size(), FileAccess.file_exists(Saved.path + ".new")], [true, 5, false], "and the next save works")
	DirAccess.make_dir_absolute(Saved.path + ".new")
	hands.clear()
	check.same(Saved.write(hands), false, "a save that cannot be written says so")
	DirAccess.remove_absolute(Saved.path + ".new")
	check.same(Saved.read().layout.pieces.size(), 5, "a file that cannot be written leaves the last table whole")
	# A full disk takes a text without a word and leaves an empty or a short file.
	for it in [["", false], [LOOP.left(-1), false], [LOOP, true]]:
		_store(it[0], Saved.path + ".new")
		check.same(Saved.is_written(Saved.path + ".new", LOOP.to_utf8_buffer()), it[1], "a file with %d of %d letters is %s" % [it[0].length(), LOOP.length(), "whole" if it[1] else "not whole"])
	_forget()
	check.same(Saved.is_written(Saved.path, LOOP.to_utf8_buffer()), false, "and one that is not there neither")

## What lies and stands on the table, from its places alone: every piece with its cells, and every train with its cars.
func _seen(hands: Hands) -> Dictionary:
	var pieces := {}
	for id in hands.layout.pieces:
		var piece: Dictionary = hands.layout.pieces[id]
		pieces[id] = [piece.kind, piece.cell, piece.turn, hands.layout.cells_of(id).all(func(cell): return hands.layout.owner_of(cell) == id),
			hands.layout.ends(id).map(hands.layout.next)]
	var trains := {}
	for train in hands.trains.all + hands.trains.loose:
		var under := train.track.map(func(entry): return entry.x) if train in hands.trains.all else train.cells.keys()
		trains[train.color] = [train in hands.trains.loose, train.way, under, hands.trains.cars(train)]
	return {"pieces": pieces, "cells": hands.layout.cells().size(), "trains": trains}

## Files hold angles, so the cars may differ in the last digit.
func _is_same(some: Dictionary, others: Dictionary) -> bool:
	if some.pieces != others.pieces or some.cells != others.cells or some.trains.size() != others.trains.size():
		return false
	for color in some.trains:
		var one: Array = some.trains[color]
		var other: Array = others.trains.get(color, [])
		if one.slice(0, 3) != other.slice(0, 3):
			return false
		for i in 3:
			if one[3][i].origin.distance_to(other[3][i].origin) > 0.0001 or absf(one[3][i].x.angle_to(other[3][i].x)) > 0.0001:
				return false
	return true

func _again(hands: Hands) -> Hands:
	Saved.write(hands)
	return Saved.read()

func _pull(hands: Hands, at: Vector2) -> void:
	hands.down(1, at)
	hands.move(1, at + Vector2(0, 5))

func _in_hand() -> void:
	var hands := Hands.new()
	for x in 12:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	for x in [3, 9]:
		hands.carry(1, Vector2(x, 0.5))
		hands.up(1, Vector2(x, 0.5))
	var before := _seen(hands)
	_pull(hands, Vector2(3, 0.5))
	hands.carry(2, Vector2(20, 20))
	hands.down(3, Vector2(3.5, 0.5))
	hands.hold(3, Vector2(3.5, 0.5))
	hands.move(3, Vector2(20, 20))
	check.same([hands.carried.size(), hands.held.size()], [2, 1], "two trains and a piece are in hands")
	check.yes(_is_same(_seen(_again(hands)), before), "a train and the piece that was under it are saved where they were, and a train from the box is not")
	hands.put_away(3)
	var after := _seen(_again(hands))
	check.same([after.pieces.size(), after.trains.keys()], [11, [2]], "a train in a hand whose track is gone is back in its box")
	hands = Hands.new()
	for x in 12:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	hands.carry(1, Vector2(3, 0.5))
	hands.up(1, Vector2(3, 0.5))
	_pull(hands, Vector2(3, 0.5))
	hands.carry(2, Vector2(4, 0.5))
	hands.up(2, Vector2(4, 0.5))
	check.same(_seen(_again(hands)).trains.keys(), [2], "and so is one whose place another train has taken")

## A car or a boat keeps no place on the table while it is in a hand, so its old one can be taken.
func _held_from_a_place_that_is_taken() -> void:
	for it in [["car", true], ["tractor", true], ["boat", false], ["tugboat", false]]:
		for taken_by in ["", "tree", "straight"]:
			var hands := Hands.new()
			for x in 6:
				if it[1]:
					hands.layout.join_street(Vector2i(x, 0), 0)
				else:
					hands.layout.put("water", Vector2i(x, 0), 0)
			var id: int = hands.layout.put(it[0], Vector2i(3, 0), 0)
			var at: Vector2 = (hands.layout.cars[id].place().origin if it[1] else hands.layout.boats[id].at)
			hands.down(1, at, Vector2(-9, -9), false)
			hands.hold(1, at)
			hands.move(1, Vector2(3.5, 6.5))
			check.same(hands.held.size(), 1, "a finger holds a %s" % it[0])
			var cell: Vector2i = hands.held[1].piece.cell
			hands.erase(hands.layout.street_at(cell) if it[1] else hands.layout.water_at(cell))
			if taken_by:
				check.yes(hands.layout.put(taken_by, cell, 0) > 0, "a %s lies where the %s was" % [taken_by, it[0]])
			var others := hands.layout.pieces.duplicate(true)
			var again := Saved.from_text(Saved.to_text(hands))
			check.yes(again != null, "a table with a %s in a hand loads, with '%s' in its old place" % [it[0], taken_by])
			if again:
				check.same([again.layout.pieces.has(id), others.keys().filter(func(other): return again.layout.pieces.get(other, {}).get("cell") != others[other].cell)], [true, []], "the %s is there too, and all others lie as they did" % it[0])
			hands.cancel(1)
			check.same(hands.layout.pieces.values().filter(func(piece): return piece.kind == it[0]).size(), 1, "a %s does not vanish if Board loses the finger, with '%s' in its old place" % [it[0], taken_by])

## Written by the game before it had bends, with trains that ride either way and one that is loose.
func _older_file() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-4c15113.json")
	var hands := _read(text)
	var wanted: Dictionary = JSON.parse_string(text)
	check.same(hands.layout.pieces.keys().map(func(id): return [id, hands.layout.pieces[id].kind, hands.layout.pieces[id].cell, hands.layout.pieces[id].turn]),
		wanted.pieces.map(func(piece): return [int(piece.id), piece.kind, Vector2i(piece.cell[0], piece.cell[1]), int(piece.turn)]), "a table of an older game has the same pieces")
	check.same([hands.layout.pieces.size(), hands.trains.all.map(func(train): return [train.color, train.way, train.track[0], snappedf(train.at, 0.001)])],
		[38, [[0, 1, Vector2i(9, 1), 0.033], [1, -1, Vector2i(16, 1), 0.667], [3, 1, Vector2i(40, -1), 1.321]]], "and the same trains")
	check.same(hands.trains.loose.map(func(train): return [train.color, train.stands[0].origin.snappedf(0.01), train.cells.size()]), [[2, Vector2(8.5, 3.62), 4]], "also the loose one")

## Written by the games before the scenery, with every kind of theirs in every turn and way, and two trains that crashed.
func _tables_with_every_kind() -> void:
	for wanted in [["073bded", 73, 9], ["3214462", 113, 16]]:
		var text := FileAccess.get_file_as_string("res://tests/table-%s.json" % wanted[0])
		var written: Dictionary = JSON.parse_string(text)
		var hands := _read(text)
		var kinds := {}
		for piece in hands.layout.pieces.values():
			kinds[piece.kind] = true
		check.same([hands.layout.pieces.size(), kinds.size(), FileAccess.file_exists(_bad_path())], [wanted[1], wanted[2], false], "a table of %s loads with every kind" % wanted[0])
		check.same(written.pieces.map(func(piece): return [int(piece.id), piece.kind, Vector2i(piece.cell[0], piece.cell[1]), int(piece.turn), int(piece.get("way", 0))]),
			hands.layout.pieces.keys().map(func(id):
				var piece: Dictionary = hands.layout.pieces[id]
				return [id, piece.kind, piece.cell, piece.turn, piece.get("way", 0)]), "each piece lies as it did")
		check.same([hands.trains.all.map(func(train): return [train.color, train.way, train.track[0], train.track.size()]), hands.trains.loose.map(func(train): return [train.color, train.stands[0].origin])],
			[[[2, -1, Vector2i(14, 1), 4], [3, 1, Vector2i(29, 1), 3]], [[0, Vector2(5.5, -10.5)], [1, Vector2(8.5, -10.5)]]], "with two trains on their track and two that crashed beside it")

## Written by the last game without a turntable, with all its kinds in every turn and way, animals that had walked, two trains that
## go their own ways, one on a bridge, and one that is loose.
func _table_before_the_moving_pieces() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-fe38ab3.json")
	var written: Dictionary = JSON.parse_string(text)
	var hands := _read(text)
	var kinds := {}
	for piece in written.pieces:
		kinds[piece.kind] = true
	check.same([kinds.size(), written.pieces.size(), hands.layout.pieces.size()], [32, 180, 180], "a table of fe38ab3 loads with every kind")
	check.same(written.pieces.filter(func(piece):
		var found: Dictionary = hands.layout.pieces[int(piece.id)]
		var is_same: bool = [found.kind, found.cell, found.turn, 0 if piece.kind == "fence" else found.get("way", 0)] == [piece.kind, Vector2i(piece.cell[0], piece.cell[1]), _turn(piece), int(piece.get("way", 0))]
		return not is_same or piece.has("at") and hands.layout.walkers[int(piece.id)].at.distance_to(Vector2(piece.at[0], piece.at[1])) > 0.001), [], "each piece lies as it did, and each animal stands where it was")
	check.same([hands.trains.all.map(func(train): return [train.color, train.way, train.track[0]]), hands.trains.loose.map(func(train): return train.color)],
		[[[0, 1, Vector2i(157, 1)], [1, -1, Vector2i(169, 1)], [3, 1, Vector2i(173, 1)]], [2]], "with its trains")
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	check.same([again.pieces.size(), again.trains], [180, written.trains], "and is saved as it was")

## Written by the last game without tight and wide curves, with all its kinds in every turn and way, and beside them close track with
## crossings and lines below bridges.
func _table_before_the_turns() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-3498c14.json")
	var written: Dictionary = JSON.parse_string(text)
	var hands := _read(text)
	var kinds := {}
	for piece in written.pieces:
		kinds[piece.kind] = true
	check.same([kinds.size(), written.pieces.size(), hands.layout.pieces.size()], [35, 500, 500], "a table of 3498c14 loads with every kind")
	check.same([hands.layout.pieces.keys().filter(func(id): return hands.layout.across(id)).size(), hands.trains.all.size(), hands.trains.loose.size()], [138, 4, 1], "with its crossings and its trains")
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	# Turning degrees into an angle and back changes the last digits.
	for piece in written.pieces:
		piece.turn = float(_turn(piece))
	for piece in written.pieces + again.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	check.same([again.pieces, again.trains], [written.pieces, written.trains], "and is saved as it was")

## Written by the last game without loads, with all its kinds of scenery, usual and changed wagons, and a train beside its track.
func _table_before_the_loads() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-0a849a4.json")
	var hands := _read(text)
	check.same(hands.trains.all.map(func(train): return [train.color, train.engine, train.wagons, train.goes, train.loads.size()]),
		[[1, 0, 2, false, 0], [2, 1, 2, false, 0], [3, 2, 3, false, 0], [0, 3, 2, false, 0]], "the trains of a table of 0a849a4 have their engines and wagons")
	check.same(hands.trains.all.map(func(train): return train.kinds.size()), [0, 2, 0, 0], "and no wagon of a steam engine turns into a flat one")
	check.same(hands.trains.loose.map(func(train): return train.color), [4], "the loose one is there too")
	var written: Dictionary = JSON.parse_string(text)
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	# Turning degrees into an angle and back changes the last digits.
	for piece in written.pieces + again.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	# A boat comes after the water on which it floats.
	again.pieces.sort_custom(func(one, other): return one.id < other.id)
	check.same([again.pieces, again.trains], [written.pieces, written.trains], "and all is saved as it was")

## Written by the last game with four engines and seven wagons, with every one of those, and things that ride.
func _table_before_the_cabooses() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-1ec1f6d.json")
	var hands := _read(text)
	var names := func(train): return range(train.wagons + 1).map(func(car): return Trains.Stock.NAMES[train.kind(car)])
	check.same((hands.trains.all + hands.trains.loose).map(names), [["steam", "box", "flat"], ["diesel", "coach", "coach"],
		["tank_engine", "box", "coach", "logs", "tanker", "tender", "salon", "flat"], ["express", "tender", "salon", "salon"], ["diesel", "coach", "salon", "flat"]], "the trains of a table of 1ec1f6d have their engines and wagons")
	check.same(hands.trains.all.map(func(train): return train.loads), [{Vector2i(2, 0): {"kind": "cow", "rides": false}}, {Vector2i(1, 0): {"kind": "conductor", "rides": true}},
		{Vector2i(2, 0): {"kind": "boy", "rides": true}, Vector2i(6, 0): {"kind": "farmer", "rides": false}, Vector2i(7, 0): {"kind": "car", "rides": false}}, {Vector2i(2, 0): {"kind": "grandmother", "rides": true}}], "with all that rides on them")
	var written: Dictionary = JSON.parse_string(text)
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	# Turning degrees into an angle and back changes the last digits.
	for piece in written.pieces + again.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	for train in written.trains + again.trains:
		for stand in train.get("loose", []):
			stand[2] = snappedf(stand[2], 0.001)
	check.same(again, written, "and all is saved as it was")

## Written by the last game without a truck and an open wagon: every engine and wagon, things that ride, and cars on a road and beside it.
func _table_before_the_open_wagon() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-d18bcc8.json")
	var hands := _read(text)
	var names := func(train): return range(train.wagons + 1).map(func(car): return Trains.Stock.NAMES[train.kind(car)])
	check.same((hands.trains.all + hands.trains.loose).map(names), [["steam", "box", "flat"], ["diesel", "coach", "coach"],
		["tank_engine", "box", "coach", "logs", "tanker", "tender", "salon", "flat", "coal_car", "bullet_coach", "electric_coach"], ["express", "tender", "salon"],
		["western", "coal_car", "flat"], ["bullet", "bullet_coach", "bullet_coach", "lookout"], ["electric", "electric_coach", "electric_coach", "balcony"],
		["western", "coal_car", "flat", "lookout"]], "the trains of a table of d18bcc8 have their engines and wagons, and the smoke-stack engine its flat one")
	check.same((hands.trains.all + hands.trains.loose).map(func(train): return train.loads.values().map(func(load): return load.kind)),
		[["horse"], ["conductor"], ["boy", "farmer", "car", "traveler"], ["grandmother"], ["cow"], ["girl"], [], ["grandfather"]], "with all that rides on them")
	check.same([hands.layout.cars.size(), hands.layout.pieces.values().filter(func(piece): return piece.kind == "car").size(), hands.trains.loose.size()], [3, 4, 1], "its cars drive, and one stands beside the road")
	var written: Dictionary = JSON.parse_string(text)
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	for piece in written.pieces + again.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	for train in written.trains + again.trains:
		for stand in train.get("loose", []):
			stand[2] = snappedf(stand[2], 0.001)
	again.pieces.sort_custom(func(one, other): return one.id < other.id)
	check.same([written.trains[4].has("kinds"), again.trains[4].kinds], [false, ["coal_car", "flat"]], "the wagons of the smoke-stack engine had no names, and have them now")
	again.trains[4].erase("kinds")
	check.same(again, written, "and all else is saved as it was")

## Written by the last game with a car, a truck and one kind of boat: those on roads, on water, beside both and on flat wagons, and people
## on an open wagon.
func _table_before_the_ten_vehicles() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-a3dd48c.json")
	var hands := _read(text)
	var kind_of := func(id): return hands.layout.pieces[id].kind
	check.same([hands.layout.cars.keys().map(kind_of), hands.layout.boats.keys().map(kind_of)], [["car", "truck", "truck"], ["boat", "boat"]], "a table of a3dd48c has a car and two trucks on its road, and two boats on its water")
	var beside := hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind in ["car", "truck", "boat"] and not hands.layout.cars.has(id) and not hands.layout.boats.has(id))
	check.same(beside.map(func(id): return [kind_of.call(id), hands.layout.pieces[id].cell]), [["car", Vector2i(10, 4)], ["truck", Vector2i(10, 6)], ["boat", Vector2i(12, 5)]], "one of each stands on the floor")
	check.same(hands.trains.all.map(func(train): return train.loads.values().map(func(load): return load.kind)), [["car", "truck", "boat"], ["girl", "farmer", "boy"]], "and rides, with three people behind it")
	var written: Dictionary = JSON.parse_string(text)
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	for piece in written.pieces + again.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	again.pieces.sort_custom(func(one, other): return one.id < other.id)
	check.same(again, written, "and all is saved as it was")

## In older files, a straight fence has one of four turns. Two of them look the same, and only 0 and 1 are left.
static func _turn(piece: Dictionary) -> int:
	return int(piece.turn) % 2 if piece.kind == "fence" else int(piece.turn)

## Written by games whose fences had no corners. The last one is of the last such game, with fences in all four turns, in rows and at
## right angles, near houses and with animals beside them.
func _tables_with_old_fences() -> void:
	for it in [["full-table-f16b131", 2], ["table-0a849a4", 1], ["table-18ff237", 4], ["table-3498c14", 4], ["table-f541bd6", 1], ["table-fe38ab3", 4], ["fences-0833138", 15]]:
		var text := FileAccess.get_file_as_string("res://tests/%s.json" % it[0])
		var written: Dictionary = JSON.parse_string(text)
		var hands := _read(text)
		check.same(hands.layout.pieces.size(), written.pieces.size(), "%s loads with all its pieces" % it[0])
		var is_fence := func(piece): return piece.kind == "fence"
		var again: Array = JSON.parse_string(Saved.to_text(hands)).pieces.filter(is_fence)
		var wanted: Array = written.pieces.filter(is_fence)
		check.same([wanted.size(), again.size()], [it[1], it[1]], "with its fences")
		for piece in wanted:
			piece.turn = {0.0: 0.0, 1.0: 1.0, 2.0: 0.0, 3.0: 1.0}[piece.turn]
		check.same(again, wanted, "which are written without a way, and have turn 0 and 1 in the place of 2 and 3")

func _fences_and_gates() -> void:
	var file := func(pieces: String) -> String: return '{"format":1,"pieces":[%s],"trains":[]}' % pieces
	var hands := _read(file.call('{"id":1,"kind":"fence","cell":[2,2],"turn":2,"way":3},{"id":2,"kind":"fence","cell":[3,2],"turn":0},{"id":3,"kind":"gate","cell":[4,2],"turn":0,"way":1},{"id":4,"kind":"fence","cell":[5,2],"turn":2,"way":4}'))
	check.same(range(2, 6).map(func(x): return hands.layout.fence_arms(Vector2i(x, 2))), [3, 5, 5, 4], "a file has the arms of a corner, a straight, a gate and an end")
	check.same(hands.layout.is_gate_open(Vector2i(4, 2)), true, "and whether the gate is open")
	var again: Array = JSON.parse_string(Saved.to_text(hands)).pieces
	check.same(again.map(func(piece): return [piece.kind, int(piece.turn), int(piece.get("way", -1))]), [["fence", 2, 3], ["fence", 0, -1], ["gate", 0, 1], ["fence", 2, 4]], "and is written like that")
	hands = _read(file.call('{"id":1,"kind":"fence","cell":[2,2],"turn":2,"way":11},{"id":2,"kind":"gate","cell":[3,2],"turn":0},{"id":3,"kind":"fence","cell":[4,2],"turn":2,"way":6},{"id":4,"kind":"gate","cell":[2,3],"turn":1}'))
	for id in [2, 4]:
		hands.held[id] = {"id": id, "piece": hands.layout.lift(id)}
	again = JSON.parse_string(Saved.to_text(hands)).pieces.filter(func(piece): return piece.kind == "fence")
	check.same(again.map(func(piece): return [int(piece.turn), int(piece.get("way", -1))]), [[2, 11], [2, 6]], "the joint and the corner beside two gates in hands are written as they were")
	check.same([hands.layout.fence_arms(Vector2i(2, 2)), hands.layout.fence_arms(Vector2i(4, 2))], [10, 2], "but have no arms there on the table")
	hands.held.clear()
	for wrong in ['"turn":0,"way":0', '"turn":2,"way":0', '"turn":2,"way":16', '"turn":0,"way":2.5', '"turn":1,"way":5', '"turn":2,"way":10']:
		check.same(Saved.from_text(file.call('{"id":1,"kind":"fence","cell":[2,2],%s}' % wrong)), null, "no fence has %s" % wrong)
	check.same(Saved.from_text(file.call('{"id":1,"kind":"gate","cell":[2,2],"turn":0,"way":2}')), null, "and no gate a third way")

## Written by the last game without roads, with all its kinds in every turn and way, and toy cars beside its road crossings.
func _table_before_the_roads() -> void:
	var text := FileAccess.get_file_as_string("res://tests/table-18ff237.json")
	var written: Dictionary = JSON.parse_string(text)
	var hands := _read(text)
	var kinds := {}
	for piece in written.pieces:
		kinds[piece.kind] = true
	check.same([kinds.size(), written.pieces.size(), hands.layout.pieces.size(), hands.layout.cars.size(), hands.trains.all.size()], [39, 210, 210, 0, 3], "a table of 18ff237 loads with every kind, and its cars stand")
	var again: Dictionary = JSON.parse_string(Saved.to_text(hands))
	for piece in written.pieces:
		piece.turn = float(_turn(piece))
	for piece in written.pieces + again.pieces:
		if piece.has("heading"):
			piece.heading = snappedf(piece.heading, 0.001)
	check.same([again.pieces, again.trains], [written.pieces, written.trains], "and is saved as it was")

## Written by the last game with large animals and people, with all of its toys in two turns, animals that had walked, and cars on roads.
func _table_before_the_small_toys() -> void:
	var text := FileAccess.get_file_as_string("res://tests/full-table-f16b131.json")
	var written: Dictionary = JSON.parse_string(text)
	var hands := _read(text)
	var layout := hands.layout
	check.same([written.pieces.size(), layout.pieces.size(), layout.walkers.size(), layout.cars.size(), hands.trains.all.size()], [124, 124, 23, 5, 2], "a table of f16b131 loads with every toy")
	check.same(written.pieces.filter(func(piece):
		var id := int(piece.id)
		var found: Dictionary = layout.pieces[id]
		if piece.has("from"):
			return not layout.cars[id].place().origin.is_equal_approx(Lanes.spot(Vector2i(piece.cell[0], piece.cell[1]), int(piece.from), int(piece.turn), piece.along).origin)
		if piece.has("at"):
			return found.kind != piece.kind or layout.walkers[id].at.distance_to(Vector2(piece.at[0], piece.at[1])) > 0.001
		return [found.kind, found.cell, found.turn] != [piece.kind, Vector2i(piece.cell[0], piece.cell[1]), _turn(piece)]), [], "and each stands or drives where it was")
	hands.walkers.advance(0.0)
	check.same(layout.walkers.values().filter(func(it): return it.jumps > 0).size(), 0, "nobody has to jump aside")

func _trains_in_the_shed_and_the_wash() -> void:
	var hands := Hands.new()
	hands.layout.put("shed", Vector2i(2, 0), 0)
	hands.layout.put("wash", Vector2i(6, 0), 0)
	hands.layout.put("crane", Vector2i(10, 0), 0)
	for x in range(0, 15):
		hands.layout.put("straight", Vector2i(x, 0), 0)
	for at in [Vector2(3.5, 0.5), Vector2(7.5, 0.5)]:
		var like := Trains.Train.new()
		like.wagons = 0
		var train := hands.trains.landing(at, like)
		train.color = hands.next_color()
		hands.trains.add(train)
		train.goes = true
	while not hands.trains.all.any(hands.trains.is_asleep):
		hands.trains.advance(1 / 60.0)
		hands.motion.advance(1 / 60.0)
	var file: Dictionary = JSON.parse_string(Saved.to_text(hands))
	check.same(file.format, 1.0, "the format stays 1")
	check.same(file.pieces.slice(0, 3), [
		{"id": 1.0, "kind": "shed", "cell": [2.0, 0.0], "turn": 0.0},
		{"id": 2.0, "kind": "wash", "cell": [6.0, 0.0], "turn": 0.0},
		{"id": 3.0, "kind": "crane", "cell": [10.0, 0.0], "turn": 0.0}], "only the pieces themselves are in the file")
	var again := Saved.from_text(Saved.to_text(hands))
	check.same(again.layout.pieces, hands.layout.pieces, "a shed, a wash and a crane come back")
	check.same([again.trains.all.map(func(train): return [train.goes, train.stops_for]), again.layout.guarded], [[[false, 0.0], [false, 0.0]], {}], "with their trains parked, and the shed is open")

func _random_tables() -> void:
	seed(29)
	var wrong := 0
	var astray := 0
	var had := {"pieces": 0, "bends": 0, "on track": 0, "loose": 0, "backward": 0, "held pieces": 0, "held trains": 0, "negative": 0, "far": 0}
	for table in TABLES:
		var hands := _random_table()
		var wanted := _seen(hands)
		had.pieces += hands.layout.pieces.size()
		had.bends += hands.layout.pieces.values().filter(func(piece): return piece.kind.begins_with("bend")).size()
		had["on track"] += hands.trains.all.size()
		had.loose += hands.trains.loose.size()
		had.backward += hands.trains.all.filter(func(train): return train.way < 0).size()
		had.negative += int(hands.layout.cells().any(func(cell): return cell.x < 0 or cell.y < 0))
		had.far += int(hands.layout.cells().any(func(cell): return absi(cell.x) > 1000))
		if table % 2:
			_take_in_hand(hands)
		had["held pieces"] += hands.held.size()
		had["held trains"] += hands.carried.size()
		var loaded := _again(hands)
		wrong += int(not _is_same(_seen(loaded), wanted))
		if table % 10 == 0:
			astray += int(not _run_alike(hands, loaded))
	print("%d tables: %s" % [TABLES, had])
	check.same([wrong, astray], [0, 0], "every random table is the same after a restart, and its trains go on in the same way")
	check.same(FileAccess.file_exists(_bad_path()), false, "and no file was refused")
	check.yes(had.values().all(func(count): return count >= 100), "with everything in it, found %s" % had)

func _random_table() -> Hands:
	var hands := Hands.new()
	var corner := Vector2(randi_range(-5000, 5000), randi_range(-5000, 5000)) if randf() < 0.5 else Vector2(randi_range(-15, 5), randi_range(-12, 5))
	for stroke in randi_range(1, 4):
		var points := _oval() if randf() < 0.6 else _wander()
		hands.down(1, corner + points[0])
		for point in points:
			hands.move(1, corner + point)
		hands.up(1, corner + points.back())
	for i in randi_range(0, 12):
		if hands.layout.pieces:
			var at := hands.layout.spot(hands.layout.pieces.keys().pick_random(), randf()).origin
			hands.carry(1, at)
			hands.up(1, at)
	for train in hands.trains.all:
		train.goes = randf() < 0.8
		train.way = [1, -1].pick_random()
	for frame in randi_range(0, 60):
		hands.trains.advance(1 / 30.0)
	for train in hands.trains.all.duplicate():
		if randf() < 0.3:
			var id: int = train.track.pick_random().x
			hands.trains.free_piece(id)
			if randf() < 0.7:
				hands.layout.take(id)
	return hands

func _take_in_hand(hands: Hands) -> void:
	if hands.trains.all + hands.trains.loose:
		hands._taps[2] = [(hands.trains.all + hands.trains.loose).pick_random(), Vector2.ZERO, Vector2i.ZERO]
		hands._lift(2, Vector2.ZERO)
	var free := hands.layout.pieces.keys().filter(func(id): return not hands.layout.busy.has(id))
	if free:
		var id: int = free.pick_random()
		var at := Vector2(hands.layout.pieces[id].cell) + Vector2(0.5, 0.5)
		hands._touched[3] = id
		hands.hold(3, at)

## The trains of both tables start together and go for ten seconds.
func _run_alike(hands: Hands, loaded: Hands) -> bool:
	if hands.carried or hands.held:
		return true
	for table in [hands, loaded]:
		table.trains.all.sort_custom(func(one, other): return one.color < other.color)
		for train in table.trains.all:
			train.goes = true
			train.speed = 0.0
			train.waits = 0.0
			# A train that stands has not claimed the piece ahead, and a file does not say that it had.
			table.trains._claim(train)
	for frame in 300:
		hands.trains.advance(1 / 30.0)
		loaded.trains.advance(1 / 30.0)
	return _is_same(_seen(hands), _seen(loaded))

func _oval() -> Array:
	var half := Vector2(randf_range(1.8, 6), randf_range(1.8, 5))
	var middle := Vector2(randf_range(4, 14), randf_range(3, 10))
	return range(31).map(func(step): return middle + half * Vector2.from_angle(step / 30.0 * TAU * 0.97))

func _wander() -> Array:
	var at := Vector2(randf_range(0, 18), randf_range(0, 13))
	var angle := randf_range(0, TAU)
	var points := []
	for step in 30:
		points.append(at)
		angle += randf_range(-0.5, 0.5)
		at += Vector2.from_angle(angle) * 0.5
	return points

func _files() -> Array:
	return Array(DirAccess.get_files_at(Saved.folder())) if DirAccess.dir_exists_absolute(Saved.folder()) else []

## Every file with its bytes.
func _disk() -> Dictionary:
	var found := {}
	for file in _files().map(func(name): return Saved.folder() + "/" + name) + [Saved.path]:
		if FileAccess.file_exists(file):
			found[file.get_file()] = FileAccess.get_file_as_bytes(file)
	return found

func _put_back(disk: Dictionary) -> void:
	_forget()
	DirAccess.make_dir_absolute(Saved.folder())
	for name in disk:
		var file := FileAccess.open((Saved.path.get_base_dir() if name == Saved.path.get_file() else Saved.folder() + "/").path_join(name), FileAccess.WRITE)
		file.store_buffer(disk[name])
		file.close()

func _old(name: String) -> String:
	return FileAccess.get_file_as_string("res://tests/table-%s.json" % name)

func _in_place(place: int) -> String:
	return "%s/%d.json" % [Saved.folder(), place]

func _row(length: int, y := 0) -> Hands:
	var hands := Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, y), 0)
	return hands

func _lengths() -> Dictionary:
	var found := {}
	for place in range(1, 10):
		if FileAccess.file_exists(_in_place(place)):
			var hands := Saved.table_in(place)
			found[place] = hands.layout.pieces.size() if hands else -1
	return found

func _picture(color: Color) -> Image:
	var made := Image.create(480, 236, false, Image.FORMAT_RGB8)
	made.fill(color)
	return made

func _places() -> void:
	_forget()
	Saved.day = "2027-01-31"
	var hands := _row(3)
	check.same([Saved.free_place(hands), Saved.save_in(1, hands, _picture(Color.RED)), _files(), _lengths()], [1, true, ["1.jpg", "1.json"], {1: 3}], "a table and its picture go into the first place")
	check.same([Saved.day_of(1), Saved.picture_in(1).get_size(), JSON.parse_string(FileAccess.get_file_as_string(_in_place(1))).place], ["2027-01-31", Vector2i(480, 236), 1.0], "with the day and its place")
	hands.place = 1
	check.same([Saved.write(hands), Saved.read().place, FileAccess.get_file_as_string(Saved.path).contains("saved")], [true, 1, false], "the table on the floor knows its place after a restart")
	check.same([Saved.free_place(hands), Saved.free_place(Hands.new())], [2, 2], "the next one is free")
	DirAccess.remove_absolute(_in_place(1))
	check.same(Saved.free_place(hands), 2, "the place of the table on the floor is not free, also without its file")
	Saved.day = "2027-02-14"
	Saved.save_in(1, hands, null)
	check.same([Saved.day_of(1), _files()], ["2027-02-14", ["1.json"]], "a table that is saved again has the new day, and without a new picture not the old one")
	Saved.day = ""
	Saved.save_in(5, hands, null)
	check.same(Saved.day_of(5), Time.get_date_string_from_system(), "the day is that of the clock")
	_store(_old("d18bcc8"), _in_place(4))
	check.same([Saved.day_of(4), Saved.table_in(4).place, Saved.table_in(4).trains.all.size() + Saved.table_in(4).trains.loose.size()], ["", 4, 8], "a file without a day and a place opens too")
	_store('{"saved": 7, "place": 9, ' + _old("d18bcc8").right(-1), _in_place(4))
	check.same([Saved.day_of(4), Saved.table_in(4).place], ["", 4], "a day that is none counts as none, and the name of the file says the place")
	hands.clear()
	check.same(hands.place, 0, "a cleared table has no place")

## All that a file says about a table, apart from its place. An angle may differ in its last digits.
func _rounded(hands: Hands) -> Variant:
	return _round(JSON.parse_string(Saved.to_text(hands, 0)))

func _round(value: Variant) -> Variant:
	if value is Array:
		return value.map(_round)
	if value is Dictionary:
		var found := {}
		for key in value:
			found[key] = _round(value[key])
		return found
	return snappedf(value, 0.001) if value is float else value

func _places_of_old_tables() -> void:
	for name in ["073bded", "0a849a4", "18ff237", "1ec1f6d", "3214462", "3498c14", "4a7c467", "4c15113", "a3dd48c", "d18bcc8", "f16b131", "f541bd6", "fe38ab3"]:
		_forget()
		DirAccess.make_dir_absolute(Saved.folder())
		_store(_old(name), _in_place(2))
		var table := Saved.from_text(_old(name))
		var found := Saved.go_on_with(2, Hands.new(), null)
		check.same([found.trouble, found.hands.place, _files()], [Saved.NO_TROUBLE, 2, ["2.json"]], "table %s is continued from an empty floor" % name)
		check.same(_rounded(Saved.read()), _rounded(table), "and is the same on the floor")
		Saved.save_in(2, Saved.read(), null)
		check.same(_rounded(Saved.table_in(2)), _rounded(table), "and when it is saved again")

func _bad_places() -> void:
	for place in ["0", "10", "2.5", '"x"', "-1", "null", "[1]"]:
		var hands := Saved.from_text(LOOP.replace('"format": 1', '"format": 1, "place": ' + place))
		check.same([hands.place, hands.layout.pieces.size()], [0, 4], "a table with the place %s has none" % place)
	check.same(Saved.from_text(LOOP.replace('"format": 1', '"format": 1, "place": 9')).place, 9, "but 9 is one")

## Runs something again and again, each time with one more of these files that cannot be written or replaced, as if the app had been killed there,
## and looks at the disk after that.
func _stopped_at(before: Dictionary, blocked: Array, act: Callable, look: Callable) -> void:
	for file in blocked:
		_put_back(before)
		DirAccess.make_dir_recursive_absolute(file + "/full")
		act.call()
		DirAccess.remove_absolute(file + "/full")
		DirAccess.remove_absolute(file)
		look.call("stopped at " + file.get_file())

func _killed_while_saving() -> void:
	_forget()
	DirAccess.make_dir_absolute(Saved.folder())
	Saved.save_in(1, _row(3), _picture(Color.RED))
	var before := _disk()
	_stopped_at(before, [_in_place(1) + ".new", Saved.folder() + "/1.jpg.new"], func(): Saved.save_in(1, _row(5), _picture(Color.BLUE)), func(when):
		check.same(_disk(), before, "a save in a place is %s, and the place is as before" % when))
	# Killed between the two files, or with a file half written.
	_store(LOOP.left(40), _in_place(1) + ".new")
	check.same([_lengths(), Saved.free_place(Hands.new())], [{1: 3}, 2], "half a file is no table")
	check.same([Saved.save_in(1, _row(5), _picture(Color.BLUE)), _lengths(), _files()], [true, {1: 5}, ["1.jpg", "1.json"]], "and the next save works")
	DirAccess.copy_absolute(Saved.folder() + "/1.jpg", Saved.folder() + "/2.jpg")
	check.same([Saved.is_taken(2), Saved.free_place(Hands.new())], [false, 2], "a picture alone takes no place")

func _killed_while_switching() -> void:
	for own in [0, 1]:
		_forget()
		DirAccess.make_dir_absolute(Saved.folder())
		Saved.save_in(1, _row(3), null)
		Saved.save_in(2, _row(4), null)
		var floor := _row(6)
		floor.place = own
		Saved.write(floor)
		var before := _disk()
		var target := 1 if own else 3
		_stopped_at(before, [Saved.path + ".new", _in_place(target) + ".new", "%s/%d.jpg.new" % [Saved.folder(), target]], func():
			check.same(Saved.go_on_with(2, Saved.read(), _picture(Color.RED)).trouble, Saved.NO_ROOM, "a switch that cannot be written says so"), func(when):
			check.same(_disk(), before, "a switch from place %d is %s, and nothing has changed" % [own, when]))
		# The last step is the one that changes the floor.
		_put_back(before)
		check.same(Saved.go_on_with(2, Saved.read(), null).trouble, Saved.NO_TROUBLE, "then it works")
		var after := _lengths()
		check.same([Saved.read().layout.pieces.size(), Saved.read().place, after], [4, 2, {1: 6, 2: 4} if own else {1: 3, 2: 4, 3: 6}], "the other table is on the floor, and the one before in its place")
		_store(before[Saved.path.get_file()].get_string_from_utf8())
		check.same([Saved.read().layout.pieces.size(), Saved.read().place, _lengths()], [6, own, after], "killed just before the end, the old table is on the floor, and none is lost")

func _killed_while_throwing_away() -> void:
	_forget()
	for place in [1, 2, 3]:
		Saved.save_in(place, _row(place), _picture(Color.RED))
	Saved.throw_away(1)
	var before := _disk()
	# After the first step, and after the second.
	DirAccess.remove_absolute(Saved.folder() + "/thrown.jpg")
	check.same([_lengths(), Saved.bring_back(Hands.new()), _lengths(), Saved.picture_in(1)], [{2: 2, 3: 3}, true, {1: 1, 2: 2, 3: 3}, null], "the one thrown away before comes back without its picture")
	_put_back(before)
	DirAccess.remove_absolute(Saved.folder() + "/thrown.jpg")
	DirAccess.rename_absolute(_in_place(3), Saved.folder() + "/thrown.json")
	check.same([_lengths(), Saved.bring_back(Hands.new()), _lengths(), Saved.picture_in(3) != null], [{2: 2}, true, {2: 2, 3: 3}, true], "one whose picture was left behind comes back to it")
	_put_back(before)
	DirAccess.rename_absolute(Saved.folder() + "/thrown.json", _in_place(1))
	check.same([_lengths(), Saved.place_to_bring_back(Hands.new()), Saved.picture_in(1)], [{1: 1, 2: 2, 3: 3}, 0, null], "killed while it comes back, it is there, and only its picture is not")

func _no_room() -> void:
	_forget()
	for place in range(1, 10):
		Saved.save_in(place, _row(place), null)
	Saved.write(_row(12))
	var before := _disk()
	check.same([Saved.free_place(Hands.new()), Saved.go_on_with(2, Saved.read(), null).trouble, _disk() == before], [0, Saved.NO_PLACE, true], "with nine tables, one without a place cannot be left")
	var bad := {"half a file": _old("d18bcc8").left(500), "a newer format": LOOP.replace('"format": 1', '"format": 2'), "an unknown kind": LOOP.replace('"kind": "curve", "cell": [3, 5]', '"kind": "rocket", "cell": [3, 5]')}
	for what in bad:
		_store(bad[what], _in_place(3))
		before = _disk()
		check.same([Saved.go_on_with(3, Saved.read(), null).trouble, _disk() == before, FileAccess.file_exists(_bad_path())], [Saved.UNREADABLE, true, false], "%s in a place stays as it is" % what)
		var floor := Saved.read()
		floor.place = 3
		Saved.check_place(floor)
		check.same(floor.place, 0, "and the table on the floor does not go over it")
	var empty := Hands.new()
	empty.place = 1
	Saved.go_on_with(2, empty, null)
	check.same([_lengths()[1], Saved.read().layout.pieces.size()], [1, 2], "an empty floor leaves its place as it was")
	DirAccess.remove_absolute(_in_place(4))
	var floor := _row(12)
	floor.place = 3
	check.same([Saved.go_on_with(2, floor, null).trouble, FileAccess.get_file_as_string(_in_place(3)) == bad["an unknown kind"], _lengths().get(4)], [Saved.NO_TROUBLE, true, 12], "a table whose place has a file that cannot be read goes into a free one when another is continued")

func _thrown_away() -> void:
	_forget()
	check.same([Saved.place_to_bring_back(Hands.new()), Saved.bring_back(Hands.new())], [0, false], "at first nothing can come back")
	for place in range(1, 10):
		Saved.save_in(place, _row(place), _picture(Color.RED))
	check.same([Saved.throw_away(3), Saved.is_taken(3), Saved.place_to_bring_back(Hands.new())], [true, false, 3], "one is thrown away")
	Saved.save_in(3, _row(11), null)
	check.same(Saved.place_to_bring_back(Hands.new()), 0, "it cannot come back while all places are taken")
	Saved.throw_away(3)
	check.same([Saved.bring_back(Hands.new()), _lengths()[3]], [true, 11], "only the last one does")
	Saved.throw_away(3)
	Saved.save_in(3, _row(12), null)
	DirAccess.remove_absolute(_in_place(7))
	check.same([Saved.bring_back(Hands.new()), _lengths()[3], _lengths()[7], Saved.picture_in(7)], [true, 12, 11, null], "if its place is taken, it goes to the first free one, without the picture of another table")
	_store("{", _in_place(5))
	check.same([Saved.throw_away(5), Saved.bring_back(Hands.new()), FileAccess.get_file_as_string(_in_place(5))], [true, true, "{"], "one that cannot be read can be thrown away, and comes back as it was")

func _what_counts_as_a_change() -> void:
	_forget()
	var hands := Saved.from_text(_old("d18bcc8"))
	check.same(Saved.is_as_saved(hands), false, "a table without a place is not saved")
	Saved.save_in(1, hands, null)
	hands.place = 1
	check.same(Saved.is_as_saved(hands), true, "one that was just saved is")
	for train in hands.trains.all:
		train.goes = true
	for i in 1200:
		hands.trains.advance(1 / 60.0)
		hands.walkers.advance(1 / 60.0, [])
		hands.riders.advance(1 / 60.0, [], [])
		hands.cars.advance(1 / 60.0, [])
		hands.boats.advance(1 / 60.0, [])
	check.same(Saved.is_as_saved(hands), true, "also after 20 seconds in which all that can move has moved")
	hands.trains.add_wagon(hands.trains.all[0])
	check.same(Saved.is_as_saved(hands), false, "one more wagon is a change")
	hands = Saved.table_in(1)
	hands.layout.put("tree", Vector2i(40, 40), 0)
	check.same(Saved.is_as_saved(hands), false, "and so is a tree")

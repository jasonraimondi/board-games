extends SceneTree

## Boats: where they sail, how they meet, the bridges that open for them, hands, the eraser and a file.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Pictures := preload("res://tests/water_pictures.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const STEP := 1 / 30.0
const MINUTE := 1800
## A bridge that is up less than this looks closed.
const SHUT := 0.2
const KINDS := ["boat", "tugboat", "sailboat", "ferry", "fishing_boat"]

var check := preload("res://tests/check.gd").new()
## By kind.
var _hulls := {}
## The next of KINDS that _boat() launches.
var _next := 0
var _waters := {}
var _posts := _posts_of_long_bridge()

func _init() -> void:
	seed(11)
	for kind in KINDS:
		_hulls[kind] = _hull_of(kind)
	_turns_round_in_place()
	_lake()
	_river()
	_pond()
	_crowd()
	_trains_first()
	_alarm()
	_cars_first()
	_drawbridge()
	_open_bridges()
	_between_posts()
	_long_bridge_over_boats()
	_hands()
	_many_fingers()
	_erase()
	_track_over()
	_file()
	_scales()
	_everything()
	_shepherd_at_a_lake()
	for kind in KINDS:
		_stays_itself(kind)
		_below_high_bridges(kind)
		_beside_open_bridges(kind)
	_order_in_a_file()
	check.finish(self, "Boats")

## The outline of the model that is drawn, seen from above, at its largest.
func _hull_of(kind: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in Shapes.piece(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		points.append(Vector2(point.x, point.z))
	return Geometry2D.convex_hull(points)

func _outline(layout: Layout, boat: Layout.Boat) -> PackedVector2Array:
	return Transform2D(boat.heading, boat.at) * (_hulls[layout.pieces[layout.boats.find_key(boat)].kind] as PackedVector2Array)

## Whether water is drawn at this place.
func _is_wet(layout: Layout, at: Vector2) -> bool:
	var cell := Vector2i(at.floor())
	if not layout.water_at(cell):
		return false
	if layout.over_water(cell) and layout.pieces[layout.over_water(cell)].kind == "drawbridge":
		return true
	var shores := layout.shores(cell)
	if not _waters.has(shores):
		var shape: Array = Shapes.water_of(shores)
		var arrays: Array = Shapes.piece(shape[0]).surface_get_arrays(0)
		var flat := []
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: Variant = arrays[Mesh.ARRAY_INDEX]
		var numbers: Array = Array(order) if order else range(points.size())
		for i in range(0, numbers.size(), 3):
			var corners := range(3).map(func(k): return points[numbers[i + k]])
			if corners.all(func(point): return absf(point.y - Shapes.RIVER_HEIGHT) < 0.001):
				flat.append(corners.map(func(point): return Vector2(point.x, point.z).rotated(shape[1] * PI / 2)))
		_waters[shores] = flat
	var place := at - Vector2(cell) - Vector2(0.5, 0.5)
	return _waters[shores].any(func(corners):
		var middle: Vector2 = (corners[0] + corners[1] + corners[2]) / 3
		var grown: Array = corners.map(func(corner): return middle + (corner - middle) * 1.03)
		# is_point_in_polygon() misses a point that is in line with a corner.
		return Geometry2D.point_is_inside_triangle(place, grown[0], grown[1], grown[2]))

func _is_afloat(layout: Layout, boat: Layout.Boat) -> bool:
	return Array(_outline(layout, boat)).all(func(point): return _is_wet(layout, point))

func _touching(layout: Layout) -> int:
	var boats: Array = layout.boats.values().filter(func(boat): return boat.jumps == 0)
	var found := 0
	for i in boats.size():
		for j in i:
			if boats[i].at.distance_to(boats[j].at) < 0.8 and Geometry2D.intersect_polygons(_outline(layout, boats[i]), _outline(layout, boats[j])):
				found += 1
	return found

## The posts of a long bridge where they stand on the ground, seen from above, by how far along it they are.
func _posts_of_long_bridge() -> Dictionary:
	var found := {}
	var drawn: PackedVector3Array = Shapes.piece("long_bridge").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for number in Kinds.DECKS.long_bridge.slice(1):
		var points := PackedVector2Array()
		for point in drawn:
			if absf(point.x + 0.5 - number) < 0.2 and point.y < 0.3:
				points.append(Vector2(point.x + 0.5 - number, point.z))
		found[number] = Geometry2D.convex_hull(points)
	return found

## How often a boat is in a post.
func _in_posts(layout: Layout) -> int:
	var found := 0
	for piece in layout.pieces.values():
		if piece.kind != "long_bridge":
			continue
		for number in _posts:
			var place := Kinds.spot(piece.kind, piece.cell, piece.turn, number)
			found += layout.boats.values().filter(func(boat):
				return boat.jumps == 0 and boat.at.distance_to(place.origin) < 1 and Geometry2D.intersect_polygons(_outline(layout, boat), place * (_posts[number] as PackedVector2Array))).size()
	return found

## What is above a boat at a bridge that is not up.
func _below_shut(layout: Layout) -> int:
	return layout.boats.values().filter(func(boat):
		var cell := Vector2i(boat.at.floor())
		return boat.jumps == 0 and layout.passage(cell) >= 0 and layout.pieces[layout.over_water(cell)].kind != "drawbridge" and layout.lifts.get(cell, 0.0) < 0.99).size()

func _advance(hands: Hands) -> void:
	hands.trains.advance(STEP)
	hands.walkers.advance(STEP)
	hands.visits.advance(STEP)
	hands.cars.advance(STEP, hands.waiting())
	hands.boats.advance(STEP, hands.waiting())
	hands.woofs.advance(STEP)

## Whether a train is on the bridge in this cell.
static func _is_on(hands: Hands, cell: Vector2i) -> bool:
	var id := hands.layout.over_water(cell)
	return id > 0 and hands.trains.all.any(func(train): return train.track.any(func(entry): return entry.x == id))

## What went wrong in some time, and how it went.
func _watch(hands: Hands, frames: int, act := Callable()) -> Dictionary:
	var layout := hands.layout
	var found := {"touch": 0, "ashore": 0, "leaps": 0, "caught": 0, "shut": 0, "posts": 0, "longest": 0.0, "cells": {}, "opened": 0}
	var stood := {}
	var last := {}
	for frame in frames:
		if act:
			act.call(frame)
		var lifts := layout.lifts.duplicate()
		_advance(hands)
		for cell in lifts:
			if lifts[cell] > SHUT and _is_on(hands, cell):
				found.caught += 1
		found.opened += layout.lifts.keys().filter(func(cell): return not lifts.has(cell)).size()
		found.touch += _touching(layout)
		found.shut += _below_shut(layout)
		found.posts += _in_posts(layout)
		for id in last.keys():
			if not layout.boats.has(id):
				last.erase(id)
		for id in layout.boats:
			var boat: Layout.Boat = layout.boats[id]
			if frame % 10 == 0 and boat.jumps == 0 and not _is_afloat(layout, boat):
				found.ashore += 1
			if last.has(id) and boat.jumps == 0 and last[id].distance_to(boat.at) > Feel.BOAT_HURRIES * STEP * 1.1:
				found.leaps += 1
			last[id] = boat.at
			found.cells[Vector2i(boat.at.floor())] = true
			if not stood.has(id) or stood[id][0].distance_to(boat.at) > 0.5 or id in hands.waiting():
				stood[id] = [boat.at, frame]
			found.longest = maxf(found.longest, (frame - stood[id][1]) * STEP)
	return found

func _went_well(found: Dictionary, longest: float, what: String) -> void:
	check.same([found.touch, found.ashore, found.leaps, found.caught, found.shut, found.posts], [0, 0, 0, 0, 0, 0], "%s: no boat touches another, leaves the water, leaps, holds a bridge open or sails through a shut one or a post" % what)
	check.yes(found.longest < longest, "%s: none waits for more than %d seconds (%.1f)" % [what, longest, found.longest])

func _flood(hands: Hands, rows: Array) -> Hands:
	for row in rows:
		Pictures.flood(hands, row.map(func(cell): return Vector2i(cell[0], cell[1])))
	return hands

func _lake_table() -> Hands:
	return _flood(Hands.new(), range(0, 6).map(func(y): return [[0 + int(y in [0, 5]), y], [8 - int(y in [0, 5]), y]]))

## Without a kind, all of them take their turn.
func _boat(hands: Hands, x: int, y: int, turn := 0, kind := "") -> Layout.Boat:
	_next += int(not kind)
	return hands.layout.boats.get(hands.layout.put(kind if kind else KINDS[_next % KINDS.size()], Vector2i(x, y), turn))

## The kinds of all boats, on water, on the floor and in hands, and how many of them are on water.
func _boats_of(hands: Hands) -> Array:
	var pieces := hands.layout.pieces.values() + hands.held.values().map(func(it): return it.piece)
	return [pieces.map(func(piece): return piece.kind).filter(func(kind): return kind in KINDS), hands.layout.boats.size()]

func _lift(hands: Hands) -> void:
	var at: Vector2 = hands.layout.boats.values()[0].at
	hands.down(0, at)
	hands.hold(0, at)

## Whatever happens to a boat, it is never turned into another kind.
func _stays_itself(kind: String) -> void:
	var other := "ferry" if kind != "ferry" else "tugboat"
	var hands := _flood(Hands.new(), [[[0, 0], [5, 0]]])
	hands.bring(0, kind, Vector2(2.5, 0.5))
	hands.up(0, Vector2(2.5, 0.5))
	check.same(_boats_of(hands), [[kind], 1], "a %s that is dropped on water sails" % kind)
	_lift(hands)
	check.same([hands.held.size(), _boats_of(hands), _boats_of(Saved.from_text(Saved.to_text(hands)))], [1, [[kind], 0], [[kind], 1]], "a finger holds a %s, and a file has it on its water meanwhile" % kind)
	hands.up(0, Vector2(4.5, 0.5))
	check.same(_boats_of(hands), [[kind], 1], "a %s sails where it is let go" % kind)
	_lift(hands)
	hands.cancel(0)
	check.same(_boats_of(hands), [[kind], 1], "a finger that is lost puts a %s back" % kind)
	_lift(hands)
	var cell: Vector2i = hands.held[0].piece.cell
	check.yes(hands.layout.put(other, cell, 0) > 0, "another boat can take its place meanwhile")
	hands.cancel(0)
	check.same([_boats_of(hands)[0].count(kind), _boats_of(hands)[0].count(other)], [1, 1], "a %s whose place is taken stays one" % kind)
	hands.layout.take(hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind == other)[0])
	var id: int = hands.layout.pieces.keys().filter(func(each): return hands.layout.pieces[each].kind == kind)[0]
	hands.erase(id)
	hands.take_back()
	check.same(_boats_of(hands), [[kind], 1], "an eraser takes a %s and the arrow brings it back" % kind)
	_lift(hands)
	hands.throw_away(0)
	check.same(_boats_of(hands), [[], 0], "a bin takes a %s" % kind)
	hands.take_back()
	for i in 50:
		_advance(hands)
	var again := Saved.from_text(Saved.to_text(hands))
	check.same(_boats_of(again), [[kind], 1], "a file has a %s" % kind)
	check.yes(again.layout.boats.values()[0].at.distance_to(hands.layout.boats.values()[0].at) < 0.001, "where it was")
	hands = Hands.new()
	hands.layout.put("water", Vector2i(2, 0), 0)
	hands.layout.put(kind, Vector2i(2, 0), 0)
	hands.erase(hands.layout.water_at(Vector2i(2, 0)))
	for i in 50:
		_advance(hands)
	check.same([_boats_of(hands), _boats_of(Saved.from_text(Saved.to_text(hands)))], [[[kind], 0], [[kind], 0]], "a %s without water lies on the floor, also in a file" % kind)
	_flood(hands, [[[0, 0], [5, 0]], [[0, 1], [5, 1]], [[0, 2], [5, 2]]])
	check.same(_boats_of(hands), [[kind], 1], "a %s sails off when water comes back" % kind)
	# In one cell of water there is no other place for it.
	hands = Hands.new()
	hands.layout.put("water", Vector2i(2, 0), 0)
	hands.layout.put(kind, Vector2i(2, 0), 0)
	_lift(hands)
	hands.layout.put(other, Vector2i(2, 0), 0)
	hands.cancel(0)
	check.same([_boats_of(hands)[0].count(kind), hands.layout.boats.size()], [1, 1], "a %s without a place on the water lies beside it" % kind)
	hands = Hands.new()
	hands.layout.put("water", Vector2i(2, 0), 0)
	hands.erase(hands.layout.put(kind, Vector2i(2, 0), 0))
	hands.layout.put(other, Vector2i(2, 0), 0)
	hands.take_back()
	check.same(_boats_of(hands)[0].count(kind), 1, "the arrow brings a %s back also when another boat has its place" % kind)

## The points of a boat that leans as far as it rocks on the water, to each side.
func _rocking(kind: String) -> Array:
	var found := []
	for lean in [-0.06, 0.06]:
		for nod in [-0.03, 0.03]:
			var pose := Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, nod)
			for point in Shapes.piece(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				found.append(pose * point)
	return found

func _below_high_bridges(kind: String) -> void:
	var top: float = _rocking(kind).map(func(point): return point.y).max()
	check.yes(top < 0.7, "a %s is lower than 0.70 while it rocks, found %.3f" % [kind, top])
	for bridge in ["bridge", "long_bridge"]:
		var lowest := INF
		for number in Kinds.DECKS[bridge]:
			for point in Shapes.piece(bridge).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if absf(point.x - number) < 0.4:
					lowest = minf(lowest, point.y)
		check.yes(absf(lowest - 0.72) < 0.001, "and the underside of a %s is at 0.72, found %.3f" % [bridge, lowest])

## Low track, a low road and the halves of a drawbridge, quite up, are nowhere as near to the middle of the water as the side of a boat.
func _beside_open_bridges(kind: String) -> void:
	var points := _rocking(kind)
	var side: float = points.map(func(point): return absf(point.z)).max()
	var top: float = points.map(func(point): return point.y).max()
	for shape in ["straight", "street", "railing"]:
		var swing := Transform3D(Basis(Vector3.BACK, View.BRIDGE_ANGLE), Vector3(-0.5, 0, 0)) * Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0))
		var away := _nearest_to_middle(Shapes.piece(shape), swing, 0, top)
		check.yes(away - side > 0.01, "a %s has room beside a %s that is up: %.3f of %.3f" % [kind, shape, side, away])
	var away := _nearest_to_middle(Shapes.piece("drawbridge 1"), Transform3D.IDENTITY, 1, top)
	check.yes(away - side > 0.3, "a %s has room in an open drawbridge: %.3f of %.3f" % [kind, side, away])

## How near to this place along x any part comes, up to this height and above the water.
func _nearest_to_middle(mesh: ArrayMesh, pose: Transform3D, middle: float, top: float) -> float:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var nearest := INF
	for i in order.size():
		var from := pose * points[order[i]]
		var to := pose * points[order[i - 2 if i % 3 == 2 else i + 1]]
		for part in 21:
			var at := from.lerp(to, part / 20.0)
			if at.y > Shapes.RIVER_HEIGHT + 0.03 and at.y <= top:
				nearest = minf(nearest, absf(at.x - middle))
	return nearest

func _order_in_a_file() -> void:
	var read := Saved.from_text('{"format":1,"pieces":[{"id":1,"kind":"tugboat","cell":[1,0],"turn":1,"at":[1.3,0.5],"heading":180},{"id":2,"kind":"water","cell":[0,0],"turn":0},{"id":3,"kind":"water","cell":[1,0],"turn":0}],"trains":[]}')
	check.same([read.layout.boats.keys(), read.layout.pieces[1].kind, read.layout.boats[1].at.snappedf(0.001), snappedf(rad_to_deg(read.layout.boats[1].heading), 0.1)], [[1], "tugboat", Vector2(1.3, 0.5).snappedf(0.001), 180.0], "a tugboat that a file names before the water below it is at its place on the water")

func _turns_round_in_place() -> void:
	var bad := []
	for rows in [[[[0, 0], [1, 0]]], [[[0, 0], [2, 0]]], [[[0, 0], [1, 0], [1, 1]]], [[[0, 0], [1, 0], [1, 1], [0, 1]]], [[[0, 0], [2, 0]], [[1, 0], [1, 1]]]]:
		var hands := _flood(Hands.new(), rows)
		for x in 2:
			if hands.layout.water_at(Vector2i(x, 0)):
				for kind in KINDS:
					var boat := _boat(hands, x, 0, 0, kind)
					for i in 24:
						boat.heading = i * TAU / 24
						if not _is_afloat(hands.layout, boat):
							bad.append([kind, rows, x, i])
					hands.layout.take(hands.layout.boats.keys()[0])
	check.same(bad, [], "each boat can lie in any water in any direction without touching a shore")

func _lake() -> void:
	var hands := _lake_table()
	for place in [[2, 2], [5, 3], [7, 1], [1, 4]]:
		_boat(hands, place[0], place[1])
	var version := hands.layout.version
	var found := _watch(hands, 10 * MINUTE)
	_went_well(found, 15, "four boats on a lake")
	check.yes(found.cells.size() >= 45, "they come to nearly all of its 50 cells (%d)" % found.cells.size())
	check.same(hands.layout.version, version, "and the table is not drawn or saved anew for each step")

func _river() -> void:
	var hands := _flood(Hands.new(), [[[0, 0], [7, 0], [7, 4]]])
	_boat(hands, 0, 0)
	_boat(hands, 7, 4, 3)
	var cells := {}
	var found := _watch(hands, 10 * MINUTE)
	_went_well(found, 25, "two boats that meet in a narrow river")
	cells = found.cells
	check.same(cells.size(), 12, "they turn round and come to each end")

func _pond() -> void:
	var hands := Hands.new()
	hands.layout.put("water", Vector2i(3, 3), 0)
	var boat := _boat(hands, 3, 3)
	_watch(hands, MINUTE)
	check.same([boat != null, hands.layout.boats.size(), boat.at], [true, 1, Vector2(3.5, 3.5)], "in one cell of water, a boat stays")
	check.same(hands.layout.put("ferry", Vector2i(3, 3), 0), 0, "and another has no room")

func _crowd() -> void:
	var hands := _lake_table()
	for x in range(0, 9):
		for y in range(0, 6):
			_boat(hands, x, y)
	check.same(hands.layout.boats.size(), 15, "50 cells hold 15 boats")
	var small := _flood(Hands.new(), range(5).map(func(y): return [[0, y], [7, y]]))
	for y in 5:
		for x in 8:
			_boat(small, x, y)
	check.same(small.layout.boats.size(), 12, "and 40 cells 12, whichever they are")
	hands.layout.put("duck", Vector2i(4, 2), 0)
	_went_well(_watch(hands, 5 * MINUTE), 30, "15 boats and a duck")

## Her woof sends ducks across the water on which boats sail, while she runs from one person to the next on its shore.
func _shepherd_at_a_lake() -> void:
	var hands := _lake_table()
	var layout := hands.layout
	for place in [[1, 1], [4, 2], [7, 1], [6, 4]]:
		_boat(hands, place[0], place[1])
	for duck in [[2, 1], [4, 1], [6, 1]]:
		layout.put("duck", Vector2i(duck[0], duck[1]), 0)
	var her: Layout.Walker = layout.walkers[layout.put("shepherd", Vector2i(4, -1), 0)]
	for toy in [["girl", 2, -2], ["farmer", 6, -2], ["cow", 4, -4]]:
		layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)
	var ducks := layout.walkers.keys().filter(func(id): return layout.pieces[id].kind == "duck").map(func(id): return layout.walkers[id])
	var bad := {"on a duck": 0, "her in the water": 0}
	var heard := []
	var fled := []
	var swam := [0]
	var bows := [0, 0.0]
	var last := [0]
	var act := func(frame: int) -> void:
		for duck in ducks:
			swam[0] += int(duck.at != duck.goal and _is_wet(layout, duck.at))
			for boat in layout.boats.values():
				if boat.jumps == 0 and duck.jumps == 0:
					bad["on a duck"] += int(_is_near(_outline(layout, boat), duck.at, 0.2))
		bad["her in the water"] += int(her.jumps == 0 and layout.water_at(Vector2i(her.at.floor())) > 0)
		bows[0] += int(her.bow == 1 and bows[1] < 1)
		bows[1] = her.bow
		if hands.woofs.count != last[0]:
			last[0] = hands.woofs.count
			for duck in ducks.filter(func(it): return it.at.distance_to(hands.woofs.at) < Feel.WOOF_NEAR):
				heard.append([frame, duck, duck.at.distance_to(hands.woofs.at), hands.woofs.at])
		for it in heard.filter(func(it): return it[0] == frame - 150):
			fled.append(it[1].at.distance_to(it[3]) - it[2])
	var found := _watch(hands, 30 * MINUTE, act)
	_went_well(found, 40, "boats, ducks and the shepherd at one lake")
	check.same(bad, {"on a duck": 0, "her in the water": 0}, "no boat sails into a duck that swims away, and she stays on the shore")
	check.yes(fled.size() > 5 and fled.filter(func(way): return way > 0.8).size() > fled.size() * 0.5, "ducks that hear her swim away between the boats: %d of %d" % [fled.filter(func(way): return way > 0.8).size(), fled.size()])
	check.yes(swam[0] > 1000 and found.cells.size() >= 40 and bows[0] > 40, "and all go on: ducks swim, boats come to %d cells, and she visits people %d times" % [found.cells.size(), bows[0]])
	check.same([layout.boats.size(), ducks.size()], [4, 3], "with all four boats")

static func _is_near(outline: PackedVector2Array, at: Vector2, reach: float) -> bool:
	if Geometry2D.is_point_in_polygon(at, outline):
		return true
	return range(outline.size()).any(func(i): return Geometry2D.get_closest_point_to_segment(at, outline[i], outline[(i + 1) % outline.size()]).distance_to(at) < reach)

## A ring of low track, 14 cells wide and 8 high, over a river that goes through its middle and another one beside it.
func _ring(boats := 3) -> Hands:
	var hands := Hands.new()
	var layout := hands.layout
	for piece in [["curve", 14, 0, 0], ["curve", 15, 8, 1], ["curve", 1, 9, 2], ["curve", 0, 1, 3]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 14):
		layout.put("straight", Vector2i(x, 0), 0)
		layout.put("straight", Vector2i(x, 9), 0)
	for y in range(2, 8):
		layout.put("straight", Vector2i(0, y), 1)
		layout.put("straight", Vector2i(15, y), 1)
	_flood(hands, [[[6, -3], [6, 12]], [[6, 4], [18, 4]], [[6, 5], [12, 5]]])
	for i in boats:
		_boat(hands, [6, 6, 17][i], [-3, 11, 4][i])
	return hands

func _train(hands: Hands, at: Vector2, wagons: int, step: int) -> Trains.Train:
	var like := Trains.Train.new()
	like.wagons = wagons
	like.pace = step
	var train := hands.trains.landing(at, like)
	if train:
		train.color = hands.next_color()
		hands.trains.add(train)
		train.goes = true
	return train

func _trains_first() -> void:
	for it in [[2, 2, 1], [15, 3, 1], [5, 3, 2]]:
		var hands := _ring()
		var alone := _ring(0)
		var trains := []
		for table in [hands, alone]:
			trains.append(range(it[2]).map(func(i): return _train(table, Vector2(9, 0.5 + i * 9), it[0], it[1])))
		var apart := [0]
		var act := func(frame: int) -> void:
			if frame:
				_advance(alone)
			for i in it[2]:
				if trains[0][i].track != trains[1][i].track or absf(trains[0][i].at - trains[1][i].at) > 0.0001:
					apart[0] += 1
			if frame % 400 == 399:
				var train: int = randi() % it[2]
				var step: int = [0, 1, 2, 3, 3, 3].pick_random()
				var is_back := randf() < 0.4
				for table in 2:
					trains[table][train].set_step(step)
					if is_back:
						[hands, alone][table].trains.reverse(trains[table][train])
		var what := "%d trains with %d wagons" % [it[2], it[0]]
		var found := _watch(hands, 12 * MINUTE, func(frame):
			act.call(frame))
		_went_well(found, 60, what)
		check.same(apart[0], 0, "%s drive as on a table without boats" % what)
		check.yes(found.opened > 3, "%s: bridges opened (%d times)" % [what, found.opened])

## Runs until a boat is in the middle of a bridge. Returns it.
func _until_below(hands: Hands, cell: Vector2i) -> Layout.Boat:
	for i in 10 * MINUTE:
		_advance(hands)
		for boat: Layout.Boat in hands.layout.boats.values():
			if boat.jumps == 0 and boat.at.distance_to(Vector2(cell) + Vector2(0.5, 0.5)) < 0.05:
				return boat
	return null

## The train stands right at the bridge, or a finger drops it onto the bridge, just when a boat is below it.
func _alarm() -> void:
	for wagons in [0, 15]:
		for place in [Vector2(6.5, 0.5), Vector2(8.6 + wagons * 0.47, 0.5), Vector2(7.7 + wagons * 0.47, 0.5)]:
			var hands := _ring(2)
			var layout := hands.layout
			var bridge := Vector2i(6, 0)
			var boat := _until_below(hands, bridge)
			check.yes(boat != null, "a boat sails below low track")
			var train := _train(hands, place, wagons, 3)
			hands.trains.reverse(train)
			var closed := []
			var before := train.gone
			var is_on := _is_on(hands, bridge)
			for i in 90:
				var lift: float = layout.lifts.get(bridge, 0.0)
				_advance(hands)
				if not is_on and _is_on(hands, bridge):
					is_on = true
					closed.append(lift < SHUT)
			var what := "with %d wagons at %s" % [wagons, place]
			check.yes(not closed.has(false), "the bridge is shut before a train that is dropped near it comes, " + what)
			check.yes(absf(train.gone - before) > 4 and train in hands.trains.all, "which drives on, " + what)
			check.same([_touching(layout), layout.boats.values().all(func(it): return _is_afloat(layout, it)), layout.boats.size()], [0, true, 2], "and both boats are on the water, " + what)
			_went_well(_watch(hands, MINUTE), 40, "after that, " + what)

func _cars_first() -> void:
	var hands := _flood(Hands.new(), [[[4, -3], [4, 6]]])
	Roads.draw(hands, [Vector2i(0, 1), Vector2i(9, 1)])
	hands.layout.put("car", Vector2i(1, 1), 0)
	_boat(hands, 4, -3)
	var layout := hands.layout
	var bad := [0, 0]
	var car: Layout.Car = layout.cars.values()[0]
	var last := [Vector2.ZERO, 0]
	var act := func(frame: int) -> void:
		var place := Rect2(4, 1, 1, 1).grow(0.2)
		if place.has_point(car.place().origin) and layout.lifts.get(Vector2i(4, 1), 0.0) > SHUT:
			bad[0] += 1
		if car.place().origin.distance_to(last[0]) > 0.3:
			last[0] = car.place().origin
			last[1] = frame
		elif frame - last[1] > 60:
			bad[1] += 1
	var found := _watch(hands, 10 * MINUTE, act)
	_went_well(found, 40, "a road over a river")
	check.same(bad, [0, 0], "a car never is on an open bridge, and never waits for one")
	check.yes(found.opened > 3, "the road opens between the cars (%d times)" % found.opened)

func _drawbridge() -> void:
	var hands := Hands.new()
	var layout := hands.layout
	var bridge := layout.put("drawbridge", Vector2i(3, 1), 0)
	for x in [2, 6]:
		layout.put("straight", Vector2i(x, 1), 0)
	_flood(hands, [[[4, -3], [4, 5]]])
	var boat := _boat(hands, 4, -3)
	var found := _watch(hands, 3 * MINUTE)
	_went_well(found, 25, "a river below a closed drawbridge")
	check.yes(not found.cells.has(Vector2i(4, 1)) and boat.at.y < 1, "a closed drawbridge holds a boat")
	layout.wishes[bridge] = true
	found = _watch(hands, 4 * MINUTE)
	_went_well(found, 25, "a river below an open drawbridge")
	check.yes(found.cells.has(Vector2i(4, 3)), "an open one lets it through")
	boat = _until_below(hands, Vector2i(4, 1))
	layout.wishes[bridge] = true
	_advance(hands)
	check.same(layout.pieces[bridge].way, 1, "nobody can lower it on a boat")
	var is_clear := true
	for i in 300:
		_advance(hands)
		if layout.pieces[bridge].way == 0:
			is_clear = is_clear and absf(boat.at.y - 1.5) > 0.5
	check.same([layout.pieces[bridge].way, is_clear], [0, true], "it closes once the boat has gone")

func _open_bridges() -> void:
	for kind in ["bridge", "long_bridge"]:
		var hands := Hands.new()
		hands.layout.put(kind, Vector2i(0, 1), 0)
		var middle: int = Kinds.ALL[kind].cells.size() / 2
		_flood(hands, [[[middle, -2], [middle, 5]]])
		_boat(hands, middle, -2)
		var found := _watch(hands, 4 * MINUTE)
		_went_well(found, 25, kind)
		check.yes(found.cells.has(Vector2i(middle, 5)), "a boat passes below a %s" % kind)

## Wide water below long bridges: each with its turn, its cells, and the corners of the lake.
func _between_posts() -> void:
	for it in [
		["a long bridge over a lake", [[0, 0, 1]], [-1, -1, 7, 3]],
		["a long bridge along y", [[1, 1, 0]], [-1, -1, 3, 7]],
		["two long bridges side by side", [[0, 0, 1], [0, 0, 2]], [-1, -1, 7, 4]],
		["a lake as wide as the deck", [[0, 0, 1]], [2, 0, 4, 2]],
		["a long bridge over the edge of a lake", [[0, 0, 0]], [2, 0, 4, 2]],
		["a long bridge over two corners of lakes", [[0, 0, 0]], [3, 0, 6, 2]],
	]:
		var hands := Hands.new()
		var area: Array = it[2]
		for bridge in it[1]:
			check.yes(hands.layout.put("long_bridge", Vector2i(bridge[1], bridge[2]), bridge[0]) > 0, it[0])
		_flood(hands, range(area[1], area[3] + 1).map(func(y): return [[area[0], y], [area[2], y]]))
		var seas := hands.layout.pieces.values().filter(func(piece): return piece.kind == "water" and hands.layout.is_sea(piece.cell)).map(func(piece): return piece.cell)
		for i in 3:
			var open: Array = seas.filter(hands.layout.has_room_for_boat)
			var cell: Vector2i = open[open.size() * i / 3]
			_boat(hands, cell.x, cell.y)
		var found := _watch(hands, 10 * MINUTE)
		_went_well(found, 40, it[0])
		check.same(seas.filter(func(cell): return not found.cells.has(cell)), [], "%s: boats come to all open water" % it[0])

## The bridge comes down at many moments, over boats that sail in every direction or lie still.
func _long_bridge_over_boats() -> void:
	var bad := {"posts": 0, "touch": 0, "ashore": 0, "leaps": 0, "lost": 0}
	for i in 120:
		var hands := _flood(Hands.new(), range(0, 5).map(func(y): return [[0, y], [6, y]]))
		for place in [[1, 1], [3, 2], [5, 3]]:
			_boat(hands, place[0], place[1])
		for frame in 60 + i * 7:
			_advance(hands)
		hands.layout.put("long_bridge", Vector2i(0, 2) if i % 2 else Vector2i(3, -1), (i + 1) % 2)
		var found := _watch(hands, 300)
		for what in ["posts", "touch", "ashore", "leaps"]:
			bad[what] += found[what]
		bad.lost += 3 - hands.layout.boats.size()
	check.same(bad, {"posts": 0, "touch": 0, "ashore": 0, "leaps": 0, "lost": 0}, "a long bridge that is laid over boats leaves none in a post")
	for x in 3:
		var hands := _flood(Hands.new(), [[[0, 0], [9, 0]]])
		var boat := _boat(hands, 2 + x, 0)
		hands.layout.put("long_bridge", Vector2i.ZERO, 0)
		var found := _watch(hands, 2 * MINUTE)
		_went_well(found, 30, "a long bridge along a river")
		check.yes(boat.at.x > 7, "a boat that it would shut in hops out")

func _hands() -> void:
	var hands := _lake_table()
	var layout := hands.layout
	var boat := _boat(hands, 4, 2)
	var id: int = layout.boats.keys()[0]
	for i in 100:
		_advance(hands)
	var at := boat.at
	hands.down(0, at)
	for i in 30:
		_advance(hands)
	check.same(boat.at, at, "a boat below a finger stands still")
	hands.hold(0, at)
	check.same([hands.held.has(0), layout.boats.is_empty()], [true, true], "a finger that rests lifts it")
	hands.move(0, Vector2(2.5, 3.5))
	hands.up(0, Vector2(2.5, 3.5))
	check.same(layout.boats.size(), 1, "it lies on the water again")
	id = layout.boats.keys()[0]
	check.yes(layout.boats[id].at.distance_to(Vector2(2.5, 3.5)) < 1.3, "where the finger let it go")
	hands.down(0, layout.boats[id].at)
	hands.up(0, layout.boats[id].at)
	_went_well(_watch(hands, MINUTE), 15, "after a tap")
	hands.down(0, layout.boats[id].at)
	hands.hold(0, layout.boats[id].at)
	hands.move(0, Vector2(12.5, 3.5))
	hands.up(0, Vector2(12.5, 3.5))
	check.same([layout.boats.size(), layout.owner_of(Vector2i(12, 3)) > 0], [0, true], "beside the water it lies on the floor")
	Pictures.flood(hands, [Vector2i(9, 3), Vector2i(12, 3)])
	check.same(layout.boats.size(), 1, "until water comes below it")
	_went_well(_watch(hands, MINUTE), 25, "a boat that the water reached")

func _many_fingers() -> void:
	var hands := _lake_table()
	var layout := hands.layout
	for place in [[1, 1], [3, 1], [5, 1], [7, 1], [1, 4], [3, 4], [5, 4], [7, 4]]:
		_boat(hands, place[0], place[1])
	var act := func(frame: int) -> void:
		for finger in 6:
			var phase := (frame + finger * 13) % 78
			if phase == 0 and layout.boats:
				hands.down(finger, layout.boats.values().pick_random().at)
			elif phase == 12 and hands._touched.get(finger, 0):
				var id: int = hands._touched[finger]
				if layout.boats.has(id):
					hands.hold(finger, layout.boats[id].at)
			elif phase > 12 and phase < 60 and hands.held.has(finger):
				hands.move(finger, hands.held[finger].at + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)))
			elif phase == 60:
				hands.up(finger, hands.held[finger].at if hands.held.has(finger) else Vector2(-50, -50))
	var found := _watch(hands, 5 * MINUTE, act)
	_went_well(found, 60, "six fingers that lift and drop boats")
	hands.drop()
	check.same(layout.pieces.values().filter(func(piece): return piece.kind in KINDS).size(), 8, "no boat is lost")

func _erase() -> void:
	var hands := _lake_table()
	var layout := hands.layout
	for place in [[2, 2], [5, 3], [7, 1]]:
		_boat(hands, place[0], place[1])
	for i in 200:
		_advance(hands)
	var water := layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "water")
	water.shuffle()
	var act := func(frame: int) -> void:
		if frame % 20 == 0 and water:
			hands.erase(water.pop_back())
	_went_well(_watch(hands, water.size() * 20 + 60, act), 1000, "water that goes cell by cell")
	check.same([layout.boats.size(), layout.pieces.size()], [0, 3], "without water, three boats lie on the floor")
	while hands.can_take_back():
		hands.take_back()
	_went_well(_watch(hands, 2 * MINUTE), 20, "after the water came back")
	check.same(layout.boats.size() + layout.pieces.values().filter(func(piece): return piece.kind in KINDS and not layout.water_at(piece.cell)).size(), 3, "each is on the water or beside it")
	var boat: int = layout.boats.keys()[0]
	hands.erase(boat)
	check.yes(not layout.boats.has(boat) and not layout.pieces.has(boat), "the eraser takes a boat")
	var left := layout.boats.size()
	hands.take_back()
	check.same(layout.boats.size(), left + 1, "and it comes back")

func _track_over() -> void:
	for x in range(0, 9):
		var hands := _lake_table()
		for place in [[2, 2], [5, 3], [7, 1], [4, 4]]:
			_boat(hands, place[0], place[1])
		for i in 150 + x * 7:
			_advance(hands)
		if x % 2:
			Roads.draw(hands, [Vector2i(x, -2), Vector2i(x, 7)])
		else:
			Roads.draw(hands, [Vector2i(x, -2), Vector2i(x, 7)], 0, false)
		check.same(hands.layout.water_at(Vector2i(x, 2)) > 0 and hands.layout.over_water(Vector2i(x, 2)) > 0, true, "a line goes over the lake at %d" % x)
		var found := _watch(hands, 3 * MINUTE)
		_went_well(found, 40, "a line over boats at %d" % x)
		check.same(hands.layout.boats.size(), 4, "all of them sail on")

func _file() -> void:
	var hands := _ring()
	var layout := hands.layout
	for i in 500:
		_advance(hands)
	var text := Saved.to_text(hands)
	var read := Saved.from_text(text)
	check.same(read.layout.boats.size(), 3, "boats come back after a restart")
	for id in layout.boats:
		var now: Layout.Boat = read.layout.boats[id]
		var before: Layout.Boat = layout.boats[id]
		if layout.is_sea(Vector2i(before.at.floor())):
			check.yes(now.at.distance_to(before.at) < 0.001 and absf(angle_difference(now.heading, before.heading)) < 0.001, "at the same place")
	_went_well(_watch(read, 2 * MINUTE), 25, "after a restart")
	var bad := [0, 0]
	for i in 200:
		for step in 23:
			_advance(hands)
		read = Saved.from_text(Saved.to_text(hands))
		if read == null or read.layout.boats.size() != 3:
			bad[0] += 1
		else:
			var found := _watch(read, 20)
			bad[1] += found.touch + found.ashore + found.leaps
	check.same(bad, [0, 0], "at any moment, also below a bridge")
	for change in [["at", "[1e300,0]"], ["at", "7"], ["at", "[900,900]"], ["heading", "\"x\""], ["at", "[null,1]"]]:
		var table: Dictionary = JSON.parse_string(text)
		for piece in table.pieces:
			if piece.kind in KINDS:
				piece[change[0]] = JSON.parse_string(change[1])
		var loaded := Saved.from_text(JSON.stringify(table))
		if loaded:
			_went_well(_watch(loaded, 200), 25, "a file with %s for %s" % [change[1], change[0]])
		check.yes(loaded == null or loaded.layout.boats.size() == 3, "%s for %s breaks nothing" % [change[1], change[0]])
	var old := Saved.from_text('{"format":1,"pieces":[{"id":1,"kind":"boat","cell":[1,0],"turn":1},{"id":2,"kind":"water","cell":[0,0],"turn":0},{"id":3,"kind":"water","cell":[1,0],"turn":0},{"id":4,"kind":"boat","cell":[5,5],"turn":0}],"trains":[]}')
	check.same([old.layout.boats.keys(), old.layout.pieces[4].cell], [[1], Vector2i(5, 5)], "boats without a place in the file lie in the middle of their cells")

func _scales() -> void:
	var lengths := {}
	for scale in Sizes.SCALES:
		Sizes.show(scale)
		var hands := _lake_table()
		for kind in KINDS:
			var size: Vector3 = View.boat_pose(Layout.Boat.new(), kind).basis.get_scale()
			lengths.get_or_add(scale, []).append(snappedf(size.x, 0.01))
		var boat := _boat(hands, 4, 2)
		hands.down(0, boat.at + Vector2(0.45, 0))
		hands.hold(0, boat.at + Vector2(0.45, 0))
		check.yes(hands.held.has(0), "a finger half a cell beside a boat gets it, toys: %s" % scale)
	Sizes.show(Sizes.USUAL)
	check.same(lengths, {"in scale": [1.0, 1.0, 1.0, 1.0, 1.0], "smaller": [0.75, 0.75, 0.75, 0.75, 0.75], "big": [1.0, 1.0, 1.0, 1.0, 1.0]}, "no scale makes a boat larger than the river allows")

## Trains, cars, animals and boats, while fingers tap, draw, erase and drop.
func _everything() -> void:
	for crashes in [false, true]:
		var hands := _ring()
		var layout := hands.layout
		hands.trains.let_crash(crashes)
		Roads.draw(hands, [Vector2i(2, 7), Vector2i(12, 7)])
		for x in [3, 9]:
			layout.put("car", Vector2i(x, 7), 0)
		for toy in ["cow", "duck", "girl"]:
			layout.put(toy, Vector2i(9, 2), 0)
		_train(hands, Vector2(9, 0.5), 3, 2)
		_train(hands, Vector2(9, 9.5), 3, 3)
		var act := func(frame: int) -> void:
			if frame % 45 != 44:
				return
			var cell := Vector2i(randi_range(-1, 17), randi_range(-3, 12))
			match randi() % 9:
				0, 1:
					for train in hands.trains.all:
						train.set_step([0, 1, 2, 3].pick_random())
				2:
					if hands.trains.all:
						hands.trains.reverse(hands.trains.all.pick_random())
				3:
					var id := layout.piece_at(Vector2(cell) + Vector2(0.5, 0.5))
					if hands.may_erase(id) and layout.pieces[id].kind not in KINDS:
						hands.erase(id)
				4, 5:
					hands.take_back()
				6:
					Pictures.flood(hands, [cell, cell + Vector2i(2, 0), cell + Vector2i(2, 2)])
				7:
					Roads.draw(hands, [cell, cell + Vector2i(3, 0)], 0, randf() < 0.5)
				8:
					if hands.next_color() >= 0 and hands.trains.all.size() < 2:
						_train(hands, Vector2(cell), 3, 3)
		var found := _watch(hands, 15 * MINUTE, act)
		check.same([found.touch, found.ashore, found.leaps, found.shut], [0, 0, 0, 0], "play of all kinds%s: boats stay whole, afloat and out from under shut bridges" % (" with crashes" if crashes else ""))
		check.same(layout.pieces.values().filter(func(piece): return piece.kind in KINDS).size(), 3, "and none is lost")
		check.yes(Saved.from_text(Saved.to_text(hands)) != null, "and the table can be saved")

extends RefCounted

const Climb := preload("res://climb.gd")
const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Scenery := preload("res://scenery.gd")
## Whatever lies on the ground in a cell has one of these layers.
const GROUND := [0, 1, Kinds.RIM]

## An animal or a person on the table. It takes no cell, so that it never keeps anything from lying there. In `pieces`, its cell is
## its home, near which it stays.
class Walker:
	var at := Vector2.ZERO
	var heading := 0.0
	var goal := Vector2.ZERO
	## The seconds until it may walk again.
	var rest := randf_range(Feel.REST_LEAST, Feel.REST_MOST)
	## Whether it was just put down and has not moved since.
	var is_new := false
	## How far it has gone on this walk, and how fast it goes.
	var gone := 0.0
	var pace := Feel.WALK
	## How far it is stretched down to play, from 0 to 1. Only the shepherd does.
	var bow := 0.0
	## For how many seconds it has eaten, or 0 if it does not.
	var eats := 0.0
	## Whether it was put down too near to another one.
	var crowds := false
	## Whether it rests on a road, and for how many seconds it has not come away from there.
	var is_on_road := false
	var strays := 0.0
	## Only after it was in the way: the seconds until it has jumped aside, and where from.
	var jumps := 0.0
	var from := Vector2.ZERO
	## Of a ball the id of the dog that has it in its mouth, of a person that of the merry-go-round on which that one rides, or 0.
	var carrier := 0
	## How high a person is above the floor, on a merry-go-round or just after it.
	var up := 0.0

	## On its place.
	func hop() -> void:
		from = at
		jumps = Feel.JUMP_TIME

## A car on a road. It takes no room in its cell, like a Walker.
class Car:
	var cell := Vector2i.ZERO
	## Its lane, from side to side, and how far its middle is along it.
	var from := 0
	var to := 0
	var at := 0.0
	var speed := 0.0
	## How far it has driven, for the picture alone.
	var gone := 0.0
	## How much of a turn it has done to go back on the other lane, or 0.
	var turned := 0.0
	## Its steps through the zones ahead and to the lane behind them: [cell, from, to].
	var route := []
	## The cell where its tail may still be.
	var behind := Vector2i.MAX
	## The seconds for which it has been blocked, how long it bears that, and until it looks again for a way.
	var waits := 0.0
	var patience := randf_range(Feel.CAR_PATIENCE_LEAST, Feel.CAR_PATIENCE_MOST)
	var looks := 0.0

	func place() -> Transform2D:
		var here := Lanes.spot(cell, from, to, at)
		if turned == 0:
			return here
		var middle := here.origin - here.y * Lanes.ASIDE
		return Transform2D(here.get_rotation() - turned * PI, middle + (here.origin - middle).rotated(-turned * PI))

## A boat on water. It takes no room in its cell, like a Car, but no other boat goes into a cell that is in cells().
class Boat:
	var at := Vector2.ZERO
	var heading := 0.0
	var speed := 0.0
	var cell := Vector2i.ZERO
	## The cells that it goes to next, and the one where its stern may still be.
	var route: Array[Vector2i] = []
	var behind := Vector2i.MAX
	## Its curve: from, toward and to. `along` is the part of it that it has done, and `rests` whether it lies in the middle of its cell.
	var curve: Array[Vector2] = []
	var along := 0.0
	var rests := false
	## By cell of the water around it when it came here, where a boat lies there.
	var shore := {}
	## Whether its route leads through a bridge, and whether a train or a car comes sooner than expected.
	var passes := false
	var hurries := false
	## The seconds for which it has not come on, how long it bears that, and until it looks again.
	var waits := 0.0
	var patience := randf_range(Feel.BOAT_PATIENCE_LEAST, Feel.BOAT_PATIENCE_MOST)
	var looks := 0.0
	## Only after something was in the way: the seconds until it has jumped aside, and where from.
	var jumps := 0.0
	var from := Vector2.ZERO

	func cells() -> Array[Vector2i]:
		var found: Array[Vector2i] = [cell]
		found.append_array(route)
		if behind != Vector2i.MAX:
			found.append(behind)
		return found

## The step on the floor from the place that a finger covers to the place below what it covers at the height of one cell. The camera
## decides it.
static var lean := Vector2.ZERO
## By kind and turn, for a piece in the cell (0, 0): {layers, ends, middle}.
static var _poses := _all_poses()

## By id: {kind, cell, turn}, and for a switch the number of the path that is set as its way, and `alternates` if it goes to the next
## way after each train.
var pieces := {}
## By id, the train that has the piece. It cannot be taken.
var busy := {}
## By id of a shed in which a train sleeps, the sign of the way in which another one may still come to it. It is 0, for none, by id of each
## piece that is closed for the rescue train.
var guarded := {}
## The trains that lost their track. Each has its cells, and the decks that it stood on.
var loose_trains := []
## By id, the Walker of each piece that walks around.
var walkers := {}
## By id, the Car of each toy car on a road.
var cars := {}
## By id, the Boat of each boat on water.
var boats := {}
## By cell, how far a low bridge over water is open, up to 1. Boats alone know of it: it never holds a train or a car.
var lifts := {}
## The drawbridges below which a boat is. Nobody can lower them on it.
var sailed := {}
## The cells of level crossings where a car is, or which it can no longer leave to a train.
var crossed := {}
## Changes with every piece that comes or goes.
var version := 0
## Changes when a train sets a switch, or one alternates.
var ways_version := 0
## Changes when a tap sets a switch or turns a piece.
var taps_version := 0
## The piece that was tapped last.
var tapped := 0
## By layer of a cell, as Kinds.layers gives it.
var _owners := {}
## The moving pieces that someone tapped. Trains.advance() moves each as soon as no train is in the way.
var wishes := {}
## By id, the seconds until a moving piece lies still in its new way.
var moves := {}
## From a joint that points out of a piece to Vector2i(id, number of the end).
var _ends := {}
var _last_id := 0
## By cell, what leads() found since the last change.
var _leads := {}
var _leads_version := -1
var _loose := []
var _loose_version := -1
## By cell of water, the number of the lake or river that it belongs to, and by that number how many cells it has.
var _seas := {}
var _sea_sizes := []
var _seas_version := -1

static func _all_poses() -> Dictionary:
	var all := {}
	for kind in Kinds.ALL:
		all[kind] = range(4).map(func(turn): return {"layers": Kinds.layers(kind, Vector2i.ZERO, turn),
			"ends": Kinds.ends(kind, Vector2i.ZERO, turn), "middle": Kinds.middle(kind, turn)})
	return all

## The piece that is seen from above in this cell, or 0. Of two straights that cross, it is the one that was laid last.
func owner_of(cell: Vector2i) -> int:
	if is_bridged(cell):
		return owner(Vector3i(cell.x, cell.y, Kinds.DECK))
	if fence_at(cell):
		return fence_at(cell)
	var all := owners_of(cell)
	# Track lies on top of a road, and both on top of water.
	for below in [water_at(cell), street_at(cell)]:
		if all.size() > 1:
			all.erase(below)
	return all.max() if all else 0

func owner(layer: Vector3i) -> int:
	return _owners.get(layer, 0)

## Whether an animal has room here and all the way to another place: on bare floor or a road, not where a train lies or too near to a
## fence, and a duck also on a pond.
func is_open(kind: String, from: Vector2, to := from) -> bool:
	var reach: float = Scenery.WALKERS[kind]
	var first := Vector2i((from.min(to) - Vector2.ONE * reach).floor())
	var last := Vector2i((from.max(to) + Vector2.ONE * reach).floor())
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			if _keeps_out(kind, Vector2i(x, y)) and _distance_to_cell(Vector2(x, y), from, to) < reach or _distance_to_fence(Vector2i(x, y), from, to) < reach:
				return false
	return kind != "duck" or not _is_sailed(reach, from, to)

## Whether an animal is on a road, here or anywhere on its way to another place.
func is_on_road(kind: String, from: Vector2, to := from) -> bool:
	var reach: float = Scenery.WALKERS[kind]
	var first := Vector2i((from.min(to) - Vector2.ONE * reach).floor())
	var last := Vector2i((from.max(to) + Vector2.ONE * reach).floor())
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			if street_at(Vector2i(x, y)) and _distance_to_cell(Vector2(x, y), from, to) < reach:
				return true
	return false

## Whether every car can still stop before an animal that comes onto a road here and goes on to another place.
func is_safe(kind: String, from: Vector2, to := from) -> bool:
	if cars.is_empty() or not is_on_road(kind, from, to):
		return true
	var reach: float = Scenery.WALKERS[kind] + 0.1
	for car: Car in cars.values():
		var at := car.place().origin
		var body := Lanes.CAR.length() / 2 + car.speed ** 2 / 2 / Feel.CAR_BRAKE + (2 * Lanes.ASIDE if car.turned > 0 else 0.0)
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)) < reach + body:
			return false
		if car.route.any(func(step): return _distance_to_cell(Vector2(step[0]), from, to) < reach + Lanes.CAR.x / 2):
			return false
	return true

func _keeps_out(kind: String, cell: Vector2i) -> bool:
	for layer in GROUND:
		var id := owner(Vector3i(cell.x, cell.y, layer))
		var below: String = pieces[id].kind if pieces.has(id) else ""
		if id and below not in ["street"] + Kinds.FENCES and not (kind == "duck" and below == "pond"):
			return true
	if lifts.has(cell) or water_at(cell) and not street_at(cell) and kind != "duck":
		return true
	return loose_trains.any(func(train): return train.cells.has(cell) or train.decks.has(cell))

## From a cell to the line between two places.
static func _distance_to_cell(corner: Vector2, from: Vector2, to: Vector2) -> float:
	var nearest := from.distance_to(from.clamp(corner, corner + Vector2.ONE))
	var corners := [corner, corner + Vector2.RIGHT, corner + Vector2.ONE, corner + Vector2.DOWN]
	for i in 4 if from != to else 0:
		var points := Geometry2D.get_closest_points_between_segments(from, to, corners[i], corners[i - 1])
		nearest = minf(nearest, points[0].distance_to(points[1]))
	return nearest

func is_fence_between(from: Vector2, to: Vector2) -> bool:
	for x in range(floori(minf(from.x, to.x)), floori(maxf(from.x, to.x)) + 1):
		for y in range(floori(minf(from.y, to.y)), floori(maxf(from.y, to.y)) + 1):
			if _distance_to_fence(Vector2i(x, y), from, to) < 0.001:
				return true
	return false

## Whether the line between two places leads through an open gate or ends in one.
func is_gate_between(from: Vector2, to: Vector2) -> bool:
	if is_gate_open(Vector2i(to.floor())):
		return true
	for x in range(floori(minf(from.x, to.x)), floori(maxf(from.x, to.x)) + 1):
		for y in range(floori(minf(from.y, to.y)), floori(maxf(from.y, to.y)) + 1):
			if is_gate_open(Vector2i(x, y)):
				var middle := Vector2(x, y) + Vector2(0.5, 0.5)
				var along := Vector2.RIGHT.rotated(pieces[fence_at(Vector2i(x, y))].turn * PI / 2) / 2
				if Geometry2D.segment_intersects_segment(from, to, middle - along, middle + along) != null:
					return true
	return false

## From the fence or the shut gate in this cell to the line between two places, or INF if there is none.
func _distance_to_fence(cell: Vector2i, from: Vector2, to: Vector2) -> float:
	var nearest := INF
	var arms := fence_arms(cell)
	if not arms or is_gate_open(cell):
		return nearest
	var middle := Vector2(cell) + Vector2(0.5, 0.5)
	for heading in 4:
		if arms & 1 << heading:
			var points := Geometry2D.get_closest_points_between_segments(from, to, middle, middle + Vector2(Kinds.STEPS[heading]) / 2)
			nearest = minf(nearest, points[0].distance_to(points[1]))
	return nearest

## Whether something that reaches this far from its middle would touch an animal on its way from one place to another, or one that
## crosses this way.
func is_crowded(reach: float, from: Vector2, to: Vector2, own := 0) -> bool:
	for id in walkers:
		var other: Walker = walkers[id]
		# A ball gives way to all.
		if id != own and pieces[id].kind != "ball" and other.at.distance_to(from) < from.distance_to(to) + other.at.distance_to(other.goal) + 1:
			var nearest := Geometry2D.get_closest_points_between_segments(from, to, other.at, other.goal)
			if nearest[0].distance_to(nearest[1]) < reach + Scenery.WALKERS[pieces[id].kind] - 0.001:
				return true
	return false

## The first piece of this kind, or 0.
func find(kind: String) -> int:
	for id in pieces:
		if pieces[id].kind == kind:
			return id
	return 0

## The pieces in a cell, one below the other or across.
func owners_of(cell: Vector2i) -> Array:
	var found := []
	for layer in GROUND + [Kinds.DECK, Kinds.WATER]:
		var id := owner(Vector3i(cell.x, cell.y, layer))
		if pieces.has(id) and id not in found:
			found.append(id)
	return found

func is_bridged(cell: Vector2i) -> bool:
	return pieces.has(owner(Vector3i(cell.x, cell.y, Kinds.DECK)))

func is_free(cell: Vector2i) -> bool:
	return not GROUND.any(func(layer): return _owners.has(Vector3i(cell.x, cell.y, layer)))

func cells() -> Array:
	var found := {}
	for layer in _owners:
		found[Vector2i(layer.x, layer.y)] = true
	for it in walkers.values():
		found[Vector2i(it.at.floor())] = true
	return found.keys()

## The other straight in the cell of a straight, or 0.
func across(id: int) -> int:
	var piece: Dictionary = pieces[id]
	if piece.kind != "straight":
		return 0
	var other := owner(Vector3i(piece.cell.x, piece.cell.y, 1 - piece.turn % 2))
	return other if pieces.has(other) and pieces[other].kind == "straight" else 0

## The straights under a bridge.
func below(id: int) -> Array:
	return Kinds.DECKS.get(pieces[id].kind, []).map(func(number): return _under_deck(cells_of(id)[number])).filter(func(under): return under > 0)

## The straight under the deck in this cell, or 0.
func _under_deck(cell: Vector2i) -> int:
	var bridge: Dictionary = pieces[owner(Vector3i(cell.x, cell.y, Kinds.DECK))]
	var found := owner(Vector3i(cell.x, cell.y, 1 - bridge.turn % 2))
	return found if pieces.has(found) else 0

## The piece that a finger covers at this place on the floor. Raised parts hide what is behind them. On bare floor, a road or in the cell
## of a fence, a finger beside an animal takes it too.
func piece_at(at: Vector2) -> int:
	var raised := raised_at(at)
	var id := raised if raised else _owner_at(at)
	if not raised and (not id or street_at(Vector2i(at.floor())) or pieces[id].kind in ["water"] + Kinds.FENCES):
		var toy := _car_beside(at)
		if not toy:
			toy = _boat_beside(at)
		if not toy and id:
			toy = _walker_beside(at, Feel.REACH_CAR)
		if toy:
			return toy
	if not id:
		return _walker_beside(at, Feel.REACH_WALKER)
	if raised or not lean:
		return id
	var under := _under_deck(Vector2i(at.floor())) if is_bridged(Vector2i(at.floor())) else 0
	return under if under else id

## Like owner_of, but where a curve and the wide curve around it share a cell, the nearer one.
func _owner_at(at: Vector2) -> int:
	var cell := Vector2i(at.floor())
	var wide := owner(Vector3i(cell.x, cell.y, Kinds.RIM))
	if not pieces.has(wide) or pieces[wide].kind != "wide_curve":
		return owner_of(cell)
	var center := Vector2(pieces[wide].cell) + Vector2(0.5, 0.5) + Vector2(-0.5, Kinds.WIDE_RADIUS).rotated(pieces[wide].turn * PI / 2)
	var inner := owner(Vector3i(cell.x, cell.y, 0))
	return inner if pieces.has(inner) and at.distance_to(center) < (Kinds.CURVE_RADIUS + Kinds.WIDE_RADIUS) / 2 else wide

## The piece whose raised part a finger covers, or 0.
func raised_at(at: Vector2) -> int:
	var near := walkers.keys().filter(func(id): return walkers[id].at.distance_squared_to(at) < 4) if lean else []
	near.sort_custom(func(one, other): return walkers[one].carrier > walkers[other].carrier)
	var highest := roundi(Climb.CASTLE_TOP * 10) if find("castle") else 9
	for step in range(highest, 0, -1) if lean else []:
		var place: Vector2 = at + lean * step / 10.0
		for car in cars:
			var from_car: Vector2 = (place - cars[car].place().origin).rotated(-cars[car].place().get_rotation()).abs()
			if from_car.x <= Lanes.CAR.x / 2 and from_car.y <= Lanes.CAR.y / 2 and step / 10.0 <= Kinds.TALL[pieces[car].kind].y * Lanes.SCALE:
				return car
		for boat in boats:
			var size := Kinds.tall(pieces[boat].kind)
			var from_boat: Vector2 = (place - boats[boat].at).rotated(-boats[boat].heading).abs()
			if from_boat.x <= size.x / 2 and from_boat.y <= size.z / 2 and step / 10.0 <= size.y:
				return boat
		for walker in near:
			var size := Kinds.tall(pieces[walker].kind)
			var aside: Vector2 = (place - walkers[walker].at).rotated(-walkers[walker].heading).abs()
			if aside.x <= size.x / 2 and aside.y <= size.z / 2 and step / 10.0 <= walkers[walker].up + size.y:
				return walker
		var id := owner_of(Vector2i(place.floor()))
		if pieces.has(id) and Kinds.is_raised_at(pieces[id], place, step / 10.0):
			return id
	return 0

## How high above the floor a finger touches a castle here, or 0. All that lies lower there is hidden behind it.
func castle_over(at: Vector2) -> float:
	for step in range(roundi(Climb.CASTLE_TOP * 10), 0, -1) if find("castle") else []:
		var place: Vector2 = at + lean * step / 10.0
		var id := owner_of(Vector2i(place.floor()))
		if pieces.has(id) and pieces[id].kind == "castle" and Kinds.is_raised_at(pieces[id], place, step / 10.0):
			return step / 10.0
	return 0.0

func _car_beside(at: Vector2) -> int:
	var nearest := Feel.REACH_CAR
	var found := 0
	for id in cars:
		var distance: float = cars[id].place().origin.distance_to(at)
		if distance <= nearest:
			nearest = distance
			found = id
	return found

func _boat_beside(at: Vector2) -> int:
	var nearest := Feel.REACH_BOAT
	var found := 0
	for id in boats:
		var distance: float = boats[id].at.distance_to(at)
		if distance <= nearest:
			nearest = distance
			found = id
	return found

func _walker_beside(at: Vector2, nearest: float) -> int:
	var found := 0
	for id in walkers:
		var top: Vector2 = at + lean * Kinds.tall(pieces[id].kind).y
		var distance: float = walkers[id].at.distance_to(Geometry2D.get_closest_point_to_segment(walkers[id].at, at, top))
		if distance <= nearest:
			nearest = distance
			found = id
	return found

## Returns the id of the new piece, or 0 if it does not fit.
func put(kind: String, cell: Vector2i, turn: int, id := _last_id + 1, way := 0) -> int:
	if kind in Kinds.FENCES and (kind == "gate" or not way):
		turn %= 2
		way = way if kind == "gate" else 5 << turn
	return _put(kind, cell, turn, id, way) if fits(kind, cell, turn) else 0

func _put(kind: String, cell: Vector2i, turn: int, id: int, way: int) -> int:
	_last_id = maxi(_last_id, id)
	version += 1
	pieces[id] = {"kind": kind, "cell": cell, "turn": turn}
	if Kinds.ways(kind) > 1:
		pieces[id].way = way
	if kind in Scenery.WALKERS:
		stand(id, Vector2(cell) + Kinds.middle(kind, turn), turn * PI / 2)
		walkers[id].is_new = true
		walkers[id].rest = randf_range(Feel.REST_NEW_LEAST, Feel.REST_NEW_MOST)
		return id
	if kind in Scenery.DRIVERS and street_at(cell):
		_start_car(id, cell, _lane_to(cell, turn))
		return id
	if kind in Scenery.BOATS and water_at(cell):
		_start_boat(id, cell, turn)
		return id
	var afloat := boat_at(cell) if kind == "water" else 0
	if afloat:
		release(pieces[afloat], afloat)
	var parked := _parked_at(cell) if kind == "street" else 0
	if parked:
		release(pieces[parked], parked)
	for layer in Kinds.layers(kind, cell, turn):
		_owners[layer] = id
	if afloat:
		_start_boat(afloat, cell, pieces[afloat].turn)
	if track_across(cell) and cars.values().any(func(car): return car.cell == cell or car.behind == cell):
		crossed[cell] = true
	if parked:
		_start_car(parked, cell, _lane_to(cell, pieces[parked].turn))
	var ends := Kinds.ends(kind, cell, turn)
	for i in ends.size():
		_ends[ends[i]] = Vector2i(id, i)
	return id

## Puts an animal on this place, from where it jumps aside if it has no room.
func stand(id: int, at: Vector2, heading: float) -> void:
	var it := Walker.new()
	it.at = at
	it.goal = at
	it.heading = heading
	it.crowds = pieces[id].kind != "ball" and is_crowded(Scenery.WALKERS[pieces[id].kind], at, at, id) or not is_safe(pieces[id].kind, at)
	walkers[id] = it

func lay_on_road(id: int, kind: String, cell: Vector2i, lane: Vector2i, along: float) -> void:
	_put(kind, cell, lane.y, id, 0)
	cars[id].from = lane.x
	cars[id].to = lane.y
	cars[id].at = along

func _start_boat(id: int, cell: Vector2i, turn: int) -> void:
	var boat := Boat.new()
	boat.cell = cell
	boat.at = berth(cell)
	boat.heading = turn * PI / 2
	boat.rests = true
	boats[id] = boat

## The water below a boat has gone. It lies on the nearest free floor now.
func beach(id: int) -> void:
	var from: Vector2 = boats[id].at
	pieces[id].turn = posmod(roundi(boats[id].heading / (PI / 2)), 4)
	boats.erase(id)
	pieces[id].cell = _nearest_cell(from, func(cell): return not water_at(cell) and fits(pieces[id].kind, cell, pieces[id].turn), INF)
	for layer in Kinds.layers(pieces[id].kind, pieces[id].cell, pieces[id].turn):
		_owners[layer] = id
	version += 1

## The nearest open water without a boat or a duck, or Vector2i.MAX if none is near.
func nearest_sea(from: Vector2, own := 0) -> Vector2i:
	return _nearest_cell(from, func(cell): return has_room_for_boat(cell, own), Feel.JUMP_FAR)

static func _nearest_cell(from: Vector2, is_good: Callable, reach: float) -> Vector2i:
	var found := Vector2i.MAX
	var nearest := INF
	var away := 0
	while away - 1 < nearest and away <= reach:
		for cell in ring(Vector2i(from.floor()), away):
			var distance := from.distance_to(Vector2(cell) + Vector2(0.5, 0.5))
			if distance < nearest and is_good.call(cell):
				nearest = distance
				found = cell
		away += 1
	return found

func _start_car(id: int, cell: Vector2i, lane: Vector2i) -> void:
	var car := Car.new()
	car.cell = cell
	car.from = lane.x
	car.to = lane.y
	car.at = Lanes.length(lane.x, lane.y) / 2
	cars[id] = car

## The car or truck that stands beside all roads in this cell, or 0.
func _parked_at(cell: Vector2i) -> int:
	var id := owner(Vector3i(cell.x, cell.y, 0))
	return id if pieces.has(id) and pieces[id].kind in Scenery.DRIVERS else 0

## The road below a car has gone. It stands in the nearest free cell now.
func park(id: int) -> void:
	var from: Vector2 = cars[id].place().origin
	var piece: Dictionary = pieces[id]
	piece.turn = posmod(roundi(cars[id].place().get_rotation() / (PI / 2)), 4)
	cars.erase(id)
	var nearest := INF
	var away := 0
	while away - 1 < nearest:
		for cell in ring(Vector2i(from.floor()), away):
			var distance := from.distance_to(Vector2(cell) + Vector2(0.5, 0.5))
			if distance < nearest and not street_at(cell) and fits(piece.kind, cell, piece.turn):
				nearest = distance
				piece.cell = cell
		away += 1
	for layer in Kinds.layers(piece.kind, piece.cell, piece.turn):
		_owners[layer] = id
	version += 1

static func ring(middle: Vector2i, away: int) -> Array[Vector2i]:
	if away == 0:
		return [middle]
	var found: Array[Vector2i] = []
	for i in range(-away, away):
		for step in [Vector2i(i, -away), Vector2i(away, i), Vector2i(-i, away), Vector2i(-away, -i)]:
			found.append(middle + step)
	return found

## The headings, as bits, in which a road leads on from this cell to one where a car can stand: not to the end of a road on a track.
func leads(cell: Vector2i) -> int:
	if _leads_version != version:
		_leads_version = version
		_leads.clear()
	if not _leads.has(cell):
		var found := arms(cell)
		for heading in 4:
			var on: Vector2i = cell + Kinds.STEPS[heading]
			while found & 1 << heading and track_across(on):
				if not has_arm(on, heading):
					found &= ~(1 << heading)
				on += Kinds.STEPS[heading]
		_leads[cell] = found
	return _leads[cell]

## The lanes in a cell on which a car can be put, each as the sides where it comes in and goes out.
func lanes(cell: Vector2i) -> Array[Vector2i]:
	var ways := leads(cell)
	var sides := range(4).filter(func(side): return ways & 1 << side)
	if sides.size() == 2 and not track_across(cell):
		return [Vector2i(sides[0], sides[1]), Vector2i(sides[1], sides[0])]
	if sides.size() < 3:
		var along: int = sides[0] if sides else pieces[street_at(cell)].turn % 2
		return [Vector2i(along, (along + 2) % 4), Vector2i((along + 2) % 4, along)]
	var found: Array[Vector2i] = []
	found.assign(sides.map(func(side): return Vector2i((side + 2) % 4, side)))
	return found

## The lane that leaves a cell on this side, or another one.
func _lane_to(cell: Vector2i, side: int) -> Vector2i:
	var all := lanes(cell)
	var found := all.filter(func(lane): return lane.y == side)
	return found[0] if found else all[0]

## The middle of the lane that leaves a cell on this side.
func spot_on_road(cell: Vector2i, side: int) -> Transform2D:
	var lane := _lane_to(cell, side)
	return Lanes.spot(cell, lane.x, lane.y, Lanes.length(lane.x, lane.y) / 2)

## Whether the roads that lead here have as many cars as can still drive on them.
func _is_full(cell: Vector2i) -> bool:
	var seen := {cell: true}
	var queue := [cell]
	for on in queue:
		for heading in 4:
			var next: Vector2i = on + Kinds.STEPS[heading]
			if has_arm(on, heading) and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return cars.values().filter(func(car): return seen.has(car.cell)).size() >= seen.size() * Feel.CARS_PER_CELL

## Whether a car that is put here touches no other and no animal. Those on the lane beside it may pass.
func has_room_on_road(spot: Transform2D, own := 0, reach := Lanes.CAR.x + Feel.CAR_GAP) -> bool:
	if loose_trains.any(func(train): return train.cells.has(Vector2i(spot.origin.floor()))) or is_crowded(Lanes.CAR.length() / 2, spot.origin, spot.origin):
		return false
	for id in cars:
		var place: Transform2D = cars[id].place()
		var distance := spot.origin.distance_to(place.origin)
		if id != own and distance < reach + (Lanes.CAR.x / 2 if cars[id].turned > 0 else 0.0):
			var is_beside: bool = place.x.dot(spot.x) < -0.9 and absf((place.origin - spot.origin).dot(spot.y)) > Lanes.ASIDE * 1.8 and cars[id].turned == 0
			if not is_beside:
				return false
	return true

## Puts down a piece as `pieces` has it. An animal always finds room, and a car that comes back to a road does near it.
func lay(piece: Dictionary, id := _last_id + 1) -> int:
	if piece.kind in Scenery.WALKERS:
		return _put(piece.kind, piece.cell, piece.turn, id, 0)
	if piece.kind in Scenery.DRIVERS and street_at(piece.cell) and not fits(piece.kind, piece.cell, piece.turn):
		_put(piece.kind, piece.cell, piece.turn, id, 0)
		park(id)
		return id
	# A car from a road keeps no place while it is in a hand.
	if piece.kind in Scenery.DRIVERS and not fits(piece.kind, piece.cell, piece.turn):
		piece.cell = _nearest_cell(Vector2(piece.cell) + Vector2(0.5, 0.5), func(cell): return not street_at(cell) and fits(piece.kind, cell, piece.turn), INF)
	if piece.kind in Scenery.BOATS and not fits(piece.kind, piece.cell, piece.turn):
		_start_boat(id, piece.cell, piece.turn)
		var sea := nearest_sea(boats[id].at, id)
		if sea == Vector2i.MAX:
			version += 1
			pieces[id] = piece
			_last_id = maxi(_last_id, id)
			beach(id)
			return id
		boats.erase(id)
		return _put(piece.kind, sea, piece.turn, id, 0)
	var laid := put(piece.kind, piece.cell, piece.turn, id, piece.get("way", 0))
	if laid and piece.get("alternates", false):
		pieces[laid].alternates = true
	if laid and piece.kind == "street":
		for heading in 4:
			var other: Vector2i = piece.cell + Kinds.STEPS[heading]
			if piece.way & 1 << heading and street_at(other) and takes_arm(other, (heading + 2) % 4):
				join_street(piece.cell, heading)
	if laid and piece.kind in Kinds.FENCES:
		for heading in 4:
			if piece.get("joined", 15) & fence_arms(piece.cell) & 1 << heading:
				_point_back(piece.cell, heading)
	return laid

## `own` is a piece whose layers count as free.
func fits(kind: String, cell: Vector2i, turn: int, own := 0) -> bool:
	if kind in Scenery.WALKERS:
		var at := Vector2(cell) + Kinds.middle(kind, turn)
		return is_open(kind, at) and not is_crowded(Scenery.WALKERS[kind], at, at, own) and is_safe(kind, at)
	if kind in Scenery.DRIVERS and street_at(cell):
		return not track_across(cell) and _lane_to(cell, turn).y == turn and not _is_full(cell) and has_room_on_road(spot_on_road(cell, turn), own)
	if kind in Scenery.BOATS and water_at(cell):
		return has_room_for_boat(cell, own) and not _is_sea_full(cell, own)
	var may_go := [0, own]
	match kind:
		"street":
			may_go.append(_parked_at(cell))
		"water":
			may_go.append(boat_at(cell))
	return _poses[kind][turn].layers.all(func(layer): return owner(layer + Vector3i(cell.x, cell.y, 0)) in may_go)

## The pieces that a new one here would take the place of, or nothing. It must cover each of them whole and lead on wherever they are
## joined to others, so that nothing changes outside of it and trains still find their way.
func replaced(kind: String, cell: Vector2i, turn: int, own := 0) -> Array:
	if kind == "gate":
		var fence := fence_at(cell)
		var is_along: bool = fence and pieces[fence].kind == "fence" and not pieces[fence].way & ~(5 << turn % 2)
		return [fence] if is_along and not through_fence(cell) else []
	var found := []
	for layer in _poses[kind][turn].layers:
		var id := owner(layer + Vector3i(cell.x, cell.y, 0))
		if id not in [0, own] and id not in found:
			if not pieces.has(id) or is_in_use(id) or ends(id).is_empty():
				return []
			found.append(id)
	if found.size() == 1 and pieces[found[0]].kind == kind:
		return []
	var cells := Kinds.cells(kind, cell, turn)
	var joints := Kinds.ends(kind, cell, turn)
	var joined := []
	for id in found:
		if cells_of(id).any(func(place): return place not in cells):
			return []
		for end in ends(id):
			if next(end).x not in found + [0]:
				joined.append(end)
	if joined.any(func(end): return end not in joints) or joined.size() > 1 and not joined.all(func(end): return _path_between(kind, joints, joined, end) >= 0):
		return []
	return found

## The number of the path from this end to another one of these, or -1.
static func _path_between(kind: String, joints: Array[Vector3i], joined: Array, end: Vector3i) -> int:
	for i in Kinds.paths[kind].size():
		var both: Array = Kinds.paths[kind][i].slice(0, 2).filter(func(number): return number < joints.size()).map(func(number): return joints[number])
		if end in both and both.all(func(joint): return joint in joined):
			return i
	return -1

func take(id: int) -> bool:
	if not pieces.has(id) or busy.has(id):
		return false
	release(lift(id), id)
	return true

## Takes an animal or a person from the floor. Like arrive(), it makes no new version, because nobody asks for the track again after it.
func leave(id: int) -> void:
	walkers.erase(id)
	pieces.erase(id)

func arrive(kind: String, at: Vector2, heading: float) -> int:
	_last_id += 1
	pieces[_last_id] = {"kind": kind, "cell": Vector2i(at.floor()), "turn": posmod(roundi(heading / (PI / 2)), 4)}
	stand(_last_id, at, heading)
	return _last_id

## Takes a piece up but keeps its cells for it, so that it can always go back, until release().
func lift(id: int) -> Dictionary:
	var piece: Dictionary = pieces[id]
	if piece.kind == "street":
		# The piece itself keeps its arms, in case it comes back.
		for heading in 4:
			if has_arm(piece.cell, heading):
				_drop_arm(piece.cell + Kinds.STEPS[heading], (heading + 2) % 4)
	if piece.kind in Kinds.FENCES:
		# If it comes back to its place, it joins what it was joined to, and nothing else.
		piece.joined = joined_fences(piece.cell)
		for heading in 4:
			if piece.joined & 1 << heading:
				_drop_fence_arm(piece.cell + Kinds.STEPS[heading], (heading + 2) % 4)
	if walkers.has(id):
		piece.cell = Vector2i(walkers[id].at.floor())
		piece.turn = posmod(roundi(walkers[id].heading / (PI / 2)), 4)
		walkers.erase(id)
	if boats.has(id):
		piece.cell = boats[id].cell if is_sea(boats[id].cell) or not boats[id].route else boats[id].route.back()
		piece.turn = posmod(roundi(boats[id].heading / (PI / 2)), 4)
		boats.erase(id)
	if cars.has(id):
		piece.cell = cars[id].cell
		piece.turn = cars[id].to
		cars.erase(id)
	for end in ends(id):
		_ends.erase(end)
	wishes.erase(id)
	moves.erase(id)
	pieces.erase(id)
	version += 1
	return piece

func release(piece: Dictionary, id: int) -> void:
	for layer in Kinds.layers(piece.kind, piece.cell, piece.turn):
		if owner(layer) == id:
			_owners.erase(layer)
	version += 1
	if piece.kind == "street" and not pieces.has(id):
		for car in cars.keys():
			if cars[car].cell == piece.cell:
				park(car)

func street_at(cell: Vector2i) -> int:
	var id := owner(Vector3i(cell.x, cell.y, Kinds.STREET))
	return id if pieces.has(id) and pieces[id].kind == "street" else 0

func fence_at(cell: Vector2i) -> int:
	var id := owner(Vector3i(cell.x, cell.y, Kinds.FENCE))
	return id if pieces.has(id) else 0

## The sides, as bits, toward which a fence or a gate in this cell goes.
func fence_arms(cell: Vector2i) -> int:
	var id := fence_at(cell)
	return 0 if not id else pieces[id].way if pieces[id].kind == "fence" else 5 << pieces[id].turn

func is_gate_open(cell: Vector2i) -> bool:
	var id := fence_at(cell)
	return id > 0 and pieces[id].kind == "gate" and pieces[id].way == 1

## The sides, as bits, on which the fence here and that in the next cell go toward each other.
func joined_fences(cell: Vector2i) -> int:
	var found := 0
	for heading in 4:
		if fence_arms(cell) & 1 << heading and fence_arms(cell + Kinds.STEPS[heading]) & 1 << (heading + 2) % 4:
			found |= 1 << heading
	return found

## Whether a fence can go toward these sides here, besides those toward which it goes already.
func takes_fence(cell: Vector2i, arms: int) -> bool:
	var id := fence_at(cell)
	arms |= fence_arms(cell)
	if id and pieces[id].kind == "gate":
		return arms == fence_arms(cell)
	return fits("fence", cell, Kinds.fence_turn(arms), id)

func add_fence(cell: Vector2i, arms: int) -> void:
	_set_fence(cell, fence_arms(cell) | arms)

## Takes up these arms of a fence, and all of it if no other is left. Its neighbors stay as they are.
func cut_fence(cell: Vector2i, arms: int) -> void:
	var id := fence_at(cell)
	if not id or pieces[id].kind == "gate":
		return
	var left := fence_arms(cell) & ~arms
	if left == 0:
		var piece: Dictionary = pieces[id]
		pieces.erase(id)
		release(piece, id)
	elif fits("fence", cell, Kinds.fence_turn(left), id):
		_set_fence(cell, left)

func _set_fence(cell: Vector2i, arms: int) -> void:
	var id := fence_at(cell)
	if not id:
		_put("fence", cell, Kinds.fence_turn(arms), _last_id + 1, arms)
	elif pieces[id].kind == "fence" and pieces[id].way != arms:
		release(pieces[id], id)
		pieces[id].way = arms
		pieces[id].turn = Kinds.fence_turn(arms)
		for layer in Kinds.layers("fence", cell, pieces[id].turn):
			_owners[layer] = id

## Lets the fence on this side of a cell go toward it.
func _point_back(cell: Vector2i, heading: int) -> void:
	var other: Vector2i = cell + Kinds.STEPS[heading]
	if fence_at(other) and takes_fence(other, 1 << (heading + 2) % 4):
		add_fence(other, 1 << (heading + 2) % 4)

## The neighbor on this side has gone. A fence that also goes the other way stays as long as its cell, and the last arm stays too.
func _drop_fence_arm(cell: Vector2i, heading: int) -> void:
	var left := fence_arms(cell) & ~(1 << heading)
	if left and not left & 1 << (heading + 2) % 4:
		_set_fence(cell, left)

## The building whose wall a fence in this cell reaches on this side, or 0.
func wall_beside(cell: Vector2i, heading: int) -> int:
	var next: Vector2i = cell + Kinds.STEPS[heading]
	var id := owner(Vector3i(next.x, next.y, 0))
	if not pieces.has(id) or not Kinds.WALLS.has(pieces[id].kind):
		return 0
	return 0 if pieces[id].kind == "station" and next in cells_of(id).slice(0, 3) else id

## From the side of this cell to the wall there, as it is drawn.
func gap_to_wall(cell: Vector2i, heading: int) -> float:
	var piece: Dictionary = pieces[wall_beside(cell, heading)]
	var half: float = Kinds.WALLS[piece.kind][(heading + piece.turn) % 2] * Kinds.Sizes.of(piece.kind).x
	var aside := Kinds.PLATFORM_ASIDE.rotated(piece.turn * PI / 2) if piece.kind == "station" else Vector2.ZERO
	var middle := Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn) + aside
	return (middle - Vector2(cell) - Vector2(0.5, 0.5)).dot(Kinds.STEPS[heading]) - 0.5 - half

## The road or track that goes through the straight fence or the gate in this cell, or 0. Below a bridge, a fence has no gate.
func through_fence(cell: Vector2i) -> int:
	var id := fence_at(cell)
	if not id or pieces[id].turn > 1 or is_bridged(cell):
		return 0
	var found := owner(Vector3i(cell.x, cell.y, 1 - pieces[id].turn))
	return found if pieces.has(found) else 0

func water_at(cell: Vector2i) -> int:
	var id := owner(Vector3i(cell.x, cell.y, Kinds.WATER))
	return id if pieces.has(id) and pieces[id].kind == "water" else 0

## The boat that lies on the floor in this cell, or 0.
func boat_at(cell: Vector2i) -> int:
	var id := owner(Vector3i(cell.x, cell.y, 0))
	return id if pieces.has(id) and pieces[id].kind in Scenery.BOATS else 0

## The sides, as bits, on which the water in this cell goes on, and as bits the corners, each clockwise after its side, around which
## all is water.
func shores(cell: Vector2i) -> Vector2i:
	var found := Vector2i.ZERO
	for heading in 4:
		found.x |= int(water_at(cell + Kinds.STEPS[heading]) > 0) << heading
	for heading in 4:
		var next := (heading + 1) % 4
		if found.x & 1 << heading and found.x & 1 << next and water_at(cell + Kinds.STEPS[heading] + Kinds.STEPS[next]):
			found.y |= 1 << heading
	return found

## Along x or y (0 or 1), the way between the posts of the long bridge above this cell, or -1 if there is none.
func between_posts(cell: Vector2i) -> int:
	var id := owner(Vector3i(cell.x, cell.y, Kinds.DECK))
	return 1 - pieces[id].turn % 2 if pieces.has(id) and pieces[id].kind == "long_bridge" else -1

## Whether the posts of a long bridge shut a boat in here, or leave it no room to turn round where a shore pushes it aside.
func _is_shut_in(cell: Vector2i) -> bool:
	var axis := between_posts(cell)
	if axis < 0:
		return false
	var step := Vector2i(1 - axis, axis)
	return not (water_at(cell + step) or water_at(cell - step)) or berth(cell) != Vector2(cell) + Vector2(0.5, 0.5)

## Whether a boat can lie here: on water below nothing, or only below the deck of a bridge. Below a long one it sails only between
## the posts.
func is_sea(cell: Vector2i) -> bool:
	if not water_at(cell):
		return false
	var deck := owner(Vector3i(cell.x, cell.y, Kinds.DECK))
	return GROUND.all(func(layer): return owner(Vector3i(cell.x, cell.y, layer)) in [0, deck]) and not loose_trains.any(func(train): return train.cells.has(cell)) and not _is_shut_in(cell)

## Whether water goes on below one straight piece of track, one straight road or an end of one, or a drawbridge, along x or y (0 or 1),
## or -1.
func passage(cell: Vector2i) -> int:
	if not water_at(cell) or is_bridged(cell) or loose_trains.any(func(train): return train.cells.has(cell)):
		return -1
	var over := owners_of(cell)
	over.erase(water_at(cell))
	if over.size() != 1:
		return -1
	var piece: Dictionary = pieces[over[0]]
	return 1 - piece.turn % 2 if piece.kind in ["straight", "road", "drawbridge"] or piece.kind == "street" and piece.turn < 2 else -1

## What lies over the water in this cell, or 0.
func over_water(cell: Vector2i) -> int:
	var id := owner_of(cell)
	return 0 if id == water_at(cell) else id

func has_room_for_boat(cell: Vector2i, own := 0) -> bool:
	var middle := berth(cell)
	return is_sea(cell) and not is_claimed(cell, own) and not is_crowded(Kinds.BOAT.x / 2 + 0.05, middle, middle)

func is_claimed(cell: Vector2i, own := 0) -> bool:
	for id in boats:
		if id != own and cell in boats[id].cells():
			return true
	return false

## Whether a duck on its way would come too near to a boat on its own.
func _is_sailed(reach: float, from: Vector2, to: Vector2) -> bool:
	for boat: Boat in boats.values():
		var on := boat.at
		for cell in boat.cells().slice(0, boat.route.size() + 1):
			var nearest := Geometry2D.get_closest_points_between_segments(from, to, on, berth(cell))
			if nearest[0].distance_to(nearest[1]) < reach + Kinds.BOAT.x / 2 + 0.05:
				return true
			on = berth(cell)
	return false

## Whether the water that belongs together here has as many boats as can still sail on it.
func _is_sea_full(cell: Vector2i, own: int) -> bool:
	if _seas_version != version:
		_find_seas()
	var number: int = _seas[cell]
	var there := boats.keys().filter(func(id): return id != own and _seas.get(boats[id].cell, -1) == number)
	return there.size() >= maxf(1, floorf(_sea_sizes[number] * Feel.BOATS_PER_CELL))

func _find_seas() -> void:
	_seas_version = version
	_seas.clear()
	_sea_sizes.clear()
	for piece in pieces.values():
		if piece.kind != "water" or _seas.has(piece.cell):
			continue
		var queue := [piece.cell]
		_seas[piece.cell] = _sea_sizes.size()
		for on in queue:
			for step in Kinds.STEPS:
				if water_at(on + step) and not _seas.has(on + step):
					_seas[on + step] = _sea_sizes.size()
					queue.append(on + step)
		_sea_sizes.append(queue.size())

## Where a boat lies in this cell: in the middle, but off the rounded corner of a lake.
func berth(cell: Vector2i) -> Vector2:
	var middle := Vector2(cell) + Vector2(0.5, 0.5)
	var around := shores(cell)
	for heading in 4:
		if water_at(cell) and around.y in [0, 1 << heading] and around.x == (1 << heading | 1 << (heading + 1) % 4):
			middle += Vector2(Kinds.STEPS[heading] + Kinds.STEPS[(heading + 1) % 4]) * Feel.BERTH_ASIDE
	return middle

## The sides, as bits, on which the road in this cell goes on to that in the next. After its last neighbor has gone, a street that
## track crosses still keeps its arm, but it leads nowhere.
func arms(cell: Vector2i) -> int:
	var id := street_at(cell)
	var found := 0
	for heading in 4 if id else 0:
		var other := street_at(cell + Kinds.STEPS[heading])
		if other and pieces[id].way & 1 << heading and pieces[other].way & 1 << (heading + 2) % 4:
			found |= 1 << heading
	return found

## The track that crosses the road in this cell, or 0.
func track_across(cell: Vector2i) -> int:
	var id := street_at(cell)
	var found := owner(Vector3i(cell.x, cell.y, 1 - pieces[id].turn)) if id and pieces[id].turn < 2 else 0
	return found if pieces.has(found) and pieces[found].kind in ["straight", "road"] else 0

func has_arm(cell: Vector2i, heading: int) -> bool:
	return arms(cell) & 1 << heading > 0

## Whether a road can start here, or lies here, and can turn: not across track or below a bridge.
func may_turn_street(cell: Vector2i) -> bool:
	return fits("street", cell, 2, street_at(cell))

func may_pave(cell: Vector2i) -> bool:
	return street_at(cell) == 0 and may_turn_street(cell)

func takes_arm(cell: Vector2i, heading: int) -> bool:
	return fits("street", cell, Kinds.street_turn(arms(cell) | 1 << heading), street_at(cell))

## Lets the road go on from this cell to the next, and lays it where there is none yet.
func join_street(cell: Vector2i, heading: int) -> void:
	var next: Vector2i = cell + Kinds.STEPS[heading]
	var both := [arms(cell) | 1 << heading, arms(next) | 1 << (heading + 2) % 4]
	_set_arms(cell, both[0])
	_set_arms(next, both[1])

func part_street(cell: Vector2i, heading: int) -> void:
	_drop_arm(cell, heading)
	_drop_arm(cell + Kinds.STEPS[heading], (heading + 2) % 4)

func _drop_arm(cell: Vector2i, heading: int) -> void:
	var left := arms(cell) & ~(1 << heading)
	if left or may_turn_street(cell):
		_set_arms(cell, left)

func _set_arms(cell: Vector2i, arms: int) -> void:
	var id := street_at(cell)
	if not id:
		_put("street", cell, Kinds.street_turn(arms), _last_id + 1, arms)
	elif pieces[id].way != arms:
		release(pieces[id], id)
		pieces[id].way = arms
		pieces[id].turn = Kinds.street_turn(arms)
		for layer in Kinds.layers("street", cell, pieces[id].turn):
			_owners[layer] = id

func is_joined(id: int) -> bool:
	if pieces[id].kind == "gate":
		var cell: Vector2i = pieces[id].cell
		return joined_fences(cell) or through_fence(cell) or range(4).any(func(heading): return fence_arms(cell) & 1 << heading and wall_beside(cell, heading))
	return ends(id).any(func(end): return next(end) != Vector2i.ZERO)

func change_way(id: int) -> void:
	pieces[id].way = (pieces[id].way + 1) % Kinds.ways(pieces[id].kind)
	version += 1
	taps_version += 1
	tapped = id

func let_alternate(id: int, is_on: bool) -> void:
	pieces[id].alternates = is_on
	version += 1
	taps_version += 1
	tapped = id

func set_next_way(id: int) -> void:
	set_way(Vector2i(id, (pieces[id].way + 1) % Kinds.ways(pieces[id].kind) + 1))

## Turns the deck of a turntable by a quarter, or raises or lowers a drawbridge. One that still moves goes back from where it is.
func start_move(id: int) -> void:
	moves[id] = Feel.MOVE_TIMES[pieces[id].kind] - moves.get(id, 0.0)
	change_way(id)

## The part of its way that a moving piece still has to go, from 1 to 0, slow at both ends.
func left_to_move(id: int) -> float:
	return smoothstep(0, 1, moves[id] / Feel.MOVE_TIMES[pieces[id].kind]) if moves.has(id) else 0.0

## Whether this piece, or one that it crosses, is closed for the rescue train.
func is_barred(id: int) -> bool:
	return guarded.get(id, 1) == 0 or not guarded.is_empty() and pieces.has(id) and guarded.get(across(id), 1) == 0

## Whether no train can go this way now, although the piece is joined: across the deck of a turntable, over an open drawbridge, from
## the front into a shed in which a train sleeps, where the rescue train works, or where a car is on the track.
func is_closed(entry: Vector2i) -> bool:
	if guarded.has(entry.x) and signi(entry.y) != guarded[entry.x] or is_barred(entry.x):
		return true
	if not entry.x or pieces[entry.x].kind not in Kinds.MOVING:
		return entry.x > 0 and crossed.has(pieces[entry.x].cell) and track_across(pieces[entry.x].cell) == entry.x
	var open_way := absi(entry.y) - 1 if pieces[entry.x].kind == "turntable" else 0
	return moves.has(entry.x) or pieces[entry.x].way != open_way

## A train that comes from a branch sets the switch.
func set_way(entry: Vector2i) -> void:
	var piece: Dictionary = pieces[entry.x]
	if piece.has("way") and piece.way != absi(entry.y) - 1:
		piece.way = absi(entry.y) - 1
		ways_version += 1

## Turns a piece a quarter around the cell nearest to its middle, if it fits, and otherwise around another or further.
func turn(id: int) -> void:
	var piece: Dictionary = pieces[id]
	if walkers.has(id):
		walkers[id].goal = walkers[id].at
		walkers[id].gone = 0.0
		walkers[id].heading += PI / 2
		piece.turn = posmod(roundi(walkers[id].heading / (PI / 2)), 4)
		version += 1
		taps_version += 1
		tapped = id
		return
	var pivots: Array = Kinds.ALL[piece.kind].cells.duplicate()
	var distances := pivots.map(func(cell): return Kinds.ALL[piece.kind].middle.distance_to(cell))
	pivots.push_front(pivots.pop_at(distances.find(distances.min())))
	for i in range(1, 4):
		var turn: int = (piece.turn + i) % 4
		for pivot in pivots:
			var cell: Vector2i = piece.cell + Kinds.turned(pivot, piece.turn) - Kinds.turned(pivot, turn)
			if fits(piece.kind, cell, turn, id):
				release(lift(id), id)
				piece.erase("joined")
				lay(piece.merged({"cell": cell, "turn": turn}, true), id)
				taps_version += 1
				tapped = id
				return

## The places where a piece in a hand fits near this point, each with its joints, the distance of its middle, where its middle should
## be, and the pieces that it takes the place of: around the point, and at every open end within reach of it. `grip` leads from the
## finger to the middle, and turns with the piece. `own` is the id that the piece had on the table.
func places_near(piece: Dictionary, at: Vector2, own: int, grip := Vector2.ZERO) -> Array:
	var found := []
	var kind: String = piece.kind
	# More turns would only move a bridge along below the finger.
	for i: int in Kinds.SAME_AFTER.get(kind, 4):
		var turn: int = (piece.turn + i) % 4
		var pose: Dictionary = _poses[kind][turn]
		var middle := at + grip.rotated(i * PI / 2)
		var corner: Vector2 = middle - pose.middle
		var below := owner_of(Vector2i(middle.floor()))
		var is_on_curve: bool = pieces.has(below) and Kinds.RADII.has(pieces[below].kind)
		var reach := Feel.REACH_BESIDE_CURVE if is_on_curve else Feel.REACH_PLACE
		var from := Vector2i((corner - Vector2.ONE * reach).ceil())
		var to := Vector2i((corner + Vector2.ONE * reach).floor())
		var cells := {}
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				if corner.distance_to(Vector2(x, y)) <= reach:
					cells[Vector2i(x, y)] = true
		var at_ends := {}
		for loose in loose_ends() if pose.ends else []:
			if middle.distance_to(Kinds.place_of(loose)) <= Feel.reach_join(kind):
				for end in pose.ends:
					if (end.z + 2) % 4 == loose.z:
						at_ends[Vector2i(loose.x - end.x, loose.y - end.y) / 2] = true
		cells.merge(at_ends)
		for cell in cells:
			var is_free := fits(kind, cell, turn, own)
			# A bridge that lies across a line goes over it, and into one that runs its own way.
			var may_replace: bool = not is_free and (pose.ends or kind == "gate") and (i == 0 or not Kinds.DECKS.has(kind))
			var take := replaced(kind, cell, turn, own) if may_replace else []
			var is_near: bool = corner.distance_to(cell) <= (Feel.REACH_PLACE if is_free else Feel.REACH_ONTO)
			if is_free and (is_near or cell in at_ends) or take and (is_near or is_on_curve):
				var place := piece.duplicate()
				place.merge({"cell": cell, "turn": turn}, true)
				place.erase("joined")
				var is_in_fence := kind == "gate" and corner.distance_to(cell) <= Feel.REACH_ONTO and (not take.is_empty() or _is_gap_in_fence(cell, turn, own))
				var joints: Array = pose.ends.map(func(end): return end + Vector3i(cell.x * 2, cell.y * 2, 0)).filter(func(end): return next(end).x not in take + [0])
				if take and place.has("way") and joints.size() > 1:
					# Two far ends have no path between them.
					place.way = maxi(0, _path_between(kind, Kinds.ends(kind, cell, turn), joints, joints[0]))
				if kind == "turntable" and joints:
					place.way = _way_of_deck(place, joints)
				# A piece that joins nothing has nothing to turn for, except to fit at all. Only a straight and a road
				# crossing turn to cross what lies there.
				var distance := spot_on_road(cell, turn).origin.distance_to(at) if kind in Scenery.DRIVERS and street_at(cell) else corner.distance_to(cell) + (0.0 if joints or is_in_fence or kind in ["straight", "road"] else 10.0 * i)
				found.append({"place": place, "joints": joints, "distance": distance, "middle": middle, "take": take, "is_near": is_near, "is_in_fence": is_in_fence})
	return found

## Whether a fence beside this cell goes toward a gate in it.
func _is_gap_in_fence(cell: Vector2i, turn: int, own: int) -> bool:
	return [turn % 2, turn % 2 + 2].any(func(heading):
		var beside: Vector2i = cell + Kinds.STEPS[heading]
		return fence_at(beside) not in [0, own] and fence_arms(beside) & 1 << (heading + 2) % 4)

## The deck of a turntable points to a joint, and stays as it is if it does already.
static func _way_of_deck(place: Dictionary, joints: Array) -> int:
	var ends := Kinds.ends(place.kind, place.cell, place.turn)
	var ways := joints.map(func(joint): return ends.find(joint) / 2)
	return place.way if place.way in ways else ways[0]

func clear() -> void:
	busy.clear()
	for id in pieces.keys():
		take(id)

## Whether a train stands on the piece or has claimed it, also the rescue train.
func is_in_use(id: int) -> bool:
	return busy.has(id) or is_barred(id) or has_loose_train(id)

## Whether a train that lost its track stands on the piece. One that stood on a bridge which is gone stands on the floor.
func has_loose_train(id: int) -> bool:
	if loose_trains.is_empty() or walkers.has(id) or cars.has(id) or boats.has(id):
		return false
	var cells := ground_cells_of(id)
	return loose_trains.any(func(train): return cells.any(func(cell): return train.cells.has(cell) or train.decks.has(cell) and not is_bridged(cell)))

func ends(id: int) -> Array[Vector3i]:
	return Kinds.ends(pieces[id].kind, pieces[id].cell, pieces[id].turn)

func cells_of(id: int) -> Array[Vector2i]:
	return Kinds.cells(pieces[id].kind, pieces[id].cell, pieces[id].turn)

## Without the cells below a deck.
func ground_cells_of(id: int) -> Array[Vector2i]:
	var decks := deck_cells_of(id)
	return cells_of(id).filter(func(cell): return cell not in decks)

func deck_cells_of(id: int) -> Array:
	return Kinds.DECKS.get(pieces[id].kind, []).map(func(number): return cells_of(id)[number])

func length(id: int, path := 0) -> float:
	return Kinds.paths[pieces[id].kind][path][3]

func spot(id: int, along: float, path := 0) -> Transform2D:
	return Kinds.spot(pieces[id].kind, pieces[id].cell, pieces[id].turn, along, path)

## The piece that is entered through this joint and the way on it, or Vector2i.ZERO. The way is the number of a path, counted from 1,
## and negative from its second end to its first.
func next(joint: Vector3i) -> Vector2i:
	var found: Vector2i = _ends.get(Kinds.opposite(joint), Vector2i.ZERO)
	if found.x == 0:
		return found
	var way: int = Kinds.entries[pieces[found.x].kind][found.y]
	return Vector2i(found.x, way if way else pieces[found.x].way + 1)

## The joint through which a train leaves this piece on this way.
func far_joint(entry: Vector2i) -> Vector3i:
	var piece: Dictionary = pieces[entry.x]
	var end: int = Kinds.paths[piece.kind][absi(entry.y) - 1][1 if entry.y > 0 else 0]
	# Behind an end stop: the middle of its cell, where no joint can be.
	return ends(entry.x)[end] if end < Kinds.ALL[piece.kind].ends.size() else Vector3i(piece.cell.x * 2 + 1, piece.cell.y * 2 + 1, 0)

## The joints that point out of a piece and lead to no other, also where something is in the way.
func loose_ends() -> Array:
	if _loose_version != version:
		_loose_version = version
		_loose = _ends.keys().filter(func(end): return next(end) == Vector2i.ZERO)
	return _loose

## The loose ends with a free cell ahead.
func open_ends() -> Array:
	return loose_ends().filter(func(end): return is_free(Kinds.cell_ahead(end)))

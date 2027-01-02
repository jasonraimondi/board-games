extends RefCounted

## People near a station walk to it when a train drives that could take them. They get on while it stands there, and off at a station
## after that. They sit in a coach or on an open wagon, or stand on a flat one. An open wagon has doors, and they go through
## them. What a finger put on a wagon stays there.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
## Only the farmer stays with his animals.
static var PEOPLE := Scenery.PEOPLE.filter(func(kind): return kind != "farmer")
## Around a station, from its first cell: beside both ends of its platform, across the track, and behind the platform.
const SPOTS: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(3, -1), Vector2i(1, 1), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, -2), Vector2i(0, -2), Vector2i(2, -2)]
## A way leads from cell to cell, or straight over a road.
const STRIDES := 3

## Someone on the way to a station, or there.
class Guest:
	var it: Layout.Walker
	var station := 0
	var route: Array[Vector2] = []
	var is_seeking := true
	var is_there := false
	## Until it goes home.
	var patience := Feel.RIDER_WAITS
	## The search for a way: by cell, the one before it, and the cells from which it goes on.
	var before := {}
	var edge: Array[Vector2i] = []

var layout: Layout
var trains: Trains
var walkers: Walkers
var visits: Visits
## By id.
var _guests := {}
## By id, when that one likes to ride again.
var _again := {}
var _clock := 0.0
var _looks := 0.0
## By train that stands at a station, the seconds until the next one gets on.
var _gaps := {}

func _init(on: Layout, with: Trains, walk: Walkers, she_visits: Visits) -> void:
	layout = on
	trains = with
	walkers = walk
	visits = she_visits

## Must be called once in every frame, after the visits. `waiting` has the ids of those that are below a finger, and `touched` the
## places on trains whose things are, each as [train, place].
func advance(delta: float, waiting := [], touched := []) -> void:
	_clock += delta
	_looks -= delta
	for train in _gaps.keys():
		if train not in trains.all or train.stops_for == 0:
			_gaps.erase(train)
	for train in trains.all:
		if train.stops_for > 0 and layout.pieces[train.served].kind == "station":
			_serve(train, delta, waiting, touched)
		else:
			for load in train.loads.values():
				load.erase("is_new")
				load.erase("leaves")
		_move_doors(train, delta)
	for id in _guests.keys():
		if layout.walkers.get(id) != _guests[id].it or not layout.pieces.has(_guests[id].station):
			_guests.erase(id)
		else:
			_go(id, _guests[id], delta, waiting)
	if _looks <= 0:
		_looks = Feel.RIDER_LOOKS
		_look_around(waiting)

## Whether this one is on the way to a train, or waits for one.
func is_going(id: int) -> bool:
	return _guests.has(id)

func _is_busy(id: int, waiting: Array) -> bool:
	return id in waiting or walkers.rides.has(id) or visits.partner == layout.walkers[id] or layout.walkers[id].jumps > 0

## First they get off, one after the other, and then others get on.
func _serve(train: Trains.Train, delta: float, waiting: Array, touched: Array) -> void:
	_go_through_doors(train, touched)
	_gaps[train] = _gaps.get(train, Feel.RIDER_NEXT) - delta
	if _gaps[train] > 0 or train.stops_for < Feel.JUMP_TIME:
		return
	var station := train.served
	var places := trains.cars(train)
	var middle := layout.spot(station, layout.length(station) / 2)
	var here := range(1, train.wagons + 1).filter(func(car):
		return (train.stops_for >= Feel.RIDER_LAST or train.kind(car) != Stock.OPEN_WAGON) and absf((middle.affine_inverse() * places[car].origin).x) < layout.length(station) / 2 and absf((middle.affine_inverse() * places[car].origin).y) < 0.5)
	for car in here:
		for place in train.places_on(car):
			var load: Dictionary = train.loads[place]
			if not load.get("rides", false) or load.has("is_new") or load.has("leaves") or [train, place] in touched:
				continue
			var from := _exit(train, car, places[car])
			var spots := _free_spots(station, load.kind)
			if spots.is_empty():
				continue
			var spot: Vector2 = spots.reduce(func(best, other): return other if other.distance_to(from) < best.distance_to(from) else best)
			if train.kind(car) == Stock.OPEN_WAGON:
				load.leaves = spot
				_open_door(train, car, places[car], spot)
			else:
				_get_off(train, place, from, spot)
			_gaps[train] = Feel.RIDER_NEXT
			return
	for id in _guests.keys():
		var guest: Guest = _guests[id]
		if layout.walkers.get(id) != guest.it or guest.station != station or not guest.is_there or _is_busy(id, waiting):
			continue
		var free := trains.free_places(train, layout.pieces[id].kind).filter(func(place): return place.x in here)
		if free.is_empty():
			continue
		var place: Vector2i = free.reduce(func(best, other): return other if places[other.x].origin.distance_to(guest.it.at) < places[best.x].origin.distance_to(guest.it.at) else best)
		trains.put_on(train, place, {"kind": layout.pieces[id].kind, "rides": true, "is_new": true, "jumps": Feel.JUMP_TIME, "from": guest.it.at})
		if train.kind(place.x) == Stock.OPEN_WAGON:
			train.loads[place].walks = Feel.RIDER_WALKS
			_open_door(train, place.x, places[place.x], guest.it.at)
		layout.leave(id)
		_guests.erase(id)
		_gaps[train] = Feel.RIDER_NEXT
		return

## Whoever has come from a seat to the door hops down, or goes back if the place on the floor is taken by now or a finger is on that one.
func _go_through_doors(train: Trains.Train, touched: Array) -> void:
	for place in train.loads.keys():
		var load: Dictionary = train.loads[place]
		if not load.has("leaves"):
			continue
		if [train, place] in touched or load.leaves not in _free_spots(train.served, load.kind):
			load.erase("leaves")
		elif load.get("walks", 0.0) == Feel.RIDER_WALKS:
			_get_off(train, place, _exit(train, place.x, trains.cars(train)[place.x]), load.leaves)

func _get_off(train: Trains.Train, place: Vector2i, from: Vector2, spot: Vector2) -> void:
	var id := layout.arrive(trains.take_off(train, place).kind, spot, (spot - from).angle())
	layout.walkers[id].from = from
	layout.walkers[id].jumps = Feel.JUMP_TIME
	_again[id] = _clock + randf_range(Feel.RIDER_LEAST, Feel.RIDER_MOST)

## Where someone leaves this wagon.
func _exit(train: Trains.Train, car: int, at: Transform2D) -> Vector2:
	return at * Vector2(Stock.Bodies.DOOR, 0) if train.kind(car) == Stock.OPEN_WAGON else at.origin

## The one on the side of this place, for one person more.
func _open_door(train: Trains.Train, car: int, at: Transform2D, to: Vector2) -> void:
	var side := 1 if (at.affine_inverse() * to).y > 0 else -1
	train.doors.get_or_add(Vector2i(car, side), {"open": 0.0}).stays = Feel.JUMP_TIME + Feel.RIDER_WALKS + Feel.DOOR_STAYS

## All are shut when the stop ends.
func _move_doors(train: Trains.Train, delta: float) -> void:
	for place in train.doors.keys():
		var door: Dictionary = train.doors[place]
		door.stays -= delta
		var opens: bool = door.stays > 0 and train.stops_for > Feel.DOOR_TIME + delta
		door.open = move_toward(door.open, float(opens), delta / Feel.DOOR_TIME)
		if door.open == 0:
			train.doors.erase(place)

## The places around a station where someone of this kind has room, and for which nobody else is on the way.
func _free_spots(station: int, kind: String, own := 0) -> Array:
	var piece: Dictionary = layout.pieces[station]
	var all := SPOTS.map(func(cell): return Vector2(piece.cell + Kinds.turned(cell, piece.turn)) + Vector2(0.5, 0.5))
	return all.filter(func(spot):
		return layout.is_open(kind, spot) and not layout.is_on_road(kind, spot) and not layout.is_crowded(Scenery.WALKERS[kind], spot, spot, own) \
			and not _guests.keys().any(func(id): return id != own and _guests[id].route and _guests[id].route.back() == spot))

## One more person sets off, if a train drives that still has room.
func _look_around(waiting: Array) -> void:
	var stations := layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "station")
	if stations.is_empty():
		return
	var room := 0
	for train in trains.all:
		if train.goes:
			room += trains.free_places(train, PEOPLE[0]).size()
	if _guests.size() >= room or _guests.values().any(func(guest): return guest.is_seeking):
		return
	var nearest := Feel.RIDER_NEAR
	var found: Guest = null
	var who := 0
	for id in layout.walkers:
		if layout.pieces[id].kind not in PEOPLE or _guests.has(id) or _again.get(id, 0.0) > _clock or _is_busy(id, waiting):
			continue
		for station in stations:
			var away: float = layout.walkers[id].at.distance_to(layout.spot(station, layout.length(station) / 2).origin)
			if away < nearest:
				nearest = away
				found = Guest.new()
				found.it = layout.walkers[id]
				found.station = station
				who = id
	if found:
		_guests[who] = found
		_seek(found)

func _seek(guest: Guest) -> void:
	guest.route.clear()
	guest.is_there = false
	guest.is_seeking = true
	var cell := Vector2i(guest.it.at.floor())
	guest.before = {cell: cell}
	guest.edge = [cell]

func _go(id: int, guest: Guest, delta: float, waiting: Array) -> void:
	guest.patience -= delta
	if guest.patience <= 0:
		_give_up(id)
	elif _is_busy(id, waiting):
		if guest.route and not guest.is_there:
			_seek(guest)
	elif guest.is_seeking:
		_find_way(id, guest)
	elif guest.is_there:
		if guest.it.goal != guest.it.at:
			# The sheep of a herd have sent it aside.
			_give_up(id)
			return
		if guest.it.at != guest.route.back():
			_seek(guest)
			return
		Walkers.halt(guest.it, Feel.VISIT_WAITS)
		var ahead := (layout.spot(guest.station, layout.length(guest.station) / 2).origin - guest.it.at).angle()
		guest.it.heading = rotate_toward(guest.it.heading, ahead, Feel.WALK_TURN * delta)
	elif guest.it.at == guest.route[0]:
		if guest.route.size() == 1:
			guest.is_there = true
		else:
			guest.route.pop_front()
			_walk(id, guest)
	elif guest.it.goal != guest.route[0]:
		# Something stopped it.
		_seek(guest)

func _give_up(id: int) -> void:
	_guests.erase(id)
	_again[id] = _clock + randf_range(Feel.RIDER_LEAST, Feel.RIDER_MOST)

func _walk(id: int, guest: Guest) -> void:
	if not walkers.send(id, guest.route[0], Feel.RIDER_PACE):
		Walkers.halt(guest.it, Feel.VISIT_WAITS)
		_seek(guest)

## A few cells in every frame, since each costs time.
func _find_way(id: int, guest: Guest) -> void:
	Walkers.halt(guest.it, Feel.VISIT_WAITS)
	var spots := _free_spots(guest.station, layout.pieces[id].kind, id)
	for i in Feel.RIDER_CELLS:
		if guest.edge.is_empty() or spots.is_empty():
			_give_up(id)
			return
		var cell: Vector2i = guest.edge.pop_front()
		var at := _place(cell, guest)
		if at in spots:
			_set_off(id, guest, cell)
			return
		for step in Kinds.STEPS:
			for stride in range(1, STRIDES + 1):
				var next: Vector2i = cell + step * stride
				if guest.before.has(next) or Vector2(next).distance_to(Vector2(layout.pieces[guest.station].cell)) > Feel.RIDER_NEAR + STRIDES:
					continue
				if walkers.may_go(id, at, Vector2(next) + Vector2(0.5, 0.5)):
					guest.before[next] = cell
					guest.edge.append(next)
					break

func _place(cell: Vector2i, guest: Guest) -> Vector2:
	return guest.it.at if guest.before[cell] == cell else Vector2(cell) + Vector2(0.5, 0.5)

## Straight to the furthest place on the way that it can reach, and so on.
func _set_off(id: int, guest: Guest, cell: Vector2i) -> void:
	var cells: Array[Vector2i] = [cell]
	while guest.before[cells[0]] != cells[0]:
		cells.push_front(guest.before[cells[0]])
	guest.is_seeking = false
	var from := 0
	guest.route.assign([guest.it.at])
	while from < cells.size() - 1:
		var to := cells.size() - 1
		while to > from + 1 and not walkers.may_go(id, _place(cells[from], guest), _place(cells[to], guest)):
			to -= 1
		guest.route.append(_place(cells[to], guest))
		from = to
	if guest.route.size() > 1:
		guest.route.pop_front()
		_walk(id, guest)

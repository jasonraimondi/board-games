extends RefCounted

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Shapes := preload("res://shapes.gd")

const MOST := 8
## By number of the color, its name in a file.
const COLORS := ["red", "blue", "green", "purple", "orange", "pink", "turquoise", "gray"]
const LENGTH := 2.7
const CAR := 0.82
## The middle of the engine and of each wagon, from the front of the train.
const CARS := [0.41, 1.35, 2.29]
const AXLE := 0.25
## What touches another car.
const CAR_SIZE := Vector2(CAR, 0.34)

class Train:
	## The pieces under the train, from the engine back. Each is Vector2i(id, way), as Layout.next gives it.
	var track: Array[Vector2i] = []
	## How far the front of the engine is along the first piece.
	var at := 0.0
	var goes := false
	## 1 with the engine ahead, -1 with the wagons ahead.
	var way := 1
	## Someone wants it to go the other way, and it brakes first.
	var turns := false
	## It waits for a turntable or a drawbridge.
	var is_at_gate := false
	var speed := 0.0
	var waits := 0.0
	var color := 0
	## Only for a loose train: where its cars stand, and the cells of the track that it stood on.
	var stands: Array[Transform2D] = []
	var cells := {}
	## The cells where it stood on the deck of a bridge.
	var decks := {}
	## Only after a crash: the seconds until it lies still, and where its cars were and how high.
	var tumbles := 0.0
	var fell_from: Array[Transform2D] = []
	var fell_heights: Array[Vector2] = []

	## The way that it goes, or will go once it has braked.
	func heads() -> int:
		return -way if turns else way

var layout: Layout
var all: Array[Train] = []
## Trains that lost the track below them or crashed. They stand still, and no other train may pass through them.
var loose: Array[Train] = []
## Trains drive on until they touch, and then fall off the track. Otherwise they wait for each other.
var crashes := false
## Changes with every crash.
var crashes_version := 0
## Gives the part of the floor that is seen, empty if all of it is, and the places on it that something on the screen covers.
var seen_floor := func() -> Array: return [Rect2(), []]

func _init(on: Layout) -> void:
	layout = on
	layout.loose_trains = loose

func clear() -> void:
	all.clear()
	loose.clear()
	layout.busy.clear()

## Where a train that is dropped here would stand, or null.
func landing(at: Vector2) -> Train:
	var nearest := Feel.REACH_TRACK
	var best := Vector2i.ZERO
	var along := 0.0
	var covered := layout.raised_at(at)
	for id in [covered] if covered and Kinds.DECKS.has(layout.pieces[covered].kind) else _pieces_near(at):
		var kind: String = layout.pieces[id].kind
		for path in Kinds.paths[kind].size():
			if layout.is_closed(Vector2i(id, path + 1)):
				continue
			var length := layout.length(id, path)
			for i in ceili(length / 0.1) + 1:
				var here := minf(i * 0.1, length)
				var distance := (at + Layout.lean * Kinds.height(kind, here)).distance_to(layout.spot(id, here, path).origin)
				if distance < nearest:
					nearest = distance
					best = Vector2i(id, path + 1)
					along = here
	if best == Vector2i.ZERO:
		return null
	var train := Train.new()
	train.track = [best]
	# In the middle of a turntable, a train stands completely on the deck.
	train.at = layout.length(best.x) / 2 if layout.pieces[best.x].kind == "turntable" else along
	_extend_back(train)
	_forward(train, LENGTH / 2 + maxf(0, LENGTH / 2 - _covered(train)))
	if _covered(train) < LENGTH - 0.001 or train.track.any(func(entry): return _is_taken(entry.x)):
		return null
	return train

func add(train: Train) -> void:
	all.append(train)
	_claim(train)

## Whether the pieces under a train from a file lie in one line and are long enough for it.
func is_on_track(train: Train) -> bool:
	for i in range(1, train.track.size()):
		# Not by the way that a switch is set, because another train on it can have set it since.
		if layout.far_joint(train.track[i]) != Kinds.opposite(_near(train.track[i - 1])):
			return false
	return train.at >= 0 and train.at <= _length(train.track[0]) + 0.001 and _covered(train) >= LENGTH - 0.01

func remove(train: Train) -> void:
	all.erase(train)
	loose.erase(train)
	train.way = train.heads()
	train.turns = false
	_let_go(train)
	if crashes:
		_claim_anew()

## The train goes back the way it came, with the wagons ahead or with the engine ahead again. No car turns around.
func reverse(train: Train) -> void:
	train.turns = not train.turns
	_turn_if_still(train)

func _turn_if_still(train: Train) -> void:
	if train.turns and train.speed == 0:
		train.way = -train.way
		train.turns = false
		train.waits = 0

## With crashes, trains can share a piece. Those that do when it ends could never pass each other, so only the first stays on it.
func let_crash(is_on: bool) -> void:
	crashes = is_on
	if crashes:
		return
	layout.busy.clear()
	var in_the_way: Array[Train] = []
	for train in all:
		if train.track.any(func(entry): return _is_taken(entry.x, train)):
			in_the_way.append(train)
		else:
			_claim_track(train)
	_throw_off(in_the_way)

## Must be called before a piece is lifted. A train that has only claimed the piece finds the end of its track there. A train that
## falls from a bridge onto another one goes back into its box.
func free_piece(id: int) -> void:
	for train in _trains_on(id):
		if train.track.any(func(entry): return layout.has_loose_train(entry.x)):
			_throw_off([train])
			continue
		train.stands = cars(train)
		for entry in train.track:
			for cell in layout.ground_cells_of(entry.x):
				train.cells[cell] = true
			for cell in layout.deck_cells_of(entry.x):
				train.decks[cell] = true
		remove(train)
		loose.append(train)
	layout.busy.erase(id)
	for under in layout.below(id):
		if layout.has_loose_train(under) or _stands_on(under):
			for other in loose.filter(func(other): return other.decks.has(layout.pieces[under].cell)):
				loose.erase(other)

func _stands_on(id: int) -> bool:
	return not _trains_on(id).is_empty()

func _trains_on(id: int) -> Array[Train]:
	return all.filter(func(train): return train.track.any(func(entry): return entry.x == id))

## `at` is the place that the finger points at on the height of a train on the floor. A deck hides the trains below it.
func train_at(at: Vector2) -> Train:
	var nearest := Feel.REACH_TRAIN
	var found: Train = null
	var floor := at - Layout.lean * Shapes.CAR_MIDDLE
	var deck := Vector2i((floor + Layout.lean * (Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT)).floor())
	var is_on_deck := layout.is_bridged(deck) and layout.raised_at(floor) == layout.owner_of(deck)
	for train in all + loose:
		var cars := cars(train)
		var ups := heights(train)
		for i in cars.size():
			var up := (ups[i].x + ups[i].y) / 2
			var distance := (at + Layout.lean * up).distance_to(cars[i].origin)
			if distance <= nearest and (up > 0 or not is_on_deck):
				nearest = distance
				found = train
	return found

## How high the track lies below the front and the back axle of each car.
func heights(train: Train) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var is_flat := train.decks.is_empty() and not train.track.any(func(entry): return layout.pieces.has(entry.x) and Kinds.DECKS.has(layout.pieces[entry.x].kind))
	for i in CARS.size():
		if is_flat:
			found.append(Vector2.ZERO)
		elif train.stands:
			var axle := train.stands[i].x * AXLE
			found.append(Vector2(_height_at(train, train.stands[i].origin + axle), _height_at(train, train.stands[i].origin - axle)))
		else:
			found.append(Vector2(_height(train, CARS[i] - AXLE), _height(train, CARS[i] + AXLE)))
	return found

func _height(train: Train, behind: float) -> float:
	var on := _along(train, behind)
	return Kinds.height(layout.pieces[on[0].x].kind, on[1])

## Below a loose train, which stands on a bridge again if someone has put it back.
func _height_at(train: Train, at: Vector2) -> float:
	for cell in train.decks:
		if layout.is_bridged(cell):
			var bridge: Dictionary = layout.pieces[layout.owner_of(cell)]
			var from := Vector2(bridge.cell) + Vector2(0.5, 0.5) - Vector2.RIGHT.rotated(bridge.turn * PI / 2) / 2
			return Kinds.height(bridge.kind, (at - from).rotated(-bridge.turn * PI / 2).x)
	return 0.0

## The middle of each car, turned along the train. Both axles stand on the middle of the track, also in a tight curve.
func cars(train: Train) -> Array[Transform2D]:
	if train.stands:
		return train.stands
	var found: Array[Transform2D] = []
	for middle in CARS:
		var front := _spot(train, middle - AXLE)
		var back := _spot(train, middle + AXLE)
		found.append(Transform2D((front - back).angle(), (front + back) / 2))
	var id := train.track[0].x
	if layout.moves.has(id):
		var middle := Vector2(layout.pieces[id].cell) + Kinds.middle("turntable", layout.pieces[id].turn)
		var back := Transform2D(-layout.left_to_move(id) * PI / 2, middle) * Transform2D(0, -middle)
		for i in found.size():
			found[i] = back * found[i]
	return found

func advance(delta: float) -> void:
	for train in loose:
		train.tumbles = maxf(0, train.tumbles - delta)
	for id in layout.moves.keys():
		layout.moves[id] -= delta
		if layout.moves[id] <= 0:
			layout.moves.erase(id)
	for id in layout.wishes.keys():
		if layout.pieces[id].kind == "turntable":
			_turn_table(id)
		else:
			_move_drawbridge(id)
	for train in all:
		_drive(train, delta)
		if not crashes:
			_claim(train)
	if crashes:
		_throw_off(_touching())
		_claim_anew()

## A train that drives onto the deck stops on it, turns with it and drives on. One that stands on it only in part goes onto it first.
func _turn_table(id: int) -> void:
	if layout.moves.has(id):
		return
	var on := _trains_on(id)
	if on.is_empty():
		if not layout.is_in_use(id):
			_start_move(id)
		elif layout.has_loose_train(id):
			layout.wishes.erase(id)
	elif on.size() == 1 and on[0].speed == 0:
		var train := on[0]
		if train.track.size() == 1:
			train.waits = 0
			var way := train.track[0].y
			train.track[0].y = signi(way) * 2 if absi(way) == 1 else -signi(way)
			_start_move(id)
		elif not train.goes and _head(train).x != id:
			train.way = -train.way
			train.waits = 0

func _move_drawbridge(id: int) -> void:
	if not layout.is_in_use(id):
		_start_move(id)
	elif not layout.busy.has(id) or not layout.busy[id].goes:
		layout.wishes.erase(id)

func _start_move(id: int) -> void:
	layout.wishes.erase(id)
	layout.start_move(id)

func _touching() -> Array[Train]:
	var found: Array[Train] = []
	var near := all + loose
	var middles := near.map(func(train): return train.stands[1].origin if train.stands else _spot(train, CARS[1]))
	for i in all.size():
		for j in range(i + 1, near.size()):
			if middles[i].distance_squared_to(middles[j]) < LENGTH * LENGTH and _touch(near[i], near[j]):
				for train in [near[i], near[j]]:
					if train not in found:
						found.append(train)
	return found

func _touch(train: Train, other: Train) -> bool:
	var some := cars(train)
	var others := cars(other)
	for i in some.size():
		for j in others.size():
			if some[i].origin.distance_squared_to(others[j].origin) < CAR_SIZE.length_squared() and Geometry2D.intersect_polygons(_outline(some[i]), _outline(others[j])):
				# One can be on a bridge and the other below it.
				if absf(heights(train)[i].x - heights(other)[j].x) < Kinds.BRIDGE_HEIGHT / 2:
					return true
	return false

static func _outline(car: Transform2D) -> PackedVector2Array:
	return car * PackedVector2Array([-CAR_SIZE / 2, CAR_SIZE * Vector2(0.5, -0.5), CAR_SIZE / 2, CAR_SIZE * Vector2(-0.5, 0.5)])

## Off the track or out of the way, onto free floor beside it.
func _throw_off(trains: Array[Train]) -> void:
	if trains.is_empty():
		return
	crashes_version += 1
	for train in trains:
		train.fell_heights = heights(train)
		train.fell_from = cars(train)
		train.tumbles = Feel.TUMBLE_TIME
		remove(train)
	for train in trains:
		var middle := train.fell_from[1]
		var cells := _room_beside(middle.origin, middle.x)
		var steps: Array[Vector2i] = [cells[0] - cells[1], cells[0] - cells[2], cells[1] - cells[2]]
		train.stands = []
		train.cells = {}
		train.decks = {}
		train.track.clear()
		train.goes = false
		train.speed = 0
		train.waits = 0
		for i in cells.size():
			train.stands.append(Transform2D(Vector2(steps[i]).angle() + randf_range(-1, 1) * Feel.TUMBLE_TURN, Vector2(cells[i]) + Vector2(0.5, 0.5)))
			train.cells[cells[i]] = true
		loose.append(train)

## The free cells for the engine and the wagons of a train that falls here, one beside the other. A car fits into a cell whichever way
## it is turned.
func _room_beside(from: Vector2, ahead: Vector2) -> Array[Vector2i]:
	var taken := {}
	for train in loose:
		taken.merge(train.cells)
		taken.merge(train.decks)
	var seen: Array = seen_floor.call()
	var found := _nearest_room(from, ahead, taken, seen[1], seen[0])
	return found if found else _nearest_room(from, ahead, taken, seen[1], Rect2())

func _nearest_room(from: Vector2, ahead: Vector2, taken: Dictionary, covered: Array, seen: Rect2) -> Array[Vector2i]:
	var known := {}
	var is_free := func(cell: Vector2i) -> bool:
		if not known.has(cell):
			var place := Rect2(cell, Vector2.ONE)
			known[cell] = not taken.has(cell) and layout.is_free(cell) and not layout.is_bridged(cell) and not layout.raised_at(place.get_center()) \
				and not layout.is_crowded(CAR / 2, place.get_center(), place.get_center()) \
				and (not seen.has_area() or seen.encloses(place)) and not covered.any(func(cover): return cover.intersects(place))
		return known[cell]
	var found: Array[Vector2i] = []
	var nearest := INF
	var reach := float(Feel.REACH_SEEN) if seen.has_area() else INF
	var away := 0
	while away <= reach and away - 0.5 < nearest:
		for cell in ring(Vector2i(from.floor()), away):
			var middle := Vector2(cell) + Vector2(0.5, 0.5)
			if from.distance_to(middle) < nearest and is_free.call(cell):
				var beside := ring(cell, 1).filter(is_free)
				if beside.size() > 1:
					nearest = from.distance_to(middle)
					var front := _take_nearest(beside, middle + ahead)
					found = [front, cell, _take_nearest(beside, middle - ahead)]
		away += 1
	return found

static func ring(middle: Vector2i, away: int) -> Array[Vector2i]:
	if away == 0:
		return [middle]
	var found: Array[Vector2i] = []
	for i in range(-away, away):
		for step in [Vector2i(i, -away), Vector2i(away, i), Vector2i(-i, away), Vector2i(-away, -i)]:
			found.append(middle + step)
	return found

static func _take_nearest(cells: Array[Vector2i], to: Vector2) -> Vector2i:
	var distances := cells.map(func(cell): return to.distance_to(Vector2(cell) + Vector2(0.5, 0.5)))
	return cells.pop_at(distances.find(distances.min()))

func _drive(train: Train, delta: float) -> void:
	if layout.moves.has(train.track[0].x):
		return
	if train.waits > 0 and train.is_at_gate and not layout.is_closed(layout.next(_joint_ahead(train))):
		train.waits = 0
	if train.waits > 0:
		train.waits -= delta
		if train.waits <= 0:
			train.way = -train.way
		return
	var to_middle := _to_middle_of_table(train)
	var drives := (train.goes or to_middle < INF) and not train.turns
	train.speed = move_toward(train.speed, Feel.CRUISE if drives else 0.0, delta * (Feel.SPEED_UP if drives else Feel.BRAKE))
	_turn_if_still(train)
	if train.speed == 0:
		return
	var joint := _joint_ahead(train)
	var entry := layout.next(joint)
	var ahead := entry.x
	train.is_at_gate = layout.is_closed(entry)
	var room := INF
	if not ahead:
		# On a curve, a corner of a car that stands behind the end can reach over it.
		var is_blocked := loose.any(func(other): return other.cells.has(Kinds.cell_ahead(joint)))
		room = maxf(0, _to_joint(train) - (Feel.KEEP_OFF if is_blocked else 0.0))
	elif train.is_at_gate or not crashes and _is_taken(ahead, train):
		room = maxf(0, _to_joint(train) - Feel.KEEP_OFF)
	room = minf(room, to_middle)
	train.speed = minf(train.speed, sqrt(2 * Feel.BRAKE * room) + Feel.CREEP)
	var step := minf(room, train.speed * delta)
	if train.way > 0:
		_forward(train, step)
	else:
		_backward(train, step)
	if room - step < 0.0001:
		train.speed = 0
		if to_middle == INF:
			train.waits = Feel.WAIT_AT_GATE if train.is_at_gate else Feel.WAIT_FOR_TRAIN if ahead else Feel.TURN_BACK_AFTER
		_turn_if_still(train)

## How far a train still goes until it stands in the middle of a turntable that someone tapped, or INF if it is not on its way there.
func _to_middle_of_table(train: Train) -> float:
	var id := _head(train).x
	if not layout.wishes.has(id) or layout.pieces[id].kind != "turntable":
		return INF
	var room := _to_joint(train) - (layout.length(id) - LENGTH) / 2
	return maxf(0, room) if room > -0.001 else INF

## The piece below the end that goes ahead.
func _head(train: Train) -> Vector2i:
	return train.track[0] if train.way > 0 else train.track.back()

func _to_joint(train: Train) -> float:
	return maxf(0, _length(train.track[0]) - train.at if train.way > 0 else _covered(train) - LENGTH)

func _joint_ahead(train: Train) -> Vector3i:
	return layout.far_joint(train.track[0]) if train.way > 0 else _near(train.track.back())

func _forward(train: Train, step: float) -> void:
	train.at += step
	while train.at > _length(train.track[0]):
		var entry := _next(layout.far_joint(train.track[0]))
		if entry == Vector2i.ZERO:
			train.at = _length(train.track[0])
			break
		train.at -= _length(train.track[0])
		train.track.push_front(entry)
	while train.track.size() > 1 and _covered(train) - _length(train.track.back()) >= LENGTH:
		train.track.pop_back()

func _backward(train: Train, step: float) -> void:
	train.at -= step
	_extend_back(train)
	while train.at < 0:
		train.track.pop_front()
		train.at += _length(train.track[0])

func _extend_back(train: Train) -> void:
	while _covered(train) < LENGTH:
		var entry := _next(_near(train.track.back()))
		if entry == Vector2i.ZERO:
			return
		train.track.push_back(_back(entry))

## As Layout.next gives it, but nothing where the way is closed.
func _next(joint: Vector3i) -> Vector2i:
	var entry := layout.next(joint)
	return Vector2i.ZERO if layout.is_closed(entry) else entry

## The length of the track from the front of the engine to the end of the last piece under the train.
func _covered(train: Train) -> float:
	var length := train.at
	for i in range(1, train.track.size()):
		length += _length(train.track[i])
	return length

func _length(entry: Vector2i) -> float:
	return layout.length(entry.x, absi(entry.y) - 1)

static func _back(entry: Vector2i) -> Vector2i:
	return Vector2i(entry.x, -entry.y)

func _near(entry: Vector2i) -> Vector3i:
	return layout.far_joint(_back(entry))

func _spot(train: Train, behind: float) -> Vector2:
	var on := _along(train, behind)
	return layout.spot(on[0].x, on[1], absi(on[0].y) - 1).origin

## The piece at this distance behind the front of the train, as its entry in the track, and the distance from the first end of the path.
func _along(train: Train, behind: float) -> Array:
	var along := train.at - behind
	var i := 0
	while along < 0 and i + 1 < train.track.size():
		i += 1
		along += _length(train.track[i])
	var entry := train.track[i]
	return [entry, along if entry.y > 0 else _length(entry) - along]

## The pieces under the train, and the next one from shortly before the joint.
func _claim(train: Train) -> void:
	_let_go(train)
	_claim_track(train)
	_claim_ahead(train)

## For trains that can share a piece. One that leaves it must not end the claim of the other.
func _claim_anew() -> void:
	layout.busy.clear()
	for train in all:
		_claim_track(train)
	for train in all:
		_claim_ahead(train)

func _claim_track(train: Train) -> void:
	for entry in train.track:
		# Of two trains on one switch, only one may set it.
		if not layout.busy.has(entry.x):
			_take(train, entry)

func _claim_ahead(train: Train) -> void:
	var ahead := _next(_joint_ahead(train))
	if ahead.x and train.speed > 0 and _to_joint(train) <= Feel.CLAIM_AHEAD and not _is_taken(ahead.x):
		_take(train, ahead)

func _take(train: Train, entry: Vector2i) -> void:
	layout.busy[entry.x] = train
	layout.set_way(entry)

## By another train than this one, also one that crosses here, or by a loose train that stands there.
func _is_taken(id: int, by: Train = null) -> bool:
	return layout.busy.get(id, by) != by or layout.busy.get(layout.across(id), by) != by or layout.has_loose_train(id)

func _let_go(train: Train) -> void:
	for id in layout.busy.keys():
		if layout.busy[id] == train:
			layout.busy.erase(id)

func _pieces_near(at: Vector2) -> Dictionary:
	var found := {}
	var reach := Vector2.ONE * Feel.REACH_TRACK
	var from := Vector2i((at - reach).floor())
	var to := Vector2i((at + reach + Layout.lean * Kinds.BRIDGE_HEIGHT).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for id in layout.owners_of(Vector2i(x, y)):
				found[id] = true
	return found

extends RefCounted

## After a crash, a short orange train comes for each wreck that nobody touches: out of a puff of smoke near by, to the place where its
## crane puts the cars back on the track, and away again. It is not among the trains of the table, so it has no color and no button and
## is in no file. Other trains wait before the track that it needs.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Motion := preload("res://motion.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
enum {COMES, LIFTS, LEAVES}
## The engine, and the wagon with the crane, which is nearer to the wreck.
const WAGONS := 1
## The height of the hook at rest, and how far it is from the middle of its wagon then.
const REST_UP := 0.8
const REST_OUT := 0.95
## So much higher than the floor or the track the hook carries a car.
const CARRIES_UP := 0.3
## The parts of the lift at which the hook has come to the car, has raised it, and holds it above its place.
const AT_CAR := 0.35
const RAISED := 0.5
const ABOVE := 0.8

var layout: Layout
var trains: Trains
var motion: Motion
## What is heard of it in this frame, each as [sound, place on the floor].
var heard := []
## Its engine and its wagon as they stand now, and the heights below their axles. Both are empty while it is not there.
var cars: Array[Transform2D] = []
var heights: Array[Vector2] = []
## How far it is from where it works.
var away := 0.0
## Where its hook is, with the height.
var hook := Vector3.ZERO
## By wreck, the seconds until it looks for a place for that one.
var _waits := {}
## The one for which it works, or null, and the same train once it is back on the track.
var _wreck: Trains.Train = null
var _train: Trains.Train = null
var _state := COMES
var _time := 0.0
## The seconds since the lift began.
var _since := 0.0
## The track on which it rolls, away from the wreck, as Layout.next gives it, how far the end of the put-back train is along the first
## piece of that, and how far it rolls.
var _path: Array[Vector2i] = []
var _edge := 0.0
var _roll := 0.0
## The pieces that are closed for it.
var _closed := []
## Where the cars lay, and how many of them are on the track again.
var _stands: Array[Transform2D] = []
var _landed := 0

func _init(on: Layout, with: Trains, smoke: Motion) -> void:
	layout = on
	trains = with
	motion = smoke

## Whether it is there or keeps track closed.
func is_at_work() -> bool:
	return _train != null

## Must be called once in every frame, right after the trains have moved. `pointers` are the places on the floor below all fingers and
## erasers.
func advance(delta: float, pointers := []) -> void:
	heard.clear()
	var before := _waits
	_waits = {}
	for wreck in trains.loose:
		if not wreck.has_crashed:
			continue
		_waits[wreck] = before.get(wreck, Feel.RESCUE_WAITS) - delta
		if not trains.crashes or wreck != _wreck and _is_near(wreck.stands, pointers):
			_waits[wreck] = Feel.RESCUE_WAITS
	if is_at_work():
		_work(delta, pointers)
		return
	for wreck in _waits:
		if _waits[wreck] <= 0:
			if not _start(wreck):
				_waits[wreck] = Feel.RESCUE_LOOKS
			# The search is slow, so there is only one in a frame.
			return

func clear() -> void:
	_waits.clear()
	_forget()

static func _is_near(places: Array[Transform2D], pointers: Array) -> bool:
	return pointers.any(func(at): return places.any(func(car): return car.origin.distance_to(at) < Feel.RESCUE_SHY))

## Closes the track for this wreck and lets the train appear. Returns false if there is no room now.
func _start(wreck: Trains.Train) -> bool:
	var found := _find_place(wreck)
	if not found:
		return false
	_wreck = wreck
	_train = found.train
	_path = found.path
	_edge = found.edge
	_roll = found.roll
	_closed = (_path + _train.track).map(func(entry): return entry.x)
	for id in _closed:
		layout.guarded[id] = 0
	_state = COMES
	_time = 0
	_since = 0
	_landed = 0
	_stands = wreck.stands
	_stand(_roll)
	hook = _hook_at_rest()
	_smoke()
	heard.append(["whistle", cars[0].origin])
	return true

## The place for a wreck that is nearest to where it crashed and has room beside it for the whole roll, or else the one with the most
## room, as {train, path, edge, roll}. Empty if there is none.
func _find_place(wreck: Trains.Train) -> Dictionary:
	var middle: Vector2 = wreck.fell_from.reduce(func(sum, car): return sum + car.origin, Vector2.ZERO) / wreck.fell_from.size()
	var spots := []
	for id in layout.pieces:
		if Vector2(layout.pieces[id].cell).distance_to(middle) > 2 * Feel.RESCUE_REACH:
			continue
		for path in Kinds.paths[layout.pieces[id].kind].size():
			var length := layout.length(id, path)
			var parts := maxi(1, roundi(length))
			for i in parts:
				var along := (i + 0.5) * length / parts
				var away := layout.spot(id, along, path).origin.distance_to(middle)
				if away <= Feel.RESCUE_REACH:
					spots.append([away, Vector2i(id, path + 1), along])
	spots.sort_custom(func(one, other): return one[0] < other[0])
	var best := {}
	for spot in spots:
		var train := null if layout.is_closed(spot[1]) or trains._is_taken(spot[1].x) else trains.landing_on(spot[1], spot[2], wreck)
		if not train:
			continue
		for found in [_room_beside(train, true), _room_beside(train, false)]:
			if found.roll > best.get("roll", -0.001):
				best = found
		if best.get("roll", 0.0) == Feel.RESCUE_ROLL:
			break
	return best

## The free track beyond the front or the back of a train that would stand here. Less than 0 to roll is too little to stand on.
func _room_beside(train: Trains.Train, is_ahead: bool) -> Dictionary:
	var entry := train.track[0] if is_ahead else Trains._back(train.track.back())
	var edge := train.at if is_ahead else trains._length(entry) - trains._covered(train) + train.length()
	var path: Array[Vector2i] = [entry]
	var seen := {}
	for under in train.track:
		seen[under.x] = true
		seen[layout.across(under.x)] = true
	var room := trains._length(entry) - edge - _length() - Feel.RESCUE_GAP - Feel.KEEP_OFF_TIGHT
	while room < Feel.RESCUE_ROLL:
		entry = layout.next(layout.far_joint(entry))
		if not entry.x or seen.has(entry.x) or layout.is_closed(entry) or trains._is_taken(entry.x):
			break
		seen[entry.x] = true
		seen[layout.across(entry.x)] = true
		path.append(entry)
		room += trains._length(entry)
	return {"train": train, "path": path, "edge": edge, "roll": minf(room, Feel.RESCUE_ROLL)}

static func _length() -> float:
	return Trains.CARS[WAGONS] + Trains.CAR / 2

## Puts its two cars this far from where it works, with the engine away from the wreck.
func _stand(now: float) -> void:
	away = now
	var it := Trains.Train.new()
	it.wagons = WAGONS
	it.at = _edge + Feel.RESCUE_GAP + _length() + away
	for entry in _path:
		it.track.push_front(entry)
		if it.at <= trains._length(entry):
			break
		it.at -= trains._length(entry)
	cars = trains.cars(it)
	heights = trains.heights(it)

func _work(delta: float, pointers: Array) -> void:
	var is_left_alone: bool = _wreck in trains.loose if _state == COMES else _train in trains.all and _train.wagons + 1 == _stands.size()
	if not is_left_alone or not layout.pieces.has_all(_closed):
		_give_up()
		return
	if _state == COMES and _is_near(_wreck.stands, pointers) or _state == LIFTS and _is_near(_shown_places(), pointers):
		return
	_time += delta
	match _state:
		COMES:
			_stand(_roll * (1 - _rolled(_time - Feel.RESCUE_SMOKE)))
			hook = _hook_at_rest()
			if _rolled(_time - Feel.RESCUE_SMOKE) == 1:
				_lift()
		LIFTS:
			_since += delta
			_swing()
			_knock_for_cars()
			if _landed == _stands.size():
				_load(pointers)
				_state = LEAVES
				_time = 0
		LEAVES:
			_since += delta
			if cars and _rolled(_time - Feel.JUMP_TIME) < 1:
				_stand(_roll * _rolled(_time - Feel.JUMP_TIME))
				hook = _hook_at_rest()
			elif cars:
				_smoke()
				cars.clear()
				heights.clear()
			elif _since >= Feel.RESCUE_KEEPS:
				_forget()

## The part of its way that it has rolled after this time.
func _rolled(time: float) -> float:
	return smoothstep(0, 1, time / (_roll / Feel.RESCUE_SPEED)) if _roll > 0.01 and time > 0 else float(time > 0)

## The train is whole on the track from now on, and only the picture follows. So a finger or a save in the middle finds all of it.
func _lift() -> void:
	if not trains._has_room(_train):
		_give_up()
		return
	_train.color = _wreck.color
	_train.loads = _wreck.loads
	_train.spilled = _wreck.spilled
	_stands = _wreck.stands
	trains.remove(_wreck)
	trains.add(_train)
	trains.held = _train
	_waits.erase(_wreck)
	_wreck = null
	_state = LIFTS
	_time = 0
	_swing()

## The train goes up in smoke where it is. What is on the track stays there.
func _give_up() -> void:
	if _waits.has(_wreck):
		_waits[_wreck] = Feel.RESCUE_WAITS
	if cars:
		_smoke()
	_forget()

func _forget() -> void:
	for id in _closed:
		if layout.guarded.get(id, 1) == 0:
			layout.guarded.erase(id)
	_closed = []
	trains.held = null
	# Or what stayed on the floor would hop onto this train after its next crash, wherever that is.
	if _train in trains.all:
		_train.spilled = {}
	_wreck = null
	_train = null
	cars.clear()
	heights.clear()

func _smoke() -> void:
	for i in cars.size():
		motion.cloud(cars[i].origin, (heights[i].x + heights[i].y) / 2)

## What fell off goes back onto its wagon if it still lies where it fell and nobody has touched it. Who walks still has a home there.
func _load(pointers: Array) -> void:
	for place in _train.spilled:
		var it: Dictionary = _train.spilled[place]
		var piece: Dictionary = layout.pieces.get(it.id, {})
		if not piece or piece.cell != it.cell or piece.turn != it.turn or layout.cars.has(it.id) or layout.boats.has(it.id) or place not in trains.free_places(_train, piece.kind):
			continue
		var at: Vector2 = layout.walkers[it.id].at if layout.walkers.has(it.id) else Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn)
		if pointers.any(func(pointer): return pointer.distance_to(at) < Feel.RESCUE_SHY):
			continue
		if layout.walkers.has(it.id):
			layout.leave(it.id)
		else:
			layout.take(it.id)
		trains.put_on(_train, place, {"kind": piece.kind, "jumps": Feel.JUMP_TIME, "from": at})

## The order in which a car goes onto the track, from 0 for the one beside the crane.
func _order(car: int) -> int:
	return car if _path[0] == _train.track[0] else _stands.size() - 1 - car

func _knock_for_cars() -> void:
	for car in _stands.size():
		if _order(car) == _landed and _part(_landed) == 1:
			_landed += 1
			heard.append(["knock", trains.cars(_train)[car].origin])
			return

## How much of its way onto the track the car with this place in the order has done.
func _part(order: int) -> float:
	if order == 0:
		return minf(1, _time / Feel.RESCUE_LIFTS)
	return clampf((_time - Feel.RESCUE_LIFTS - (order - 1) * Feel.RESCUE_NEXT) / Feel.RESCUE_HOPS, 0, 1)

## The cars of a train that is being put back, each as [place, heights of its axles, height above them]. Empty for any other train.
func in_air(train: Trains.Train) -> Array:
	if _state != LIFTS or train != _train:
		return []
	var places := trains.cars(train)
	var below := trains.heights(train)
	return range(places.size()).map(func(car): return _on_hook(places[car], below[car], _stands[car]) if _order(car) == 0 else _hopping(places[car], below[car], _stands[car], _part(_order(car))))

func _shown_places() -> Array[Transform2D]:
	var found: Array[Transform2D] = []
	found.assign(in_air(_train).map(func(car): return car[0]))
	return found

static func _hopping(to: Transform2D, below: Vector2, from: Transform2D, part: float) -> Array:
	return [Transform2D(lerp_angle(from.get_rotation(), to.get_rotation(), part), from.origin.lerp(to.origin, part)), below * part, 4 * part * (1 - part) * Feel.JUMP_HOP]

## The first car hops below the hook if it lies too far away, and then hangs there until it stands on the track.
func _on_hook(to: Transform2D, below: Vector2, from: Transform2D) -> Array:
	var part := _part(0)
	var middle := cars[WAGONS].origin
	var near := Transform2D(from.get_rotation(), middle + (from.origin - middle).limit_length(Feel.RESCUE_ARM))
	if part < AT_CAR:
		return _hopping(near, Vector2.ZERO, from, part / AT_CAR) if near.origin.distance_to(from.origin) > 0.01 else [from, Vector2.ZERO, 0.0]
	var turned := smoothstep(RAISED, ABOVE, part)
	var up := CARRIES_UP * minf(smoothstep(AT_CAR, RAISED, part), 1 - smoothstep(ABOVE, 1, part))
	return [Transform2D(lerp_angle(from.get_rotation(), to.get_rotation(), turned), _around(near.origin, to.origin, turned)), below * turned, up]

## On the way from one place to another around the crane.
func _around(from: Vector2, to: Vector2, part: float) -> Vector2:
	var middle := cars[WAGONS].origin
	from -= middle
	to -= middle
	return middle + Vector2.from_angle(lerp_angle(from.angle(), to.angle(), part)) * lerpf(from.length(), to.length(), part)

func _hook_at_rest() -> Vector3:
	var at := cars[WAGONS] * Vector2(-REST_OUT, 0)
	return Vector3(at.x, (heights[WAGONS].x + heights[WAGONS].y) / 2 + REST_UP, at.y)

func _swing() -> void:
	var car := 0 if _order(0) == 0 else _stands.size() - 1
	var it: Array = in_air(_train)[car]
	var on_car := Vector3(it[0].origin.x, (it[1].x + it[1].y) / 2 + it[2] + _top(_train.kind(car)), it[0].origin.y)
	var rest := _hook_at_rest()
	var is_on_way := _part(0) < AT_CAR
	# Until the car is below the hook, this goes to the place where they meet.
	if is_on_way:
		var middle := cars[WAGONS].origin
		var near: Vector2 = middle + (it[0].origin - middle).limit_length(Feel.RESCUE_ARM)
		on_car = Vector3(near.x, _top(_train.kind(car)), near.y)
	var part := smoothstep(0, 1, _part(0) / AT_CAR) if is_on_way else 1 - smoothstep(0, 1, (_time - Feel.RESCUE_LIFTS) / Feel.RESCUE_HOPS)
	var at := _around(Vector2(rest.x, rest.z), Vector2(on_car.x, on_car.z), part)
	hook = Vector3(at.x, lerpf(rest.y, on_car.y, part), at.y)

## How high the hook takes a car of this kind.
static func _top(kind: int) -> float:
	return 0.34 if kind in [Stock.FLAT, Stock.OPEN_WAGON, Stock.COAL_CAR] else 0.62

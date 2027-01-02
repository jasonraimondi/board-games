extends RefCounted

## The cranes load and unload the trains that stop below them, and a finger can take their hooks. What hangs on a hook is always a load
## of its wagon, or a toy in the hand of that finger, so that whatever happens to those happens to it.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const Walkers := preload("res://walkers.gd")
## In cells from the middle of the first cell of a crane: its mast, and where its empty hook hangs, with the height.
const MAST := Vector2(1, -1)
const REST := Vector2(2.26, -0.68)
const REST_UP := 0.75
static var TAKES := Scenery.WALKERS.keys().filter(func(kind): return kind not in Scenery.PEOPLE and kind != "shepherd") + Scenery.DRIVERS + Scenery.BOATS

class Crane:
	var at := Vector2.ZERO
	## Of the point below the hook where a thing hangs.
	var up := REST_UP
	## The one that stands below it, or null, how many things it has moved for that one, and the wagons that it has loaded.
	var train: Trains.Train = null
	var jobs := 0
	var loaded := {}
	## What it does now, or nothing: {loads, wagon, id, from, left}. `id` is the thing on the floor that it fetches, `from` the place and
	## height where the hook began, and `left` the seconds.
	var job := {}
	## Whether a finger is on the hook, for how long the hook has rested below it, and how long a train has waited for it.
	var is_led := false
	var rests := 0.0
	var waited := 0.0
	## The seconds until it works by itself again.
	var idle := 0.0

var layout: Layout
var trains: Trains
## By id of its piece.
var all := {}
## By id of a thing that was put down: since when it lies there, and when a crane may take it.
var _lain := {}
var _clock := 0.0
var _known := -1

func _init(on: Layout, with: Trains) -> void:
	layout = on
	trains = with
	trains.wants_wagon = _wants

## A finger has put this thing down.
func lay(id: int, rests := Feel.CRANE_SPARES) -> void:
	_lain[id] = {"since": _clock, "until": _clock + rests}

## A finger has put something on this wagon, which a crane leaves there as long as the train stands below it.
func spare(train: Trains.Train, wagon: int) -> void:
	for crane: Crane in all.values():
		if crane.train == train:
			crane.loaded[wagon] = true

## The crane whose hook, or what hangs there, a finger covers at this place on the floor, or 0. Each hook is for one finger.
func hook_at(at: Vector2) -> int:
	var nearest := Feel.REACH_HOOK
	var found := 0
	for id in all:
		var crane: Crane = all[id]
		for up: float in [crane.up + 0.1, crane.up - 0.25] if _hanging(crane) else [crane.up + 0.1]:
			var distance := (at + Layout.lean * up).distance_to(crane.at)
			if distance < nearest and not crane.is_led:
				nearest = distance
				found = id
	return found

func touch(id: int) -> void:
	all[id].is_led = true
	all[id].rests = 0

## Whether the hook below a finger has been still for a moment.
func has_rested(id: int) -> bool:
	return all.has(id) and all[id].rests >= Feel.HOOK_RESTS

## The finger leads the hook from now on. Returns what hangs there, as a train and the place on it, or nothing.
func hand_over(id: int) -> Array:
	if not all.has(id):
		return []
	var crane: Crane = all[id]
	var load := [crane.train, Vector2i(crane.job.wagon, 0)] if _hanging(crane) else []
	crane.job = {}
	return load

## Leads the hook as far toward this place as it can go, and returns where it is then. `kind` is what hangs there.
func point(id: int, at: Vector2, kind := "") -> Vector2:
	var crane: Crane = all[id]
	at = within(id, at)
	if at.distance_to(crane.at) > 0.02:
		crane.rests = 0
	crane.at = at
	crane.up = Feel.HOOK_UP + (Kinds.tall(kind).y if kind else 0.0)
	return at

## What a hook that a finger leads takes here: [the id of a thing on the floor], [a train, the place on it], or nothing.
func below(id: int, waiting: Array, touched: Array) -> Array:
	var at: Vector2 = all[id].at
	var nearest := Feel.REACH_HOOK
	var found := []
	for thing in layout.pieces:
		if _may_take(thing, waiting) and _place_of(thing).distance_to(at) < nearest:
			nearest = _place_of(thing).distance_to(at)
			found = [thing]
	for train in trains.all:
		if train.speed == 0:
			var cars := trains.cars(train)
			for place in train.loads:
				if train.kind(place.x) == Stock.FLAT and train.loads[place].kind in TAKES and not train.loads[place].has("hangs") and [train, place] not in touched and cars[place.x].origin.distance_to(at) < nearest:
					nearest = cars[place.x].origin.distance_to(at)
					found = [train, place]
	return found

func let_go(id: int, has_led: bool) -> void:
	if all.has(id):
		all[id].is_led = false
		if has_led:
			all[id].idle = Feel.CRANE_IDLES

## Must be called once in every frame. `waiting` has the ids of the pieces below a finger, and `touched` the places on trains whose things
## are, each as [train, place].
func advance(delta: float, waiting := [], touched := []) -> void:
	_clock += delta
	if layout.version != _known:
		_known = layout.version
		_find()
	for id in all:
		var crane: Crane = all[id]
		if crane.train and not _stands_below(crane.train, id):
			_leave(crane)
		for train in trains.all:
			if not crane.train and _stands_below(train, id):
				crane.train = train
		if crane.is_led:
			crane.rests += delta
			_keep(crane, delta)
			continue
		if crane.idle > 0:
			crane.idle -= delta
			if crane.train and _next(id, crane, waiting, touched):
				_keep(crane, delta)
			else:
				_hurry(crane)
		elif crane.train:
			_work(id, crane, delta, waiting, touched)
		if not crane.job:
			_go_to_rest(id, crane, delta)

func _find() -> void:
	for id in all.keys():
		if not layout.pieces.has(id):
			_leave(all[id])
			all.erase(id)
	for id in layout.pieces:
		if layout.pieces[id].kind == "crane" and not all.has(id):
			all[id] = Crane.new()
			all[id].at = _on_piece(id, REST)
	for id in _lain.keys():
		if not layout.pieces.has(id):
			_lain.erase(id)

static func _stands_below(train: Trains.Train, id: int) -> bool:
	return train.stops_for > 0 and train.served == id

func _on_piece(id: int, place: Vector2) -> Vector2:
	return layout.spot(id, 0.5) * place

func mast(id: int) -> Vector2:
	return _on_piece(id, MAST)

## The place nearest to this one that the hook can reach.
func within(id: int, at: Vector2) -> Vector2:
	return mast(id) + (at - mast(id)).limit_length(Feel.CRANE_REACH)

func _reaches(id: int, at: Vector2) -> bool:
	return at.distance_to(mast(id)) < Feel.CRANE_REACH

## The train has gone, or has lost what hangs there.
func _leave(crane: Crane) -> void:
	_drop_job(crane)
	crane.train = null
	crane.jobs = 0
	crane.loaded = {}
	crane.waited = 0

## What hangs on the hook hops onto its wagon.
func _drop_job(crane: Crane) -> void:
	if _hanging(crane):
		var load: Dictionary = crane.train.loads[Vector2i(crane.job.wagon, 0)]
		load.erase("hangs")
		load.jumps = Feel.JUMP_TIME
		load.from = crane.at
	crane.job = {}

func _hanging(crane: Crane) -> bool:
	return not crane.job.is_empty() and crane.train.loads.get(Vector2i(crane.job.wagon, 0), {}).has("hangs")

## The train waits for a finger on the hook, but not for ever.
func _keep(crane: Crane, delta: float) -> void:
	if crane.train and crane.waited < Feel.CRANE_WAITS:
		crane.waited += delta
		crane.train.stops_for = maxf(crane.train.stops_for, Feel.CRANE_LEAVES)

func _hurry(crane: Crane) -> void:
	if crane.train:
		crane.train.stops_for = minf(crane.train.stops_for, Feel.CRANE_LEAVES)

func _go_to_rest(id: int, crane: Crane, delta: float) -> void:
	crane.at = crane.at.move_toward(_on_piece(id, REST), Feel.CRANE_SPEED * delta)
	crane.up = move_toward(crane.up, REST_UP, Feel.CRANE_SPEED * delta)

func _wants(id: int, train: Trains.Train, wagon: int) -> bool:
	if train.kind(wagon) != Stock.FLAT:
		return false
	var place := Vector2i(wagon, 0)
	return train.loads[place].kind in TAKES and not _spots(id).is_empty() if train.loads.has(place) else not _things(id, []).is_empty()

## The ids of what it may take from the floor, and first what has lain there longest.
func _things(id: int, waiting: Array) -> Array:
	var others := all.values().map(func(crane): return crane.job.get("id", 0))
	var found := layout.pieces.keys().filter(func(thing):
		return _may_take(thing, waiting) and thing not in others and _lain.get(thing, {"until": 0.0}).until <= _clock and _reaches(id, _place_of(thing)))
	found.sort_custom(func(one, other): return _lain.get(one, {"since": -1.0}).since < _lain.get(other, {"since": -1.0}).since)
	return found

func _may_take(thing: int, waiting: Array) -> bool:
	return layout.pieces[thing].kind in TAKES and not layout.cars.has(thing) and not layout.boats.has(thing) and thing not in waiting \
		and not (layout.walkers.has(thing) and layout.walkers[thing].jumps > 0)

func _place_of(thing: int) -> Vector2:
	return layout.walkers[thing].at if layout.walkers.has(thing) else Vector2(layout.pieces[thing].cell) + Kinds.middle(layout.pieces[thing].kind, layout.pieces[thing].turn)

## The free floor on which it may put a thing down, and first what is nearest to its mast.
func _spots(id: int) -> Array:
	var from := mast(id)
	var found := []
	for away in ceili(Feel.CRANE_REACH) + 1:
		found.append_array(Layout.ring(Vector2i(from.floor()), away).filter(func(cell): return _reaches(id, _middle(cell)) and _is_bare(cell)))
	found.sort_custom(func(one, other): return _middle(one).distance_to(from) < _middle(other).distance_to(from))
	return found

static func _middle(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)

func _is_bare(cell: Vector2i) -> bool:
	return layout.is_free(cell) and not layout.street_at(cell) and not layout.water_at(cell) and not layout.is_bridged(cell) \
		and not layout.is_crowded(0.5, _middle(cell), _middle(cell)) and not trains.loose.any(func(train): return train.cells.has(cell) or train.decks.has(cell))

func _work(id: int, crane: Crane, delta: float, waiting: Array, touched: Array) -> void:
	if not crane.job and crane.jobs < Feel.CRANE_MOST:
		crane.job = _next(id, crane, waiting, touched)
		crane.jobs += int(not crane.job.is_empty())
	if not crane.job:
		_hurry(crane)
		return
	crane.train.stops_for = maxf(crane.train.stops_for, crane.job.left + Feel.CRANE_LEAVES)
	if crane.job.left > Feel.CRANE_CARRIES:
		_come(id, crane, delta, waiting, touched)
	else:
		_carry(id, crane, delta)

## First it clears the wagons in its reach, and then it loads those that are empty.
func _next(id: int, crane: Crane, waiting: Array, touched: Array) -> Dictionary:
	var train := crane.train
	var cars := trains.cars(train)
	var near := range(1, train.wagons + 1).filter(func(wagon): return train.kind(wagon) == Stock.FLAT and _reaches(id, cars[wagon].origin))
	var job := {"from": Vector3(crane.at.x, crane.up, crane.at.y), "left": Feel.CRANE_COMES + Feel.CRANE_CARRIES}
	for wagon in near:
		var place := Vector2i(wagon, 0)
		if train.loads.has(place) and train.loads[place].kind in TAKES and not crane.loaded.has(wagon) and [train, place] not in touched and _spots(id):
			return job.merged({"loads": false, "wagon": wagon, "id": 0})
	var things := _things(id, waiting)
	for wagon in near:
		if not train.loads.has(Vector2i(wagon, 0)) and things:
			return job.merged({"loads": true, "wagon": wagon, "id": things[0]})
	return {}

## The hook comes down to a thing. Until it is there, the thing stays what it was.
func _come(id: int, crane: Crane, delta: float, waiting: Array, touched: Array) -> void:
	var job := crane.job
	var place := Vector2i(job.wagon, 0)
	var is_there: bool = layout.pieces.has(job.id) and job.id not in waiting and _reaches(id, _place_of(job.id)) if job.loads else crane.train.loads.has(place) and [crane.train, place] not in touched
	if not is_there:
		crane.job = {}
		return
	if layout.walkers.has(job.id):
		Walkers.halt(layout.walkers[job.id], Feel.CRANE_COMES)
	job.left = maxf(job.left - delta, Feel.CRANE_CARRIES)
	_swing(crane, _above(_place_of(job.id), layout.pieces[job.id].kind) if job.loads else _above_wagon(crane), 1 - (job.left - Feel.CRANE_CARRIES) / Feel.CRANE_COMES, 0)
	if job.left > Feel.CRANE_CARRIES:
		return
	job.from = Vector3(crane.at.x, crane.up, crane.at.y)
	if not job.loads:
		crane.train.loads[place].hangs = job.from
	elif trains.put_on(crane.train, place, {"kind": layout.pieces[job.id].kind, "hangs": job.from}):
		if layout.walkers.has(job.id):
			layout.leave(job.id)
		else:
			layout.take(job.id)
		job.id = 0
		crane.loaded[job.wagon] = true
	else:
		crane.job = {}

func _carry(id: int, crane: Crane, delta: float) -> void:
	var job := crane.job
	var place := Vector2i(job.wagon, 0)
	var spots := [] if job.loads else _spots(id)
	if not _hanging(crane):
		crane.job = {}
		return
	if not job.loads and spots.is_empty():
		_drop_job(crane)
		return
	# It keeps to its place on the floor as long as that is free.
	if spots and job.get("to") not in spots:
		job.to = spots[0]
	job.left = maxf(0, job.left - delta)
	var load: Dictionary = crane.train.loads[place]
	_swing(crane, _above_wagon(crane) if job.loads else _above(_middle(job.to), load.kind), 1 - job.left / Feel.CRANE_CARRIES, Feel.CRANE_LIFTS)
	load.hangs = Vector3(crane.at.x, crane.up, crane.at.y)
	if job.left > 0:
		return
	load.erase("hangs")
	if not job.loads:
		trains.take_off(crane.train, place)
		lay(layout.lay({"kind": load.kind, "cell": job.to, "turn": 0}), Feel.CRANE_RESTS)
	crane.job = {}

func _above(at: Vector2, kind: String) -> Vector3:
	return Vector3(at.x, Kinds.tall(kind).y, at.y)

func _above_wagon(crane: Crane) -> Vector3:
	var wagon: int = crane.job.wagon
	var heights := trains.heights(crane.train)[wagon]
	var kind: String = crane.train.loads[Vector2i(wagon, 0)].kind if crane.train.loads.has(Vector2i(wagon, 0)) else layout.pieces[crane.job.id].kind
	return _above(trains.cars(crane.train)[wagon].origin, kind) + Vector3(0, (heights.x + heights.y) / 2 + Stock.LOAD_PLACE.y, 0)

func _swing(crane: Crane, to: Vector3, part: float, lifts: float) -> void:
	var place: Vector3 = crane.job.from.lerp(to, smoothstep(0, 1, part))
	crane.at = Vector2(place.x, place.z)
	crane.up = place.y + 4 * part * (1 - part) * lifts

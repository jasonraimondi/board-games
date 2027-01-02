extends RefCounted

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")

const MOST := 8
## By number of the color, its name in a file.
const COLORS := ["red", "blue", "green", "purple", "orange", "pink", "turquoise", "gray"]
## By number of the step of its lever, its name in a file.
const STEPS := ["stop", "slow", "normal", "fast"]
const CAR := 0.82
## The middle of the engine and of each wagon, from the front of the train.
const CARS := [0.41, 1.35, 2.29, 3.23, 4.17, 5.11, 6.05, 6.99, 7.93, 8.87, 9.81, 10.75, 11.69, 12.63, 13.57, 14.51]
const MOST_WAGONS := 15
const AXLE := 0.25
## What touches another car.
const CAR_SIZE := Vector2(CAR, 0.34)

## What a train finds in a way beyond a switch that alternates: no room for all of it, a train that comes toward it but is still far
## away, room until it must wait behind one that stands, or none of these.
enum { BLOCKED, MEETS, HAS_ROOM, CLEAR }

class Train:
	## The pieces under the train, from the engine back. Each is Vector2i(id, way), as Layout.next gives it.
	var track: Array[Vector2i] = []
	## By id of a piece under it, the way in which it came onto it, 1 or -1. It has nothing for those on which it was put.
	var came := {}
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
	## The seconds that are left at a station, in a shed or below a crane, or 0 if it does not stand there.
	var stops_for := 0.0
	## The station, shed or crane at which it has stopped already, or 0.
	var served := 0
	## On the way to its place below a crane: {id, left}, the piece and how far it still goes.
	var due := {}
	## It stands, or brakes, behind a train that makes a stop, or behind another one in this line.
	var is_in_line := false
	var waits := 0.0
	## While it waits: the train in its way, if any, and whether it waits for that one at a switch that alternates.
	var held_by: Train = null
	var is_at_switch := false
	## How long it has waited there, and when it last went back for another train, as a number that grows with each time.
	var waited := 0.0
	var gave_way := 0
	## By id of a piece that it has claimed ahead, the way in which it will go over it.
	var ahead := {}
	var color := 0
	var wagons := 2
	## As numbered in Stock.
	var engine := Stock.STEAM
	## The kinds of all its wagons, or empty while they are the usual ones behind this engine.
	var kinds: Array[int] = []
	## By place, as Vector2i(wagon, seat) with seat 0 where there is only one, what rides there: its `kind`, whether it `rides` because it got on by itself, and for the picture the seconds
	## until its hop ends in `jumps` and where that began in `from`. On an open wagon `walks` has the seconds that are left from the door to the
	## seat, and for someone who gets off `leaves` has the place on the floor to which that one goes. What hangs on the hook of a crane
	## has that place in `hangs`, with the height.
	var loads := {}
	## The doors of its open wagons that are not shut, by wagon and side, as Vector2i(wagon, 1 or -1) with 1 on its right: how far each is
	## `open`, from 0 to 1, and for how many seconds more it `stays` so.
	var doors := {}
	## The step of the lever at which it goes, or went before it stopped.
	var pace := 2
	## Only for a loose train: where its cars stand, and the cells of the track that it stood on.
	var stands: Array[Transform2D] = []
	var cells := {}
	## The cells where it stood on the deck of a bridge.
	var decks := {}
	## Only after a crash: the seconds until it lies still, and where its cars were and how high.
	var tumbles := 0.0
	## How far it has driven, less after it went back, for the picture alone.
	var gone := 0.0
	var fell_from: Array[Transform2D] = []
	## Whether it fell in a crash, and not because someone took its track. Then `spilled` has, by its place on the wagons, each thing that
	## fell onto the floor, as set_down() gives it.
	var has_crashed := false
	var spilled := {}
	var fell_heights: Array[Vector2] = []

	## The kind of its engine, which is car 0, or of a wagon.
	func kind(car: int) -> int:
		if car == 0:
			return engine
		return kinds[car - 1] if kinds else Stock.usual(engine, car - 1)

	## The way that it goes, or will go once it has braked.
	func heads() -> int:
		return -way if turns else way

	## Its wagons without the caboose, which is always the last one.
	func ordinary() -> int:
		return wagons - int(wagons > 0 and Stock.is_caboose(kind(wagons)))

	## The places on this wagon where something rides, from the back.
	func places_on(wagon: int) -> Array[Vector2i]:
		var found: Array[Vector2i] = []
		for seat in range(Stock.seats(kind(wagon)) - 1, -1, -1):
			if loads.has(Vector2i(wagon, seat)):
				found.append(Vector2i(wagon, seat))
		return found

	func length() -> float:
		return CARS[wagons] + CAR / 2

	## Where its lever stands. A tap that stops the train moves it too.
	func step() -> int:
		return pace if goes else 0

	func set_step(to: int) -> void:
		goes = to > 0
		if goes:
			pace = to

var layout: Layout
var all: Array[Train] = []
## Trains that lost the track below them or crashed. They stand still, and no other train may pass through them.
var loose: Array[Train] = []
## Trains drive on until they touch, and then fall off the track. Otherwise they wait for each other.
var crashes := false
## Changes with every crash.
var crashes_version := 0
var _times_given := 0
## The version of the layout for which no loose train is inside a castle that someone put over it.
var _cleared_for := -1
## The one that the rescue train has just put back. It stands still until the track around it is open again.
var held: Train = null
## Whether a crane wants this wagon of a train below its hook.
var wants_wagon := func(_crane: int, _train: Train, _wagon: int) -> bool: return false
## Gives the part of the floor that is seen, empty if all of it is, and the places on it that something on the screen covers.
var seen_floor := func() -> Array: return [Rect2(), []]

func _init(on: Layout) -> void:
	layout = on
	layout.loose_trains = loose

func clear() -> void:
	all.map(_forget_wait)
	all.clear()
	loose.clear()
	held = null
	layout.busy.clear()
	layout.guarded.clear()

## Where a train that is dropped here would stand, or null. It has the engine, the wagons and the pace of the other one.
func landing(at: Vector2, like := Train.new()) -> Train:
	var nearest := Feel.REACH_TRACK
	var best := Vector2i.ZERO
	var along := 0.0
	var covered := layout.raised_at(at)
	for id in [covered] if covered and layout.pieces[covered].kind in Kinds.CLIMBS else _pieces_near(at):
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
	return null if best == Vector2i.ZERO else landing_on(best, along, like)

## The same with its middle at this place of a piece, which is given with the way on it.
func landing_on(entry: Vector2i, along: float, like: Train) -> Train:
	var train := Train.new()
	train.wagons = like.wagons
	train.pace = like.pace
	train.engine = like.engine
	train.kinds = like.kinds.duplicate()
	train.loads = like.loads.duplicate()
	train.track = [entry]
	# In the middle of a turntable, a train stands completely on the deck.
	train.at = layout.length(entry.x) / 2 if layout.pieces[entry.x].kind == "turntable" else along
	_extend_back(train)
	_forward(train, train.length() / 2 + maxf(0, train.length() / 2 - _covered(train)))
	return train if _has_room(train) else null

## Whether the track under a train is long enough for it, and free of others and of its own other end. `own` is the train itself if it
## stands there already.
func _has_room(train: Train, own: Train = null) -> bool:
	return _covered(train) >= train.length() - 0.001 and not train.track.any(func(entry): return _is_taken(entry.x, own)) \
		and not range(train.track.size()).any(func(i): return _meets_itself(train, train.track[i], train.track.slice(i + 1)))

func add(train: Train) -> void:
	train.came.clear()
	all.append(train)
	_claim(train)

## Whether the pieces under a train from a file lie in one line and are long enough for it.
func is_on_track(train: Train) -> bool:
	for i in range(1, train.track.size()):
		# Not by the way that a switch is set, because another train on it can have set it since.
		if layout.far_joint(train.track[i]) != Kinds.opposite(_near(train.track[i - 1])):
			return false
	return train.at >= 0 and train.at <= _length(train.track[0]) + 0.001 and _covered(train) >= train.length() - 0.01

func remove(train: Train) -> void:
	all.erase(train)
	loose.erase(train)
	train.way = train.heads()
	train.turns = false
	train.ahead.clear()
	end_stop(train)
	train.served = 0
	train.due = {}
	train.doors.clear()
	for load in train.loads.values():
		for what in ["jumps", "from", "walks", "leaves", "hangs"]:
			load.erase(what)
	_forget_wait(train)
	# One that waited for this train goes on, and does not keep it in memory.
	for other in all:
		if other.held_by == train:
			other.waits = 0
			_forget_wait(other)
	_let_go(train)
	if crashes:
		_claim_anew()

func end_stop(train: Train) -> void:
	train.stops_for = 0
	# Another one can sleep in the shed in which this one is parked.
	if not sleeper_in(train.served):
		layout.guarded.erase(train.served)

func is_asleep(train: Train) -> bool:
	return train.stops_for > 0 and layout.pieces[train.served].kind == "shed"

## The one that sleeps in this shed, or null.
func sleeper_in(id: int) -> Train:
	for train in all:
		if train.served == id and is_asleep(train):
			return train
	return null

## The train goes back the way it came, with the wagons ahead or with the engine ahead again. No car turns around.
func reverse(train: Train) -> void:
	train.turns = not train.turns
	_turn_if_still(train)

## The pieces under the train with one more wagon at its end, or nothing if there is no room for one.
func _longer(train: Train) -> Array[Vector2i]:
	if train not in all or train == held or train.wagons == MOST_WAGONS or layout.moves.has(train.track[0].x):
		return []
	var longer := Train.new()
	longer.track = train.track.duplicate()
	longer.at = train.at
	longer.wagons = train.wagons + 1
	_extend_back(longer)
	var beyond := layout.next(_near(longer.track.back())).x
	var is_close := beyond > 0 and _covered(longer) - longer.length() < _keep_off(_near(longer.track.back())) and _is_taken(beyond, train)
	if is_close or not _has_room(longer, train):
		return []
	return longer.track

func has_room_for_wagon(train: Train) -> bool:
	return not _longer(train).is_empty()

## Hangs one more on, before the caboose. It is like the last one if someone chose that.
func add_wagon(train: Train) -> void:
	var before := train.ordinary()
	var has_caboose := before < train.wagons
	var is_chosen := before > 0 and not train.kinds.is_empty() and not (has_caboose and has_usual_wagons(train))
	var kind := train.kind(before) if is_chosen else Stock.usual(train.engine, before)
	if _lengthen(train) and train.kinds:
		train.kinds.insert(before, kind)

## The track below one more wagon is the train's from now on. Returns false if there is no room for it.
func _lengthen(train: Train) -> bool:
	var track := _longer(train)
	if not track:
		return false
	for entry in track.slice(train.track.size()):
		train.came[entry.x] = -1
	train.track = track
	train.wagons += 1
	_claim_track(train)
	return true

## The caboose goes only when nothing else is left.
func take_wagon(train: Train) -> void:
	if train.wagons:
		_unhook(train, maxi(1, train.ordinary()))

func _unhook(train: Train, wagon: int) -> void:
	set_down(train, [wagon])
	train.wagons -= 1
	if train.kinds:
		train.kinds.remove_at(wagon - 1)
	# The file of such a train names all its wagons, also those that nobody chose.
	if train.engine == Stock.WESTERN and train.ordinary() == train.wagons and has_usual_wagons(train):
		train.kinds.clear()
	_leave_behind(train)
	# Anybody can lift that piece from now on.
	if not _is_under(train, train.served):
		end_stop(train)
	if train.due and not _is_under(train, train.due.id):
		train.due = {}

## The last wagon before the caboose becomes one of the next kind. From then on, a new wagon is like that one.
func change_wagon(train: Train) -> void:
	var wagon := train.ordinary()
	if wagon:
		set_down(train, [wagon])
		_name_kinds(train)
		train.kinds[wagon - 1] = Stock.next_wagon(train.kinds[wagon - 1])

## The train gets a caboose, then the next kind of it, and after the last one it has none again.
func change_caboose(train: Train) -> void:
	var place := train.ordinary() + 1
	var has_caboose := place == train.wagons
	var next := Stock.next_caboose(train.kind(place) if has_caboose else Stock.NO_CABOOSE)
	if next == Stock.NO_CABOOSE:
		_unhook(train, place)
		if has_usual_wagons(train):
			train.kinds.clear()
	elif has_caboose or _lengthen(train):
		_name_kinds(train)
		train.kinds.resize(place)
		train.kinds[-1] = next

func has_usual_wagons(train: Train) -> bool:
	return range(train.ordinary()).all(func(i): return train.kind(i + 1) == Stock.usual(train.engine, i))

func _name_kinds(train: Train) -> void:
	if not train.kinds:
		train.kinds.assign(range(train.wagons).map(func(i): return train.kind(i + 1)))

func _turn_if_still(train: Train) -> void:
	if train.turns and train.speed == 0:
		train.way = -train.way
		train.turns = false
		train.waits = 0
		_forget_wait(train)
		if is_asleep(train):
			_guard(train)

## Another train may come into its shed only from behind, where the line stops it.
func _guard(train: Train) -> void:
	layout.guarded[train.served] = signi(_way_on(train, train.served).y)

func _forget_wait(train: Train) -> void:
	train.held_by = null
	train.is_at_switch = false
	train.is_in_line = false
	train.waited = 0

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

## Returns whether there is such a place and it takes the thing, which is given by its kind. It may not be anywhere else then.
func put_on(train: Train, place: Vector2i, thing: Dictionary) -> bool:
	if place not in free_places(train, thing.kind):
		return false
	train.loads[place] = thing
	return true

## Where this kind of thing could ride, from the front of the train.
func free_places(train: Train, kind: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for wagon in range(1, train.wagons + 1):
		if Stock.takes(train.kind(wagon), kind):
			for seat in Stock.seats(train.kind(wagon)):
				if not train.loads.has(Vector2i(wagon, seat)):
					found.append(Vector2i(wagon, seat))
	return found

## Returns the thing that rode at this place. Whoever takes it must put it somewhere.
func take_off(train: Train, place: Vector2i) -> Dictionary:
	var thing: Dictionary = train.loads[place]
	train.loads.erase(place)
	return thing

## Puts all that rides on these wagons onto the floor, near the places of the cars. Returns by place the `id`, `cell` and `turn` of each,
## without those who rode by themselves.
func set_down(train: Train, wagons := range(1, train.wagons + 1), places := cars(train)) -> Dictionary:
	var laid := {}
	for place in train.loads.keys():
		if place.x in wagons:
			var load := take_off(train, place)
			var id := lay_near(load.kind, places[place.x])
			if not load.get("rides", false):
				laid[place] = {"id": id, "cell": layout.pieces[id].cell, "turn": layout.pieces[id].turn}
	for door in train.doors.keys():
		if door.x in wagons:
			train.doors.erase(door)
	return laid

## Puts a small thing onto the free floor that is nearest to this place, and returns its id.
func lay_near(kind: String, at: Transform2D) -> int:
	var cell := floor_near(at.origin)
	var id := layout.lay({"kind": kind, "cell": cell, "turn": posmod(roundi(at.get_rotation() / (PI / 2)), 4)})
	if layout.walkers.has(id):
		layout.walkers[id].from = at.origin
		layout.walkers[id].jumps = Feel.JUMP_TIME
	return id

## The nearest free cell, and rather one that is seen. `taken` has cells that are free but may not be used.
func floor_near(from: Vector2, taken := {}) -> Vector2i:
	taken = taken.duplicate()
	for train in loose:
		taken.merge(train.cells)
		taken.merge(train.decks)
	var seen: Array = seen_floor.call()
	var cell := _nearest_room(from, taken, {}, seen[1], seen[0])
	return cell if cell != Vector2i.MAX else _nearest_room(from, taken, {}, [], Rect2())

## The free place here on which a finger can put this kind of thing, as [train, place], or nothing. `at` is as in train_at().
func place_at(at: Vector2, kind: String) -> Array:
	var nearest := Feel.REACH_WAGON
	var found := []
	for train in all + loose:
		var empty := free_places(train, kind).filter(func(place): return Stock.is_open(train.kind(place.x)))
		if train.tumbles > 0 or empty.is_empty():
			continue
		var places := cars(train)
		var ups := heights(train)
		for place in empty:
			var distance := (at + Layout.lean * (ups[place.x].x + ups[place.x].y) / 2).distance_to(places[place.x].origin)
			if distance < nearest:
				nearest = distance
				found = [train, place]
	return found

## The place on this train whose thing a finger takes here, or Vector2i.ZERO.
func loaded_at(at: Vector2, train: Train) -> Vector2i:
	var places := cars(train)
	var ups := heights(train)
	var away := func(car: int) -> float: return (at + Layout.lean * (ups[car].x + ups[car].y) / 2).distance_to(places[car].origin)
	var nearest: int = range(places.size()).reduce(func(car, other): return other if away.call(other) < away.call(car) else car)
	var beside := func(place: Vector2i) -> float:
		var below := ups[place.x]
		var person := Vector2(Stock.seat(train.kind(place.x), place.y), Stock.Bodies.SITTER_FACE).rotated(atan2(below.x - below.y, 2 * AXLE))
		return (at + Layout.lean * ((below.x + below.y) / 2 + person.y - Shapes.CAR_MIDDLE)).distance_to(places[place.x] * Vector2(person.x, 0))
	# On the ramp of a bridge, someone can be seen before the next car.
	var near := train.loads.keys().filter(func(place): return Stock.is_open(train.kind(place.x)) and (place.x == nearest or beside.call(place) < Feel.REACH_SEAT))
	return near.reduce(func(best, other): return other if beside.call(other) < beside.call(best) else best) if near else Vector2i.ZERO

## Must be called before a piece is lifted. A train that has only claimed the piece finds the end of its track there. A train that
## falls from a bridge onto another one goes back into its drawer.
func free_piece(id: int) -> void:
	for train in _trains_on(id):
		# Nothing would hold up those who stand on the mountain.
		if layout.pieces[id].kind == "castle" or train.track.any(func(entry): return layout.has_loose_train(entry.x)):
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
		if layout.has_loose_train(under) or stands_on(under):
			for other in loose.filter(func(other): return other.decks.has(layout.pieces[under].cell)):
				set_down(other)
				loose.erase(other)

func stands_on(id: int) -> bool:
	return not _trains_on(id).is_empty()

func _trains_on(id: int) -> Array[Train]:
	return all.filter(func(train): return train.track.any(func(entry): return entry.x == id))

## `at` is the place that the finger points at on the height of a train on the floor. A deck hides the trains below it.
func train_at(at: Vector2) -> Train:
	var nearest := Feel.REACH_TRAIN
	var found: Train = null
	var floor := at - Layout.lean * Shapes.CAR_MIDDLE
	var deck := Vector2i((floor + Layout.lean * (Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT)).floor())
	var castle := layout.castle_over(floor)
	var is_on_deck := layout.is_bridged(deck) and layout.raised_at(floor) == layout.owner_of(deck)
	for train in all + loose:
		var cars := cars(train)
		var ups := heights(train)
		for i in cars.size():
			var up := (ups[i].x + ups[i].y) / 2
			var distance := (at + Layout.lean * up).distance_to(cars[i].origin)
			if distance <= nearest and (up > 0 or not is_on_deck) and up > castle - Shapes.CAR_MIDDLE - Kinds.TRACK_HEIGHT:
				nearest = distance
				found = train
	return found

## How high the track lies below the front and the back axle of each car.
func heights(train: Train) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var is_flat := train.decks.is_empty() and not train.track.any(func(entry): return layout.pieces.has(entry.x) and layout.pieces[entry.x].kind in Kinds.CLIMBS)
	var axles := [] if is_flat or train.stands else _axles(train)
	for i in train.wagons + 1:
		if is_flat:
			found.append(Vector2.ZERO)
		elif train.stands:
			var axle := train.stands[i].x * AXLE
			found.append(Vector2(_height_at(train, train.stands[i].origin + axle), _height_at(train, train.stands[i].origin - axle)))
		else:
			found.append(Vector2(_height(axles[i * 2]), _height(axles[i * 2 + 1])))
	return found

func _height(on: Array) -> float:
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
	var axles := _axles(train)
	for i in train.wagons + 1:
		var front := _spot(axles[i * 2])
		var back := _spot(axles[i * 2 + 1])
		found.append(Transform2D((front - back).angle(), (front + back) / 2))
	var id := train.track[0].x
	if layout.moves.has(id):
		var middle := Vector2(layout.pieces[id].cell) + Kinds.middle("turntable", layout.pieces[id].turn)
		var back := Transform2D(-layout.left_to_move(id) * PI / 2, middle) * Transform2D(0, -middle)
		for i in found.size():
			found[i] = back * found[i]
	return found

func advance(delta: float) -> void:
	if _cleared_for != layout.version:
		_cleared_for = layout.version
		_throw_off(loose.filter(_is_in_mountain))
	for train in loose:
		train.tumbles = maxf(0, train.tumbles - delta)
	for train in all + loose:
		for load in train.loads.values():
			load.jumps = maxf(0, load.get("jumps", 0.0) - delta)
			if load.jumps == 0 and (load.has("walks") or load.has("leaves")):
				load.walks = move_toward(load.get("walks", 0.0), Feel.RIDER_WALKS if load.has("leaves") else 0.0, delta)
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
		if train.speed > 0:
			train.doors.clear()
		if not crashes:
			_claim(train)
	if crashes:
		var crashed := _touching()
		_throw_off(crashed)
		for train in crashed:
			train.has_crashed = true
		_claim_anew()

## A train that drives onto the deck stops on it, turns with it and drives on. One that stands on it only in part goes onto it first.
## Below one that is longer than the deck, it turns only once the train has driven off.
func _turn_table(id: int) -> void:
	if layout.moves.has(id) or layout.is_barred(id):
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
		elif not train.goes and train.length() > layout.length(id):
			layout.wishes.erase(id)
		elif not train.goes and _head(train).x != id:
			train.way = -train.way
			train.waits = 0

func _move_drawbridge(id: int) -> void:
	if layout.sailed.has(id):
		return
	if not layout.is_in_use(id):
		_start_move(id)
	elif not layout.busy.has(id) or not layout.busy[id].goes:
		layout.wishes.erase(id)

func _start_move(id: int) -> void:
	layout.wishes.erase(id)
	layout.start_move(id)

func _is_in_mountain(train: Train) -> bool:
	return train.cells.keys().any(func(cell):
		var id := layout.owner_of(cell)
		return layout.pieces.has(id) and layout.pieces[id].kind == "castle")

func _touching() -> Array[Train]:
	var found: Array[Train] = []
	var near := all + loose
	var places := near.map(cars)
	var around := places.map(_around)
	for i in all.size():
		for j in range(i + 1, near.size()):
			var shared: Rect2 = around[i].intersection(around[j])
			if shared.has_area():
				var some: Array = range(places[i].size()).filter(func(car): return shared.has_point(places[i][car].origin))
				var others: Array = range(places[j].size()).filter(func(car): return shared.has_point(places[j][car].origin))
				if _touch(near[i], places[i], some, near[j], places[j], others):
					for train in [near[i], near[j]]:
						if train not in found:
							found.append(train)
	return found

## A box around all cars, so large that a car of another train that touches one of them has its middle in it.
static func _around(cars: Array[Transform2D]) -> Rect2:
	var found := Rect2(cars[0].origin, Vector2.ZERO)
	for car in cars:
		found = found.expand(car.origin)
	return found.grow(CAR_SIZE.length())

## `some_cars` and `other_cars` are the numbers of the cars that may touch.
func _touch(train: Train, some: Array[Transform2D], some_cars: Array, other: Train, others: Array[Transform2D], other_cars: Array) -> bool:
	for i in some_cars:
		for j in other_cars:
			if some[i].origin.distance_squared_to(others[j].origin) < CAR_SIZE.length_squared() and Geometry2D.intersect_polygons(_outline(some[i]), _outline(others[j])):
				# One can be on a bridge and the other below it.
				if absf(heights(train)[i].x - heights(other)[j].x) < Kinds.BRIDGE_HEIGHT / 2:
					return true
	return false

static func _outline(car: Transform2D) -> PackedVector2Array:
	return car * PackedVector2Array([-CAR_SIZE / 2, CAR_SIZE * Vector2(0.5, -0.5), CAR_SIZE / 2, CAR_SIZE * Vector2(-0.5, 0.5)])

## Off the track or out of the way, onto free floor beside it, and further from it if one of them was fast.
func _throw_off(trains: Array[Train]) -> void:
	if trains.is_empty():
		return
	crashes_version += 1
	var far: float = maxf(0, trains.map(func(train): return train.speed).max() - Feel.CRUISE) * Feel.THROW
	for train in trains:
		train.fell_heights = heights(train)
		train.fell_from = cars(train)
		train.tumbles = Feel.TUMBLE_TIME
		remove(train)
	var taken := {}
	for train in loose:
		taken.merge(train.cells)
		taken.merge(train.decks)
	var seen: Array = seen_floor.call()
	var known := [{}, {}]
	for train in trains:
		train.stands = []
		train.cells = {}
		train.decks = {}
		train.track.clear()
		train.goes = false
		train.speed = 0
		train.waits = 0
		for car in train.fell_from:
			var from: Vector2 = car.origin + car.y * far * [-1, 1].pick_random()
			var cell := _nearest_room(from, taken, known[0], seen[1], seen[0])
			if cell == Vector2i.MAX:
				cell = _nearest_room(from, taken, known[1], seen[1], Rect2())
			train.stands.append(Transform2D(car.get_rotation() + randf_range(-1, 1) * Feel.TUMBLE_TURN, Vector2(cell) + Vector2(0.5, 0.5)))
			train.cells[cell] = true
			taken[cell] = true
		loose.append(train)
	for train in trains:
		train.spilled.merge(set_down(train, range(1, train.wagons + 1), train.fell_from), true)

## The free cell for a car that falls here, or Vector2i.MAX if none is seen nearby. A car fits into a cell whichever way it is turned.
## `known` keeps for the next car which cells are free.
func _nearest_room(from: Vector2, taken: Dictionary, known: Dictionary, covered: Array, seen: Rect2) -> Vector2i:
	var is_free := func(cell: Vector2i) -> bool:
		if not known.has(cell):
			var place := Rect2(cell, Vector2.ONE)
			known[cell] = layout.is_free(cell) and not layout.water_at(cell) and not layout.is_bridged(cell) and not layout.raised_at(place.get_center()) \
				and not layout.is_crowded(CAR / 2, place.get_center(), place.get_center()) \
				and (not seen.has_area() or seen.encloses(place)) and not covered.any(func(cover): return cover.intersects(place))
		return known[cell] and not taken.has(cell)
	var found := Vector2i.MAX
	var nearest := INF
	var reach := float(Feel.REACH_SEEN) if seen.has_area() else INF
	var away := 0
	while away <= reach and away - 0.5 < nearest:
		for cell in Layout.ring(Vector2i(from.floor()), away):
			var distance := from.distance_to(Vector2(cell) + Vector2(0.5, 0.5))
			if distance < nearest and is_free.call(cell):
				nearest = distance
				found = cell
		away += 1
	return found

func _drive(train: Train, delta: float) -> void:
	if train == held or layout.moves.has(train.track[0].x):
		return
	var head := _head(train).x
	# One that is turned round during its stop still stands at that platform.
	if train.served != head and train.stops_for == 0:
		train.served = 0
	if not train.goes:
		end_stop(train)
		train.is_in_line = false
		# One that is parked at a platform leaves at once when someone starts it.
		if train.speed == 0 and _has_platform(head):
			train.served = head
	if train.stops_for > 0:
		train.stops_for = maxf(0, train.stops_for - delta)
		if train.stops_for > 0:
			return
		end_stop(train)
	# One that was stopped does not turn round by itself.
	if train.waits > 0 and (not train.goes or train.is_at_gate and not layout.is_closed(layout.next(_joint_ahead(train)))):
		train.waits = 0
	if train.waits > 0:
		var looks := floori(train.waits / Feel.SWITCH_LOOKS)
		train.waits -= delta
		train.waited += delta
		if train.is_at_switch and floori(train.waits / Feel.SWITCH_LOOKS) != looks and _room(train, _look_ahead(train)) > 0.001:
			train.waits = 0
		elif train.waits <= 0 and _goes_back(train):
			train.way = -train.way
			if train.held_by:
				_times_given += 1
				train.gave_way = _times_given
			_forget_wait(train)
		return
	_come_to_crane(train, head)
	var to_middle := _to_middle_of_table(train)
	var drives := (train.goes or to_middle < INF) and not train.turns
	var goal: float = Feel.SPEEDS[train.pace] if drives else 0.0
	if _is_washed(train):
		goal = minf(goal, Feel.WASH_SPEED)
	train.speed = move_toward(train.speed, goal, delta * (Feel.SPEED_UP if goal > train.speed else Feel.BRAKE))
	_turn_if_still(train)
	if train.speed == 0:
		return
	var way := _look_ahead(train)
	var to_line := INF
	if crashes:
		var line := _line_ahead(train)
		if line.by and line.room < way.room:
			to_line = line.room
			way.end = Vector2i.ZERO
			way.by = line.by
	train.is_at_gate = layout.is_closed(way.end)
	var to_platform := _to_platform(train)
	# The front can come onto a switch in this step, before the train claims it.
	if not crashes and to_platform == INF and way.pieces and not _is_under(train, way.pieces[0].x):
		layout.set_way(way.pieces[0])
	var room := minf(_room(train, way) if to_platform == INF else to_platform, minf(train.due.get("left", INF), minf(to_middle, to_line)))
	train.speed = minf(train.speed, sqrt(2 * Feel.BRAKE * room) + Feel.CREEP)
	var step := minf(room, train.speed * delta)
	train.gone += step * train.way
	if train.due:
		train.due.left -= step
	if train.way > 0:
		_forward(train, step)
	else:
		_backward(train, step)
	# Rounding can leave a tiny step to one that stands, and it would never lose its patience.
	if step > 0.0001:
		_forget_wait(train)
		if to_line < INF:
			train.held_by = way.by
			train.is_in_line = true
	if room - step < 0.0001:
		train.speed = 0
		if to_platform - step < 0.0001:
			_forget_wait(train)
			train.stops_for = _stop_time(head)
			train.served = head
			if is_asleep(train):
				_guard(train)
		elif train.due:
			# Also where the way ends before the wagon is there.
			_forget_wait(train)
			train.stops_for = Feel.STATION_STOP
			train.served = train.due.id
			train.due = {}
		elif to_middle == INF and not _is_left_free(way.end.x):
			train.held_by = way.by if way.by or not way.end.x else _taker(way.end.x, train)
			train.is_at_switch = not crashes and train.held_by != null and _is_at_switch(train, way.end.x)
			train.is_in_line = not train.is_at_gate and not train.is_at_switch and _time_in_line(train) < INF
			if not train.is_in_line:
				train.waits = Feel.WAIT_AT_GATE if train.is_at_gate else Feel.WAIT_FOR_TRAIN if way.end.x or way.by else Feel.TURN_BACK_AFTER
		_turn_if_still(train)

func _has_platform(id: int) -> bool:
	return layout.pieces[id].kind in ["station", "shed"]

func _stop_time(id: int) -> float:
	return Feel.SHED_SLEEP if layout.pieces[id].kind == "shed" else Feel.STATION_STOP

func _is_washed(train: Train) -> bool:
	return train.track.any(func(entry): return layout.pieces[entry.x].kind == "wash")

## How far a train still goes until its end has left the last wash below it.
func _slow_for(train: Train) -> float:
	var under := train.track.duplicate()
	if train.way < 0:
		under.reverse()
	var found := 0.0
	var ahead := _to_joint(train)
	for entry in under:
		if layout.pieces[entry.x].kind == "wash":
			found = maxf(found, ahead + train.length())
		ahead -= _length(entry)
	return found

## The seconds that a train gains because it comes into a wash faster than it may drive there, and brakes only then.
static func _gain_by_braking(speed: float) -> float:
	return pow(maxf(0, speed - Feel.WASH_SPEED), 2) / (2 * Feel.BRAKE * Feel.WASH_SPEED)

## Once for each crane that its front comes to, it chooses the first of its wagons that is wanted below the hook.
func _come_to_crane(train: Train, head: int) -> void:
	if not train.goes or train.turns:
		train.due = {}
		return
	if train.due or train.served == head or layout.pieces[head].kind != "crane":
		return
	train.served = head
	var to_hook := _to_joint(train) - layout.length(head) / 2
	for i in train.wagons:
		var wagon := i + 1 if train.way > 0 else train.wagons - i
		var left: float = to_hook + (CARS[wagon] if train.way > 0 else train.length() - CARS[wagon])
		if left >= 0 and wants_wagon.call(head, train, wagon):
			train.due = {"id": head, "left": left}
			return

## How far a train still goes until it stops at the platform below its front, or INF if it does not stop there. A short train stands in
## the middle.
func _to_platform(train: Train) -> float:
	var id := _head(train).x
	if not train.goes or train.turns or train.served == id or not _has_platform(id):
		return INF
	return maxf(0, _to_joint(train) - maxf(Feel.PLATFORM_END, (layout.length(id) - train.length()) / 2))

## The seconds until the train at the front of a line leaves its station, for one that waits in this line, and otherwise INF.
func _time_in_line(train: Train) -> float:
	var line: Array[Train] = [train]
	var other := train.held_by
	while other and other.goes and other not in line and not _comes_toward(other, line.back()):
		if other.stops_for > 0:
			return other.stops_for
		# One that stands without a wait has the train before it just driving off.
		if other.speed > 0 and (crashes or line.size() > 1) or other.speed == 0 and other.waits <= 0 and not other.is_in_line:
			return 0.0
		if not other.is_in_line:
			break
		line.append(other)
		other = other.held_by
	return INF

func _comes_toward(other: Train, train: Train) -> bool:
	var entry := layout.next(_joint_ahead(train))
	var over := _way_on(other, entry.x)
	return over != Vector2i.ZERO and layout.far_joint(over) == layout.far_joint(_back(entry))

## With crashes on, the train ahead on the same way that is at a station, in a shed, below a crane, in a wash or in a line there, and how far this one may go behind it.
## Nothing else makes one wait then.
func _line_ahead(train: Train) -> Dictionary:
	var found := {"room": INF, "by": null}
	var others := all.filter(func(other): return other != train and (other.is_in_line or other.track.any(func(entry): return layout.pieces[entry.x].kind in Kinds.HOLDS_UP)))
	if others.is_empty():
		return found
	var entry := _head(train) if train.way > 0 else _back(_head(train))
	var joint := layout.far_joint(entry)
	var room := _to_joint(train)
	for other in others:
		var end := _way_of_tail(other)
		var apart := room - _from_tail(other)
		if end.x == entry.x and layout.far_joint(end) == joint and apart > 0 and apart < found.room:
			found = {"room": apart, "by": other}
	var speed := maxf(train.speed, Feel.SPEEDS[train.pace])
	while found.by == null and room <= speed * speed / (2 * Feel.BRAKE) + Feel.KEEP_OFF_LINE:
		entry = layout.next(joint)
		if not entry.x or layout.is_closed(entry):
			break
		joint = layout.far_joint(entry)
		for other in others:
			if not other.track.any(func(on): return on.x == entry.x) or layout.far_joint(_way_on(other, entry.x)) != joint:
				continue
			# A shed is for one train, also where a short one leaves room in it.
			var has_room: bool = _way_of_tail(other) == entry and layout.pieces[entry.x].kind != "shed"
			var apart := room + (_length(entry) - _from_tail(other) if has_room else 0.0)
			if apart < found.room:
				found = {"room": apart, "by": other}
		room += _length(entry)
	found.room = maxf(0, found.room - Feel.KEEP_OFF_LINE)
	return found

## The piece below the end that goes last, and the way in which the train goes over it.
func _way_of_tail(train: Train) -> Vector2i:
	return train.track.back() if train.heads() > 0 else _back(train.track[0])

## How far that end is from where the train leaves the piece.
func _from_tail(train: Train) -> float:
	return _length(train.track.back()) - _covered(train) + train.length() if train.heads() > 0 else train.at

## How far a train can go on this way, as _look_ahead() gives it, before it must stop.
func _room(train: Train, way: Dictionary) -> float:
	var keeps_off: bool = way.end.x > 0
	if way.room < INF and not way.end.x:
		# On a curve, a corner of a car that stands behind the end can reach over it.
		keeps_off = loose.any(func(other): return other.cells.has(Kinds.cell_ahead(way.joint)))
	return maxf(0, way.room - (_keep_off(way.joint) if keeps_off else 0.0))

## How far a train stays from this joint if another train has the piece beyond it.
func _keep_off(joint: Vector3i) -> float:
	var is_tight := [layout.next(joint).x, layout.next(Kinds.opposite(joint)).x].all(func(id): return id and layout.pieces[id].kind == "tight_curve")
	return Feel.KEEP_OFF_TIGHT if is_tight else Feel.KEEP_OFF

## Whether a train that found this piece taken stands before a switch that alternates, or on one, or behind a train that waits at one.
func _is_at_switch(train: Train, end: int) -> bool:
	return _alternates(end) or train.track.any(func(entry): return _alternates(entry.x)) \
		or train.held_by.is_at_switch and _tail(train.held_by).x == end

func _alternates(id: int) -> bool:
	return layout.pieces[id].get("alternates", false)

## Whether a train that has waited long enough gives way. At a switch that alternates, it waits until the other one is gone. Only if
## trains there wait for each other in a circle, one of them goes back: the one that has not done so for the longest time. If trains
## keep coming, it does not wait for ever before a switch that is free.
func _goes_back(train: Train) -> bool:
	if not train.is_at_switch or not train.held_by.goes:
		return true
	if train.waited > Feel.SWITCH_PATIENCE and not _taker(layout.next(_joint_ahead(train)).x, train):
		return true
	var circle: Array[Train] = [train]
	var next := train.held_by
	while next and next.goes and next.speed == 0 and next not in circle:
		circle.append(next)
		next = next.held_by
	return next == train and circle.all(func(other): return other == train or _gives_way_before(train, other))

## Of two that never did, the one that waits at no switch goes back, as everywhere, or the one with free track behind it.
func _gives_way_before(train: Train, other: Train) -> bool:
	if train.gave_way != other.gave_way:
		return train.gave_way < other.gave_way
	if train.is_at_switch != other.is_at_switch:
		return other.is_at_switch
	var is_free := _is_free_behind(train)
	return is_free if is_free != _is_free_behind(other) else all.find(train) < all.find(other)

func _is_free_behind(train: Train) -> bool:
	var behind := layout.next(_near(train.track.back()) if train.way > 0 else layout.far_joint(train.track[0]))
	return behind.x > 0 and not layout.is_closed(behind) and not _is_taken(behind.x, train)

## By id, the seconds until a train comes to each piece, for all that one reaches soon if nothing stops it.
func arrivals() -> Dictionary:
	var found := {}
	for train in all:
		if not train.goes or train.turns or layout.moves.has(train.track[0].x):
			continue
		var joint := _joint_ahead(train)
		# It has waited long enough for the cars before it.
		if train.waits > 0:
			if train.is_at_gate:
				found[layout.next(joint).x] = 0.0
			continue
		var stands := train.stops_for
		if train.is_in_line and _time_in_line(train) < INF:
			stands = _time_in_line(train)
		if stands == 0 and _to_platform(train) < INF:
			stands = _stop_time(_head(train).x)
		var speed := maxf(train.speed, Feel.SPEEDS[train.pace])
		var room := _to_joint(train)
		var slow := _slow_for(train)
		var time := stands + _time_for(room, slow, speed) - (_gain_by_braking(train.speed) if slow > 0 else 0.0)
		slow = maxf(0, slow - room)
		while time < Feel.TRAIN_IN_SIGHT:
			var entry := layout.next(joint)
			if not entry.x:
				break
			found[entry.x] = minf(found.get(entry.x, INF), maxf(0, time))
			# It stops at a crane only for work, so nobody can count on that.
			if _has_platform(entry.x):
				time += _stop_time(entry.x)
			room = _length(entry)
			if layout.pieces[entry.x].kind == "wash":
				if slow == 0:
					time -= _gain_by_braking(speed)
				slow = room + train.length()
			time += _time_for(room, slow, speed)
			slow = maxf(0, slow - room)
			joint = layout.far_joint(entry)
	return found

static func _time_for(room: float, slow: float, speed: float) -> float:
	return minf(room, slow) / Feel.WASH_SPEED + maxf(0, room - slow) / speed

## The free way ahead, as far as the train needs it to brake: the pieces on it, the length of it, or INF if it goes on beyond that, the
## piece that ends it, if any, the joint before that one, and the train for which it waits before a switch that is free.
func _look_ahead(train: Train) -> Dictionary:
	var pieces: Array[Vector2i] = []
	var under := train.track.duplicate()
	if train.way < 0:
		under.reverse()
		under.assign(under.map(_back))
	var room := _to_joint(train)
	var joint := _joint_ahead(train)
	# Not less far than at its full speed, so that no other train takes a piece that it could not brake for.
	var speed := maxf(train.speed, Feel.SPEEDS[train.pace])
	while room <= speed * speed / (2 * Feel.BRAKE) + Feel.KEEP_OFF_TIGHT:
		var entry := layout.next(joint)
		if not entry.x or layout.is_closed(entry) or not crashes and _is_taken(entry.x, train) or _meets_itself(train, entry, under):
			return {"pieces": pieces, "room": room, "end": entry, "joint": joint, "by": null}
		if not crashes and _alternates(entry.x) and not train.ahead.has(entry.x) and not _is_under(train, entry.x):
			var over := _way_over(train, entry)
			if over.by:
				return {"pieces": pieces, "room": room, "end": entry, "joint": joint, "by": over.by}
			entry = over.entry
		pieces.append(entry)
		under.push_front(entry)
		room += _length(entry)
		joint = layout.far_joint(entry)
	return {"pieces": pieces, "room": INF, "end": Vector2i.ZERO, "joint": joint, "by": null}

## The way that a train takes over a free switch that alternates, or in `by` the train for which it waits before it. From the stem it
## takes the way that is shown, unless a train is in it and another way is better.
func _way_over(train: Train, shown: Vector2i) -> Dictionary:
	var best := shown
	var most := BLOCKED
	var waits_for: Train = null
	for i in Kinds.ways(layout.pieces[shown.x].kind) if shown == Vector2i(shown.x, layout.pieces[shown.x].way + 1) else 1:
		var entry := Vector2i(shown.x, (shown.y - 1 + i) % Kinds.ways(layout.pieces[shown.x].kind) + 1) if i else shown
		var found := _beyond(train, entry)
		# Where no train is, it goes as shown, also into a branch that is too short for it.
		var is_free: int = CLEAR if i == 0 and found.is_short else found.is_free
		if is_free > most:
			most = is_free
			best = entry
		if found.by and found.by.goes and (not waits_for or found.by.speed > waits_for.speed):
			waits_for = found.by
	return {"entry": best, "by": waits_for if most == BLOCKED else null}

## Whether a train that drives over this switch gets off it completely, by what lies beyond, up to the next switch that alternates
## before which it can stand. BLOCKED also if a train comes from there, because the two would meet with no switch between them.
func _beyond(train: Train, over: Vector2i) -> Dictionary:
	var needs := train.length() + Feel.KEEP_OFF
	var is_free := CLEAR
	var before: Train = null
	var room := 0.0
	var seen := {}
	var joint := layout.far_joint(over)
	while true:
		var entry := layout.next(joint)
		if not entry.x or layout.pieces[entry.x].kind in Kinds.MOVING and layout.is_closed(entry):
			# One that drives ahead into a dead end nearby soon comes back.
			if before and room < maxf(Feel.NEAR_END, needs + before.length()):
				return {"is_free": BLOCKED, "is_short": false, "by": before}
			break
		if entry.x == over.x or seen.has(entry):
			break
		seen[entry] = true
		var other := _taker(entry.x, train)
		if other or layout.has_loose_train(entry.x):
			var goes := _way_on(other, entry.x) if other and other.goes else Vector2i.ZERO
			if goes and layout.far_joint(goes) == layout.far_joint(_back(entry)):
				var is_near := room < maxf(needs, Feel.SPEEDS[other.pace] * Feel.SWITCH_SEES)
				return {"is_free": BLOCKED if is_near else MEETS, "is_short": false, "by": other}
			if goes and layout.far_joint(goes) == layout.far_joint(entry):
				before = other
			if not other or not other.goes or other.speed == 0 and other.stops_for == 0 and not other.is_in_line:
				if room < train.length() + _keep_off(joint):
					return {"is_free": BLOCKED, "is_short": false, "by": other}
				is_free = HAS_ROOM
		if room >= needs and _alternates(entry.x):
			break
		room += _length(entry)
		joint = layout.far_joint(entry)
	var is_short := room < needs
	return {"is_free": BLOCKED if is_short else is_free, "is_short": is_short, "by": null}

## The way in which a train goes over a piece that it is on or has claimed ahead, or nothing.
func _way_on(train: Train, id: int) -> Vector2i:
	for entry in train.track:
		if entry.x == id:
			return entry if train.heads() > 0 else _back(entry)
	return train.ahead.get(id, Vector2i.ZERO)

func _is_under(train: Train, id: int) -> bool:
	return train.track.any(func(entry): return entry.x == id)

## Whether a train that comes onto this piece finds its own other end there. `under` has the pieces behind it, the nearest first.
func _meets_itself(train: Train, entry: Vector2i, under: Array[Vector2i]) -> bool:
	var between := 0.0
	for other in under:
		if between >= train.length():
			return false
		if other.x == entry.x or other.x == layout.across(entry.x):
			# Round a ring the front follows the end, and on a crossing it passes behind it. Any other way, the end must be gone before.
			var passes: bool = other == entry or other.x != entry.x or layout.pieces[entry.x].kind == "cross" and absi(other.y) != absi(entry.y)
			return not passes or between + _length(entry) < train.length() + CAR_SIZE.y
		between += _length(other)
	return false

## Whether a train is just driving off this piece, so that one behind it needs no other way.
func _is_left_free(id: int) -> bool:
	var other: Train = layout.busy.get(id)
	return other != null and other.speed > 0 and _tail(other).x == id

## How far a train still goes until it stands in the middle of a turntable that someone tapped, or INF if it is not on its way there
## or is longer than the deck.
func _to_middle_of_table(train: Train) -> float:
	var id := _head(train).x
	if not layout.wishes.has(id) or layout.pieces[id].kind != "turntable" or train.length() > layout.length(id):
		return INF
	var room := _to_joint(train) - (layout.length(id) - train.length()) / 2
	return maxf(0, room) if room > -0.001 else INF

## The piece below the end that goes ahead.
func _head(train: Train) -> Vector2i:
	return train.track[0] if train.way > 0 else train.track.back()

## The piece below its other end.
func _tail(train: Train) -> Vector2i:
	return train.track.back() if train.way > 0 else train.track[0]

func _to_joint(train: Train) -> float:
	return maxf(0, _length(train.track[0]) - train.at if train.way > 0 else _covered(train) - train.length())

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
		train.came[entry.x] = 1
	_leave_behind(train)

func _leave_behind(train: Train) -> void:
	while train.track.size() > 1 and _covered(train) - _length(train.track.back()) >= train.length():
		_come_off(train, train.track.pop_back().x, 1)

func _backward(train: Train, step: float) -> void:
	train.at -= step
	_extend_back(train)
	while train.at < 0:
		_come_off(train, train.track.pop_front().x, -1)
		train.at += _length(train.track[0])

## Its last car has left a piece, on which it was going this way. A switch that alternates goes to its next way then, but not after a
## train that turned back on it, and not while something is still on it.
func _come_off(train: Train, id: int, way: int) -> void:
	var came: int = train.came.get(id, way)
	train.came.erase(id)
	if came == way and layout.pieces[id].get("alternates", false) and not stands_on(id) and not layout.has_loose_train(id):
		layout.set_next_way(id)

func _extend_back(train: Train) -> void:
	while _covered(train) < train.length():
		var entry := _next(_near(train.track.back()))
		if entry == Vector2i.ZERO:
			return
		train.track.push_back(_back(entry))
		train.came[entry.x] = -1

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

## Where an axle stands, as _axles() gives it.
func _spot(on: Array) -> Vector2:
	return layout.spot(on[0].x, on[1], absi(on[0].y) - 1).origin

## By axle, from the front of the train: the piece below it, as its entry in the track, and the distance from the first end of the path.
func _axles(train: Train) -> Array:
	var found := []
	var i := 0
	var reach := train.at
	for car in train.wagons + 1:
		for behind in [CARS[car] - AXLE, CARS[car] + AXLE]:
			while reach < behind and i + 1 < train.track.size():
				i += 1
				reach += _length(train.track[i])
			var entry := train.track[i]
			found.append([entry, reach - behind if entry.y > 0 else _length(entry) - reach + behind])
	return found

## The pieces under the train, and those ahead that it could not brake for.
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
	# What lies behind the platform at which it stops stays free, for other trains and for cars.
	if train.speed == 0 or _to_platform(train) < INF:
		train.ahead.clear()
		return
	var pieces: Array[Vector2i] = _look_ahead(train).pieces
	train.ahead.clear()
	for entry in pieces:
		if _is_taken(entry.x, train):
			return
		train.ahead[entry.x] = entry
		# Not a switch that its own end is still on.
		if not layout.busy.has(entry.x):
			_take(train, entry)

func _take(train: Train, entry: Vector2i) -> void:
	layout.busy[entry.x] = train
	layout.set_way(entry)

## By another train than this one, also one that crosses here, or by a loose train that stands there.
func _is_taken(id: int, by: Train = null) -> bool:
	return layout.busy.get(id, by) != by or layout.busy.get(layout.across(id), by) != by or layout.has_loose_train(id)

## The other train that has this piece, or the one that crosses it here.
func _taker(id: int, by: Train) -> Train:
	for place in [id, layout.across(id)]:
		if layout.busy.has(place) and layout.busy[place] != by:
			return layout.busy[place]
	return null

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

extends RefCounted

## What every finger on the table does, from down to up. Places are cells.

const Ball := preload("res://ball.gd")
const Birds := preload("res://birds.gd")
const Boats := preload("res://boats.gd")
const Carousel := preload("res://carousel.gd")
const Cars := preload("res://cars.gd")
const Chimes := preload("res://chimes.gd")
const Cranes := preload("res://cranes.gd")
const Feel := preload("res://feel.gd")
const Feeding := preload("res://feeding.gd")
const Fencing := preload("res://fencing.gd")
const Flooding := preload("res://flooding.gd")
const Herding := preload("res://herding.gd")
const Kinds := preload("res://kinds.gd")
const Laying := preload("res://laying.gd")
const Layout := preload("res://layout.gd")
const Mills := preload("res://mills.gd")
const Motion := preload("res://motion.gd")
const Paving := preload("res://paving.gd")
const Rescue := preload("res://rescue.gd")
const Riders := preload("res://riders.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")
const Trains := preload("res://trains.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
const Woofs := preload("res://woofs.gd")
## By tool, the strokes that lay something else than track.
const STROKES := {"road": Paving, "water": Flooding, "fence": Fencing}
## By engine, the wagons of a new train, if they are not the usual two.
const NEW_WAGONS := {
	Trains.Stock.STEAM: [Trains.Stock.BOX, Trains.Stock.FLAT],
	Trains.Stock.WESTERN: [Trains.Stock.COAL_CAR, Trains.Stock.OPEN_WAGON, Trains.Stock.LOOKOUT],
}
## By engine, the color that it takes first if that is free, as numbered in Trains.COLORS.
const BEST_COLORS := {Trains.Stock.EXPRESS: 0, Trains.Stock.WESTERN: 6, Trains.Stock.BULLET: 3, Trains.Stock.ELECTRIC: 2}

## The number of the place among the saved tables that this table has, or 0.
var place := 0
var layout := Layout.new()
var trains := Trains.new(layout)
var walkers := Walkers.new(layout)
var cars := Cars.new(layout, trains)
var boats := Boats.new(layout, trains)
var mills := Mills.new(layout)
var motion := Motion.new(layout, trains)
var rescue := Rescue.new(layout, trains, motion)
var visits := Visits.new(layout, walkers)
var riders := Riders.new(layout, trains, walkers, visits)
var cranes := Cranes.new(layout, trains)
var woofs := Woofs.new(layout, walkers, visits)
var herding := Herding.new(layout, walkers, visits, woofs)
var feeding := Feeding.new(layout, walkers, visits)
var ball := Ball.new(layout, trains, walkers, visits, herding)
var chimes := Chimes.new(layout, trains, rescue)
var birds := Birds.new(layout, trains, rescue)
var carousel := Carousel.new(layout, walkers, visits, herding, ball, riders)
var strokes := {}
## By finger, the train that it holds above the table: {at, color}, and the train as it stood if it comes from the table, with the places
## of its cars.
var carried := {}
## By finger, the piece that it holds above the table: {at, from, id, piece, grip, aside}. The id is 0 for a piece from a drawer.
## `grip` leads along the piece from the finger to its middle, and turns with it, and `aside` across.
var held := {}
## By finger that would throw its toy away if it lifted now, the number of the bin below it.
var over_bin := {}
## The ids of the pieces below an eraser, which will go in a moment.
var fading := {}
## The pieces that an eraser or a bin took, the last one at the end, and how many an eraser ever took.
var erased := []
var erases := 0
## By finger, the train on which it went down, where, and the place below it from which it would take a thing, or Vector2i.ZERO.
var _taps := {}
## By finger, the id of the piece that it went down on.
var _touched := {}
## By finger, where it went down on that piece.
var _touched_at := {}
## And for how many seconds it has been on the table since.
var _touched_for := {}
## By finger on the hook of a crane: the `crane`, where the finger went down in `from`, and whether it leads the hook by now.
var _hooks := {}
## By finger that went down without a tool, whether it has rested on a musical track in a line, and the tools of the others.
var _movers := {}
var _tools := {}

## `raised` is the place that the finger points at on the height of a train. A finger that does not draw moves what is loose.
func down(finger: int, at: Vector2, raised := at, draws := true, tool := "track") -> void:
	cancel(finger)
	var crane := cranes.hook_at(at)
	if crane:
		_hooks[finger] = {"crane": crane, "from": at, "leads": false}
		cranes.touch(crane)
		return
	var train := trains.train_at(raised)
	if train:
		_taps[finger] = [train, at, trains.loaded_at(raised, train)]
	else:
		_touched[finger] = layout.piece_at(at)
		_touched_at[finger] = at
		_touched_for[finger] = 0.0
		if draws and not carousel.under(_touched[finger]):
			_tools[finger] = tool
			_begin(finger, at)
		else:
			_movers[finger] = false

## The finger has rested since it went down. If it still is on the same piece, it lifts it. A musical track in a line only comes out once the
## finger goes across its bars, because whoever plays also rests on a bar and strokes slowly.
func hold(finger: int, at: Vector2) -> void:
	var id: int = _touched.get(finger, 0)
	_touched.erase(finger)
	# A merry-go-round can have brought another person below the finger.
	var is_there := layout.piece_at(at) == id or carousel.under(id) and carousel.under(layout.piece_at(at)) == carousel.under(id)
	if not _may_lift(id) or not is_there or strokes.has(finger) and strokes[finger].is_drawing:
		return
	strokes.erase(finger)
	if layout.pieces[id].kind == "chimes" and layout.is_joined(id):
		_touched[finger] = id
		_movers[finger] = true
	else:
		_pick_up(finger, id, at)

## The pieces that wait for what a finger or an eraser does with them, so that nobody has to catch a car.
func waiting() -> Array:
	var fingers := _touched.keys().filter(func(finger): return not (strokes.has(finger) and strokes[finger].is_drawing))
	return fingers.map(func(finger): return _touched[finger]) + fading.keys()

## The places of the things on wagons on which a finger went down, each as [train, place].
func touched_places() -> Array:
	return _taps.values().filter(func(tap): return tap[2] != Vector2i.ZERO).map(func(tap): return [tap[0], tap[2]])

## Must be called once in every frame, after the animals have walked.
func work_cranes(delta: float) -> void:
	cranes.advance(delta, waiting() + ball.busy(), touched_places())
	for finger in _hooks:
		if not cranes.has_rested(_hooks[finger].crane):
			continue
		if not _hooks[finger].leads:
			_take_over(finger)
		if not held.has(finger):
			var found := cranes.below(_hooks[finger].crane, waiting(), touched_places())
			if found:
				_hang(finger, found)

## Must be called once in every frame, after all others have moved.
func move_birds(delta: float, pointers: Array) -> void:
	birds.advance(delta, pointers, held.values().map(func(it): return it.id))

## The crane stops its own work, and what hangs on the hook goes to this finger.
func _take_over(finger: int) -> void:
	_hooks[finger].leads = true
	var load := cranes.hand_over(_hooks[finger].crane)
	if load:
		_hang(finger, load)

## What the hook takes is in the hand of its finger from now on. `found` is the id of a thing on the floor, or a train and the place on it.
func _hang(finger: int, found: Array) -> void:
	var crane: int = _hooks[finger].crane
	var at: Vector2 = cranes.all[crane].at
	if found.size() > 1:
		_take_load(finger, found[0], found[1], at)
	else:
		_pick_up(finger, found[0], at)
	cranes.point(crane, at, held[finger].piece.kind)

func _lead(finger: int, at: Vector2) -> void:
	var it: Dictionary = _hooks[finger]
	if not it.leads:
		if at.distance_to(it.from) <= Feel.START:
			return
		_take_over(finger)
	# Another finger can have lifted the crane since the last frame.
	if cranes.all.has(it.crane) and layout.pieces.has(it.crane):
		at = cranes.point(it.crane, at, held[finger].piece.kind if held.has(finger) else "")
	if held.has(finger):
		held[finger].at = at

## Roads, water and fences are drawn and erased, but never carried.
func _may_lift(id: int) -> bool:
	return layout.pieces.has(id) and layout.pieces[id].kind not in ["street", "water", "fence"]

## Whether this finger came down on a merry-go-round, and has not taken that.
func is_on_carousel(finger: int) -> bool:
	return carousel.fingers.has(finger) or carousel.under(_touched.get(finger, 0)) > 0

## Whether a finger on the table does nothing else, so that it can play on a musical track.
func is_idle(finger: int) -> bool:
	return not (carousel.fingers.has(finger) or held.has(finger) or carried.has(finger) or _hooks.has(finger) or _taps.has(finger) or strokes.has(finger))

## Whether a finger that goes down here is on a musical track, and not on what stands on it. `raised` is as in down().
func plays_at(at: Vector2, raised: Vector2) -> bool:
	return chimes.has_point(at) and not trains.train_at(raised) and not cranes.hook_at(at)

## Must be called once in every frame, before the ball rolls. A finger that stops before it lets go throws nothing, but many stand still for a
## few frames when they lift, so that does not count yet.
func measure(delta: float) -> void:
	for finger in _touched_for:
		_touched_for[finger] += delta
	for it in held.values():
		it.since += delta
		if it.at.distance_to(it.was) > Feel.BALL_STILL:
			it.speed = it.speed.lerp((it.at - it.was) / maxf(it.since, 0.001), 1 - exp(-it.since / Feel.BALL_LAG))
		elif it.since > Feel.BALL_RESTS:
			it.speed = Vector2.ZERO
		else:
			continue
		it.was = it.at
		it.since = 0.0

## Whether the finger went down on bare floor or water and does not draw.
func is_on_floor(finger: int) -> bool:
	var id: int = _touched.get(finger, 0)
	return _movers.has(finger) and (id == 0 or layout.pieces.has(id) and layout.pieces[id].kind == "water")

func _pick_up(finger: int, id: int, at: Vector2) -> void:
	for stroke in strokes.values():
		stroke.lose(id)
	trains.free_piece(id)
	var piece := layout.lift(id)
	var grip := Vector2.ZERO
	var aside := Vector2.ZERO
	# A bridge is so long that it would jump away if its middle came to the finger. The part of it that the finger took stays there.
	if Kinds.DECKS.has(piece.kind):
		var to_middle := Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn) - at
		grip = to_middle.project(Vector2.RIGHT.rotated(piece.turn * PI / 2))
		aside = to_middle - grip
	elif piece.kind == "castle":
		grip = Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn) - at
	held[finger] = {"at": at, "from": at, "id": id, "piece": piece, "grip": grip, "aside": aside, "known": {}, "was": at, "since": 0.0, "speed": Vector2.ZERO}

static func _throws(it: Dictionary) -> bool:
	return it.speed.length() > (Feel.BALL_THROW if it.since == 0 else Feel.BALL_THROW_LATE)

## Whether there is only one of this kind, and she is on the table, on a train or in a hand.
func is_out(kind: String) -> bool:
	return kind in Scenery.ONLY_ONE and ((layout.pieces.values() + held.values().map(func(it): return it.piece)).any(func(piece): return piece.kind == kind) \
		or (trains.all + trains.loose + _carried_trains()).any(func(train): return train.loads.values().any(func(load): return load.kind == kind)))

func _carried_trains() -> Array:
	return carried.values().filter(func(it): return it.has("train")).map(func(it): return it.train)

## A new piece from a drawer. Returns false if there is only one of it and it is out.
func bring(finger: int, kind: String, at: Vector2) -> bool:
	cancel(finger)
	if is_out(kind):
		return false
	var piece := {"kind": kind, "cell": Vector2i.ZERO, "turn": 0}
	if Kinds.ways(kind) > 1:
		piece.way = 0
	held[finger] = {"at": at, "from": Vector2.INF, "id": 0, "piece": piece, "grip": Vector2.ZERO, "aside": Vector2.ZERO, "known": {}, "was": at, "since": 0.0, "speed": Vector2.ZERO}
	return true

## Where the piece that this finger holds would land, and the pieces that the game would add, as Laying.drop gives it. In `wagon` is
## instead the train and the place on it to which it would go.
func drop_of(finger: int) -> Dictionary:
	var it: Dictionary = held[finger]
	if over_bin.has(finger):
		return {"place": {}, "take": [], "put": [], "joins": []}
	if it.at.distance_to(it.from) < Feel.START:
		return {"place": it.piece, "take": [], "put": [], "joins": []}
	var wagon: Array = trains.place_at(it.at + it.aside + Layout.lean * Shapes.CAR_MIDDLE, it.piece.kind)
	if wagon:
		return {"place": {}, "take": [], "put": [], "joins": [], "wagon": wagon}
	# Asked several times in every frame, and a finger often rests.
	var asked := [it.at, layout.version, layout.busy.keys(), layout.loose_trains.duplicate()]
	if it.get("asked") != asked:
		it.asked = asked
		it.drop = Laying.drop(layout, it.piece, it.at + it.aside, it.known, it.id, it.grip)
	return it.drop

## Where the middle of a held piece is when it is turned this way.
func middle_in_hand(finger: int, turn: int) -> Vector2:
	var it: Dictionary = held[finger]
	return it.at + it.aside + it.grip.rotated((turn - it.piece.turn) * PI / 2)

## Empty if a piece from a drawer fits nowhere.
func landing(finger: int) -> Dictionary:
	return drop_of(finger).place

func _lay(finger: int, place: Dictionary) -> void:
	var id: int = held[finger].id
	_forget_held(finger)
	if place:
		var laid := layout.lay(place)
		mills.go_on(id, laid)
		carousel.go_on(id, laid)
		cranes.lay(laid)

func _forget_held(finger: int) -> void:
	if held[finger].id:
		layout.release(held[finger].piece, held[finger].id)
	held.erase(finger)

## The open ends that a lift of any finger would join, and those that a line has just reached.
func joins() -> Array:
	var found := []
	for stroke in strokes.values():
		var plan: Dictionary = stroke.plan()
		if plan:
			found.append(plan.join)
		elif stroke is Laying and stroke.is_drawing and layout.next(stroke.end()) != Vector2i.ZERO:
			found.append(stroke.end())
	for finger in held:
		found.append_array(drop_of(finger).joins)
	return found

func _begin(finger: int, at: Vector2) -> void:
	if STROKES.has(_tools[finger]):
		var drawn: RefCounted = STROKES[_tools[finger]].begin(layout, at)
		if drawn:
			strokes[finger] = drawn
		return
	var is_bare := layout.is_free(Vector2i(at.floor())) and not layout.raised_at(at)
	var stroke := Laying.begin(layout, at, strokes.values().filter(func(other): return other is Laying), is_bare)
	if stroke:
		strokes[finger] = stroke

func is_drawing() -> bool:
	return strokes.values().any(func(stroke): return stroke.is_drawing)

## The floor has moved below a finger that rests on it, which must not count as drawing.
func floor_moved(finger: int, at: Vector2) -> void:
	_touched_at[finger] = at
	if _hooks.has(finger):
		if _hooks[finger].leads:
			_lead(finger, at)
		else:
			_hooks[finger].from = at
	elif carried.has(finger):
		carried[finger].at = at
	elif held.has(finger):
		held[finger].was += at - held[finger].at
		held[finger].at = at
	elif carousel.fingers.has(finger):
		carousel.shift(finger, at)
	elif strokes.has(finger):
		strokes.erase(finger)
		_begin(finger, at)
	elif _taps.has(finger):
		_taps[finger][1] = at

## A new train. There is none if all colors are in use.
func carry(finger: int, at: Vector2, engine := Trains.Stock.STEAM) -> void:
	cancel(finger)
	if next_color(engine) >= 0:
		carried[finger] = {"at": at, "color": next_color(engine), "new": new_train(engine)}

static func new_train(engine: int) -> Trains.Train:
	var train := Trains.Train.new()
	train.engine = engine
	if NEW_WAGONS.has(engine):
		train.kinds.assign(NEW_WAGONS[engine])
		train.wagons = train.kinds.size()
	return train

## Where the train that this finger holds would stand, or null.
func train_landing(finger: int) -> Trains.Train:
	var it: Dictionary = carried[finger]
	return trains.landing(it.at, it.get("train", it.get("new")))

## The color of a new train with this engine, or -1 if all are in use. Others than the express get red last.
func next_color(engine := Trains.Stock.STEAM) -> int:
	var in_use := (trains.all + trains.loose + carried.values()).map(func(train): return train.color)
	for color in [BEST_COLORS.get(engine, 1)] + range(1, Trains.MOST) + [0]:
		if color not in in_use:
			return color
	return -1

## A hand can still become a pinch until `may_lift` is true.
func move(finger: int, at: Vector2, may_lift := true) -> void:
	if _hooks.has(finger):
		_lead(finger, at)
	elif strokes.has(finger):
		strokes[finger].move(at)
	elif carried.has(finger):
		carried[finger].at = at
	elif held.has(finger):
		held[finger].at = at
	elif carousel.fingers.has(finger):
		carousel.fingers[finger].at = at
	elif _taps.has(finger) and at.distance_to(_taps[finger][1]) > Feel.START:
		_lift(finger, at)
	elif _movers.has(finger) and at.distance_to(_touched_at[finger]) > Feel.START:
		var id: int = _touched.get(finger, 0)
		if chimes.is_along(id, at - _touched_at[finger]):
			# This finger plays from now on. It does not take the toy.
			_touched.erase(finger)
			_movers.erase(finger)
		elif carousel.is_round(id, _touched_at[finger], at):
			_touched.erase(finger)
			_movers.erase(finger)
			carousel.begin(finger, id, _touched_at[finger].move_toward(at, Feel.START), at)
		elif may_lift and _may_lift(id) and (not layout.is_joined(id) or _movers[finger] and layout.piece_at(_touched_at[finger]) == id):
			_touched.erase(finger)
			_pick_up(finger, id, _touched_at[finger])
			held[finger].at = at
			held[finger].was = at
			held[finger].speed = (at - _touched_at[finger]) / maxf(_touched_for[finger], 0.001)

## Takes the train off the track. From here on it is like one from a drawer. A thing on a flat wagon comes off alone.
func _lift(finger: int, at: Vector2) -> void:
	var train: Trains.Train = _taps[finger][0]
	var place: Vector2i = _taps[finger][2]
	_taps.erase(finger)
	if train not in trains.all and train not in trains.loose:
		return
	var stood := trains.cars(train)
	if train.loads.has(place):
		_take_load(finger, train, place, at)
	else:
		trains.remove(train)
		carried[finger] = {"at": at, "color": train.color, "train": train, "stood": stood}

## It counts as standing beside the train, so that it can always go back.
func _take_load(finger: int, train: Trains.Train, place: Vector2i, at: Vector2) -> void:
	_pick_up(finger, trains.lay_near(trains.take_off(train, place).kind, trains.cars(train)[place.x]), at)
	held[finger].from = Vector2.INF

func up(finger: int, at: Vector2) -> void:
	move(finger, at)
	var is_tap: bool = _touched.has(finger) and at.distance_to(_touched_at[finger]) <= Feel.START and not (strokes.has(finger) and strokes[finger].is_drawing)
	if is_tap:
		_tap(_touched[finger])
	elif strokes.has(finger):
		strokes[finger].close()
	elif carried.has(finger):
		var train := train_landing(finger)
		if train:
			train.color = carried[finger].color
			trains.add(train)
			motion.knock(at)
			carried.erase(finger)
		elif carried[finger].has("train"):
			for i in carried[finger].stood.size():
				carried[finger].stood[i].origin = at
	elif held.has(finger) and held[finger].piece.kind == "ball" and _throws(held[finger]) and not _hooks.has(finger):
		var it: Dictionary = held[finger]
		_forget_held(finger)
		ball.throw(layout.lay(it.piece.merged({"cell": Vector2i(at.floor())}, true)), at, it.speed)
	elif held.has(finger):
		var drop := drop_of(finger)
		if drop.has("wagon"):
			trains.put_on(drop.wagon[0], drop.wagon[1], {"kind": held[finger].piece.kind})
			cranes.spare(drop.wagon[0], drop.wagon[1].x)
			motion.knock(trains.cars(drop.wagon[0])[drop.wagon[1].x].origin)
			_forget_held(finger)
			cancel(finger)
			return
		for id in drop.take:
			for stroke in strokes.values():
				stroke.lose(id)
			layout.take(id)
		_lay(finger, drop.place)
		if drop.place:
			motion.knock(Vector2(drop.place.cell) + Kinds.middle(drop.place.kind, drop.place.turn))
		for piece in drop.put:
			layout.put(piece[0], piece[1], piece[2])
	elif _taps.has(finger) and _taps[finger][0] in trains.all:
		if trains.is_asleep(_taps[finger][0]):
			trains.end_stop(_taps[finger][0])
		else:
			_taps[finger][0].goes = not _taps[finger][0].goes
	cancel(finger)

## Wakes a train in a shed, moves the deck of a turntable or a drawbridge, changes the way of a switch that is joined to other track, and turns any other piece
## that is not joined.
func _tap(id: int) -> void:
	if carousel.under(id):
		carousel.push(carousel.under(id))
		return
	if layout.pieces.has(id) and layout.pieces[id].kind in Kinds.MOVING:
		layout.wishes[id] = true
		return
	var sleeper := trains.sleeper_in(id)
	if sleeper:
		trains.end_stop(sleeper)
	if not _may_lift(id) or layout.is_in_use(id) or layout.cars.has(id) or layout.boats.has(id):
		return
	if not layout.is_joined(id):
		for stroke in strokes.values():
			stroke.lose(id)
		layout.turn(id)
	elif layout.pieces[id].has("way"):
		layout.change_way(id)

## A piece with a train on it, or one that a train is about to enter, stays.
func may_erase(id: int) -> bool:
	return layout.pieces.has(id) and not layout.is_in_use(id)

func erase(id: int) -> void:
	for stroke in strokes.values():
		stroke.lose(id)
	erased.append(layout.pieces[id])
	layout.take(id)
	erases += 1

func can_take_back() -> bool:
	return erased.any(_has_room)

## Lays the piece again that was erased last, among those whose place is still free.
func take_back() -> void:
	for i in range(erased.size() - 1, -1, -1):
		if _has_room(erased[i]):
			layout.lay(erased.pop_at(i))
			return

func _has_room(piece: Dictionary) -> bool:
	if is_out(piece.kind):
		return false
	return piece.kind in Scenery.WALKERS or piece.kind in Scenery.DRIVERS and layout.street_at(piece.cell) or piece.kind in Scenery.BOATS and layout.water_at(piece.cell) or layout.fits(piece.kind, piece.cell, piece.turn)

## Whether it holds a toy that a bin or a drawer could take. What hangs on a hook stays at its crane.
func has_toy(finger: int) -> bool:
	return carried.has(finger) or held.has(finger) and not _hooks.has(finger)

func put_away(finger: int) -> void:
	if held.has(finger):
		_forget_held(finger)
	cancel(finger)

## A piece from the table can be taken back like an erased one.
func throw_away(finger: int) -> void:
	if held.has(finger) and held[finger].id:
		erased.append(held[finger].piece)
	put_away(finger)

## Track that is already laid stays, a carried train goes back into its drawer without the things on it, and a held piece to its old
## place or its drawer.
func cancel(finger: int) -> void:
	if held.has(finger):
		_lay(finger, held[finger].piece if held[finger].id else {})
	strokes.erase(finger)
	carousel.let_go(finger)
	if carried.has(finger) and carried[finger].has("train"):
		trains.set_down(carried[finger].train, range(1, carried[finger].train.wagons + 1), carried[finger].stood)
	carried.erase(finger)
	_taps.erase(finger)
	_touched.erase(finger)
	_touched_for.erase(finger)
	_movers.erase(finger)
	_tools.erase(finger)
	if _hooks.has(finger):
		cranes.let_go(_hooks[finger].crane, _hooks[finger].leads)
		_hooks.erase(finger)

func drop() -> void:
	for finger in held.keys() + carried.keys() + _hooks.keys():
		cancel(finger)
	strokes.clear()
	carousel.fingers.clear()
	_taps.clear()
	_touched.clear()
	_touched_for.clear()
	_movers.clear()
	_tools.clear()

func clear() -> void:
	drop()
	place = 0
	trains.clear()
	rescue.clear()
	layout.clear()
	erased.clear()

extends RefCounted

## The shepherd brings the sheep that stand outside into a field whose gate is open. She runs behind the one that has the longest way and
## woofs. Then they walk in, the nearest first, and she walks behind the last. The sheep know their ways by themselves, so nothing that
## stops her stops them.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Visits := preload("res://visits.gd")
const Walkers := preload("res://walkers.gd")
const Ways := preload("res://ways.gd")
const Woofs := preload("res://woofs.gd")
enum {RESTS, ASKS, RUNS, DRIVES, PRAISES}
## Someone in the way goes to a place at one of these angles from the way of the sheep, and as near as it can.
const ASIDE := [PI / 2, -PI / 2, 0.8, -0.8, 0.0, 2.2, -2.2, PI]
const ASIDE_BY := [1.0, 1.6, 2.4]

## A sheep that she brings.
class Member:
	var id := 0
	var it: Layout.Walker
	## Its place in the field, and the way to it.
	var to := Vector2.INF
	var route: Array[Vector2] = []
	var search: Ways
	## The seconds until it goes on, and how often it could not since its last step.
	var waits := 0.0
	var tries := 0
	var is_in := false

var layout: Layout
var walkers: Walkers
var visits: Visits
var woofs: Woofs
var state := RESTS
## The gate to which she brings them, or 0.
var gate := 0
var members: Array[Member] = []
## By id of each open gate that leads into a closed field: its `cells`, the nearest to the gate first, and the `middle` of the gate.
var fields := {}
## Whether she has just fetched a ball, and looks for sheep before the next one.
var is_next := false
var _her := 0
## What lay on the table when the fields were found.
var _known := []
## By id, when that one is asked again.
var _again := {}
var _clock := 0.0
var _left := Feel.HERD_FIRST
var _route: Array[Vector2] = []
var _search: Ways
## Where she was sent last, the last places of the sheep before her, and when she looks again where to follow.
var _sent := Vector2.ZERO
var _trail: Array[Vector2] = []
var _follows := 0.0

func _init(on: Layout, with: Walkers, whom: Visits, she_woofs: Woofs) -> void:
	layout = on
	walkers = with
	visits = whom
	woofs = she_woofs

## Must be called once in every frame, after the visits. `waiting` has the ids of those that are below a finger.
func advance(delta: float, waiting := []) -> void:
	_clock += delta
	_left -= delta
	var now := [layout.version, layout.loose_trains]
	if now != _known:
		_known = now.duplicate(true)
		_find_fields()
		_again.clear()
	var her := Visits.shepherd(layout)
	var flock := layout.walkers.keys().filter(func(id): return layout.pieces[id].kind == "sheep") if fields and her else []
	walkers.stays = flock
	if state != RESTS and (_her != her or not fields.has(gate)):
		_rest(Feel.HERD_FIRST)
	if state == ASKS and walkers.fetching.has(_her):
		_rest(Feel.HERD_FIRST)
	if not flock:
		is_next = false
	members = members.filter(func(one): return layout.walkers.get(one.id) == one.it)
	match state:
		RESTS:
			if _left <= 0 and flock:
				_left = Feel.HERD_LOOKS
				_look_around(her, flock, waiting)
		ASKS:
			_ask(waiting)
		RUNS:
			_run_behind()
		DRIVES:
			_drive(delta, waiting)
		PRAISES:
			_praise(delta)
	_name_herded()

## While nobody knows yet whether any sheep has a way in, all do what they like. She ends a visit first and gets up, which is not done while
## she herds.
func _name_herded() -> void:
	walkers.herded.clear()
	for one in members:
		if state != ASKS or one.route:
			walkers.herded[one.id] = true
	if state > ASKS or walkers.herded and not visits.partner and layout.walkers[_her].bow == 0:
		walkers.herded[_her] = true

func come_next() -> void:
	is_next = true
	_left = 0

func is_searching() -> bool:
	return _search != null or state == ASKS or members.any(func(one): return one.search != null)

func _rest(pause: float) -> void:
	state = RESTS
	is_next = false
	gate = 0
	members.clear()
	_search = null
	_route.clear()
	_left = pause

func _find_fields() -> void:
	fields.clear()
	for id in layout.pieces:
		var cell: Vector2i = layout.pieces[id].cell
		if layout.pieces[id].kind != "gate" or not layout.is_gate_open(cell):
			continue
		var across := Vector2i(0, 1) if layout.pieces[id].turn % 2 == 0 else Vector2i(1, 0)
		var middle := Vector2(cell) + Vector2(0.5, 0.5)
		if not layout.is_open("sheep", middle - Vector2(across), middle + Vector2(across)):
			continue
		var sides := [cell + across, cell - across].map(func(start): return Ways.room(layout, "sheep", start, Feel.FIELD_MOST))
		sides = sides.filter(func(cells): return cells.size() <= Feel.FIELD_MOST)
		if sides:
			fields[id] = {"cells": sides.reduce(func(best, other): return other if other.size() < best.size() else best), "middle": middle}

func _is_in(field: int, at: Vector2) -> bool:
	return Ways.is_in(layout, fields[field].cells, at)

func _is_free(id: int, waiting: Array) -> bool:
	var it: Layout.Walker = layout.walkers[id]
	return it.jumps == 0 and not it.is_new and not layout.is_on_road(layout.pieces[id].kind, it.at) and id not in waiting and not walkers.fed.has(id) and not walkers.fetching.has(id)

func _look_around(her: int, flock: Array, waiting: Array) -> void:
	if visits.partner or not _is_free(her, waiting):
		return
	var outside := flock.filter(func(id): return _again.get(id, 0.0) <= _clock and _is_free(id, waiting) and not fields.keys().any(func(field): return _is_in(field, layout.walkers[id].at)))
	var nearest := []
	for field in fields:
		var away := func(id): return layout.walkers[id].at.distance_to(fields[field].middle)
		var near := outside.filter(func(id): return away.call(id) < Feel.HERD_NEAR)
		if near.size() > nearest.size():
			near.sort_custom(func(one, other): return away.call(one) < away.call(other))
			nearest = near
			gate = field
	if nearest.is_empty():
		is_next = false
		return
	_her = her
	state = ASKS
	_left = Feel.HERD_ASKS
	for id in nearest.slice(0, Feel.HERD_MOST):
		var one := Member.new()
		one.id = id
		one.it = layout.walkers[id]
		members.append(one)

## One sheep after the other gets a place in the field and a way to it. Until she woofs, those that have one stand still.
func _ask(waiting: Array) -> void:
	for one in members:
		if one.route:
			walkers.hold(one.id)
	var open := members.filter(func(one): return one.route.is_empty())
	var is_late := _left <= 0 and open.size() < members.size()
	if open and not is_late:
		_ask_one(open[0], waiting)
		return
	if open and open[0].search:
		_give_up(open[0])
	members = members.filter(func(one): return not one.route.is_empty())
	if members.is_empty() or _left < -Feel.HERD_RUNS:
		_rest(Feel.HERD_FIRST)
	elif not visits.partner and layout.walkers[_her].bow == 0 and _is_free(_her, waiting):
		members.sort_custom(func(one, other): return _length(one) < _length(other))
		state = RUNS
		_left = Feel.HERD_RUNS
		walkers.hold(_her)
		_search = _search_behind(members.back())

func _ask_one(one: Member, waiting: Array) -> void:
	if not one.search:
		if not _give_place(one):
			_give_up(one)
			return
		one.search = _search_in(one)
	one.search.step(Feel.WAY_CELLS)
	if not one.search.is_done:
		return
	if one.search.route.is_empty() or not _is_free(one.id, waiting):
		_give_up(one)
		return
	_set_off(one)
	walkers.hold(one.id)

## It may have walked on during the search. Then it goes back first if it has to.
func _set_off(one: Member) -> void:
	one.route = one.search.route
	if one.route and not one.search.is_open(one.it.at, one.route[0]):
		one.route.push_front(one.search.from)
	one.search = null

func _give_up(one: Member) -> void:
	_again[one.id] = _clock + Feel.HERD_BLOCKED
	members.erase(one)

static func _length(one: Member) -> float:
	var length := one.it.at.distance_to(one.route[0])
	for i in one.route.size() - 1:
		length += one.route[i].distance_to(one.route[i + 1])
	return length

## The innermost place where it has room, so that the first ones do not stand in the way of the last.
func _give_place(one: Member) -> bool:
	var cells: Array = fields[gate].cells.keys()
	cells.reverse()
	for cell in cells:
		var place := Vector2(cell) + Vector2(0.5, 0.5)
		if not members.any(func(other): return other != one and other.to == place) and layout.is_open("sheep", place) and not layout.is_on_road("sheep", place) \
				and not layout.is_crowded(Scenery.WALKERS.sheep, place, place, one.id):
			one.to = place
			return true
	return false

func _search_in(one: Member) -> Ways:
	var together := {_her: true}
	for other in members:
		together[other.id] = true
	var to := one.to
	var middle: Vector2 = fields[gate].middle
	# Without this object itself, or the two would keep each other in memory.
	var on := layout
	var cells: Dictionary = fields[gate].cells
	var left := func(at): return Ways.length(at, to) if Ways.is_in(on, cells, at) else Ways.length(at, middle) + Ways.length(middle, to)
	return Ways.begin(layout, one.id, func(at): return at == to, left, Feel.WAY_FAR, together)

## To the side of this sheep that is away from its way.
func _search_behind(last: Member) -> Ways:
	var at := last.it.at
	var ahead := (last.route[0] - at).normalized()
	return Ways.begin(layout, _her, func(place): return place.distance_to(at) < Feel.HERD_BEHIND + 0.6 and (place - at).dot(ahead) < -0.3, func(place): return Ways.length(place, at), Feel.WAY_FAR)

func _run_behind() -> void:
	if members.is_empty():
		_rest(Feel.HERD_FIRST)
		return
	for one in members:
		walkers.hold(one.id)
	var her: Layout.Walker = layout.walkers[_her]
	if _left > 0 and _search:
		walkers.hold(_her)
		_search.step(2 * Feel.WAY_CELLS)
		if _search.is_done:
			_route = _search.route
			_search = null
		return
	if _left > 0 and walkers.follow(_her, _route, Feel.RUN):
		return
	# All set off now, also if she has found no way to them.
	walkers.hold(_her)
	if her.goal == her.at:
		her.heading = (members.back().it.at - her.at).angle()
	_sent = her.at
	woofs.sound_from(her.at)
	state = DRIVES
	_left = Feel.HERD_TIME
	_trail.assign([members.back().it.at])
	for i in members.size():
		members[i].waits = Feel.HERD_STARTS + i * Feel.HERD_APART

func _drive(delta: float, waiting: Array) -> void:
	for one in members.filter(func(one): return not one.is_in):
		_lead(one, delta, waiting)
	var outside := members.filter(func(one): return not one.is_in)
	if outside and _left > 0:
		_walk_behind(outside.back())
		return
	for one in outside:
		_give_up(one)
	if members.is_empty() or layout.is_on_road("shepherd", layout.walkers[_her].at):
		_rest(Feel.HERD_NEXT)
		return
	state = PRAISES
	_left = Feel.HERD_PRAISES

func _praise(delta: float) -> void:
	var her: Layout.Walker = layout.walkers[_her]
	walkers.hold(_her)
	if her.bow < 1:
		her.bow = minf(1, her.bow + delta / Feel.BOW_TIME)
		if her.bow == 1:
			visits.heart = 0
	if _left <= 0:
		_rest(Feel.HERD_NEXT)

func _lead(one: Member, delta: float, waiting: Array) -> void:
	one.waits -= delta
	if one.id in waiting:
		walkers.hold(one.id)
	if one.it.jumps > 0 or one.id in waiting:
		one.route.clear()
		return
	if one.search or one.waits > 0:
		walkers.hold(one.id)
		if one.search:
			_search_on(one)
		return
	if one.it.at == one.to:
		_arrive(one)
	elif walkers.follow(one.id, one.route, Feel.HERD_PACE):
		one.tries = 0
	elif one.tries > Feel.HERD_TRIES:
		if _is_in(gate, one.it.at):
			_arrive(one)
		else:
			_give_up(one)
	else:
		_look_again(one)

func _search_on(one: Member) -> void:
	one.search.step(Feel.WAY_CELLS)
	if one.search.is_done:
		_set_off(one)
		if one.route.is_empty():
			one.waits = Feel.HERD_RETRY
			one.tries += 1

func _look_again(one: Member) -> void:
	if one.route.is_empty() and walkers.send(one.id, one.to, Feel.HERD_PACE):
		one.route = [one.to]
		return
	walkers.hold(one.id)
	one.waits = Feel.HERD_RETRY
	one.tries += 1
	if one.route:
		_make_way(one)
	if one.route.is_empty() or one.tries % 3 == 0:
		if not layout.is_crowded(Scenery.WALKERS.sheep, one.to, one.to, one.id) or _give_place(one):
			one.search = _search_in(one)

## Whoever rests in the way of this sheep goes aside: another animal, a person, the shepherd, or a sheep that is in already.
func _make_way(one: Member) -> void:
	var ahead := (one.route[0] - one.it.at).angle()
	var away := func(at): return Geometry2D.get_closest_point_to_segment(at, one.it.at, one.route[0]).distance_to(at)
	for id in layout.walkers:
		var it: Layout.Walker = layout.walkers[id]
		var room: float = Scenery.WALKERS.sheep + Scenery.WALKERS[layout.pieces[id].kind]
		if it == one.it or it.at != it.goal or walkers.fed.has(id) or walkers.fetching.has(id) or walkers.rides.has(id) or layout.pieces[id].kind == "ball" or members.any(func(other): return other.id == id and not other.is_in):
			continue
		if away.call(it.at) >= room:
			continue
		for angle in ASIDE:
			for by in ASIDE_BY:
				var goal: Vector2 = it.at + Vector2.from_angle(ahead + angle) * by
				if away.call(goal) >= room and walkers.send(id, goal, Feel.WALK):
					layout.pieces[id].cell = Vector2i(it.goal.floor())
					return

func _arrive(one: Member) -> void:
	one.is_in = true
	layout.pieces[one.id].cell = Vector2i(one.it.at.floor())
	Walkers.halt(one.it, randf_range(Feel.REST_LEAST, Feel.REST_MOST))
	one.it.hop()

## In the steps of the last one, and never into the gate.
func _walk_behind(last: Member) -> void:
	var her: Layout.Walker = layout.walkers[_her]
	if last.it.at.distance_to(_trail.back()) > 0.25:
		_trail.append(last.it.at)
	# One that a finger has stopped rests too, but elsewhere.
	if her.goal != her.at or her.at != _sent and her.rest > Feel.VISIT_WAITS:
		return
	walkers.hold(_her)
	if her.at.distance_to(last.it.at) < Feel.HERD_BEHIND + 0.15 or _clock < _follows:
		return
	_follows = _clock + Feel.HERD_FOLLOWS
	var nearer := her.at.distance_to(last.it.at) - Feel.WALK_STEP
	for i in range(_trail.size() - 1, maxi(-1, _trail.size() - 1 - Feel.HERD_TRAIL), -1):
		var at := _trail[i]
		if at.distance_to(last.it.at) < Feel.HERD_BEHIND or at.distance_to(fields[gate].middle) < Feel.HERD_BEFORE_GATE or _is_in(gate, at):
			continue
		if at.distance_to(last.it.at) < nearer and walkers.send(_her, at, Feel.HERD_FOLLOW_PACE):
			_sent = at
			return

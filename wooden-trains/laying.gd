extends RefCounted

## One stroke of a finger that lays track behind itself, and closes the gap when it lifts.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const STRIDE := 0.25

## By heading, for a straight, a right and a left curve, and both bends: the piece, its layers from the cell ahead, and the step to
## its far joint.
static var _ways := _all_ways([["straight", 0, 0], ["curve", 0, 0], ["curve", 1, 1], ["bend_right", 0, 0], ["bend_left", 0, 0]])
## The same for a right and a left tight curve, which take the place of curves that do not fit.
static var _tight_ways := _all_ways([["tight_curve", 0, 0], ["tight_curve", 1, 1]])
static var _all_kinds_of_ways := range(4).map(func(heading): return _ways[heading] + _tight_ways[heading])
## By the place and heading of a joint, as seen from another that points east: the length of the shortest way there on a bare floor,
## without tight curves and with them.
static var _shortest := _all_shortest(_ways)
static var _shortest_with_tight := _all_shortest(_all_kinds_of_ways)

var layout: Layout
var from: Vector2
var finger: Vector2
## Drawn along behind the finger as if on a short string, so that the way from here to the finger is its course without the wobble.
var tail: Vector2
## The joint that the first piece is entered through.
var start: Vector3i
var goes_on := false
var is_drawing := false
## Each entry is a piece's id and the joint after it.
var laid := []
## Whether a line may only join an end that lies ahead of it, however near the finger is.
var _only_ahead := false
## Every piece with a higher id than this was laid by the stroke itself.
var _last_before := 0
## Layers for pieces that do not lie yet.
var _kept: Array[Vector3i] = []
var _plan := {}
var _planned_for := []

static func _all_ways(kinds: Array) -> Array:
	var all := []
	for heading in 4:
		var ways := []
		for way in kinds:
			var turn: int = (heading + way[1]) % 4
			var ends := Kinds.ends(way[0], Vector2i.ZERO, turn)
			var entry := Kinds.opposite(ends[way[2]])
			var far: Vector3i = ends[1 - way[2]]
			var cell := -Kinds.cell_ahead(entry)
			ways.append({"kind": way[0], "turn": turn, "cell": cell, "layers": Kinds.layers(way[0], cell, turn),
				"step": Vector2i(far.x - entry.x, far.y - entry.y), "heading": far.z})
		all.append(ways)
	return all

static func _all_shortest(ways: Array) -> Dictionary:
	var found := {Vector3i.ZERO: 0.0}
	var queue := [Vector3i.ZERO]
	var at := 0
	while at < queue.size():
		var joint: Vector3i = queue[at]
		at += 1
		for way in ways[joint.z]:
			var after := _after(joint, way)
			var length: float = found[joint] + Kinds.ALL[way.kind].length
			if length <= Feel.CLOSE_LENGTH and length < found.get(after, INF) - 0.001:
				found[after] = length
				queue.append(after)
	return found

static func _length_between(from: Vector3i, to: Vector3i, with_tight: bool) -> float:
	var step := Kinds.turned(Vector2i(to.x - from.x, to.y - from.y), (4 - from.z) % 4)
	return (_shortest_with_tight if with_tight else _shortest).get(Vector3i(step.x, step.y, posmod(to.z - from.z, 4)), INF)

## Returns null where no track can start. `others` are the strokes of the other fingers. `is_bare` says whether the finger covers only
## the floor.
static func begin(on: Layout, at: Vector2, others := [], is_bare := on.is_free(Vector2i(at.floor()))) -> RefCounted:
	var stroke := new()
	stroke.layout = on
	stroke.from = at
	stroke.finger = at
	stroke.tail = at
	stroke._last_before = on.pieces.keys().max() if on.pieces else 0
	var in_use := others.map(func(other): return other.end())
	var nearest := Feel.REACH_END
	for end in on.open_ends() if is_bare else on.loose_ends():
		var distance := at.distance_to(Kinds.place_of(end) + Vector2(Kinds.STEPS[end.z]) / 2)
		if distance <= nearest and end not in in_use:
			nearest = distance
			stroke.start = end
			stroke.goes_on = true
	if stroke.goes_on:
		stroke._take_over(others)
	return stroke if stroke.goes_on or is_bare else null

## The line up to here becomes part of this stroke, as if the finger that drew it had never lifted. It begins after the last piece
## that nobody draws.
func _take_over(others: Array) -> void:
	var held := {}
	for other in others:
		for entry in other.laid:
			held[entry[0]] = true
	var entry := layout.next(Kinds.opposite(start))
	while entry != Vector2i.ZERO and not held.has(entry.x) and layout.pieces[entry.x].kind in Kinds.LINES:
		laid.append([entry.x, start])
		start = Kinds.opposite(layout.ends(entry.x)[1 if entry.y > 0 else 0])
		entry = layout.next(Kinds.opposite(start))
	laid.reverse()

## Someone has lifted this piece out of the line, and the stroke goes on with the part after it.
func lose(id: int) -> void:
	for i in laid.size():
		if laid[i][0] == id:
			start = laid[i][1]
			laid = laid.slice(i + 1)
			goes_on = true
			return

## Where a held piece would land at this point: {place, take, put, joins}. It takes the place with the most joints, and then the
## nearest. Rather than take the place of other pieces, `take`, it goes on from an open end. If some of its ends are still open near other ones, the game lays the missing pieces between them. Without any place it stays where it
## was, or `place` is empty if `own`, its id on the table, is 0. `known` keeps the missing pieces of earlier calls.
static func drop(on: Layout, piece: Dictionary, at: Vector2, known: Dictionary, own: int, grip := Vector2.ZERO) -> Dictionary:
	if known.get("version") != on.version:
		known.clear()
		known.version = on.version
	var best := {"place": piece if own else {}, "take": [], "put": [], "joins": []}
	var most := -INF
	var nearest := INF
	for found in on.places_near(piece, at, own, grip):
		var gaps := []
		if found.joints and found.joints.size() < Kinds.ALL[piece.kind].ends.size():
			if not known.has(found.place):
				known[found.place] = _fill(on, own, found)
			gaps = known[found.place].filter(func(gap): return found.middle.distance_to(Kinds.place_of(gap.goal)) <= Feel.reach_join(piece.kind))
		var joined: int = found.joints.size() * 2 + gaps.size() - (0 if found.take.is_empty() else 1 if found.is_near else 3)
		# A gate goes into a fence rather than beside it.
		if found.is_in_fence:
			joined = 1
		if joined > most or joined == most and found.distance < nearest - 0.001:
			most = joined
			nearest = found.distance
			best = {"place": found.place, "take": found.take, "put": [], "joins": found.joints + gaps.map(func(gap): return gap.goal)}
			for gap in gaps:
				best.put.append_array(gap.put)
	return best

## For each end that is still open, the pieces that join it to another one: {put, goal}.
static func _fill(on: Layout, own: int, found: Dictionary) -> Array:
	var gaps := []
	var place: Dictionary = found.place
	var kept := Kinds.layers(place.kind, place.cell, place.turn)
	var taken: Array = found.joints.map(Kinds.opposite)
	var gone := []
	for id in found.take:
		gone.append_array(on.ends(id))
	for open in Kinds.ends(place.kind, place.cell, place.turn):
		if open not in found.joints:
			var stroke := new()
			stroke.layout = on
			stroke._only_ahead = true
			stroke._kept = kept
			stroke.finger = Kinds.place_of(open)
			var goals := on.loose_ends().filter(func(end): return end not in taken and end not in gone and stroke._distance(end) <= Feel.REACH_CLOSE).map(Kinds.opposite)
			var gap := stroke._search([{"joint": open, "ids": [own] + found.take, "cost": 0.0}], goals, Feel.CLOSE_PIECES, INF) if goals else {}
			if gap:
				gaps.append(gap)
				taken.append(Kinds.opposite(gap.goal))
				for piece in gap.put:
					kept.append_array(Kinds.layers(piece[0], piece[1], piece[2]))
	return gaps

func end() -> Vector3i:
	return laid.back()[1] if laid else start

func move(to: Vector2) -> void:
	var before := finger
	for i in ceili(before.distance_to(to) / STRIDE):
		finger = finger.move_toward(to, STRIDE)
		tail = finger + (tail - finger).limit_length(Feel.STRING)
		_follow()

func _follow() -> void:
	if not is_drawing and from.distance_to(finger) < Feel.START:
		return
	if not is_drawing and goes_on and laid.is_empty():
		_choose_side()
	is_drawing = true
	if laid.is_empty() and not goes_on:
		var travel := finger - from
		if travel.length() < Feel.START:
			return
		var heading := (0 if travel.x > 0 else 2) if absf(travel.x) > absf(travel.y) else (1 if travel.y > 0 else 3)
		var middle := Vector2i(from.floor()) * 2 + Vector2i.ONE - Kinds.STEPS[heading]
		start = Vector3i(middle.x, middle.y, heading)
	while _lay() or _take_back() or _turn_out() or _lay(_tight_ways) or _turn_out(_tight_ways) or _pass_through():
		pass

## A finger that came down on a cross or a switch says only by its first movement which of the open ends it means.
func _choose_side() -> void:
	var toy := layout.next(Kinds.opposite(start)).x
	for end in layout.ends(toy) if toy else []:
		if end in layout.loose_ends() and _distance_ahead(end) < _distance_ahead(start):
			start = end

func _distance_ahead(end: Vector3i) -> float:
	return finger.distance_to(Kinds.place_of(end) + Vector2(Kinds.STEPS[end.z]) / 2)

## A line that has come to a cross or a turntable goes on behind it once the finger is there.
func _pass_through() -> bool:
	var entry := layout.next(end())
	if entry == Vector2i.ZERO or layout.pieces[entry.x].kind not in ["cross", "turntable"]:
		return false
	var far := layout.far_joint(entry)
	if layout.next(far) != Vector2i.ZERO or (finger - Kinds.place_of(far)).dot(Kinds.STEPS[far.z]) < Feel.START:
		return false
	start = far
	laid.clear()
	goes_on = true
	return true

func _lay(ways := _ways) -> bool:
	return _lay_from(end(), finger.distance_to(Kinds.place_of(end())) - Feel.NEARER, ways)

## Lays the piece that ends nearest to the finger, and at most this far from it, in the place of the last pieces, whose ids are given.
func _lay_from(joint: Vector3i, nearest: float, ways: Array, instead_of := [], is_blocked := false) -> bool:
	var best := {}
	for way in ways[joint.z]:
		var distance := finger.distance_to(Kinds.place_of(_after(joint, way)))
		if distance <= nearest and (is_blocked or _is_meant(way, joint)) and _can_lay(way, joint, instead_of) and not (way.kind == "tight_curve" and _has_room_for_curve(way, joint, instead_of)):
			nearest = distance
			best = way
	if best.is_empty():
		return false
	for id in instead_of:
		layout.take(id)
	laid.resize(laid.size() - instead_of.size())
	laid.append([layout.put(best.kind, Kinds.cell_ahead(joint) + best.cell, best.turn), _after(joint, best)])
	return true

## Whether a curve fits that turns the same way as this tight one: from the same joint, or into the same row of cells in the place of
## the straight before it.
func _has_room_for_curve(tight: Dictionary, joint: Vector3i, without: Array) -> bool:
	var curve: Dictionary = _ways[joint.z].filter(func(way): return way.kind == "curve" and way.heading == tight.heading)[0]
	if _can_lay(curve, joint, without):
		return true
	var last: Array = laid[-without.size() - 1] if laid.size() > without.size() else []
	if last.is_empty() or layout.pieces[last[0]].kind != "straight" or layout.busy.has(last[0]):
		return false
	var step := Kinds.STEPS[joint.z] * 2
	return _can_lay(curve, joint - Vector3i(step.x, step.y, 0), without + [last[0]])

## Whether the finger really leaves the line that runs straight on from this joint, and does not only wobble or drift.
func _is_meant(way: Dictionary, joint: Vector3i) -> bool:
	if way.kind == "straight":
		return true
	var ahead := Vector2(Kinds.STEPS[joint.z])
	var side := signf(ahead.cross(way.step))
	var aside := ahead.cross(finger - Kinds.place_of(joint)) * side
	if way.kind.begins_with("bend"):
		return aside >= Feel.BEND_ASIDE
	var course := finger - tail
	return aside + Feel.CURVE_AHEAD * ahead.cross(course) * side / maxf(absf(ahead.dot(course)), 0.1) >= Feel.CURVE_ASIDE

func _take_back() -> bool:
	if laid.is_empty():
		return false
	var before: Vector3i = laid[-2][1] if laid.size() > 1 else start
	var distance := finger.distance_to(Kinds.place_of(end()))
	if distance > Feel.REACH_TAKE_BACK and layout.next(end()) != Vector2i.ZERO:
		return false
	if finger.distance_to(Kinds.place_of(before)) > distance - Feel.NEARER:
		return false
	if not layout.take(laid.back()[0]):
		return false
	laid.pop_back()
	if laid.is_empty():
		from = finger
		goes_on = layout.next(Kinds.opposite(start)) != Vector2i.ZERO
	return true

## Takes up the last pieces and lays one that ends nearer: where the finger has left a straight line, and where the line has run into
## something, such as its own hook. Only in the second case may that be track that lay there before.
func _turn_out(ways := _ways) -> bool:
	if layout.next(end()) != Vector2i.ZERO:
		return false
	var distance := finger.distance_to(Kinds.place_of(end()))
	var is_blocked := distance > Feel.LEFT_BEHIND
	var ids := []
	for cut in range(1, mini(Feel.CLOSE_TAKE_BACK if is_blocked else 2, laid.size() - 1) + 1):
		var id: int = laid[-cut][0]
		if layout.busy.has(id) or not is_blocked and (id <= _last_before or layout.pieces[id].kind != "straight"):
			return false
		ids.append(id)
		var joint: Vector3i = laid[-cut - 1][1]
		var most := minf(distance, finger.distance_to(Kinds.place_of(joint))) - (Feel.NEARER if is_blocked else Feel.NEARER_TURNED)
		if _lay_from(joint, most, ways, ids, is_blocked):
			return true
	return false

## Whether a piece fits, once some pieces are taken up. A line crosses other track only after the finger has crossed it.
func _can_lay(way: Dictionary, joint: Vector3i, without := []) -> bool:
	var ahead := Kinds.cell_ahead(joint)
	for layer in way.layers:
		var owner := layout.owner(layer + Vector3i(ahead.x, ahead.y, 0))
		if owner and owner not in without:
			return false
	if way.kind != "straight" or _owner_across(joint) in [0] + without:
		return true
	return (finger - Kinds.place_of(_after(joint, way))).dot(Kinds.STEPS[joint.z]) >= 0

## The piece that a straight from this joint would cross or go below, or 0.
func _owner_across(joint: Vector3i) -> int:
	var ahead := Kinds.cell_ahead(joint)
	return layout.owner(Vector3i(ahead.x, ahead.y, 1 - joint.z % 2))

static func _after(joint: Vector3i, way: Dictionary) -> Vector3i:
	return Vector3i(joint.x + way.step.x, joint.y + way.step.y, way.heading)

## What a lift would do now: {take: [ids], put: [[kind, cell, turn]], join}, where join is the open end that it reaches, or nothing.
func plan() -> Dictionary:
	if not is_drawing or laid.is_empty() and not goes_on or layout.next(end()) != Vector2i.ZERO:
		return {}
	# An end that is blocked now may be free once some of the stroke is taken back.
	var ends := layout.loose_ends().filter(func(loose): return loose != end() and _reaches(loose))
	ends.sort_custom(func(one, other): return _distance(one) < _distance(other))
	var goals := ends.map(Kinds.opposite)
	var near := ends.filter(func(loose): return _distance(loose) <= Feel.REACH_JOIN).size()
	var may_go := laid.slice(0, Feel.CLOSE_TAKE_BACK) + laid.slice(-Feel.CLOSE_TAKE_BACK)
	var asked := [end(), layout.version, goals, near, may_go.filter(func(entry): return layout.is_in_use(entry[0]))]
	if asked != _planned_for:
		_planned_for = asked
		_plan = _find_plan(goals) if goals else {}
	return _plan

## An end further from the finger must lie ahead of it: not one that the finger has passed.
func _reaches(loose: Vector3i) -> bool:
	var is_ahead := (finger - Kinds.place_of(loose)).dot(Kinds.STEPS[loose.z]) > 0
	return _distance(loose) <= (Feel.REACH_CLOSE if is_ahead or loose == Kinds.opposite(start) else Feel.REACH_JOIN)

func _distance(joint: Vector3i) -> float:
	return finger.distance_to(Kinds.place_of(joint))

func close() -> bool:
	var found := plan()
	if found.is_empty():
		return false
	for id in found.take:
		layout.take(id)
	for piece in found.put:
		layout.put(piece[0], piece[1], piece[2])
	return true

## The way to one of these joints that changes least.
func _find_plan(goals: Array) -> Dictionary:
	var most_taken := clampi(laid.size() - 1, 0, Feel.CLOSE_TAKE_BACK)
	var found := {}
	var others := goals.filter(func(goal): return goal != start)
	if others:
		found = _search(_cuts(0, most_taken), others, Feel.CLOSE_PIECES, INF)
	if start in goals:
		# The game never adds more than the finger drew, or a short straight would become a loop. A tight curve soon leads a line back
		# near its start, so it counts as three pieces less.
		var tight := laid.filter(func(entry): return layout.pieces[entry[0]].kind == "tight_curve").size()
		var most_added := clampi(laid.size() - 3 * tight, 0, Feel.CLOSE_PIECES)
		for from_start in most_taken + 1:
			var goal: Vector3i = laid[from_start - 1][1] if from_start else start
			# Tight curves would lead even a short line back, so with them the finger must have come near the start.
			var loop := _search(_cuts(from_start, most_taken), [goal], most_added, found.get("cost", INF), _distance(start) <= Feel.REACH_JOIN)
			if loop:
				found = loop
				found.goal = start
	return {"take": found.take, "put": found.put, "join": Kinds.opposite(found.goal)} if found else {}

## The joints from which the stroke could go on, once some pieces at its start and its end are taken back: {joint, ids, cost}.
func _cuts(from_start: int, most: int) -> Array:
	var found := []
	for cut in range(most - from_start + 1):
		var taken := laid.slice(0, from_start) + laid.slice(laid.size() - cut)
		var ids := taken.map(func(entry): return entry[0])
		if ids.any(layout.is_in_use):
			break
		found.append({"joint": laid[-cut - 1][1] if laid else start, "ids": ids, "cost": ids.reduce(func(sum, id): return sum + layout.length(id), 0.0) * Feel.TAKEN_COST})
	return found

## A way without tight curves, or one with them where that is much shorter or the only one.
func _search(cuts: Array, goals: Array, most: int, limit: float, may_be_tight := true) -> Dictionary:
	var found := _search_with(false, cuts, goals, most, limit)
	if not may_be_tight:
		return found
	var with_tight := _search_with(true, cuts, goals, most, minf(limit, found.get("cost", INF)))
	if not found or with_tight and with_tight.added <= found.added - Feel.TIGHT_SAVES:
		return with_tight
	return found

## The least cost first. An end further from the finger costs more. In `added`, the track that is taken back counts as saved.
func _search_with(with_tight: bool, cuts: Array, goals: Array, most: int, limit: float) -> Dictionary:
	var ways := _all_kinds_of_ways if with_tight else _ways
	var ends := {}
	for goal in goals:
		ends[goal] = _distance(goal) * Feel.FAR_END_COST
	var seen := {}
	# Each entry is a joint, the entry before it, how many pieces led to it, the last of them, the cost up to here, and the cut.
	var entries := []
	# The entries by the least cost of a way through them, in steps of a quarter cell.
	var queue := []
	for cut in cuts:
		if cut.cost < limit:
			cut.most = {}
			for goal in goals:
				cut.most[goal] = _most_length(cut.joint, goal, with_tight)
			_enter(queue, entries, [cut.joint, -1, 0, {}, cut.cost, cut], ends, with_tight)
	var step := 0
	while step < queue.size() and step * STRIDE < limit and entries.size() < Feel.CLOSE_EFFORT:
		if queue[step].is_empty():
			step += 1
			continue
		var at: int = queue[step].pop_back()
		var entry: Array = entries[at]
		var joint: Vector3i = entry[0]
		var key := [joint, entry[5].joint]
		if seen.has(key):
			continue
		seen[key] = true
		if ends.has(joint):
			return {"take": entry[5].ids, "put": _pieces_to(entries, at), "goal": joint, "cost": entry[4] + ends[joint],
				"added": entry[4] + ends[joint] - entry[5].cost * (1 + 1 / Feel.TAKEN_COST)}
		if entry[2] == most:
			continue
		var ahead := Kinds.cell_ahead(joint)
		for way in ways[joint.z]:
			if way.layers.all(func(layer): return _can_use(layer + Vector3i(ahead.x, ahead.y, 0), entry[5].ids, entries, at)):
				var cost: float = Kinds.ALL[way.kind].length + (Feel.CROSSING_COST if way.kind == "straight" and _owner_across(joint) not in [0] + entry[5].ids else 0.0)
				_enter(queue, entries, [_after(joint, way), at, entry[2] + 1, way, entry[4] + cost, entry[5]], ends, with_tight)
	return {}

func _enter(queue: Array, entries: Array, entry: Array, ends: Dictionary, with_tight: bool) -> void:
	var least := INF
	for goal in ends:
		var left := _length_between(entry[0], goal, with_tight)
		if entry[4] - entry[5].cost + left <= entry[5].most[goal]:
			least = minf(least, left + ends[goal])
	if least == INF:
		return
	var step := int((entry[4] + least) / STRIDE)
	while queue.size() <= step:
		queue.append([])
	queue[step].append(entries.size())
	entries.append(entry)

## The most cells of track that lead from here to a joint. To an end further from the finger, a line neither turns back nor makes a
## detour, so that it can pass other track. Tight curves lead anywhere, so a way with them must be direct.
func _most_length(joint: Vector3i, goal: Vector3i, with_tight: bool) -> float:
	var distance := Kinds.place_of(joint).distance_to(Kinds.place_of(goal))
	var most := 0.0 if goal.z == (joint.z + 2) % 4 else distance * 1.6 + 1
	if goal == start or not _only_ahead and _distance(goal) <= Feel.REACH_JOIN:
		most = Feel.CLOSE_LENGTH
	return minf(most, distance * 1.5 + 0.5) if with_tight else most

func _can_use(layer: Vector3i, ignored: Array, queue: Array, at: int) -> bool:
	if layer in _kept:
		return false
	var owner := layout.owner(layer)
	if owner and owner not in ignored:
		return false
	while queue[at][1] >= 0:
		var before: int = queue[at][1]
		var ahead := Kinds.cell_ahead(queue[before][0])
		if queue[at][3].layers.any(func(own): return own.x == layer.x - ahead.x and own.y == layer.y - ahead.y):
			return false
		at = before
	return true

func _pieces_to(queue: Array, at: int) -> Array:
	var found := []
	while queue[at][1] >= 0:
		var way: Dictionary = queue[at][3]
		at = queue[at][1]
		found.push_front([way.kind, Kinds.cell_ahead(queue[at][0]) + way.cell, way.turn])
	return found

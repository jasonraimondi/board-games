extends RefCounted

## The shepherd runs to the people near her, one after the other. Beside each she stretches down to play, and then a heart pops up over
## her. Now and then she plays like this in front of the other dog, without a heart. A visit just ends when anything gets in its way. In a
## hand she is not among the walkers.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Walkers := preload("res://walkers.gd")
enum {STROLLS, SEEKS, RUNS, TURNS, BOWS}
## She looks for a place beside someone at these angles, the nearest one first.
const ASIDE := [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]
## If something is in the way, she looks for a way around it in this many frames, twice in each.
const DETOURS := 20

var layout: Layout
var walkers: Walkers
## The one that she visits, or null.
var partner: Layout.Walker = null
## The seconds since the last heart popped up.
var heart := INF
var _her: Layout.Walker = null
var _state := STROLLS
## The seconds until she looks for someone, or gets up.
var _left := 0.0
var _clock := 0.0
var _whom := 0
## Where the partner stands.
var _where := Vector2.ZERO
## Where she is going or stands, and where to after that.
var _goal := Vector2.ZERO
var _route: Array[Vector2] = []
var _tries := 0
## By id, when she likes to visit that one again.
var _again := {}

func _init(on: Layout, with: Walkers) -> void:
	layout = on
	walkers = with

## The id of the shepherd if she stands on the table, or 0.
static func shepherd(on: Layout) -> int:
	for id in on.walkers:
		if on.pieces[id].kind == "shepherd":
			return id
	return 0

## Must be called once in every frame, after the animals have walked.
func advance(delta: float) -> void:
	_clock += delta
	heart += delta
	var id := shepherd(layout)
	var her: Layout.Walker = layout.walkers.get(id)
	if her != _her:
		_her = her
		heart = INF
		_again.clear()
		_leave(Feel.VISIT_FIRST)
	if not her:
		return
	_left -= delta
	if walkers.herded.has(id) or walkers.fetching.has(id):
		_leave(Feel.VISIT_NEXT)
		return
	if _state != STROLLS and _is_disturbed():
		_leave(Feel.VISIT_AGAIN)
	if _state != STROLLS:
		Walkers.halt(partner, Feel.VISIT_WAITS)
		partner.heading = rotate_toward(partner.heading, (her.at - partner.at).angle(), Feel.WALK_TURN * delta)
	match _state:
		STROLLS:
			if _left <= 0 and her.bow == 0 and her.jumps == 0:
				_look_around()
		SEEKS:
			_seek(id)
		RUNS:
			if her.at == _goal:
				_go_on(id)
		TURNS:
			Walkers.halt(her, Feel.VISIT_WAITS)
			var ahead := (partner.at - her.at).angle()
			her.heading = rotate_toward(her.heading, ahead, Feel.WALK_TURN * delta)
			if absf(angle_difference(her.heading, ahead)) < 0.01:
				_state = BOWS
				_left = Feel.BOW_LASTS
				_again[_whom] = _clock + (randf_range(Feel.VISIT_LEAST, Feel.VISIT_MOST) if _is_person(_whom) else randf_range(Feel.PLAY_LEAST, Feel.PLAY_MOST))
		BOWS:
			Walkers.halt(her, Feel.VISIT_WAITS)
			var was_down := her.bow == 1
			her.bow = minf(1, her.bow + delta / Feel.BOW_TIME)
			if her.bow == 1 and not was_down and _is_person(_whom):
				heart = 0
			if _left <= 0:
				_leave(Feel.VISIT_NEXT)
	if _state != BOWS and her.bow > 0:
		her.bow = maxf(0, her.bow - delta / Feel.BOW_TIME)
		her.rest = maxf(her.rest, 0.1)

func _leave(pause: float) -> void:
	_state = STROLLS
	_left = pause
	partner = null
	_route.clear()

func _is_person(id: int) -> bool:
	return layout.pieces[id].kind in Scenery.PEOPLE

## Whether someone took or moved one of the two, or one of them can not stay where it is.
func _is_disturbed() -> bool:
	if layout.walkers.get(_whom) != partner or partner.at != _where or partner.goal != partner.at:
		return true
	if layout.is_on_road(layout.pieces[_whom].kind, partner.at):
		return true
	match _state:
		RUNS:
			return _her.goal != _goal
		TURNS, BOWS:
			return _her.at != _goal or layout.is_on_road("shepherd", _her.at)
	return false

## People come before dogs, those whom she has not met for longest before others, and near ones before far ones.
func _look_around() -> void:
	_left = Feel.VISIT_LOOKS
	var best := []
	for id in layout.walkers:
		var kind: String = layout.pieces[id].kind
		var it: Layout.Walker = layout.walkers[id]
		var away := it.at.distance_to(_her.at)
		if walkers.fed.has(id) or walkers.fetching.has(id) or walkers.rides.has(id) or away > Feel.VISIT_NEAR or kind not in Scenery.PEOPLE and kind != "dog":
			continue
		if kind == "dog" and not _again.has(id):
			_again[id] = _clock + randf_range(Feel.PLAY_FIRST_LEAST, Feel.PLAY_FIRST_MOST)
		var rank := [int(kind == "dog"), _again.get(id, 0.0), away, id]
		if rank[1] <= _clock and it.jumps == 0 and (best.is_empty() or rank < best) and not layout.is_on_road(kind, it.at):
			best = rank
	if best:
		_whom = best[3]
		partner = layout.walkers[_whom]
		Walkers.halt(partner, Feel.VISIT_WAITS)
		_where = partner.at
		_state = SEEKS
		_tries = 0

func _seek(id: int) -> void:
	var beside: float = Scenery.WALKERS["shepherd"] + Scenery.WALKERS[layout.pieces[_whom].kind] + 0.02
	if _her.at.distance_to(partner.at) < beside + Feel.WALK_STEP and not layout.is_on_road("shepherd", _her.at):
		_stand()
		return
	if _tries == 0:
		var goal := _place_beside(id, _her.at, beside, ASIDE)
		if goal != _her.at:
			_route = [goal]
	for i in 2 if _tries else 0:
		var corner := _her.at + Vector2.from_angle(randf_range(0, TAU)) * Feel.WALK_STEP * randi_range(3, 13)
		if _route.is_empty() and walkers.may_go(id, _her.at, corner):
			var goal := _place_beside(id, corner, beside, ASIDE.slice(0, 3))
			if goal != corner:
				_route = [corner, goal]
	_tries += 1
	if _route:
		_go_on(id)
	elif _tries > DETOURS:
		_again[_whom] = _clock + Feel.VISIT_BLOCKED
		_leave(0)

## In whole steps, so that she ends upright. Returns `from` if there is none.
func _place_beside(id: int, from: Vector2, beside: float, aside: Array) -> Vector2:
	for angle in aside:
		var way := partner.at + (from - partner.at).normalized().rotated(angle) * beside - from
		var goal := from + way.normalized() * floorf(way.length() / Feel.WALK_STEP) * Feel.WALK_STEP
		if goal != from and walkers.may_go(id, from, goal):
			return goal
	return from

func _go_on(id: int) -> void:
	if _route.is_empty():
		_stand()
		return
	_goal = _route.pop_front()
	_state = RUNS
	if not walkers.send(id, _goal, Feel.RUN):
		_leave(Feel.VISIT_AGAIN)

func _stand() -> void:
	_state = TURNS
	_goal = _her.at

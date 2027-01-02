extends RefCounted

## Six small birds live with each birdhouse. They sit on roofs and trees and on the floor, and fly up when something comes close. They are
## no pieces: nothing stops for them, no finger takes them, and no file has them, because every birdhouse has its six. They follow it when it
## moves, and fly off over the side of the picture when it goes.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Rescue := preload("res://rescue.gd")
const Sizes := preload("res://sizes.gd")
const Trains := preload("res://trains.gd")
## By kind, where a bird sits on it, from the origin of its mesh.
const PERCHES := {
	"birdhouse": [Vector3(-0.13, 1.0, 0), Vector3(0.13, 1.0, 0), Vector3(0, 0.62, 0.21)],
	"tree": [Vector3(0, 1.15, 0)],
	"round_tree": [Vector3(-0.15, 0.96, 0), Vector3(0.15, 0.95, 0.04)],
	"house": [Vector3(-0.7, 0.97, 0), Vector3(-0.35, 0.97, 0), Vector3(0, 0.97, 0), Vector3(0.7, 0.97, 0)],
	"barn": [Vector3(-0.7, 1.12, 0), Vector3(-0.35, 1.12, 0), Vector3(0.3, 1.12, 0)],
	"station": [Vector3(0.55, 0.7, -0.72), Vector3(0.95, 0.7, -0.68), Vector3(1.4, 0.7, -0.75)],
	"shed": [Vector3(0.35, 1.05, 0), Vector3(0.75, 1.05, 0), Vector3(1.35, 1.05, 0)],
}
## The place on the board of a birdhouse. The roof hides it if the birdhouse is turned round.
const BOARD := 2
const DOGS := ["dog", "shepherd"]
## The perch of one on the floor.
const FLOOR := Vector2i.ZERO
## A toy that is higher than this hides a bird on the floor right behind it, and so does a bridge.
const HIDES := 0.5

class Bird:
	## Among the six. It gives the color.
	var number := 0
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var heading := 0.0
	var flies := true
	## The birdhouse, tree or roof on which it sits or will sit and the number of the place there, or FLOOR.
	var perch := FLOOR
	## Whether it will sit at `to`. Otherwise that is a place in the air, where it goes on to another one.
	var lands := false
	var from := Vector3.ZERO
	var pull := Vector3.ZERO
	var to := Vector3.ZERO
	var age := 0.0
	var time := 0.0
	## The seconds that it still sits here, and that it has sat below a control.
	var rest := 0.0
	var hidden := 0.0
	## The seconds since it landed.
	var sits := 0.0

class Flock:
	var birds: Array[Bird] = []
	var home := Vector2.ZERO

var layout: Layout
var trains: Trains
var rescue: Rescue
## By id of a birdhouse, also of one in a hand, its flock.
var flocks := {}
## Those that fly off for good.
var leaving: Array[Flock] = []
var _has_begun := false
var _known := []
var _homes := []
## The middles of the castles.
var _castles: Array[Vector2] = []
## Each as [the place, the piece and the number], for all pieces.
var _perches := []
var _pointers := []
## By train that moves, and for the rescue train by null, where its cars are.
var _rolling := {}
var _covers := []
var _frame := 0
var _searches := 0

func _init(on: Layout, with: Trains, also: Rescue) -> void:
	layout = on
	trains = with
	rescue = also

## Must be called once in every frame, after all others have moved. `held` has the ids of the pieces in hands.
func advance(delta: float, pointers: Array, held: Array) -> void:
	_frame += 1
	_searches = 0
	_pointers = pointers
	var now := [layout.version, Sizes.shown]
	var is_changed := now != _known
	if is_changed:
		_known = now
		_look_over()
	if _homes and _frame % Feel.BIRD_TURNS == 1:
		_covers = trains.seen_floor.call()[1]
	_match_flocks(held)
	_has_begun = true
	if flocks.is_empty() and leaving.is_empty():
		return
	_look_at_a_train()
	var number := 0
	for id in flocks:
		for bird in flocks[id].birds:
			number += 1
			if bird.flies:
				_fly(bird, flocks[id], delta)
			else:
				_sit(bird, flocks[id], delta, is_changed, (number + _frame) % Feel.BIRD_TURNS == 0)
	for flock in leaving:
		for bird in flock.birds.duplicate():
			_fly(bird, flock, delta)
			if bird.age >= bird.time:
				if _is_out(bird.at):
					flock.birds.erase(bird)
				else:
					_set_out(bird, _outside(bird.at))
	leaving = leaving.filter(func(flock): return not flock.birds.is_empty())

func all() -> Array[Bird]:
	var found: Array[Bird] = []
	for flock in flocks.values() + leaving:
		found.append_array(flock.birds)
	return found

## The horn of this train.
func hear(signal_name: String, train: Trains.Train) -> void:
	if signal_name == "horn" and train:
		var at := trains.cars(train)[0].origin
		for flock in flocks.values():
			for bird in flock.birds:
				if not bird.flies and _on_floor(bird.at).distance_to(at) < Feel.BIRD_HEARS:
					_fly_up(bird, flock, at)

func _look_over() -> void:
	_homes.clear()
	_castles.clear()
	_perches.clear()
	for id in layout.pieces:
		var piece: Dictionary = layout.pieces[id]
		if piece.kind == "birdhouse":
			_homes.append(id)
		if piece.kind == "castle":
			_castles.append(Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn))
		if PERCHES.has(piece.kind):
			for i in PERCHES[piece.kind].size():
				if piece.kind != "birdhouse" or i != BOARD or piece.turn != 2:
					_perches.append([perch_on(piece, i), Vector2i(id, i)])

static func perch_on(piece: Dictionary, number: int) -> Vector3:
	var place: Vector3 = PERCHES[piece.kind][number] * Sizes.of(piece.kind)
	var origin := Kinds.middle(piece.kind, piece.turn) if Kinds.ALL[piece.kind].ends.is_empty() else Vector2(0.5, 0.5)
	var at := Vector2(piece.cell) + origin + _on_floor(place).rotated(piece.turn * PI / 2)
	return Vector3(at.x, place.y, at.y)

func _match_flocks(held: Array) -> void:
	for id in flocks.keys():
		if id not in _homes and id not in held:
			var flock: Flock = flocks[id]
			flocks.erase(id)
			leaving.append(flock)
			for bird in flock.birds:
				_set_out(bird, _outside(bird.at))
	for id in _homes:
		if not flocks.has(id):
			_add_flock(id)
		flocks[id].home = Vector2(layout.pieces[id].cell) + Vector2(0.5, 0.5)

## Those of a table that has just been opened sit there. Later ones come from outside, or are those who were just about to leave: a
## birdhouse that is put down gets a new id.
func _add_flock(id: int) -> void:
	var flock: Flock = leaving.pop_back() if leaving else Flock.new()
	flocks[id] = flock
	flock.home = Vector2(layout.pieces[id].cell) + Vector2(0.5, 0.5)
	var is_back := flock.birds.size()
	for number in Feel.BIRDS:
		if flock.birds.all(func(bird): return bird.number != number):
			flock.birds.append(Bird.new())
			flock.birds.back().number = number
	for i in Feel.BIRDS:
		var bird := flock.birds[i]
		if i >= is_back:
			bird.heading = randf() * TAU
			bird.at = _outside(Vector3(flock.home.x, 0, flock.home.y)) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		if _has_begun:
			_set_out(bird, _in_the_air(flock.home))
		elif _find_seat(bird, flock):
			bird.at = bird.to
			_land(bird)
		else:
			bird.at = _in_the_air(flock.home)
			_set_out(bird, _in_the_air(flock.home))

## Each bird looks around only in every few frames, and all of them if the table has changed.
func _sit(bird: Bird, flock: Flock, delta: float, is_changed: bool, is_its_turn: bool) -> void:
	bird.sits += delta
	bird.rest -= delta
	if is_changed and not _holds(bird):
		_fly_up(bird, flock, _on_floor(bird.at))
		return
	if not is_its_turn:
		return
	bird.hidden = bird.hidden + delta * Feel.BIRD_TURNS if _is_covered(bird.at) else 0.0
	var scare := _scare(bird.at, bird.perch == FLOOR)
	if scare != Vector2.INF:
		_fly_up(bird, flock, scare)
	elif (bird.rest < 0 or bird.hidden > Feel.BIRD_HIDDEN) and _searches < Feel.BIRD_SEARCHES:
		_searches += 1
		bird.hidden = 0
		if _find_seat(bird, flock):
			_set_out(bird, bird.to, true)

## Whether what it sits on is still there, and as it was.
func _holds(bird: Bird) -> bool:
	if bird.perch == FLOOR:
		return _is_bare(Vector2i(_on_floor(bird.at).floor()))
	var piece: Dictionary = layout.pieces.get(bird.perch.x, {})
	return piece and PERCHES.has(piece.kind) and perch_on(piece, bird.perch.y).is_equal_approx(bird.at)

func _fly_up(bird: Bird, flock: Flock, from: Vector2) -> void:
	var away := (_on_floor(bird.at) - from).normalized() * Feel.BIRD_AWAY
	_set_out(bird, _in_the_air(flock.home.lerp(_on_floor(bird.at) + away, 0.5)))

func _in_the_air(around: Vector2) -> Vector3:
	var at := around + Vector2.from_angle(randf() * TAU) * randf_range(0.8, Feel.BIRD_CIRCLES)
	return Vector3(at.x, Feel.BIRD_HEIGHT, at.y)

func _set_out(bird: Bird, to: Vector3, lands := false) -> void:
	bird.flies = true
	bird.lands = lands
	bird.from = bird.at
	bird.pull = bird.speed * Vector3(1, 0, 1)
	bird.to = to
	bird.age = 0
	bird.time = Feel.BIRD_SETS_OUT + bird.at.distance_to(to) / Feel.BIRD_SPEED

## It rises at once and comes down only at the end, so that it is above all toys on its way.
func _fly(bird: Bird, flock: Flock, delta: float) -> void:
	bird.age = minf(bird.age + delta, bird.time)
	var part := bird.age / bird.time
	# It goes on from the speed that it had, and ends without any.
	var at := bird.from.lerp(bird.to, 3 * part ** 2 - 2 * part ** 3) + bird.pull * bird.time * (part ** 3 - 2 * part ** 2 + part)
	var up := smoothstep(0, Feel.BIRD_RISES, bird.age) * (smoothstep(0, Feel.BIRD_RISES, bird.time - bird.age) if bird.lands else 1.0)
	at.y = lerpf(at.y, _height_at(_on_floor(at)), up)
	bird.speed = (at - bird.at) / maxf(delta, 0.001)
	bird.at = at
	var along := _on_floor(bird.speed)
	if along.length() > 0.2:
		bird.heading = rotate_toward(bird.heading, along.angle(), Feel.BIRD_TURN * delta)
	if flock in leaving:
		return
	if bird.lands:
		if not _holds_there(bird):
			_set_out(bird, _in_the_air(flock.home))
		elif bird.age >= bird.time:
			_land(bird)
	elif bird.time - bird.age < Feel.BIRD_LOOKS and _searches < Feel.BIRD_SEARCHES:
		_searches += 1
		if _find_seat(bird, flock):
			_set_out(bird, bird.to, true)
		else:
			_set_out(bird, _in_the_air(flock.home))

func _height_at(at: Vector2) -> float:
	var height := Feel.BIRD_HEIGHT
	for castle in _castles:
		height = maxf(height, lerpf(Feel.BIRD_OVER_CASTLE, Feel.BIRD_HEIGHT, smoothstep(Feel.BIRD_CLIMBS_TO, Feel.BIRD_CLIMBS_FROM, at.distance_to(castle))))
	return height

## The place where it is about to land can have gone, or something can have come there.
func _holds_there(bird: Bird) -> bool:
	if bird.time - bird.age > Feel.BIRD_RISES:
		return true
	if bird.perch == FLOOR and not _is_bare(Vector2i(_on_floor(bird.to).floor())):
		return false
	if bird.perch != FLOOR:
		var piece: Dictionary = layout.pieces.get(bird.perch.x, {})
		if not piece or not PERCHES.has(piece.kind) or not perch_on(piece, bird.perch.y).is_equal_approx(bird.to):
			return false
	return bird.time - bird.age < Feel.BIRD_RISES / 2 or _scare(bird.to, bird.perch == FLOOR) == Vector2.INF

func _land(bird: Bird) -> void:
	bird.at = bird.to
	bird.speed = Vector3.ZERO
	bird.flies = false
	bird.sits = 0
	bird.hidden = 0
	bird.rest = randf_range(Feel.BIRD_RESTS_LEAST, Feel.BIRD_RESTS_MOST)

## Sets `to` and `perch` of the bird and returns true if it found a place.
func _find_seat(bird: Bird, flock: Flock) -> bool:
	var near := _perches.filter(func(perch): return _on_floor(perch[0]).distance_to(flock.home) < Feel.BIRD_ROAMS)
	near.shuffle()
	var floors := range(Feel.BIRD_TRIES).map(func(_i): return [_on_bare_floor(flock.home), FLOOR])
	var tries := floors + near if randf() < Feel.BIRD_PECKS else near + floors
	# If the birdhouse itself is below a control, there may be no other places.
	for may_be_covered in ([false, true] if _is_covered(Vector3(flock.home.x, 0, flock.home.y)) else [false]):
		for place in tries:
			var at: Vector3 = place[0]
			if at.is_finite() and not at.is_equal_approx(bird.at) and (may_be_covered or not _is_covered(at)) and not _is_taken(at, bird) and _scare(at, place[1] == FLOOR) == Vector2.INF and layout.castle_over(_seen_at(at)) <= at.y:
				bird.to = at
				bird.perch = place[1]
				return true
	return false

func _on_bare_floor(home: Vector2) -> Vector3:
	var at := home + Vector2.from_angle(randf() * TAU) * randf_range(0.8, Feel.BIRD_PECKS_AWAY)
	var cell := Vector2i(at.floor())
	at = at.clamp(Vector2(cell) + Vector2.ONE * 0.2, Vector2(cell) + Vector2.ONE * 0.8)
	if not _is_bare(cell) or _hides(cell + Vector2i(0, 1)):
		return Vector3.INF
	return Vector3(at.x, 0, at.y)

func _is_bare(cell: Vector2i) -> bool:
	return layout.is_free(cell) and layout.owners_of(cell).is_empty()

func _hides(cell: Vector2i) -> bool:
	return layout.owners_of(cell).any(func(id):
		var kind: String = layout.pieces[id].kind
		return Kinds.DECKS.has(kind) or Kinds.TALL.has(kind) and Kinds.tall(kind).y > HIDES)

func _is_taken(at: Vector3, by: Bird) -> bool:
	for flock in flocks.values():
		for bird in flock.birds:
			if bird != by and (not bird.flies or bird.lands) and (bird.to if bird.flies else bird.at).distance_squared_to(at) < Feel.BIRDS_APART ** 2:
				return true
	return false

## What is too close to this place, or Vector2.INF.
func _scare(at: Vector3, is_floor: bool) -> Vector2:
	var below := _on_floor(at)
	var seen := _seen_at(at)
	for finger in _pointers:
		if finger.distance_to(seen) < Feel.BIRD_SHY:
			return finger
	for cars in _rolling.values():
		for car in cars:
			if car.distance_to(below) < Feel.BIRD_SHY:
				return car
	for id in layout.walkers:
		var it: Layout.Walker = layout.walkers[id]
		var reach := Feel.BIRD_SHY if it.at != it.goal and layout.pieces[id].kind in DOGS else Feel.BIRD_GIVES_WAY if is_floor else 0.0
		if it.at.distance_to(below) < reach:
			return it.at
	return Vector2.INF

## One in each frame, because the places of all cars are slow to find.
func _look_at_a_train() -> void:
	for train in _rolling.keys():
		if train and train not in trains.all or train and not train.goes:
			_rolling.erase(train)
	_rolling[null] = rescue.cars.map(func(car): return car.origin)
	if trains.all:
		var train: Trains.Train = trains.all[_frame % trains.all.size()]
		if train.goes:
			_rolling[train] = trains.cars(train).map(func(car): return car.origin)

func _is_covered(at: Vector3) -> bool:
	return _covers.any(func(cover): return cover.has_point(_seen_at(at)))

static func _on_floor(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

## The place on the floor that is seen where the bird is.
static func _seen_at(at: Vector3) -> Vector2:
	return _on_floor(at) - Layout.lean * at.y

func _is_out(at: Vector3) -> bool:
	var room: Rect2 = trains.seen_floor.call()[0]
	return not room.has_area() or not room.grow(1).has_point(_seen_at(at))

## Beyond the nearest side of the picture.
func _outside(at: Vector3) -> Vector3:
	var room: Rect2 = trains.seen_floor.call()[0]
	if not room.has_area():
		return Vector3(at.x + Feel.BIRD_FAR, Feel.BIRD_HEIGHT, at.z)
	room = room.grow(Feel.BIRD_OUTSIDE)
	var place := _on_floor(at).clamp(room.position, room.end)
	var sides := [place.x - room.position.x, room.end.x - place.x, place.y - room.position.y, room.end.y - place.y]
	match sides.find(sides.min()):
		0:
			place.x = room.position.x
		1:
			place.x = room.end.x
		2:
			place.y = room.position.y
		3:
			place.y = room.end.y
	return Vector3(place.x, Feel.BIRD_HEIGHT, place.y)

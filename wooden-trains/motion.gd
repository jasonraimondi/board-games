extends RefCounted

## The small motions of the toys, which are only in the picture: no rule, no touch and no saved table knows them. The shaders move what
## only needs the clock. Here is what depends on the game: smoke, the lamps of level crossings, and where a piece was put down.

const Feel := preload("res://feel.gd")
const Gates := preload("res://gates.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Rails := preload("res://rails.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Trains := preload("res://trains.gd")
const PUFFS := 256
const KNOCKS := 4
## The puffs around each car of the rescue train when it comes or goes.
const CLOUD := 10
## The smoke of neighbors does not come at the same time.
const APART := 0.618

var layout: Layout
var trains: Trains
var clock := 0.0
## The last puffs, each as {at, size, clock}. The one with number n is at n % PUFFS.
var puffs := []
var puffed := 0
## The last places where a piece was put down, each with the clock.
var knocks := PackedVector3Array()
## The ids of the crossings on which a train is, or soon will be.
var closed := {}
var gates: Gates
## The same for the track that goes through a fence.
var _through_fences := {}
## By id of a shed, how far its left and its right shutter are down, from 0 to 1.
var shutters := {}
## The ids of the washes through which a train drives just now, and by id how far the brushes of each have turned.
var washing := {}
var scrubs := {}
## By train, the cars that have foam on them, and by train and car the clock when it began to sparkle.
var soapy := {}
var shines := {}
var _sheds := []
## By id of a shed, the train that slept there in the last frame.
var _sleepers := {}
## By train, how far it had gone at its last puff.
var _puffed_at := {}
var _houses := []
var _crossings := []
var _known := -1
var _looks := 0.0

func _init(on: Layout, with: Trains) -> void:
	layout = on
	trains = with
	gates = Gates.new(on)
	knocks.resize(KNOCKS)
	knocks.fill(Vector3(0, 0, -1000))

## Must be called once in every frame, after the trains have moved.
func advance(delta: float) -> void:
	if layout.version != _known:
		_known = layout.version
		_houses = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "house")
		_sheds = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "shed")
		_crossings = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "road" or layout.pieces[id].kind == "straight" and layout.street_at(layout.pieces[id].cell))
		_looks = 0
	clock += delta
	_smoke_from_trains()
	for id in _houses:
		if floorf(clock / Feel.CHIMNEY_TIME + id * APART) > floorf((clock - delta) / Feel.CHIMNEY_TIME + id * APART):
			_smoke_from_house(layout.pieces[id])
	_run_sheds(delta)
	_run_washes(delta)
	_looks -= delta
	if _looks <= 0:
		_looks = Feel.CROSSING_LOOKS
		_close_crossings()
	gates.advance(delta, _through_fences)

## Something was put down here.
func knock(at: Vector2) -> void:
	knocks.remove_at(0)
	knocks.append(Vector3(at.x, at.y, clock))

## Smoke in which a car comes or goes, on track at this height.
func cloud(at: Vector2, height: float) -> void:
	for i in CLOUD:
		var aside := Vector2.from_angle(i * TAU * APART) * 0.12 * sqrt(i)
		_puff(Vector3(at.x + aside.x, height + 0.15 + 0.1 * (i % 4), at.y + aside.y), Feel.CLOUD_SIZE)

func _puff(at: Vector3, size: float) -> void:
	var puff := {"at": at, "size": size, "clock": clock}
	if puffs.size() < PUFFS:
		puffs.append(puff)
	else:
		puffs[puffed % PUFFS] = puff
	puffed += 1

func _smoke_from_trains() -> void:
	var before := _puffed_at
	_puffed_at = {}
	for train in trains.all:
		if Trains.Stock.FUNNELS[train.engine] == null:
			continue
		_puffed_at[train] = before.get(train, train.gone)
		if absf(train.gone - _puffed_at[train]) < Feel.PUFF_STEP:
			continue
		_puffed_at[train] = train.gone
		var engine := trains.cars(train)[0]
		var heights := trains.heights(train)[0]
		var height := (heights.x + heights.y) / 2
		var funnel: Vector3 = Trains.Stock.FUNNELS[train.engine]
		var at := engine * Vector2(funnel.x, 0)
		if not _is_covered(Vector2i(at.floor()), height):
			_puff(Vector3(at.x, height + funnel.y, at.y), Feel.DIESEL_PUFF_SIZE if train.engine == Trains.Stock.DIESEL else Feel.PUFF_SIZE)

func _run_sheds(delta: float) -> void:
	var before := _sleepers
	_sleepers = {}
	for id in _sheds:
		var down := Vector2.ZERO
		var sleeper := trains.sleeper_in(id)
		if sleeper:
			_sleepers[id] = sleeper
			var inside := layout.spot(id, 0.5).affine_inverse()
			var places := trains.cars(sleeper).map(func(car): return (inside * car.origin).x)
			# A train that is too long keeps the shutter behind it open.
			down = Vector2(places.min() - Trains.CAR / 2 > Rails.SHUTTERS[0], places.max() + Trains.CAR / 2 < Rails.SHUTTERS[1])
			if floorf(clock / Feel.NAP_PUFF_TIME) > floorf((clock - delta) / Feel.NAP_PUFF_TIME):
				var at := layout.spot(id, 0.5) * Vector2(Rails.CHIMNEY.x, Rails.CHIMNEY.z)
				_puff(Vector3(at.x, Rails.CHIMNEY.y, at.y), Feel.CHIMNEY_SIZE)
		elif before.has(id) and before[id] in trains.all and before[id].goes:
			for car in before[id].wagons + 1:
				_shine(before[id], car)
		var now: Vector2 = shutters.get(id, Vector2.ZERO)
		shutters[id] = Vector2(move_toward(now.x, down.x, delta / Feel.SHUTTER_TIME), move_toward(now.y, down.y, delta / Feel.SHUTTER_TIME))

func _shine(train: Trains.Train, car: int) -> void:
	shines.get_or_add(train, {})[car] = clock

## Foam comes onto a car between the first brushes and the end of the wash.
func _run_washes(delta: float) -> void:
	washing.clear()
	var before := soapy
	soapy = {}
	for train in trains.all:
		var washes := train.track.filter(func(entry): return layout.pieces[entry.x].kind == "wash")
		for entry in washes:
			if train.speed > 0:
				washing[entry.x] = true
			var inside := layout.spot(entry.x, 0.5).affine_inverse()
			var is_to_right: bool = entry.y * train.heads() > 0
			var foam := Vector2(Rails.BRUSHES[0].x, Rails.WASH_ENDS.y) if is_to_right else Vector2(Rails.WASH_ENDS.x, Rails.BRUSHES[2].x)
			var cars := trains.cars(train)
			for car in cars.size():
				var at := inside * cars[car].origin
				if at.x > foam.x and at.x < foam.y and absf(at.y) < 0.1:
					soapy.get_or_add(train, {})[car] = true
		for car in before.get(train, {}):
			if not soapy.get(train, {}).has(car):
				_shine(train, car)
	for id in washing:
		scrubs[id] = fposmod(scrubs.get(id, 0.0) + TAU * delta / Feel.BRUSH_TIME, TAU)
	for train in shines.keys():
		if train not in trains.all or shines[train].values().max() + Feel.SHINE_TIME < clock:
			shines.erase(train)

## In a tunnel, in a shed and below a bridge, smoke would come through the roof.
func _is_covered(cell: Vector2i, height: float) -> bool:
	var id := layout.owner_of(cell)
	return layout.pieces.has(id) and layout.pieces[id].kind in ["tunnel", "shed"] or height < Kinds.BRIDGE_HEIGHT / 2 and layout.is_bridged(cell)

func _smoke_from_house(house: Dictionary) -> void:
	var from := Shapes.CHIMNEY * Sizes.of("house")
	var at := Vector2(house.cell) + Kinds.middle("house", house.turn) + Vector2(from.x, from.z).rotated(house.turn * PI / 2)
	_puff(Vector3(at.x, from.y, at.y), Feel.CHIMNEY_SIZE)

func _close_crossings() -> void:
	closed.clear()
	_through_fences.clear()
	if _crossings.is_empty() and gates.tracks.is_empty():
		return
	var arrivals := trains.arrivals()
	for id in _crossings + gates.tracks:
		if layout.is_in_use(id) or arrivals.get(id, INF) < Feel.CROSSING_AHEAD:
			(_through_fences if id in gates.tracks else closed)[id] = true

extends RefCounted

## The small motions of the toys, which are only in the picture: no rule, no touch and no saved table knows them. The shaders move what
## only needs the clock. Here is what depends on the game: smoke, the lamps of level crossings, and where a piece was put down.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Trains := preload("res://trains.gd")
const PUFFS := 256
const KNOCKS := 4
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
## By train, how far it had gone at its last puff.
var _puffed_at := {}
var _houses := []
var _crossings := []
var _known := -1
var _looks := 0.0

func _init(on: Layout, with: Trains) -> void:
	layout = on
	trains = with
	knocks.resize(KNOCKS)
	knocks.fill(Vector3(0, 0, -1000))

## Must be called once in every frame, after the trains have moved.
func advance(delta: float) -> void:
	if layout.version != _known:
		_known = layout.version
		_houses = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "house")
		_crossings = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "road" or layout.pieces[id].kind == "straight" and layout.street_at(layout.pieces[id].cell))
		_looks = 0
	clock += delta
	_smoke_from_trains()
	for id in _houses:
		if floorf(clock / Feel.CHIMNEY_TIME + id * APART) > floorf((clock - delta) / Feel.CHIMNEY_TIME + id * APART):
			_smoke_from_house(layout.pieces[id])
	_looks -= delta
	if _looks <= 0:
		_looks = Feel.CROSSING_LOOKS
		_close_crossings()

## Something was put down here.
func knock(at: Vector2) -> void:
	knocks.remove_at(0)
	knocks.append(Vector3(at.x, at.y, clock))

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

## In a tunnel and below a bridge, smoke would come through the roof.
func _is_covered(cell: Vector2i, height: float) -> bool:
	var id := layout.owner_of(cell)
	return layout.pieces.has(id) and layout.pieces[id].kind == "tunnel" or height < Kinds.BRIDGE_HEIGHT / 2 and layout.is_bridged(cell)

func _smoke_from_house(house: Dictionary) -> void:
	var from := Shapes.CHIMNEY * Sizes.of("house")
	var at := Vector2(house.cell) + Kinds.middle("house", house.turn) + Vector2(from.x, from.z).rotated(house.turn * PI / 2)
	_puff(Vector3(at.x, from.y, at.y), Feel.CHIMNEY_SIZE)

func _close_crossings() -> void:
	closed.clear()
	if _crossings.is_empty():
		return
	var arrivals := trains.arrivals()
	for id in _crossings:
		if layout.is_in_use(id) or arrivals.get(id, INF) < Feel.CROSSING_AHEAD:
			closed[id] = true

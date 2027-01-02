extends RefCounted

## How far each gate is open. Like all of `motion.gd`, this is only the picture: cars and trains never wait for a gate or ask for it.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")

var layout: Layout
## By id of a gate, or of a fence through which a road or track goes, from 0 to 1.
var open := {}
## The ids of the track that goes through a fence.
var tracks := []
## By cell of a gate on a road, its id.
var _on_roads := {}
var _ids := []
var _known := -1

func _init(on: Layout) -> void:
	layout = on

## Must be called once in every frame, after the cars have moved. `in_use` has the ids of the track on which a train is or soon will be.
func advance(delta: float, in_use: Dictionary) -> void:
	if layout.version != _known:
		_known = layout.version
		_find()
	if _ids.is_empty():
		open.clear()
		return
	var wanted := {}
	for car in layout.cars.values():
		_open_before(car.place().origin, wanted)
	var before := open
	open = {}
	for id in _ids:
		var cell: Vector2i = layout.pieces[id].cell
		var is_wanted: bool = layout.is_gate_open(cell) or wanted.has(id) or in_use.has(layout.through_fence(cell))
		open[id] = move_toward(before.get(id, float(is_wanted)), float(is_wanted), delta / Feel.GATE_TIME)

func _find() -> void:
	_ids = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "gate" or layout.pieces[id].kind == "fence" and layout.through_fence(layout.pieces[id].cell))
	_on_roads.clear()
	tracks.clear()
	for id in _ids:
		var cell: Vector2i = layout.pieces[id].cell
		if layout.street_at(cell):
			_on_roads[cell] = id
		elif layout.through_fence(cell):
			tracks.append(layout.through_fence(cell))

func _open_before(at: Vector2, wanted: Dictionary) -> void:
	for heading in 4:
		for step in 3:
			var cell := Vector2i(at.floor()) + Kinds.STEPS[heading] * step
			var away := (Vector2(cell) + Vector2(0.5, 0.5) - at).dot(Kinds.STEPS[heading])
			if _on_roads.has(cell) and layout.arms(cell) & 1 << (heading + 2) % 4 and away < Feel.GATE_SEES:
				wanted[_on_roads[cell]] = true

extends RefCounted

## The sails of the windmills on the table go round. One in a hand is not among them, so its sails stand still.

const Feel := preload("res://feel.gd")
const Layout := preload("res://layout.gd")
## The four sails look the same after a quarter turn. With this part of one for each id, neighbors in time are far apart and no two are equal.
const APART := 0.618 * PI / 2

var layout: Layout
## By id. Those that never turned are missing.
var _angles := {}
var _ids := []
var _known := -1

func _init(on: Layout) -> void:
	layout = on

## Must be called once in every frame.
func advance(delta: float) -> void:
	if layout.version != _known:
		_known = layout.version
		_ids = layout.pieces.keys().filter(func(id): return layout.pieces[id].kind == "windmill")
	for id in _ids:
		_angles[id] = fposmod(angle(id) + TAU * delta / Feel.SAILS_TIME, TAU)

func angle(id: int) -> float:
	return _angles.get(id, id * APART)

## A windmill that is put down gets a new id.
func go_on(from: int, to: int) -> void:
	if _angles.has(from):
		_angles[to] = _angles[from]
		_angles.erase(from)

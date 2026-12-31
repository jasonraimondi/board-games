extends Node2D

## Beside every switch that is joined to other track, a round button. While it is on, the switch goes to its next way after each train.
## Places on the floor are cells, and places on the screen are pixels.

const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Paint := preload("res://paint.gd")
const TableCamera := preload("res://table_camera.gd")
## In cells of the present zoom. It fills the cell beside the switch, which is lower on the screen than wide, and leaves the track free.
const RADIUS := 0.42
## It lies at most this many cells from the first cell of the switch.
const REACH := 3
## A cell further away is better than one with scenery or a road on it, and a little better than one below a tall toy.
const COVERS_COST := 2.0
const BELOW_TALL_COST := 0.5

## By id of a switch, the middle of its button on the screen.
var shown := {}
var _layout: Layout
var _camera: TableCamera
var _places := {}
var _places_for := []
var _shown_for := []

## By id of a switch, the cell of its button. A switch with track all around it has none.
static func places(layout: Layout) -> Dictionary:
	var found := {}
	# A small animal would be hidden below a button.
	var homes := layout.walkers.keys().map(func(id): return layout.pieces[id].cell)
	for id in layout.pieces:
		var piece: Dictionary = layout.pieces[id]
		if not Kinds.is_switch(piece.kind) or not layout.is_joined(id):
			continue
		var middle := Vector2(piece.cell) + Kinds.middle(piece.kind, piece.turn)
		var least := INF
		for away in range(1, REACH + 1):
			for cell in Layout.ring(piece.cell, away):
				var cost := _cost(layout, cell, cell in homes) + middle.distance_to(Vector2(cell) + Vector2(0.5, 0.5))
				if cost < least - 0.001 and cell not in found.values():
					least = cost
					found[id] = cell
	return found

static func _cost(layout: Layout, cell: Vector2i, is_home: bool) -> float:
	var below := layout.owners_of(cell)
	if below.any(func(id): return not layout.ends(id).is_empty()):
		return INF
	var is_below_tall := layout.owners_of(cell + Vector2i(0, 1)).any(func(id): return Kinds.TALL.has(layout.pieces[id].kind))
	return (COVERS_COST if below or is_home else 0.0) + (BELOW_TALL_COST if is_below_tall else 0.0)

## Must be called once in every frame. None is shown where one of `covers` lies on the screen.
func show_over(layout: Layout, camera: TableCamera, covers: Array) -> void:
	var now := [layout.get_instance_id(), layout.version, camera.middle, camera.cell, covers]
	if now == _shown_for:
		return
	_shown_for = now
	_layout = layout
	_camera = camera
	if now.slice(0, 2) != _places_for:
		_places_for = now.slice(0, 2)
		_places = places(layout)
	shown.clear()
	var size := Vector2.ONE * RADIUS * camera.cell
	for id in _places:
		var at := camera.ground_to_screen(Vector2(_places[id]) + Vector2(0.5, 0.5))
		if not covers.any(func(cover): return cover.intersects(Rect2(at - size, size * 2))):
			shown[id] = at
	queue_redraw()

func hide_all() -> void:
	if shown:
		shown.clear()
		queue_redraw()
	_shown_for = []

## The switch whose button is here, or 0.
func switch_at(at: Vector2) -> int:
	for id in shown:
		if at.distance_to(shown[id]) <= RADIUS * _camera.cell:
			return id
	return 0

func _draw() -> void:
	for id in shown:
		if _layout.pieces.has(id):
			var at: Vector2 = shown[id]
			var here := Vector2(_places[id]) + Vector2(0.5, 0.5)
			var middles := _layout.cells_of(id).map(func(cell): return Vector2(cell) + Vector2(0.5, 0.5))
			var distances := middles.map(func(middle): return middle.distance_to(here))
			var to_switch := at.direction_to(_camera.ground_to_screen(middles[distances.find(distances.min())]))
			Paint.alternate_button(self, at, RADIUS * _camera.cell, to_switch, _layout.pieces[id].get("alternates", false))

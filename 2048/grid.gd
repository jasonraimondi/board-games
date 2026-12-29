extends Node2D

const Burst := preload("res://burst.gd")
const Feel := preload("res://feel.gd")
const Paint := preload("res://paint.gd")
const Rules := preload("res://rules.gd")
const Tile := preload("res://tile.gd")
const WIDTH := 880.0
const STEP := 216.0

var tiles := {}
var bursts := Node2D.new()
var skin := ""
var _game: Rules
var _leaning := Vector2.ZERO
var _shifts := {}
## The merges that wait for the contact: the tile that stays, the tile that goes, and the new value.
var _meeting := []
var _until_contact := 0.0

func _init() -> void:
	bursts.z_index = 1
	add_child(bursts)

static func spot(cell: int) -> Vector2:
	return Vector2(116 + cell % 4 * STEP, 116 + floori(cell / 4.0) * STEP)

func _draw() -> void:
	Paint.box(self, Rect2(0, 0, WIDTH, WIDTH), Paint.WELL, 28)
	for cell in 16:
		Paint.box(self, Rect2(spot(cell) - Vector2(100, 100), Vector2(200, 200)), Paint.CELL, 16)

func deal(game: Rules) -> void:
	_game = game
	for tile in tiles.values():
		tile.queue_free()
	for merge in _meeting:
		merge.goes.queue_free()
	_meeting.clear()
	for burst in bursts.get_children():
		burst.queue_free()
	_forget_lean()
	tiles.clear()
	for cell in 16:
		if game.cells[cell]:
			_add(cell, 0)

func use_skin(id: String) -> void:
	skin = id
	for tile in tiles.values():
		tile.paint(tile.value, skin)
	for merge in _meeting:
		merge.goes.paint(merge.goes.value, skin)

func slide(result: Dictionary) -> void:
	meet()
	_forget_lean()
	for cell in result.vanished:
		var gone: Array = result.vanished[cell].map(func(from): return tiles[from])
		for tile in gone:
			remove_child(tile)
		bursts.add_child(Burst.new(gone, spot(cell)))
	var after := {}
	for from in result.moves:
		if tiles[from].get_parent() != self:
			continue
		var to: int = result.moves[from]
		var tile: Tile = tiles[from]
		tile.slide_to(spot(to))
		if after.has(to):
			_meeting.append({"stays": after[to], "goes": tile, "value": tile.value * 2})
		else:
			after[to] = tile
	tiles = after
	_until_contact = Feel.CONTACT
	_add(result.born, Feel.CONTACT)

func refuse(direction: Vector2i) -> void:
	for tile in tiles.values():
		tile.bump(Vector2(direction))
	_forget_lean()

func meet() -> void:
	for merge in _meeting:
		merge.stays.paint(merge.value, skin)
		merge.stays.pop()
		move_child(merge.stays, -1)
		merge.goes.queue_free()
	_meeting.clear()

## Only the tiles that a slide would move follow the finger, and none goes past its new cell.
func lean(toward: Vector2) -> void:
	if toward == _leaning:
		return
	_leaning = toward
	if toward == Vector2.ZERO:
		for tile in tiles.values():
			tile.let_go()
		return
	var direction := Vector2i(toward.sign())
	if not _shifts.has(direction):
		_shifts[direction] = _game.shift(direction)
	var shift: Dictionary = _shifts[direction]
	for cell in tiles:
		tiles[cell].lean = toward.limit_length(spot(cell).distance_to(spot(shift.moves[cell]))) if shift.moved else toward * Feel.STIFF

func advance(delta: float) -> void:
	_until_contact -= delta
	if _until_contact <= 0:
		meet()
	for tile in tiles.values():
		tile.advance(delta)
	for merge in _meeting:
		merge.goes.advance(delta)
	for burst in bursts.get_children():
		burst.advance(delta)

func _forget_lean() -> void:
	_leaning = Vector2.ZERO
	_shifts.clear()

func _add(cell: int, wait: float) -> void:
	var tile := Tile.new(_game.cells[cell], skin)
	tile.put(spot(cell))
	tile.grow(wait)
	add_child(tile)
	tiles[cell] = tile

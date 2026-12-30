extends RefCounted

const Kinds := preload("res://kinds.gd")

## By id: {kind, cell, turn}.
var pieces := {}
## The pieces that a train stands on, by id. They cannot be taken.
var busy := {}
## Changes with every piece that comes or goes.
var version := 0
var _owners := {}
## From a joint that points out of a piece to Vector2i(id, direction), where 1 is the way from the first end to the second.
var _ends := {}
var _last_id := 0
var _loose := []
var _loose_version := -1

func owner_of(cell: Vector2i) -> int:
	return _owners.get(cell, 0)

func is_free(cell: Vector2i) -> bool:
	return not _owners.has(cell)

func cells() -> Array:
	return _owners.keys()

## Returns the id of the new piece, or 0 if it does not fit.
func put(kind: String, cell: Vector2i, turn: int) -> int:
	var cells := Kinds.cells(kind, cell, turn)
	if not cells.all(is_free):
		return 0
	_last_id += 1
	version += 1
	pieces[_last_id] = {"kind": kind, "cell": cell, "turn": turn}
	for place in cells:
		_owners[place] = _last_id
	var ends := Kinds.ends(kind, cell, turn)
	_ends[ends[0]] = Vector2i(_last_id, -1)
	_ends[ends[1]] = Vector2i(_last_id, 1)
	return _last_id

func take(id: int) -> bool:
	if not pieces.has(id) or busy.has(id):
		return false
	var piece: Dictionary = pieces[id]
	for place in Kinds.cells(piece.kind, piece.cell, piece.turn):
		_owners.erase(place)
	for end in Kinds.ends(piece.kind, piece.cell, piece.turn):
		_ends.erase(end)
	pieces.erase(id)
	version += 1
	return true

func clear() -> void:
	busy.clear()
	for id in pieces.keys():
		take(id)

func ends(id: int) -> Array[Vector3i]:
	return Kinds.ends(pieces[id].kind, pieces[id].cell, pieces[id].turn)

func length(id: int) -> float:
	return Kinds.ALL[pieces[id].kind].length

func spot(id: int, along: float) -> Transform2D:
	return Kinds.spot(pieces[id].kind, pieces[id].cell, pieces[id].turn, along)

## The piece that is entered through this joint and the direction on it, or Vector2i.ZERO.
func next(joint: Vector3i) -> Vector2i:
	var found: Vector2i = _ends.get(Kinds.opposite(joint), Vector2i.ZERO)
	return Vector2i(found.x, -found.y)

## The joints that point out of a piece and lead to no other, also where something is in the way.
func loose_ends() -> Array:
	if _loose_version != version:
		_loose_version = version
		_loose = _ends.keys().filter(func(end): return next(end) == Vector2i.ZERO)
	return _loose

## The loose ends with a free cell ahead.
func open_ends() -> Array:
	return loose_ends().filter(func(end): return is_free(Kinds.cell_ahead(end)))

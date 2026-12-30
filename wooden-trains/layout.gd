extends RefCounted

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")

## By kind and turn, for a piece in the cell (0, 0): {cells, ends, middle}.
static var _poses := _all_poses()

## By id: {kind, cell, turn}.
var pieces := {}
## By id, the train that has the piece. It cannot be taken.
var busy := {}
## The trains that lost their track. Each has its cells.
var loose_trains := []
## Changes with every piece that comes or goes.
var version := 0
var _owners := {}
## From a joint that points out of a piece to Vector2i(id, direction), where 1 is the way from the first end to the second.
var _ends := {}
var _last_id := 0
var _loose := []
var _loose_version := -1

static func _all_poses() -> Dictionary:
	var all := {}
	for kind in Kinds.ALL:
		all[kind] = range(4).map(func(turn): return {"cells": Kinds.cells(kind, Vector2i.ZERO, turn),
			"ends": Kinds.ends(kind, Vector2i.ZERO, turn), "middle": Kinds.middle(kind, turn)})
	return all

func owner_of(cell: Vector2i) -> int:
	return _owners.get(cell, 0)

func is_free(cell: Vector2i) -> bool:
	return not _owners.has(cell)

func cells() -> Array:
	return _owners.keys()

## Returns the id of the new piece, or 0 if it does not fit.
func put(kind: String, cell: Vector2i, turn: int, id := _last_id + 1) -> int:
	var cells := Kinds.cells(kind, cell, turn)
	if not cells.all(is_free):
		return 0
	_last_id = maxi(_last_id, id)
	version += 1
	pieces[id] = {"kind": kind, "cell": cell, "turn": turn}
	for place in cells:
		_owners[place] = id
	var ends := Kinds.ends(kind, cell, turn)
	_ends[ends[0]] = Vector2i(id, -1)
	_ends[ends[1]] = Vector2i(id, 1)
	return id

func take(id: int) -> bool:
	if not pieces.has(id) or busy.has(id):
		return false
	release(lift(id))
	return true

## Takes a piece up but keeps its cells for it, so that it can always go back, until release().
func lift(id: int) -> Dictionary:
	var piece: Dictionary = pieces[id]
	for end in ends(id):
		_ends.erase(end)
	pieces.erase(id)
	version += 1
	return piece

func release(piece: Dictionary) -> void:
	for place in Kinds.cells(piece.kind, piece.cell, piece.turn):
		_owners.erase(place)
	version += 1

## The places where a lifted piece fits near this point, each with its joints and the distance of its middle: around the point, and
## at every open end within reach of it.
func places_near(piece: Dictionary, at: Vector2) -> Array:
	var found := []
	var own := owner_of(piece.cell)
	for i in 4:
		var turn: int = (piece.turn + i) % 4
		var pose: Dictionary = _poses[piece.kind][turn]
		var corner: Vector2 = at - pose.middle
		var from := Vector2i((corner - Vector2.ONE * Feel.REACH_PLACE).ceil())
		var to := Vector2i((corner + Vector2.ONE * Feel.REACH_PLACE).floor())
		var cells := {}
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				if corner.distance_to(Vector2(x, y)) <= Feel.REACH_PLACE:
					cells[Vector2i(x, y)] = true
		for loose in loose_ends():
			if at.distance_to(Kinds.place_of(loose)) <= Feel.REACH_JOIN:
				for end in pose.ends:
					if (end.z + 2) % 4 == loose.z:
						cells[Vector2i(loose.x - end.x, loose.y - end.y) / 2] = true
		for cell in cells:
			if pose.cells.all(func(part): return owner_of(cell + part) in [0, own]):
				var joints: Array = pose.ends.map(func(end): return end + Vector3i(cell.x * 2, cell.y * 2, 0)).filter(func(end): return next(end) != Vector2i.ZERO)
				found.append({"place": {"kind": piece.kind, "cell": cell, "turn": turn}, "joints": joints, "distance": corner.distance_to(cell)})
	return found

func clear() -> void:
	busy.clear()
	for id in pieces.keys():
		take(id)

## Whether a train stands on the piece or has claimed it.
func is_in_use(id: int) -> bool:
	return busy.has(id) or loose_trains.any(func(train): return cells_of(id).any(func(cell): return train.cells.has(cell)))

func ends(id: int) -> Array[Vector3i]:
	return Kinds.ends(pieces[id].kind, pieces[id].cell, pieces[id].turn)

func cells_of(id: int) -> Array[Vector2i]:
	return Kinds.cells(pieces[id].kind, pieces[id].cell, pieces[id].turn)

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

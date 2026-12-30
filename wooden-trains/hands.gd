extends RefCounted

## What every finger on the table does, from down to up. Places are cells.

const Feel := preload("res://feel.gd")
const Laying := preload("res://laying.gd")
const Layout := preload("res://layout.gd")
const Trains := preload("res://trains.gd")

var layout := Layout.new()
var trains := Trains.new(layout)
var strokes := {}
## By finger, the train that it holds above the table: {at, color}, and the train as it stood if it comes from the table.
var carried := {}
## By finger, the piece of track that it holds above the table: {at, from, id, piece}.
var held := {}
var _taps := {}
## By finger, the id of the piece that it went down on.
var _touched := {}

## `raised` is the place that the finger points at on the height of a train.
func down(finger: int, at: Vector2, raised := at) -> void:
	cancel(finger)
	var train := trains.train_at(raised)
	if train:
		_taps[finger] = [train, at]
	else:
		_touched[finger] = layout.owner_of(Vector2i(at.floor()))
		_begin(finger, at)

## The finger has rested since it went down. If it still is on the same piece, it lifts it.
func hold(finger: int, at: Vector2) -> void:
	var id: int = _touched.get(finger, 0)
	_touched.erase(finger)
	if not layout.pieces.has(id) or layout.owner_of(Vector2i(at.floor())) != id or strokes.has(finger) and strokes[finger].is_drawing:
		return
	strokes.erase(finger)
	for stroke in strokes.values():
		stroke.lose(id)
	trains.free_piece(id)
	held[finger] = {"at": at, "from": at, "id": id, "piece": layout.lift(id), "known": {}}

## Where the piece that this finger holds would land, and the pieces that the game would add, as Laying.drop gives it.
func drop_of(finger: int) -> Dictionary:
	var it: Dictionary = held[finger]
	if it.at.distance_to(it.from) < Feel.START:
		return {"place": it.piece, "put": [], "joins": []}
	return Laying.drop(layout, it.piece, it.at, it.known)

func landing(finger: int) -> Dictionary:
	return drop_of(finger).place

func _lay(finger: int, place: Dictionary) -> void:
	layout.release(held[finger].piece)
	held.erase(finger)
	layout.put(place.kind, place.cell, place.turn)

## The open ends that a lift of any finger would join, and those that a line has just reached.
func joins() -> Array:
	var found := []
	for stroke in strokes.values():
		var plan: Dictionary = stroke.plan()
		if plan:
			found.append(plan.join)
		elif stroke.is_drawing and layout.next(stroke.end()) != Vector2i.ZERO:
			found.append(stroke.end())
	for finger in held:
		found.append_array(drop_of(finger).joins)
	return found

func _begin(finger: int, at: Vector2) -> void:
	var stroke := Laying.begin(layout, at, strokes.values())
	if stroke:
		strokes[finger] = stroke

func is_drawing() -> bool:
	return strokes.values().any(func(stroke): return stroke.is_drawing)

## The floor has moved below a finger that rests on it, which must not count as drawing.
func floor_moved(finger: int, at: Vector2) -> void:
	if carried.has(finger):
		carried[finger].at = at
	elif held.has(finger):
		held[finger].at = at
	elif strokes.has(finger):
		strokes.erase(finger)
		_begin(finger, at)
	elif _taps.has(finger):
		_taps[finger][1] = at

func carry(finger: int, at: Vector2) -> void:
	cancel(finger)
	if has_train_in_box():
		carried[finger] = {"at": at, "color": next_color()}

func has_train_in_box() -> bool:
	return next_color() >= 0

## The color of the train in the boxes, or -1 if they are empty.
func next_color() -> int:
	var in_use := (trains.all + trains.loose + carried.values()).map(func(train): return train.color)
	for color in Trains.MOST:
		if color not in in_use:
			return color
	return -1

func move(finger: int, at: Vector2) -> void:
	if strokes.has(finger):
		strokes[finger].move(at)
	elif carried.has(finger):
		carried[finger].at = at
	elif held.has(finger):
		held[finger].at = at
	elif _taps.has(finger) and at.distance_to(_taps[finger][1]) > Feel.START:
		_lift(finger, at)

## Takes the train off the track. From here on it is like one from the box.
func _lift(finger: int, at: Vector2) -> void:
	var train: Trains.Train = _taps[finger][0]
	_taps.erase(finger)
	if train in trains.all or train in trains.loose:
		trains.remove(train)
		carried[finger] = {"at": at, "color": train.color, "train": train}

func up(finger: int, at: Vector2) -> void:
	move(finger, at)
	if strokes.has(finger):
		strokes[finger].close()
	elif carried.has(finger):
		var train := trains.landing(at)
		if train:
			train.color = carried[finger].color
			trains.add(train)
	elif held.has(finger):
		var drop := drop_of(finger)
		_lay(finger, drop.place)
		for piece in drop.put:
			layout.put(piece[0], piece[1], piece[2])
	elif _taps.has(finger) and _taps[finger][0] in trains.all:
		_taps[finger][0].goes = not _taps[finger][0].goes
	cancel(finger)

func has_toy(finger: int) -> bool:
	return carried.has(finger) or held.has(finger)

func put_away(finger: int) -> void:
	if held.has(finger):
		layout.release(held[finger].piece)
		held.erase(finger)
	cancel(finger)

## Track that is already laid stays, a carried train goes back into its box, and a held piece to its old place.
func cancel(finger: int) -> void:
	if held.has(finger):
		_lay(finger, held[finger].piece)
	strokes.erase(finger)
	carried.erase(finger)
	_taps.erase(finger)
	_touched.erase(finger)

func drop() -> void:
	for finger in held.keys():
		cancel(finger)
	strokes.clear()
	carried.clear()
	_taps.clear()
	_touched.clear()

func clear() -> void:
	drop()
	trains.clear()
	layout.clear()

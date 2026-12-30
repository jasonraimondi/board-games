extends RefCounted

## What every finger on the table does, from down to up. Places are cells.

const Feel := preload("res://feel.gd")
const Laying := preload("res://laying.gd")
const Layout := preload("res://layout.gd")
const Trains := preload("res://trains.gd")

var layout := Layout.new()
var trains := Trains.new(layout)
var strokes := {}
## By finger, where a train from the box is.
var carried := {}
var _taps := {}

## `raised` is the place that the finger points at on the height of a train.
func down(finger: int, at: Vector2, raised := at) -> void:
	cancel(finger)
	var train := trains.train_at(raised)
	if train:
		_taps[finger] = [train, at]
	else:
		_begin(finger, at)

func _begin(finger: int, at: Vector2) -> void:
	var stroke := Laying.begin(layout, at, strokes.values())
	if stroke:
		strokes[finger] = stroke

func is_drawing() -> bool:
	return strokes.values().any(func(stroke): return stroke.is_drawing)

## The floor has moved below a finger that rests on it, which must not count as drawing.
func floor_moved(finger: int, at: Vector2) -> void:
	if carried.has(finger):
		carried[finger] = at
	elif strokes.has(finger):
		strokes.erase(finger)
		_begin(finger, at)

func carry(finger: int, at: Vector2) -> void:
	cancel(finger)
	if has_train_in_box():
		carried[finger] = at

func has_train_in_box() -> bool:
	return trains.all.is_empty() and carried.is_empty()

func move(finger: int, at: Vector2) -> void:
	if strokes.has(finger):
		strokes[finger].move(at)
	elif carried.has(finger):
		carried[finger] = at
	elif _taps.has(finger) and at.distance_to(_taps[finger][1]) > Feel.START:
		_taps.erase(finger)

func up(finger: int, at: Vector2) -> void:
	move(finger, at)
	if strokes.has(finger):
		strokes[finger].close()
	elif carried.has(finger):
		var train := trains.landing(at)
		if train:
			trains.add(train)
	elif _taps.has(finger):
		_taps[finger][0].goes = not _taps[finger][0].goes
	cancel(finger)

## Track that is already laid stays, and a carried train goes back into its box.
func cancel(finger: int) -> void:
	strokes.erase(finger)
	carried.erase(finger)
	_taps.erase(finger)

func drop() -> void:
	strokes.clear()
	carried.clear()
	_taps.clear()

func clear() -> void:
	drop()
	trains.clear()
	layout.clear()

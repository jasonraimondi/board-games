extends RefCounted

## The pieces. Places are cells. A joint is Vector3i(x, y, heading): the middle of a cell edge in half cells, and a quarter turn
## clockwise from east. The two ends of a piece are joints that point out of it. The middle of a piece is seen from the center of its
## first cell.

const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const CURVE_RADIUS := 1.5
## A bend is two arcs that move the track one cell sideways over three cells.
const BEND_RADIUS := 2.5
const BEND_LENGTH := 2 * BEND_RADIUS * 0.6435011088
const ALL := {
	"straight": {
		"cells": [Vector2i(0, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(2, 1, 0)],
		"length": 1.0,
		"middle": Vector2.ZERO,
	},
	"curve": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(3, 4, 1)],
		"length": CURVE_RADIUS * PI / 2,
		"middle": Vector2(0.5, 0.5),
	},
	"bend_right": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 3, 0)],
		"length": BEND_LENGTH,
		"middle": Vector2(1, 0.5),
	},
	"bend_left": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, -1), Vector2i(2, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, -1, 0)],
		"length": BEND_LENGTH,
		"middle": Vector2(1, -0.5),
	},
}

static func turned(place: Vector2i, turn: int) -> Vector2i:
	for i in turn:
		place = Vector2i(-place.y, place.x)
	return place

static func cells(kind: String, cell: Vector2i, turn: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for place in ALL[kind].cells:
		found.append(cell + turned(place, turn))
	return found

static func ends(kind: String, cell: Vector2i, turn: int) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	for end in ALL[kind].ends:
		var place := turned(Vector2i(end.x - 1, end.y - 1), turn) + Vector2i.ONE + cell * 2
		found.append(Vector3i(place.x, place.y, (end.z + turn) % 4))
	return found

## From the corner of a piece's first cell to the middle of the piece.
static func middle(kind: String, turn: int) -> Vector2:
	return ALL[kind].middle.rotated(turn * PI / 2) + Vector2(0.5, 0.5)

static func opposite(joint: Vector3i) -> Vector3i:
	return Vector3i(joint.x, joint.y, (joint.z + 2) % 4)

static func place_of(joint: Vector3i) -> Vector2:
	return Vector2(joint.x, joint.y) / 2

## The cell that a joint points into.
static func cell_ahead(joint: Vector3i) -> Vector2i:
	return (Vector2i(joint.x, joint.y) + STEPS[joint.z] - Vector2i.ONE) / 2

## The point on a piece's path at this distance from its first end, turned along the path.
static func spot(kind: String, cell: Vector2i, turn: int, along: float) -> Transform2D:
	var place := Vector2(along - 0.5, 0)
	var angle := 0.0
	if kind == "curve":
		angle = along / CURVE_RADIUS
		place = Vector2(-0.5, CURVE_RADIUS) + Vector2(sin(angle), -cos(angle)) * CURVE_RADIUS
	elif kind != "straight":
		var side := 1 if kind == "bend_right" else -1
		var is_past := along > BEND_LENGTH / 2
		angle = (BEND_LENGTH - along if is_past else along) / BEND_RADIUS
		var gone := Vector2(sin(angle), 1 - cos(angle)) * BEND_RADIUS
		place = (Vector2(2.5, 1) - gone if is_past else gone - Vector2(0.5, 0)) * Vector2(1, side)
		angle *= side
	var quarter := turn * PI / 2
	return Transform2D(angle + quarter, place.rotated(quarter) + Vector2(cell) + Vector2(0.5, 0.5))

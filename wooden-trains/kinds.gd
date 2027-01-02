extends RefCounted

## The pieces. Places are cells. A joint is Vector3i(x, y, heading): the middle of a cell edge in half cells, and a quarter turn
## clockwise from east. The ends of a piece are joints that point out of it. The middle of a piece is seen from the center of its
## first cell.
## An end stop has one end. Its path leads to a second one that is no joint, since nothing goes on there.
## A path leads from one end to another. A switch has several, all from its first end, the stem. A cross has two that share no end.
## Trees, houses and the scenery have no ends.
## Every cell has layers, Vector3i(x, y, layer): the ground along x, the ground along y, and the deck of a bridge. A straight
## takes only the layers along its track, so that another can cross it, or lie below a bridge that crosses it. Two straights that cross
## are two pieces, which come and go one by one. A cross is one.
## A curve and the wide curve around it also share a cell, and nothing else shares it with either. So the ground has two more layers,
## RIM along x and RIM along y: a straight has both layers of its direction, a curve in the shared cell only the first two, the wide
## curve only the last two, and all else has all four.
## A street is a cell of road for cars. Its way has a bit for each side, by heading, where it goes on. Its turn says where it lies: 0
## or 1 only along x or y, so that track can cross it, and 2 with a corner or a junction. STREET keeps the wide curve and other
## streets out. The road crossing leaves only the ground across it free, which nothing but a street can use alone.
## A fence has a bit for each side, as a street has. Its turn is 0 or 1 if it runs only along x or y, and then it takes only the layers along
## itself, so that a road or a straight can go through, and 2 if it ends, turns or branches. A gate lies as a straight fence does. Both
## have the layer FENCE, which keeps a second one out.
## Water has a layer of its own, WATER, so that track and roads can lie over it. All that must stand on dry floor has that layer too.

const Scenery := preload("res://scenery.gd")
const Sizes := preload("res://sizes.gd")
const CarouselShapes := preload("res://carousel_shapes.gd")
const Climb := preload("res://climb.gd")
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const CURVE_RADIUS := 1.5
const TIGHT_RADIUS := 0.5
const WIDE_RADIUS := 2.5
const CURVE_LENGTH := CURVE_RADIUS * PI / 2
## A bend is two arcs that move the track one cell sideways over three cells, and a short one over two.
const BEND_RADIUS := 2.5
const BEND_LENGTH := 2 * BEND_RADIUS * 0.6435011088
const SHORT_RADIUS := 1.25
const SHORT_LENGTH := 2 * SHORT_RADIUS * 0.9272952180
const RADII := {"curve": CURVE_RADIUS, "curve_left": CURVE_RADIUS, "tight_curve": TIGHT_RADIUS, "wide_curve": WIDE_RADIUS,
	"bend_right": BEND_RADIUS, "bend_left": BEND_RADIUS, "short_right": SHORT_RADIUS, "short_left": SHORT_RADIUS}
const DECK := 2
const RIM := 3
const STREET := 5
const WATER := 6
const FENCE := 7
const FENCES := ["fence", "gate"]
## By kind, half of the walls that a fence joins, and of a station its platform.
const WALLS := {"house": Vector2(0.78, 0.33), "barn": Vector2(0.76, 0.62), "windmill": Vector2(0.3, 0.3), "station": Vector2(1.46, 0.55)}
## From the middle of a station to that of its platform.
const PLATFORM_ASIDE := Vector2(0, -0.38)
## A boat on water, its length and width at its largest.
const BOAT := Vector2(0.66, 0.36)
## With crashes on, a train waits behind another one that is on one of these.
const HOLDS_UP := ["station", "shed", "crane", "wash"]
## Track that leaves the ground.
const CLIMBS := ["bridge", "long_bridge", "castle"]
## Track that is no line but a building, which cannot stand in water.
const DRY := ["castle", "tunnel", "station", "turntable", "crane", "shed", "wash", "chimes"]
## By kind of curve, the cell that it shares with one around it or inside it, and its layers there.
const SHARED := {"curve": [Vector2i(1, 0), [0, 1]], "wide_curve": [Vector2i(1, 1), [RIM, RIM + 1, STREET]]}
## By kind of bridge, its cells that have a deck.
const DECKS := {"bridge": [2], "long_bridge": [2, 3, 4]}
## The deck lets a train pass below. Its ramps are straight, with a rounding at both ends.
const BRIDGE_HEIGHT := 0.72
const RAMP := 2.0
const RAMP_ROUNDING := 0.4
## The upper side of track above the ground that it lies on.
const TRACK_HEIGHT := 0.1
## Where a finger hits a raised piece: this far to the side of a bridge's track, and on others half of the size that tall() gives. This
## is the size of the models.
const BRIDGE_SIDE := 0.35
static var TALL := {"castle": Vector3(4.4, 1.5, 4.4), "tree": Vector3(0.6, 0.9, 0.6), "house": Vector3(1.7, 0.9, 0.8), "drawbridge": Vector3(2, 0.95, 0.5), "tunnel": Vector3(2, 0.95, 0.9), "station": Vector3(1.8, 0.8, 0.8),
	"crane": Vector3(0.5, 1.3, 0.5), "shed": Vector3(2.9, 1.05, 0.95), "wash": Vector3(2.9, 1.05, 0.95)}.merged(Scenery.sizes())
## From the middle of a piece to that of its raised part.
const TALL_ASIDE := {"station": Vector2(0, -0.5), "crane": Vector2(0, -0.5)}
## A tap moves a part of these, also while they are joined. The way of a turntable is the path along which its deck lies, and that of
## a drawbridge is 1 while it is open.
const MOVING := ["turntable", "drawbridge"]
## What a finger draws. All other pieces come from a drawer, and the tight curve does too.
const LINES := ["straight", "curve", "bend_right", "bend_left", "tight_curve"]
## These look the same after so many quarter turns.
const SAME_AFTER := {"cross": 1, "turntable": 1, "bridge": 2, "long_bridge": 2, "drawbridge": 2, "tunnel": 2, "shed": 2, "wash": 2, "road": 2, "short_right": 2, "short_left": 2, "gate": 2}
static var ALL := OWN.merged(Scenery.ALL)
const OWN := {
	"straight": {
		"cells": [Vector2i(0, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(2, 1, 0)],
		"length": 1.0,
		"middle": Vector2.ZERO,
	},
	"curve": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(3, 4, 1)],
		"length": CURVE_LENGTH,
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
	"tight_curve": {
		"cells": [Vector2i(0, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(1, 2, 1)],
		"length": TIGHT_RADIUS * PI / 2,
		"middle": Vector2.ZERO,
	},
	"wide_curve": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2)],
		"ends": [Vector3i(0, 1, 2), Vector3i(5, 6, 1)],
		"length": WIDE_RADIUS * PI / 2,
		"middle": Vector2(1.25, 0.75),
	},
	"short_right": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(4, 3, 0)],
		"length": SHORT_LENGTH,
		"middle": Vector2(0.5, 0.5),
	},
	"short_left": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(4, -1, 0)],
		"length": SHORT_LENGTH,
		"middle": Vector2(0.5, -0.5),
	},
	"switch_right": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(4, 1, 0), Vector3i(3, 4, 1)],
		"paths": [[0, 1, "straight", 2.0], [0, 2, "curve", CURVE_LENGTH]],
		"middle": Vector2(0.5, 0.5),
	},
	"switch_left": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(4, 1, 0), Vector3i(3, -2, 3)],
		"paths": [[0, 1, "straight", 2.0], [0, 2, "curve_left", CURVE_LENGTH]],
		"middle": Vector2(0.5, -0.5),
	},
	"cross": {
		"cells": [Vector2i(0, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(2, 1, 0), Vector3i(1, 0, 3), Vector3i(1, 2, 1)],
		"paths": [[0, 1, "straight", 1.0], [2, 3, "across", 1.0]],
		"middle": Vector2.ZERO,
	},
	# The middle is off the middle of the straight, so that the finger decides which way these two lie in a line.
	"switch_y": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(3, 4, 1), Vector3i(3, -2, 3)],
		"paths": [[0, 1, "curve", CURVE_LENGTH], [0, 2, "curve_left", CURVE_LENGTH]],
		"middle": Vector2(0.75, 0),
	},
	"switch_three": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(4, 1, 0), Vector3i(3, 4, 1), Vector3i(3, -2, 3)],
		"paths": [[0, 1, "straight", 2.0], [0, 2, "curve", CURVE_LENGTH], [0, 3, "curve_left", CURVE_LENGTH]],
		"middle": Vector2(0.75, 0),
	},
	"end_stop": {
		"cells": [Vector2i(0, 0)],
		"ends": [Vector3i(0, 1, 2)],
		"paths": [[0, 1, "straight", 0.68]],
		"middle": Vector2.ZERO,
	},
	"tunnel": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(4, 1, 0)],
		"paths": [[0, 1, "straight", 2.0]],
		"middle": Vector2(0.5, 0),
	},
	"road": {
		"cells": [Vector2i(0, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(2, 1, 0)],
		"paths": [[0, 1, "straight", 1.0]],
		"middle": Vector2.ZERO,
	},
	"station": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(2, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0)],
		"paths": [[0, 1, "straight", 3.0]],
		"middle": Vector2(1, -0.5),
	},
	# The mast stands in the fourth cell.
	"crane": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, -1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0)],
		"paths": [[0, 1, "straight", 3.0]],
		"middle": Vector2(1, -0.5),
	},
	"shed": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0)],
		"paths": [[0, 1, "straight", 3.0]],
		"middle": Vector2(1, 0),
	},
	"wash": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0)],
		"paths": [[0, 1, "straight", 3.0]],
		"middle": Vector2(1, 0),
	},
	"chimes": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0)],
		"paths": [[0, 1, "straight", 3.0]],
		"middle": Vector2(1, 0),
	},
	"bridge": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(10, 1, 0)],
		"length": 5.0,
		"middle": Vector2(2, 0),
	},
	"long_bridge": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(14, 1, 0)],
		"length": 7.0,
		"middle": Vector2(3, 0),
	},
	"drawbridge": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0)],
		"paths": [[0, 1, "straight", 3.0]],
		"middle": Vector2(1, 0),
	},
	# Its deck is a little longer than a train.
	"turntable": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(2, -1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
		"ends": [Vector3i(0, 1, 2), Vector3i(6, 1, 0), Vector3i(3, -2, 3), Vector3i(3, 4, 1)],
		"paths": [[0, 1, "straight", 3.0], [2, 3, "across_table", 3.0]],
		"middle": Vector2(1, 0),
	},
	"castle": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0),
			Vector2i(0, -1), Vector2i(1, -1), Vector2i(2, -1), Vector2i(3, -1), Vector2i(4, -1),
			Vector2i(0, -2), Vector2i(1, -2), Vector2i(2, -2), Vector2i(3, -2), Vector2i(4, -2),
			Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3), Vector2i(4, -3),
			Vector2i(0, -4), Vector2i(1, -4), Vector2i(2, -4), Vector2i(3, -4), Vector2i(4, -4)],
		"ends": [Vector3i(0, 1, 2), Vector3i(12, 1, 0)],
		"paths": [[0, 1, "castle", Climb.LENGTH]],
		"middle": Vector2(2, -2),
	},
	"street": {
		"cells": [Vector2i(0, 0)],
		"ends": [],
		"middle": Vector2.ZERO,
	},
	"water": {
		"cells": [Vector2i(0, 0)],
		"ends": [],
		"middle": Vector2.ZERO,
	},
	"tree": {
		"cells": [Vector2i(0, 0)],
		"ends": [],
		"middle": Vector2.ZERO,
	},
	"house": {
		"cells": [Vector2i(0, 0), Vector2i(1, 0)],
		"ends": [],
		"middle": Vector2(0.5, 0),
	},
}

## By kind, its paths: [first end, second end, shape, length].
static var paths := _all_paths()
## By kind, for each end the way that a train takes there, as Layout.next gives it, or 0 at the stem of a switch.
static var entries := _all_entries()

static func _all_paths() -> Dictionary:
	var all := {}
	for kind in ALL:
		all[kind] = ALL[kind].get("paths", [[0, 1, kind, ALL[kind].length]] if ALL[kind].has("length") else [])
	return all

static func _all_entries() -> Dictionary:
	var all := {}
	for kind in ALL:
		all[kind] = range(ALL[kind].ends.size()).map(func(end):
			var ways := []
			for i in paths[kind].size():
				if end in paths[kind][i].slice(0, 2):
					ways.append(i + 1 if paths[kind][i][0] == end else -i - 1)
			return ways[0] if ways.size() == 1 else 0)
	return all

## How many ways a switch, a moving piece, a street, a fence or a gate can be set to, and 1 for other pieces.
static func ways(kind: String) -> int:
	return 16 if kind in ["street", "fence"] else 2 if kind == "gate" or kind in MOVING else paths[kind].size() if 0 in entries[kind] else 1

## The turn of a street with these arms.
static func street_turn(arms: int) -> int:
	return 0 if arms in [1, 4, 5] else 1 if arms in [2, 8, 10] else 2

## The turn of a fence with these arms.
static func fence_turn(arms: int) -> int:
	return 0 if arms == 5 else 1 if arms == 10 else 2

static func is_deck(kind: String, number: int) -> bool:
	return DECKS.has(kind) and number in DECKS[kind]

static func turned(place: Vector2i, turn: int) -> Vector2i:
	for i in turn:
		place = Vector2i(-place.y, place.x)
	return place

static func cells(kind: String, cell: Vector2i, turn: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for place in ALL[kind].cells:
		found.append(cell + turned(place, turn))
	return found

static func layers(kind: String, cell: Vector2i, turn: int) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	var all := cells(kind, cell, turn)
	var along := [turn % 2, RIM + turn % 2]
	for i in all.size():
		if _is_dry(kind, i):
			found.append(Vector3i(all[i].x, all[i].y, WATER))
		if kind == "water":
			continue
		if kind in ["street", "road"]:
			for layer in [[0, STREET], [1, STREET], [0, 1, STREET], [0, 1, STREET]][turn] if kind == "street" else along + [RIM + 1 - turn % 2]:
				found.append(Vector3i(all[i].x, all[i].y, layer))
			continue
		if kind in FENCES:
			for layer in ([0, 1, RIM, RIM + 1] if kind == "fence" and turn > 1 else along) + [FENCE]:
				found.append(Vector3i(all[i].x, all[i].y, layer))
			continue
		var is_shared: bool = SHARED.has(kind) and ALL[kind].cells[i] == SHARED[kind][0]
		for layer in along if kind == "straight" else along + [DECK] if is_deck(kind, i) else SHARED[kind][1] if is_shared else [0, 1, RIM, RIM + 1]:
			found.append(Vector3i(all[i].x, all[i].y, layer))
	return found

## Whether no water can be in this cell of a piece, or whether it is the water. A river can run below the leaves of a drawbridge.
static func _is_dry(kind: String, number: int) -> bool:
	if kind == "drawbridge":
		return number != 1
	return kind in DRY or kind != "street" and ALL[kind].ends.is_empty()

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

static func is_switch(kind: String) -> bool:
	return kind.begins_with("switch_")

## The point on a path at this distance from its first end, turned along the path.
static func spot(kind: String, cell: Vector2i, turn: int, along: float, path := 0) -> Transform2D:
	var shape: String = paths[kind][path][2]
	var side := -1 if shape.ends_with("left") else 1
	var place := Vector2(along - 0.5, 0)
	var angle := 0.0
	if "curve" in shape:
		var radius: float = RADII[shape]
		angle = along / radius
		place = Vector2(-0.5, radius) + Vector2(sin(angle), -cos(angle)) * radius
	elif RADII.has(shape):
		var radius: float = RADII[shape]
		var length: float = paths[kind][path][3]
		var is_past := along > length / 2
		angle = (length - along if is_past else along) / radius
		var gone := Vector2(sin(angle), 1 - cos(angle)) * radius
		place = Vector2(ALL[kind].ends[1].x / 2.0 - 0.5, 1) - gone if is_past else gone - Vector2(0.5, 0)
	elif shape == "castle":
		var at := Climb.spot(along)
		angle = at.get_rotation()
		place = at.origin
	elif shape == "across":
		angle = PI / 2
		place = Vector2(0, along - 0.5)
	elif shape == "across_table":
		angle = PI / 2
		place = Vector2(1, along - 1.5)
	var quarter := turn * PI / 2
	return Transform2D(angle * side + quarter, (place * Vector2(1, side)).rotated(quarter) + Vector2(cell) + Vector2(0.5, 0.5))

## How high the track of a piece lies above the floor at this distance from its first end.
static func height(kind: String, along: float) -> float:
	if kind == "castle":
		return Climb.height(along)
	if not DECKS.has(kind):
		return 0.0
	var up := minf(along, ALL[kind].length - along)
	var steepness := BRIDGE_HEIGHT / (RAMP - RAMP_ROUNDING)
	if up < RAMP_ROUNDING:
		return maxf(0, up) ** 2 * steepness / 2 / RAMP_ROUNDING
	if up > RAMP - RAMP_ROUNDING:
		return BRIDGE_HEIGHT - maxf(0, RAMP - up) ** 2 * steepness / 2 / RAMP_ROUNDING
	return (up - RAMP_ROUNDING / 2) * steepness

static func tall(kind: String) -> Vector3:
	return TALL[kind] * Sizes.of(kind)

## Whether a raised part of a piece is at this place and height.
static func is_raised_at(piece: Dictionary, place: Vector2, up: float) -> bool:
	if piece.kind == "fence":
		return up <= tall("fence").y and _is_on_fence(piece.way, place - Vector2(piece.cell) - Vector2(0.5, 0.5))
	var from_middle := (place - Vector2(piece.cell) - middle(piece.kind, piece.turn)).rotated(-piece.turn * PI / 2)
	if piece.kind == "castle":
		return Climb.has_point(from_middle, up)
	if TALL.has(piece.kind) and (piece.kind != "drawbridge" or piece.way):
		var size := tall(piece.kind)
		if piece.kind == "carousel":
			return up <= size.y and from_middle.length() < CarouselShapes.ROOF_RADIUS or up <= CarouselShapes.RIDER_TOP and from_middle.length() < CarouselShapes.DECK_RADIUS
		from_middle -= TALL_ASIDE.get(piece.kind, Vector2.ZERO)
		return absf(from_middle.x) <= size.x / 2 and absf(from_middle.y) <= size.z / 2 and up <= size.y
	if not DECKS.has(piece.kind) or absf(from_middle.y) > BRIDGE_SIDE:
		return false
	var half: float = ALL[piece.kind].length / 2
	return up <= height(piece.kind, from_middle.x + half) + TRACK_HEIGHT and (up >= BRIDGE_HEIGHT or absf(from_middle.x) > half - RAMP)

static func _is_on_fence(arms: int, from_middle: Vector2) -> bool:
	var half := tall("fence").z / 2
	return range(4).any(func(heading):
		var along := from_middle.dot(STEPS[heading])
		return arms & 1 << heading and along >= -half and along <= 0.5 and absf(from_middle.cross(STEPS[heading])) <= half)

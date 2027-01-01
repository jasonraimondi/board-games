extends RefCounted

## The kinds of engines and wagons, and their meshes. Shapes has those of the first engine and its wagons, "steam" and "box".

const Bodies := preload("res://bodies.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")

enum {STEAM, DIESEL, TANK_ENGINE, EXPRESS, WESTERN, BULLET, ELECTRIC, BOX, COACH, LOGS, TANKER, TENDER, SALON, OPEN_WAGON, FLAT, COAL_CAR, BULLET_COACH, ELECTRIC_COACH, LOOKOUT, BALCONY}
## By number of the kind, its name in a file. The engines come first, and the cabooses last.
const NAMES := ["steam", "diesel", "tank_engine", "express", "western", "bullet", "electric", "box", "coach", "logs", "tanker", "tender", "salon", "open_wagon", "flat", "coal_car", "bullet_coach",
	"electric_coach", "lookout", "balcony"]
const ENGINES := 7
## The wagons before this one are the ordinary ones, which the wagon key goes through.
const FIRST_CABOOSE := LOOKOUT
const NO_CABOOSE := -1
## What rides on a flat wagon, one on each. In a coach and on an open wagon only people do.
static var LOADS := Scenery.WALKERS.keys() + Scenery.DRIVERS + Scenery.BOATS + ["tree", "round_tree", "bush"]
## Where a thing stands on a flat wagon, and the most that it takes there: along the wagon, up and across. It fits below a bridge.
const LOAD_PLACE := Vector3(0, 0.282, 0)
const LOAD_ROOM := Vector3(0.68, 0.44, 0.42)
## By engine, the wagons that a new train gets, over and over.
const USUAL := [[BOX], [COACH], [LOGS, TANKER], [SALON], [OPEN_WAGON], [BULLET_COACH], [ELECTRIC_COACH]]
## By engine, the wagon directly behind it, if that is another one.
const FIRST := {EXPRESS: TENDER, WESTERN: COAL_CAR}
## By engine, where its smoke comes out, or null.
const FUNNELS := [Shapes.FUNNEL, Vector3(-0.03, 0.59, 0), Vector3(0.24, 0.72, 0), Vector3(0.27, 0.68, 0), Vector3(0.19, 0.7, 0), null, null]

## The whole paint of the express, its tender and its salons is in these two and in mark().
const SCARLET := Color("c3201f")
const MAROON := Color("7a1822")
const BLACK := Color("262224")
const COAL := Color("1b191b")
## By kind and color of a train, the paint in the place of that color.
static var OWN_PAINT := {WESTERN: {Shapes.TRAIN_COLORS[6]: Color("1f8a8c")}, COAL_CAR: {Shapes.TRAIN_COLORS[6]: Color("1f8a8c")}, ELECTRIC: {Shapes.TRAIN_COLORS[2]: Color("2f7a45")}}
## Stands for the color of the train until a mesh is painted. No part of a drawing has it.
const UNPAINTED := Color("ff00ff")
const WARM := Color("ffd774")
const CREAM := Color("f3e6c6")
const SLATE := Color("4a4d55")
const LOG := Color("a8743f")

## Which color an express with this color of its train has on the roofs.
static func mark(color: Color) -> Color:
	return color

static func usual(engine: int, wagon: int) -> int:
	if wagon == 0 and FIRST.has(engine):
		return FIRST[engine]
	return USUAL[engine][wagon % USUAL[engine].size()]

static func takes(wagon: int, thing: String) -> bool:
	return thing in LOADS if wagon == FLAT else thing in Scenery.PEOPLE and seats(wagon) > 0

## How many things ride on a wagon.
static func seats(wagon: int) -> int:
	if wagon == OPEN_WAGON:
		return Bodies.SEATS.size()
	return int(wagon in [COACH, SALON, FLAT, BULLET_COACH, ELECTRIC_COACH])

## How far before the middle of the wagon that place is.
static func seat(wagon: int, number: int) -> float:
	return Bodies.SEATS[number] if wagon == OPEN_WAGON else 0.0

## Whether a finger reaches what rides there.
static func is_open(wagon: int) -> bool:
	return wagon in [OPEN_WAGON, FLAT]

static func next_wagon(kind: int) -> int:
	return kind + 1 if kind + 1 < FIRST_CABOOSE else ENGINES

static func is_caboose(kind: int) -> bool:
	return kind >= FIRST_CABOOSE

## Whether it looks the same in every train.
static func has_own_color(kind: int) -> bool:
	return is_caboose(kind) or kind == OPEN_WAGON

static func next_caboose(kind: int) -> int:
	if kind == NO_CABOOSE:
		return FIRST_CABOOSE
	return kind + 1 if kind + 1 < NAMES.size() else NO_CABOOSE

static func shades(kind: int) -> int:
	return 2 if kind == BOX else 1

static func mesh(kind: int, color: Color) -> ArrayMesh:
	return _shape(kind, _paint(kind, color))._finish()

## The meshes of a kind, one for each of these colors.
static func meshes(kind: int, colors: Array) -> Array:
	var shape := _shape(kind, UNPAINTED)
	return colors.map(func(color):
		var paint := _paint(kind, color)
		return shape.painted_anew({UNPAINTED: paint, Shapes.below(UNPAINTED): Shapes.below(paint), Bodies.shaded(UNPAINTED): Bodies.shaded(paint)}))

## An open wagon without its doors, and one of those. Only while one is open are they drawn apart.
static func without_doors() -> ArrayMesh:
	return _shape(OPEN_WAGON, UNPAINTED, false)._finish()

static func door() -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	Bodies.door(shape)
	return shape._finish()

static func _paint(kind: int, color: Color) -> Color:
	return OWN_PAINT.get(kind, {}).get(color, color)

static func in_shade(color: Color, shade: int) -> Color:
	return color.lightened(0.12 * shade)

static func _shape(kind: int, color: Color, has_doors := true) -> Shapes:
	if kind == STEAM:
		return Shapes.engine_shape(color)
	if kind == BOX:
		return Shapes.wagon_shape(color)
	var shape := Shapes.new()
	if kind != WESTERN:
		shape._wheels()
	shape._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)
	if kind < ENGINES:
		shape._holder(-0.415)
	else:
		_couplings(shape)
	shape._coat = Shapes.PAINT
	match kind:
		DIESEL: Bodies.diesel(shape, color)
		WESTERN: Bodies.western(shape, color)
		BULLET: Bodies.bullet(shape, color)
		ELECTRIC: Bodies.electric(shape, color)
		TANK_ENGINE: _tank_engine(shape, color)
		EXPRESS: _express(shape, color)
		COACH: _coach(shape, color)
		BULLET_COACH: Bodies.bullet_coach(shape, color)
		ELECTRIC_COACH:
			_coach(shape, color)
			Bodies.passengers(shape, 0.418, 0.162)
		OPEN_WAGON: Bodies.open_wagon(shape, has_doors)
		COAL_CAR: Bodies.coal_car(shape, color)
		LOOKOUT: Bodies.lookout(shape)
		BALCONY: Bodies.balcony(shape)
		LOGS: _logs(shape, color)
		TANKER: _tanker(shape, color)
		TENDER: _tender(shape)
		SALON: _salon(shape, color)
		FLAT: _flat(shape, color)
	return shape

static func _couplings(shape: Shapes) -> void:
	shape._holder(-0.395)
	shape._holder(0.395)
	_along(shape, [Vector2(0.016, 0.47), Vector2(0.016, 0.4)], Shapes.COUPLING_HEIGHT, Shapes.DARK)
	shape._ball(Vector3(0.47, Shapes.COUPLING_HEIGHT, 0), 0.042, Shapes.STEEL, Shapes.ROCK)
	shape._moves(Shapes.ROCK, Shapes.ROCKS_ABOUT)

## Turned about a line along the car at this height. The line gives radius and place, from the front back.
static func _along(shape: Shapes, line: Array[Vector2], height: float, color: Color, side := 0.0, parts := Shapes.TURNED_PARTS) -> void:
	shape._turned(line, Transform3D(Shapes.ALONG, Vector3(0, height, side)), color, parts)

static func _upright(shape: Shapes, line: Array[Vector2], x: float, color: Color) -> void:
	shape._turned(line, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), color)

static func _on_both_sides(shape: Shapes, middle: Vector3, size: Vector3, color: Color) -> void:
	for side in [-1, 1]:
		shape._box(Vector3(middle.x, middle.y, middle.z * side), size, color, 0)

## Scarlet and black with gold, whatever the color of the train. That is on the roof.
static func _express(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.PAINT
	shape._box(Vector3(-0.01, 0.2, 0), Vector3(0.78, 0.08, 0.26), BLACK, 0.015)
	shape._box(Vector3(0.05, 0.262, 0), Vector3(0.66, 0.025, 0.34), BLACK, 0.008)
	_on_both_sides(shape, Vector3(0.05, 0.262, 0.171), Vector3(0.64, 0.014, 0.004), Shapes.GOLD)
	shape._box(Vector3(0.385, 0.215, 0), Vector3(0.03, 0.1, 0.32), SCARLET, 0.01)
	for side in [-1, 1]:
		_along(shape, [Vector2(0, 0.435), Vector2(0.03, 0.435), Vector2(0.03, 0.425), Vector2(0.014, 0.42), Vector2(0.014, 0.395)], 0.22, Shapes.STEEL, side * 0.105, 8)
		shape._turned([Vector2(0, 0.012), Vector2(0.1, 0.012), Vector2(0.1, -0.03)], Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(-0.0, 0.262, side * 0.135)), SCARLET)
		shape._turned([Vector2(0.102, 0.014), Vector2(0.114, 0.014), Vector2(0.114, -0.03)], Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(-0.0, 0.262, side * 0.135)), Shapes.GOLD)
	_along(shape, [Vector2(0.118, 0.2), Vector2(0.118, -0.14)], 0.385, SCARLET)
	_along(shape, [Vector2(0, 0.375), Vector2(0.05, 0.372), Vector2(0.1, 0.36), Vector2(0.124, 0.335), Vector2(0.124, 0.19), Vector2(0.11, 0.19)], 0.385, BLACK)
	_along(shape, [Vector2(0, 0.392), Vector2(0.02, 0.39), Vector2(0.026, 0.372)], 0.385, Shapes.GOLD)
	for x in [0.19, 0.075, -0.06]:
		_along(shape, [Vector2(0.116, x + 0.011), Vector2(0.1255, x + 0.009), Vector2(0.1255, x - 0.009), Vector2(0.116, x - 0.011)], 0.385, Shapes.GOLD)
	_upright(shape, [Vector2(0.04, 0.68), Vector2(0.056, 0.676), Vector2(0.063, 0.655), Vector2(0.056, 0.635)], 0.27, Shapes.GOLD)
	_upright(shape, [Vector2(0, 0.677), Vector2(0.041, 0.677), Vector2(0.044, 0.63), Vector2(0.044, 0.53), Vector2(0.06, 0.49)], 0.27, BLACK)
	_upright(shape, [Vector2(0, 0.59), Vector2(0.03, 0.583), Vector2(0.05, 0.56), Vector2(0.056, 0.48)], 0.01, Shapes.GOLD)
	shape._box(Vector3(-0.25, 0.4, 0), Vector3(0.24, 0.32, 0.3), SCARLET, 0.02)
	_on_both_sides(shape, Vector3(-0.25, 0.47, 0.151), Vector3(0.13, 0.12, 0.004), Shapes.GOLD)
	_on_both_sides(shape, Vector3(-0.25, 0.47, 0.153), Vector3(0.1, 0.09, 0.004), BLACK)
	_on_both_sides(shape, Vector3(-0.25, 0.33, 0.151), Vector3(0.2, 0.016, 0.004), Shapes.GOLD)
	shape._box(Vector3(-0.255, 0.575, 0), Vector3(0.33, 0.03, 0.37), Shapes.GOLD, 0.012)
	shape._box(Vector3(-0.255, 0.6, 0), Vector3(0.3, 0.06, 0.34), mark(color), 0.028)

static func _tender(shape: Shapes) -> void:
	shape._coat = Shapes.PAINT
	shape._box(Vector3(0, 0.2, 0), Vector3(0.76, 0.08, 0.26), BLACK, 0.015)
	shape._box(Vector3(0, 0.355, 0), Vector3(0.7, 0.24, 0.31), SCARLET, 0.02)
	for y in [0.27, 0.43]:
		_on_both_sides(shape, Vector3(0, y, 0.156), Vector3(0.62, 0.014, 0.004), Shapes.GOLD)
	for x in [-0.31, 0.31]:
		_on_both_sides(shape, Vector3(x, 0.35, 0.156), Vector3(0.014, 0.17, 0.004), Shapes.GOLD)
	shape._box(Vector3(0, 0.475, 0), Vector3(0.71, 0.014, 0.32), Shapes.GOLD, 0.005)
	shape._box(Vector3(0, 0.48, 0), Vector3(0.63, 0.03, 0.25), COAL, 0.01)
	for i in 14:
		var place := Vector3(-0.25 + 0.083 * (i % 7), 0.5 + 0.018 * ((i * 3) % 4), -0.055 + 0.11 * (i / 7) + 0.018 * (i % 3 - 1))
		shape._box(place, Vector3(0.1, 0.08, 0.1), COAL.lightened(0.05 * (i % 3)), 0, Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.1))

## The color of the train is on top.
static func _salon(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.PAINT
	shape._box(Vector3(0, 0.2, 0), Vector3(0.76, 0.08, 0.26), BLACK, 0.015)
	shape._box(Vector3(0, 0.375, 0), Vector3(0.75, 0.28, 0.31), MAROON, 0.02)
	_on_both_sides(shape, Vector3(0, 0.3, 0.156), Vector3(0.7, 0.014, 0.004), Shapes.GOLD)
	for i in 5:
		_on_both_sides(shape, Vector3(-0.28 + i * 0.14, 0.415, 0.156), Vector3(0.108, 0.144, 0.004), Shapes.GOLD)
		_on_both_sides(shape, Vector3(-0.28 + i * 0.14, 0.415, 0.158), Vector3(0.084, 0.12, 0.004), WARM)
	shape._box(Vector3(0, 0.52, 0), Vector3(0.78, 0.022, 0.35), Shapes.GOLD, 0.008)
	shape._box(Vector3(0, 0.545, 0), Vector3(0.76, 0.05, 0.33), MAROON.darkened(0.25), 0.024)
	shape._box(Vector3(0, 0.585, 0), Vector3(0.64, 0.06, 0.13), WARM, 0.005)
	shape._box(Vector3(0, 0.62, 0), Vector3(0.68, 0.025, 0.16), mark(color), 0.011)

## Short and high, with water tanks at its sides and coal behind the cab.
static func _tank_engine(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.PAINT
	shape._box(Vector3(-0.03, 0.2, 0), Vector3(0.72, 0.09, 0.27), Shapes.DARK, 0.015)
	shape._box(Vector3(0.335, 0.215, 0), Vector3(0.03, 0.1, 0.32), Shapes.RED, 0.01)
	_along(shape, [Vector2(0, 0.325), Vector2(0.08, 0.32), Vector2(0.11, 0.3), Vector2(0.115, 0.28), Vector2(0.115, -0.1)], 0.39, Shapes.DARK)
	shape._coat = Shapes.WORN
	for side in [-1, 1]:
		shape._box(Vector3(0.05, 0.36, side * 0.125), Vector3(0.27, 0.23, 0.1), color, 0.025)
	shape._box(Vector3(-0.2, 0.43, 0), Vector3(0.22, 0.38, 0.33), color, 0.02)
	shape._box(Vector3(-0.35, 0.34, 0), Vector3(0.1, 0.2, 0.33), color, 0.02)
	shape._coat = Shapes.PAINT
	shape._box(Vector3(-0.35, 0.445, 0), Vector3(0.07, 0.04, 0.26), COAL, 0.015)
	_on_both_sides(shape, Vector3(-0.2, 0.5, 0.166), Vector3(0.11, 0.11, 0.004), Shapes.DARK)
	shape._box(Vector3(-0.2, 0.64, 0), Vector3(0.28, 0.06, 0.38), CREAM, 0.028)
	_upright(shape, [Vector2(0, 0.72), Vector2(0.03, 0.72), Vector2(0.055, 0.715), Vector2(0.055, 0.68), Vector2(0.042, 0.67), Vector2(0.042, 0.47)], 0.24, Shapes.DARK)
	_upright(shape, [Vector2(0, 0.62), Vector2(0.035, 0.612), Vector2(0.062, 0.585), Vector2(0.068, 0.46)], 0.06, Shapes.GOLD)

static func _coach(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.BARE
	shape._box(Vector3(0, 0.2, 0), Vector3(0.76, 0.08, 0.26), Shapes.WOOD)
	shape._coat = Shapes.WORN
	shape._box(Vector3(0, 0.375, 0), Vector3(0.74, 0.28, 0.32), color, 0.025)
	shape._coat = Shapes.PAINT
	_on_both_sides(shape, Vector3(0, 0.415, 0.161), Vector3(0.68, 0.14, 0.004), CREAM)
	for i in 4:
		_on_both_sides(shape, Vector3(-0.255 + i * 0.17, 0.415, 0.163), Vector3(0.12, 0.1, 0.004), Shapes.GLASS)
	shape._box(Vector3(0, 0.525, 0), Vector3(0.7, 0.05, 0.24), CREAM, 0.022)
	for x in [-0.2, 0.0, 0.2]:
		_upright(shape, [Vector2(0, 0.575), Vector2(0.03, 0.572), Vector2(0.034, 0.545)], x, SLATE)

static func _logs(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.WORN
	shape._box(Vector3(0, 0.215, 0), Vector3(0.76, 0.1, 0.34), color, 0.02)
	shape._coat = Shapes.PAINT
	for x in [-0.26, 0.26]:
		for side in [-1, 1]:
			shape._box(Vector3(x, 0.33, side * 0.16), Vector3(0.04, 0.24, 0.025), color, 0.008)
	shape._coat = Shapes.BARE
	for log in [[0.335, -0.075], [0.335, 0.075], [0.46, 0.0]]:
		_along(shape, [Vector2(0, 0.345), Vector2(0.058, 0.345)], log[0], Shapes.WOOD, log[1])
		_along(shape, [Vector2(0.058, 0.345), Vector2(0.072, 0.335), Vector2(0.072, -0.335), Vector2(0.058, -0.345)], log[0], LOG, log[1])
		_along(shape, [Vector2(0.058, -0.345), Vector2(0, -0.345)], log[0], Shapes.WOOD, log[1])

static func _flat(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.WORN
	shape._box(Vector3(0, 0.215, 0), Vector3(0.76, 0.09, 0.34), color, 0.02)
	for x in [-0.37, 0.37]:
		shape._box(Vector3(x, 0.285, 0), Vector3(0.025, 0.06, 0.34), color, 0.008)
	shape._coat = Shapes.BARE
	for i in 5:
		shape._box(Vector3(-0.284 + i * 0.142, LOAD_PLACE.y - 0.0125, 0), Vector3(0.132, 0.025, 0.32), Shapes.WOOD, 0.006)

static func _tanker(shape: Shapes, color: Color) -> void:
	shape._coat = Shapes.BARE
	shape._box(Vector3(0, 0.21, 0), Vector3(0.76, 0.08, 0.28), Shapes.WOOD)
	shape._coat = Shapes.PAINT
	_along(shape, [Vector2(0, 0.37), Vector2(0.08, 0.362), Vector2(0.135, 0.335), Vector2(0.155, 0.29), Vector2(0.155, -0.29), Vector2(0.135, -0.335), Vector2(0.08, -0.362), Vector2(0, -0.37)], 0.4, color)
	for x in [-0.2, 0.2]:
		_along(shape, [Vector2(0.152, x + 0.022), Vector2(0.162, x + 0.018), Vector2(0.162, x - 0.018), Vector2(0.152, x - 0.022)], 0.4, CREAM)
	_upright(shape, [Vector2(0, 0.615), Vector2(0.05, 0.612), Vector2(0.065, 0.6), Vector2(0.065, 0.53)], 0.0, SLATE)

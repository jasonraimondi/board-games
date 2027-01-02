extends RefCounted

## Animals, people and other toys that stand beside the track. The origin of each mesh is on the floor below its middle, and the
## front of an animal, a person and the car is at +x.
## `Kinds` and `Shapes` load this file, so it does not load them: `shape` is a `Shapes` that collects one mesh.

const CarouselShapes := preload("res://carousel_shapes.gd")
const Vehicles := preload("res://vehicles.gd")

const WHITE := Color("f3ead8")
const BLACK := Color("2b2624")
const PINK := Color("e79a9c")
const PIG := Color("ee9fa6")
const ROSE := Color("cf6f78")
const CHESTNUT := Color("5f2f1c")
const MANE := Color("ecd9ac")
const WOOL := Color("f0e6cf")
const FACE := Color("3a322f")
const SADDLE := Color("4a2c1f")
const DUCK := Color("f7c623")
const BEAK := Color("e8701c")
const LEAF := Color("5d9434")
const LIGHT_LEAF := Color("7fae3c")
const RED := Color("b8302a")
const GREEN := Color("4c8a3c")
const BLUE := Color("2c5f9e")
const SKY := Color("58a9d6")
const GLASS := Color("33485a")
const SLATE := Color("4d5560")
const WATER := Color("3f8fc4")
const FOAM := Color("a5d3e6")
const BANK := Color("6d9a3e")
const GOLD := Color("e0a51e")
const STRAW := Color("e9c765")
const HAIR := Color("6a3a1e")
const BLOND := Color("d9a441")
const RED_HAIR := Color("d1521b")
const GRAY_HAIR := Color("c9c5bd")
const BROWN := Color("7a5232")
const LILAC := Color("8d6bb0")
const TEAL := Color("2c8a86")
const EYE_BLUE := Color("2f7fd6")
const NAVY := Color("2f4478")
## Of the shepherd. Darker than BLACK, so that she is black beside the wood, and her nose still shows on it.
const COAT := Color("211f22")
const NOSE := Color("0c0b0c")
const AMBER := Color("d08a2a")
const INNER_EAR := Color("6b5651")
## Hats lean back, so that the face below is seen from above.
const HAT := Transform3D(Vector3(0.94, 0.342, 0), Vector3(-0.342, 0.94, 0), Vector3.BACK, Vector3(0.19, 0.045, 0))

## As in `Kinds.ALL`, with the size that a finger hits, as in `Kinds.TALL`.
const ALL := {
	"cow": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.65, 0.6)},
	"horse": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.9, 0.6)},
	"sheep": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.8, 0.6, 0.6)},
	"pig": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.8, 0.5, 0.6)},
	"dog": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.7, 0.55, 0.6)},
	"shepherd": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.78, 0.6)},
	"duck": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.45, 0.6)},
	"farmer": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.8, 0.6)},
	"conductor": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.8, 0.6)},
	"girl": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.65, 0.6)},
	"boy": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.65, 0.6)},
	"red_haired_girl": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.6, 0.6)},
	"grandmother": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.72, 0.6)},
	"grandfather": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.75, 0.6)},
	"traveler": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 0.78, 0.6)},
	"round_tree": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.7, 1.05, 0.7)},
	"bush": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.8, 0.45, 0.7)},
	"fence": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(1, 0.45, 0.5)},
	"gate": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(1, 0.8, 0.5)},
	"car": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.5, 0.6)},
	"truck": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.5, 0.6)},
	"fire_engine": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.59, 0.6)},
	"ambulance": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.59, 0.6)},
	"police_car": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.53, 0.6)},
	"school_bus": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.57, 0.6)},
	"garbage_truck": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.56, 0.6)},
	"tractor": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.9, 0.69, 0.6)},
	"boat": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.68, 0.5, 0.4)},
	"tugboat": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.68, 0.45, 0.4)},
	"sailboat": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.68, 0.68, 0.4)},
	"ferry": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.68, 0.43, 0.4)},
	"fishing_boat": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.68, 0.48, 0.4)},
	"windmill": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.8, 1.5, 0.8)},
	"pond": {"cells": [Vector2i(0, 0), Vector2i(1, 0)], "ends": [], "middle": Vector2(0.5, 0), "size": Vector3(1.9, 0.1, 0.9)},
	"barn": {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], "ends": [], "middle": Vector2(0.5, 0.5),
		"size": Vector3(1.8, 1.2, 1.6)},
	"carousel": {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], "ends": [], "middle": Vector2(0.5, 0.5),
		"size": Vector3(1.9, 0.86, 1.9)},
	"ball": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.3, 0.3, 0.3)},
	"birdhouse": {"cells": [Vector2i(0, 0)], "ends": [], "middle": Vector2.ZERO, "size": Vector3(0.6, 1.0, 0.6)},
}

## These walk around, and take this much room around their middle whichever way they are turned: as far as the nose or the tail
## reaches, and less than half a cell, so that they can stand in one.
const WALKERS := {"cow": 0.49, "horse": 0.49, "sheep": 0.43, "pig": 0.46, "dog": 0.44, "shepherd": 0.48, "duck": 0.36, "farmer": 0.25, "conductor": 0.25, "girl": 0.25,
	"boy": 0.25, "red_haired_girl": 0.25, "grandmother": 0.25, "grandfather": 0.25, "traveler": 0.25, "ball": 0.15}
## Where a dog has its mouth.
const MOUTHS := {"shepherd": Vector3(0.4, 0.5, 0), "dog": Vector3(0.33, 0.4, 0)}
const BALL_COLORS: Array[Color] = [Color("f3ead8"), Color("c8322c"), Color("f3ead8"), Color("2f66b0"), Color("f3ead8"), Color("f0b31f")]
const PEOPLE := ["farmer", "conductor", "girl", "boy", "red_haired_girl", "grandmother", "grandfather", "traveler"]
## Of a windmill and a merry-go-round. They turn, so these are drawn as their parts on the table.
const PARTS := ["tower", "sails", "carousel_base", "carousel_deck", "carousel_ponies"]
## These drive on a road, and stand in a cell beside it. The traffic gives each the room of a car.
const DRIVERS := ["car", "truck", "fire_engine", "ambulance", "police_car", "school_bus", "garbage_truck", "tractor"]
## These sail on water, and lie in a cell beside it. All have the room of the first.
const BOATS := ["boat", "tugboat", "sailboat", "ferry", "fishing_boat"]
## Of a driver, the radius of its wheels, or of its front wheels if the others have another one.
const ROAD_WHEELS := {"car": 0.1, "truck": 0.105, "fire_engine": 0.105, "ambulance": 0.105, "police_car": 0.1, "school_bus": 0.105, "garbage_truck": 0.105, "tractor": 0.125}
## Where the hind legs of the shepherd meet her body, about which it leans.
const HIP := Vector3(-0.2, 0.31, 0)
const FOUR_LEGS := ["cow", "horse", "sheep", "pig", "dog", "shepherd"]
## The table never has a second one of these.
const ONLY_ONE := ["shepherd", "red_haired_girl"]

## Where the leaves of a gate hang, from its middle, how long each is, and how far it opens.
const HINGE := 0.415
const LEAF_LONG := 0.41
const GATE_ANGLE := deg_to_rad(86)

## Where the sails of a windmill turn. They look between two sides of the cell, so they are never seen from their edge.
static var hub := _hub()

## So that one can turn round in a river.
const BOAT_SIZE := 0.8

## Sails are as bright from behind as from the front, as thin cloth is.
const SAIL_LIGHT := Vector3.UP

static func _hub() -> Transform3D:
	var ahead := Basis(Vector3.UP, PI / 4) * Basis(Vector3.RIGHT, -0.2)
	return Transform3D(ahead, Vector3(0, 1.05, 0) + ahead * Vector3(0, 0, 0.23))

## The place of the sails on their windmill.
static func sails(angle: float) -> Transform3D:
	return hub * Transform3D(Basis(Vector3.BACK, angle), Vector3.ZERO)

static func sizes() -> Dictionary:
	var found := {}
	for kind in ALL:
		found[kind] = ALL[kind].size
	return found

static func add(shape: RefCounted, kind: String) -> void:
	shape._coat = shape.PAINT
	match kind:
		"cow":
			_cow(shape)
		"horse":
			_horse(shape)
		"sheep":
			_sheep(shape)
		"pig":
			_pig(shape)
		"dog":
			_dog(shape)
		"shepherd":
			_shepherd(shape)
		"ball":
			_ball(shape)
		"birdhouse":
			_birdhouse(shape)
		"duck":
			_duck(shape)
		"farmer":
			_farmer(shape)
		"conductor":
			_conductor(shape)
		"girl":
			_girl(shape)
		"boy":
			_boy(shape)
		"red_haired_girl":
			_red_haired_girl(shape)
		"grandmother":
			_grandmother(shape)
		"grandfather":
			_grandfather(shape)
		"traveler":
			_traveler(shape)
		"round_tree":
			_round_tree(shape)
		"bush":
			_bush(shape)
		"fence":
			_fence(shape)
		"gate":
			gate(shape, 0)
		"car":
			_car(shape)
		"truck":
			_truck(shape)
		"boat":
			_boat(shape)
		"windmill":
			_tower(shape)
			_sails(shape, hub)
		"tower":
			_tower(shape)
		"sails":
			_sails(shape, Transform3D.IDENTITY)
		"pond":
			_pond(shape)
		"barn":
			_barn(shape)
		"carousel", "carousel_base", "carousel_deck", "carousel_ponies":
			CarouselShapes.add(shape, kind)
		_:
			Vehicles.add(shape, kind)

static func _cow(shape: RefCounted) -> void:
	_legs(shape, [0.2, -0.24], 0.1, 0.05, 0.26, BLACK)
	shape._coat = shape.WORN
	_limb(shape, [[Vector3(-0.27, 0.36, 0), Vector2(0.14, 0.155)], [Vector3(0, 0.35, 0), Vector2(0.16, 0.18)], [Vector3(0.18, 0.37, 0), Vector2(0.14, 0.155)]], WHITE)
	shape._coat = shape.PAINT
	# Patches are eggs that lie almost inside the body.
	_egg(shape, Vector3(-0.19, 0.41, 0.07), Vector3(0.13, 0.12, 0.12), BLACK)
	_egg(shape, Vector3(0.09, 0.42, -0.08), Vector3(0.13, 0.11, 0.115), BLACK)
	_egg(shape, Vector3(0.08, 0.35, 0.12), Vector3(0.09, 0.09, 0.075), BLACK)
	_egg(shape, Vector3(-0.23, 0.36, -0.11), Vector3(0.09, 0.09, 0.075), BLACK)
	shape._moves(shape.NOD, Vector3(0.24, 0.47, 0))
	_limb(shape, [[Vector3(0.29, 0.49, 0), Vector2(0.09, 0.095)], [Vector3(0.36, 0.45, 0), Vector2(0.075, 0.075)]], WHITE)
	_egg(shape, Vector3(0.42, 0.42, 0), Vector3(0.06, 0.062, 0.085), PINK)
	_pair(shape, Vector3(0.468, 0.44, 0.032), Vector3(0.012, 0.014, 0.014), BLACK, 6)
	_pair(shape, Vector3(0.35, 0.525, 0.07), Vector3.ONE * 0.02, BLACK, 6)
	_pair(shape, Vector3(0.25, 0.52, 0.14), Vector3(0.03, 0.035, 0.065), BLACK)
	shape._coat = shape.BARE
	for side in [-1, 1]:
		_limb(shape, [[Vector3(0.27, 0.57, side * 0.05), Vector2(0.022, 0.022)], [Vector3(0.28, 0.62, side * 0.09), Vector2(0.012, 0.012)]], shape.WOOD, 8)
	shape._coat = shape.PAINT
	shape._moves(shape.TAIL, Vector3(-0.41, 0.42, 0))
	_limb(shape, [[Vector3(-0.41, 0.42, 0), Vector2(0.016, 0.016)], [Vector3(-0.44, 0.24, 0), Vector2(0.016, 0.016)]], WHITE, 6)
	_egg(shape, Vector3(-0.44, 0.2, 0), Vector3(0.03, 0.05, 0.03), BLACK, 8)

static func _horse(shape: RefCounted) -> void:
	_legs(shape, [0.17, -0.25], 0.1, 0.05, 0.34, BLACK)
	shape._coat = shape.WORN
	_limb(shape, [[Vector3(-0.24, 0.46, 0), Vector2(0.15, 0.165)], [Vector3(-0.04, 0.44, 0), Vector2(0.14, 0.16)], [Vector3(0.14, 0.46, 0), Vector2(0.155, 0.16)]], CHESTNUT)
	_limb(shape, [[Vector3(0.15, 0.51, 0), Vector2(0.13, 0.115)], [Vector3(0.24, 0.72, 0), Vector2(0.09, 0.085)]], CHESTNUT)
	shape._moves(shape.NOD, Vector3(0.24, 0.74, 0))
	_limb(shape, [[Vector3(0.26, 0.77, 0), Vector2(0.08, 0.085)], [Vector3(0.38, 0.67, 0), Vector2(0.065, 0.07)]], CHESTNUT)
	shape._coat = shape.PAINT
	_egg(shape, Vector3(0.415, 0.64, 0), Vector3(0.065, 0.065, 0.08), MANE)
	_pair(shape, Vector3(0.462, 0.665, 0.03), Vector3(0.012, 0.014, 0.014), BLACK, 6)
	# The blaze on its nose.
	_limb(shape, [[Vector3(0.32, 0.785, 0), Vector2(0.025, 0.025)], [Vector3(0.41, 0.7, 0), Vector2(0.025, 0.03)]], MANE, 8)
	shape._moves(shape.STILL)
	_limb(shape, [[Vector3(0.01, 0.6, 0), Vector2(0.05, 0.045)], [Vector3(0.12, 0.76, 0), Vector2(0.06, 0.055)], [Vector3(0.24, 0.85, 0), Vector2(0.05, 0.05)]], MANE, 8)
	shape._moves(shape.NOD, Vector3(0.24, 0.74, 0))
	_pair(shape, Vector3(0.31, 0.76, 0.078), Vector3.ONE * 0.021, BLACK, 6)
	_pair(shape, Vector3(0.21, 0.87, 0.07), Vector3(0.025, 0.06, 0.028), CHESTNUT, 8)
	shape._moves(shape.TAIL, Vector3(-0.38, 0.55, 0))
	_limb(shape, [[Vector3(-0.38, 0.55, 0), Vector2(0.035, 0.045)], [Vector3(-0.42, 0.42, 0), Vector2(0.045, 0.06)], [Vector3(-0.42, 0.25, 0), Vector2(0.02, 0.03)]], MANE, 8)

static func _sheep(shape: RefCounted) -> void:
	_legs(shape, [0.13, -0.17], 0.08, 0.036, 0.2, FACE)
	_egg(shape, Vector3(-0.03, 0.31, 0), Vector3(0.27, 0.17, 0.19), WOOL)
	for x in [-0.2, -0.02, 0.15]:
		_pair(shape, Vector3(x, 0.33, 0.11), Vector3(0.12, 0.12, 0.11), WOOL)
		_egg(shape, Vector3(x, 0.42, 0), Vector3(0.12, 0.11, 0.12), WOOL)
	shape._moves(shape.WAG, Vector3(-0.25, 0.28, 0))
	_egg(shape, Vector3(-0.3, 0.35, 0), Vector3(0.07, 0.07, 0.06), WOOL)
	shape._moves(shape.NOD, Vector3(0.21, 0.42, 0))
	_limb(shape, [[Vector3(0.25, 0.44, 0), Vector2(0.075, 0.07)], [Vector3(0.34, 0.37, 0), Vector2(0.055, 0.052)]], FACE)
	_egg(shape, Vector3(0.23, 0.51, 0), Vector3(0.075, 0.055, 0.085), WOOL)
	_pair(shape, Vector3(0.24, 0.45, 0.105), Vector3(0.025, 0.028, 0.055), FACE)
	_pair(shape, Vector3(0.315, 0.455, 0.045), Vector3.ONE * 0.019, WHITE, 6)

static func _pig(shape: RefCounted) -> void:
	_legs(shape, [0.15, -0.17], 0.09, 0.045, 0.15, ROSE)
	shape._coat = shape.WORN
	_limb(shape, [[Vector3(-0.17, 0.25, 0), Vector2(0.14, 0.15)], [Vector3(0, 0.25, 0), Vector2(0.155, 0.17)], [Vector3(0.15, 0.27, 0), Vector2(0.135, 0.145)]], PIG)
	shape._coat = shape.PAINT
	shape._moves(shape.NOD, Vector3(0.18, 0.28, 0))
	_egg(shape, Vector3(0.25, 0.31, 0), Vector3(0.12, 0.12, 0.125), PIG)
	shape._turned([Vector2(0, 0.055), Vector2(0.05, 0.055), Vector2(0.06, 0.045), Vector2(0.06, -0.03)] as Array[Vector2],
		Transform3D(shape.ALONG, Vector3(0.36, 0.3, 0)), ROSE, 12)
	_pair(shape, Vector3(0.415, 0.305, 0.022), Vector3(0.008, 0.016, 0.011), BLACK, 6)
	_pair(shape, Vector3(0.335, 0.37, 0.06), Vector3.ONE * 0.019, BLACK, 6)
	_pair(shape, Vector3(0.24, 0.42, 0.085), Vector3(0.03, 0.05, 0.045), ROSE)
	# The tail is a ring.
	var curl := range(7).map(func(i): return [Vector3(-0.35, 0.33, 0) + Vector3(0, sin(i * 0.9), cos(i * 0.9)) * 0.038, Vector2(0.014, 0.014)])
	shape._moves(shape.WAG, Vector3(-0.31, 0.27, 0))
	_limb(shape, curl, ROSE, 6, Vector3.RIGHT)

static func _dog(shape: RefCounted) -> void:
	_legs(shape, [0.11, -0.15], 0.065, 0.036, 0.2, SADDLE)
	shape._coat = shape.WORN
	_limb(shape, [[Vector3(-0.15, 0.26, 0), Vector2(0.09, 0.095)], [Vector3(0.1, 0.28, 0), Vector2(0.105, 0.1)]], WHITE)
	shape._coat = shape.PAINT
	_egg(shape, Vector3(-0.05, 0.31, 0), Vector3(0.15, 0.085, 0.108), SADDLE)
	_limb(shape, [[Vector3(0.14, 0.34, 0), Vector2(0.075, 0.075)], [Vector3(0.17, 0.4, 0), Vector2(0.075, 0.075)]], RED, 10)
	shape._moves(shape.NOD, Vector3(0.17, 0.4, 0))
	_egg(shape, Vector3(0.19, 0.46, 0), Vector3(0.11, 0.105, 0.11), WHITE)
	_egg(shape, Vector3(0.3, 0.43, 0), Vector3(0.075, 0.05, 0.055), WHITE)
	_egg(shape, Vector3(0.365, 0.45, 0), Vector3(0.024, 0.024, 0.028), BLACK, 8)
	_pair(shape, Vector3(0.275, 0.5, 0.05), Vector3.ONE * 0.019, BLACK, 6)
	_pair(shape, Vector3(0.15, 0.45, 0.115), Vector3(0.055, 0.1, 0.03), SADDLE)
	shape._moves(shape.WAG, Vector3(-0.23, 0.32, 0))
	_limb(shape, [[Vector3(-0.23, 0.32, 0), Vector2(0.026, 0.026)], [Vector3(-0.31, 0.44, 0), Vector2(0.018, 0.018)]], SADDLE, 8)

static func _shepherd(shape: RefCounted) -> void:
	_legs(shape, [0.13, -0.2], 0.068, 0.04, 0.31, COAT, true)
	shape._coat = shape.WORN
	_limb(shape, [[Vector3(-0.2, 0.31, 0), Vector2(0.095, 0.1)], [Vector3(-0.03, 0.335, 0), Vector2(0.11, 0.105)], [Vector3(0.12, 0.355, 0), Vector2(0.135, 0.12)]], COAT)
	shape._coat = shape.PAINT
	# No wood shows through behind, where the tail does not hide it when she plays.
	_egg(shape, Vector3(-0.265, 0.31, 0), Vector3(0.045, 0.08, 0.085), COAT)
	_limb(shape, [[Vector3(0.16, 0.42, 0), Vector2(0.095, 0.09)], [Vector3(0.21, 0.51, 0), Vector2(0.08, 0.08)]], COAT)
	_egg(shape, Vector3(0.195, 0.345, 0), Vector3(0.1, 0.135, 0.1), WHITE)
	shape._turned([Vector2(0.09, 0.034), Vector2(0.108, 0.02), Vector2(0.108, -0.02), Vector2(0.09, -0.034)] as Array[Vector2],
		Transform3D(Basis(Vector3.BACK, -0.45), Vector3(0.188, 0.468, 0)), RED, 16)
	shape._moves(shape.NOD, Vector3(0.2, 0.49, 0))
	_egg(shape, Vector3(0.235, 0.565, 0), Vector3(0.1, 0.09, 0.098), COAT)
	_limb(shape, [[Vector3(0.3, 0.55, 0), Vector2(0.058, 0.06)], [Vector3(0.405, 0.53, 0), Vector2(0.042, 0.043)]], COAT, 10)
	_egg(shape, Vector3(0.448, 0.552, 0), Vector3(0.022, 0.02, 0.026), NOSE, 8)
	_pair(shape, Vector3(0.308, 0.6, 0.05), Vector3.ONE * 0.016, AMBER, 6)
	for side in [-1, 1]:
		var ear := Transform3D(Basis(Vector3.RIGHT, side * 0.16) * Basis(Vector3.BACK, 0.12), Vector3(0.2, 0.615, side * 0.056))
		_ear(shape, ear, Vector3(0.026, 0.17, 0.056), COAT)
		_ear(shape, ear * Transform3D(Basis.IDENTITY, Vector3(0.013, 0.01, 0)), Vector3(0.02, 0.12, 0.034), INNER_EAR)
	shape._moves(shape.WAG, Vector3(-0.27, 0.35, 0))
	_limb(shape, [[Vector3(-0.26, 0.355, 0), Vector2(0.04, 0.04)], [Vector3(-0.33, 0.32, 0), Vector2(0.068, 0.062)], [Vector3(-0.385, 0.245, 0), Vector2(0.066, 0.062)]], COAT, 10)
	_limb(shape, [[Vector3(-0.39, 0.225, 0), Vector2(0.067, 0.063)], [Vector3(-0.415, 0.15, 0), Vector2(0.034, 0.034)]], WHITE, 10)

## A pointed ear that stands up. `size` is half of its depth, its height and half of its width.
static func _ear(shape: RefCounted, place: Transform3D, size: Vector3, color: Color) -> void:
	shape._turned([Vector2(0, 1), Vector2(0.16, 0.93), Vector2(0.85, 0.3), Vector2(1, 0), Vector2(0.8, -0.15)] as Array[Vector2],
		place * Transform3D(Basis.from_scale(size), Vector3.ZERO), color, 10)

static func _duck(shape: RefCounted) -> void:
	_egg(shape, Vector3(-0.03, 0.13, 0), Vector3(0.21, 0.13, 0.145), DUCK)
	shape._moves(shape.WAG, Vector3(-0.15, 0.13, 0))
	_limb(shape, [[Vector3(-0.17, 0.17, 0), Vector2(0.06, 0.09)], [Vector3(-0.25, 0.26, 0), Vector2(0.02, 0.045)]], DUCK, 10)
	shape._moves(shape.STILL)
	_limb(shape, [[Vector3(0.09, 0.18, 0), Vector2(0.075, 0.07)], [Vector3(0.12, 0.3, 0), Vector2(0.06, 0.06)]], DUCK, 10)
	shape._moves(shape.NOD, Vector3(0.12, 0.29, 0))
	_egg(shape, Vector3(0.13, 0.34, 0), Vector3(0.098, 0.092, 0.09), DUCK)
	_egg(shape, Vector3(0.245, 0.325, 0), Vector3(0.075, 0.024, 0.055), BEAK)
	_pair(shape, Vector3(0.18, 0.375, 0.066), Vector3.ONE * 0.019, BLACK, 6)
	shape._moves(shape.STILL)
	_pair(shape, Vector3(-0.06, 0.17, 0.125), Vector3(0.13, 0.07, 0.035), GOLD)

## Like a beach ball, with its lower end on the floor.
static func _ball(shape: RefCounted) -> void:
	const PARTS_AROUND := 24
	const RINGS := 10
	var radius: float = ALL.ball.size.y / 2
	for ring in RINGS:
		for part in PARTS_AROUND:
			var corners := [[ring, part], [ring, part + 1], [ring + 1, part + 1], [ring + 1, part]].map(func(at):
				var up: float = PI / 2 - PI * at[0] / RINGS
				var around: float = TAU * at[1] / PARTS_AROUND
				var out := Vector3(cos(up) * cos(around), sin(up), cos(up) * sin(around))
				return shape._point(Vector3(0, radius, 0) + out * radius, out, BALL_COLORS[part * BALL_COLORS.size() / PARTS_AROUND] if ring else BALL_COLORS[0], Vector2(up, around) * radius))
			shape._four(corners)

## A turned peg with a head and a foot of bare wood. What is added next moves with the head.
static func _person(shape: RefCounted, height: float, wide: float, color: Color, eyes := BLACK, eye := 0.016) -> void:
	shape._turned([Vector2(0.05, height), Vector2(wide * 0.72, height - 0.035), Vector2(wide * 0.86, height * 0.7), Vector2(wide, height * 0.2),
		Vector2(wide, 0.05)] as Array[Vector2], Transform3D.IDENTITY, color, 16)
	var head := Vector3(0, height + 0.085, 0)
	shape._coat = shape.BARE
	shape._turned([Vector2(wide - 0.01, 0.055), Vector2(wide + 0.015, 0.045), Vector2(wide + 0.015, 0)] as Array[Vector2], Transform3D.IDENTITY, shape.WOOD, 16)
	shape._moves(shape.HEAD, head)
	_egg(shape, head, Vector3.ONE * 0.115, shape.WOOD, 14)
	shape._coat = shape.PAINT
	_pair(shape, head + Vector3(0.106, 0.012, 0.042), Vector3.ONE * eye, eyes, 6)

## The arms swing with the steps.
static func _arms(shape: RefCounted, middle: Vector3, half: Vector3, color: Color) -> void:
	for side in [-1, 1]:
		shape._moves(shape.LEG if side == 1 else shape.OTHER_LEG, middle + Vector3(0, half.y * 0.8, 0))
		_egg(shape, middle * Vector3(1, 1, side), half, color, 10)
	shape._moves(shape.STILL)

static func _farmer(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.33, 0.125), Vector3(0.05, 0.1, 0.045), RED)
	_person(shape, 0.44, 0.15, BLUE)
	shape._turned([Vector2(0, 0.7), Vector2(0.07, 0.695), Vector2(0.1, 0.67), Vector2(0.108, 0.6), Vector2(0.19, 0.585), Vector2(0.19, 0.57), Vector2(0.1, 0.57)] as Array[Vector2],
		HAT, STRAW, 18)
	shape._turned([Vector2(0.112, 0.63), Vector2(0.115, 0.6)] as Array[Vector2], HAT, RED, 18)

static func _conductor(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.35, 0.12), Vector3(0.048, 0.1, 0.045), NAVY)
	for y in [0.2, 0.29, 0.38]:
		_egg(shape, Vector3(0.147 - y * 0.05, y, 0), Vector3.ONE * 0.018, GOLD, 6)
	_person(shape, 0.46, 0.145, NAVY)
	shape._turned([Vector2(0, 0.71), Vector2(0.125, 0.71), Vector2(0.135, 0.695), Vector2(0.112, 0.64), Vector2(0.112, 0.59)] as Array[Vector2],
		HAT, NAVY, 18)
	shape._turned([Vector2(0.115, 0.625), Vector2(0.115, 0.6)] as Array[Vector2], HAT, GOLD, 18)
	_egg(shape, HAT * Vector3(0.095, 0.6, 0), Vector3(0.055, 0.014, 0.085), BLACK, 12)

static func _girl(shape: RefCounted) -> void:
	_person(shape, 0.33, 0.155, ROSE)
	_egg(shape, Vector3(-0.022, 0.44, 0), Vector3(0.115, 0.115, 0.125), HAIR, 12)
	_pair(shape, Vector3(-0.03, 0.44, 0.155), Vector3(0.05, 0.055, 0.05), HAIR)
	_pair(shape, Vector3(-0.03, 0.455, 0.118), Vector3(0.03, 0.035, 0.014), WHITE, 6)

static func _boy(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.24, 0.125), Vector3(0.045, 0.085, 0.042), GREEN)
	_person(shape, 0.33, 0.145, GREEN)
	_egg(shape, Vector3(-0.03, 0.42, 0), Vector3(0.1, 0.09, 0.117), BLOND, 12)
	shape._turned([Vector2(0, 0.535), Vector2(0.06, 0.53), Vector2(0.105, 0.5), Vector2(0.126, 0.455), Vector2(0.12, 0.445)] as Array[Vector2], Transform3D.IDENTITY, BLUE, 18)
	_egg(shape, Vector3(0.115, 0.462, 0), Vector3(0.07, 0.012, 0.075), BLUE, 12)

## Two plaits, and large eyes, since she is small.
static func _red_haired_girl(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.215, 0.12), Vector3(0.04, 0.08, 0.04), GOLD)
	_person(shape, 0.29, 0.15, GOLD, EYE_BLUE, 0.024)
	_egg(shape, Vector3(-0.024, 0.404, 0), Vector3(0.118, 0.118, 0.13), RED_HAIR, 14)
	_pair(shape, Vector3(-0.02, 0.37, 0.14), Vector3(0.038, 0.045, 0.036), RED_HAIR)
	_pair(shape, Vector3(-0.02, 0.305, 0.155), Vector3(0.034, 0.045, 0.033), RED_HAIR)
	_pair(shape, Vector3(-0.02, 0.262, 0.16), Vector3(0.022, 0.016, 0.022), SKY, 6)

static func _grandmother(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.3, 0.13), Vector3(0.048, 0.095, 0.045), LILAC)
	_egg(shape, Vector3(0.09, 0.19, 0), Vector3(0.075, 0.14, 0.09), WHITE, 12)
	_person(shape, 0.4, 0.155, LILAC)
	_egg(shape, Vector3(-0.026, 0.515, 0), Vector3(0.113, 0.113, 0.123), GRAY_HAIR, 12)
	_egg(shape, Vector3(-0.055, 0.635, 0), Vector3.ONE * 0.058, GRAY_HAIR, 10)
	for side in [-1, 1]:
		shape._turned([Vector2(0.022, 0.006), Vector2(0.031, 0.006), Vector2(0.031, 0), Vector2(0.022, 0)] as Array[Vector2],
			Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.112, 0.497, side * 0.042)), GOLD, 12)

static func _grandfather(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.32, 0.128), Vector3(0.048, 0.1, 0.045), WHITE)
	_person(shape, 0.43, 0.15, BROWN)
	_egg(shape, Vector3(0.062, 0.455, 0), Vector3(0.062, 0.07, 0.085), WHITE, 12)
	_pair(shape, Vector3(-0.02, 0.51, 0.098), Vector3(0.05, 0.04, 0.03), WHITE)
	shape._turned([Vector2(0, 0.64), Vector2(0.08, 0.632), Vector2(0.135, 0.605), Vector2(0.135, 0.592), Vector2(0.11, 0.575)] as Array[Vector2],
		Transform3D(Basis.IDENTITY, Vector3(0.01, 0, 0)), SLATE, 18)

static func _traveler(shape: RefCounted) -> void:
	_arms(shape, Vector3(0, 0.34, 0.125), Vector3(0.046, 0.1, 0.044), TEAL)
	shape._coat = shape.PAINT
	shape._box(Vector3(0.01, 0.13, 0.185), Vector3(0.23, 0.17, 0.065), RED, 0.015)
	for x in [-0.055, 0.075]:
		shape._box(Vector3(x, 0.13, 0.185), Vector3(0.018, 0.174, 0.069), STRAW, 0.004)
	shape._box(Vector3(0.01, 0.225, 0.185), Vector3(0.07, 0.02, 0.018), BLACK, 0.006)
	_person(shape, 0.45, 0.148, TEAL)
	_egg(shape, Vector3(-0.03, 0.55, 0), Vector3(0.112, 0.12, 0.125), BLACK, 12)
	_egg(shape, Vector3(-0.07, 0.47, 0), Vector3(0.07, 0.09, 0.1), BLACK, 10)
	shape._turned([Vector2(0, 0.7), Vector2(0.075, 0.695), Vector2(0.1, 0.67), Vector2(0.104, 0.625), Vector2(0.15, 0.615), Vector2(0.15, 0.603), Vector2(0.09, 0.603)] as Array[Vector2],
		HAT, WHITE, 18)
	shape._turned([Vector2(0.108, 0.65), Vector2(0.11, 0.628)] as Array[Vector2], HAT, RED, 18)

static func _round_tree(shape: RefCounted) -> void:
	shape._moves(shape.SWAY)
	shape._coat = shape.BARE
	shape._turned([Vector2(0.055, 0.5), Vector2(0.055, 0.2), Vector2(0.08, 0.07), Vector2(0.11, 0)] as Array[Vector2], Transform3D.IDENTITY, shape.WOOD.darkened(0.35), 12)
	shape._coat = shape.PAINT
	_egg(shape, Vector3(0, 0.68, 0), Vector3(0.33, 0.33, 0.33), LEAF, 18)
	for apple in [Vector3(0.2, 0.86, 0.12), Vector3(-0.12, 0.92, 0.17), Vector3(0.04, 0.72, 0.32), Vector3(-0.27, 0.72, 0.15), Vector3(0.29, 0.66, 0.1),
			Vector3(-0.16, 0.88, -0.17), Vector3(0.12, 0.84, -0.24), Vector3(-0.05, 0.62, -0.32)]:
		_egg(shape, apple, Vector3.ONE * 0.045, RED, 8)

static func _bush(shape: RefCounted) -> void:
	shape._moves(shape.SWAY)
	for ball in [[Vector3(-0.19, 0.19, 0.03), 0.19], [Vector3(0.19, 0.18, -0.04), 0.18], [Vector3(0, 0.25, -0.07), 0.21], [Vector3(0.03, 0.17, 0.14), 0.17]]:
		_egg(shape, ball[0], Vector3.ONE * ball[1], LIGHT_LEAF, 14)
	for flower in [Vector3(-0.24, 0.33, 0.08), Vector3(-0.1, 0.25, 0.19), Vector3(0.06, 0.42, 0), Vector3(0.24, 0.31, 0.03), Vector3(0.11, 0.24, 0.26), Vector3(-0.07, 0.38, -0.17), Vector3(0.24, 0.26, -0.17)]:
		_egg(shape, flower + Vector3(0, 0.03, 0), Vector3.ONE * 0.04, WHITE, 6)

## On a pole. The birds go in through the hole in front, and sit on the board below it and on the ridge.
static func _birdhouse(shape: RefCounted) -> void:
	shape._coat = shape.BARE
	shape._turned([Vector2(0.035, 0.6), Vector2(0.035, 0.07), Vector2(0.14, 0.05), Vector2(0.15, 0)] as Array[Vector2], Transform3D.IDENTITY, shape.WOOD.darkened(0.25), 14)
	shape._box(Vector3(0, 0.6, 0.06), Vector3(0.36, 0.04, 0.42), shape.WOOD, 0.01)
	shape._coat = shape.WORN
	shape._box(Vector3(0, 0.73, 0), Vector3(0.28, 0.22, 0.24), SKY, 0.01)
	var first: int = shape._vertices.size()
	for side in [-1, 1]:
		for corner in [Vector2(-0.14, 0.82), Vector2(0, 0.97), Vector2(0.14, 0.82)]:
			var place := Vector3(side * 0.139, corner.y, corner.x * 0.86)
			shape._point(place, Vector3(side, 0, 0), SKY, shape._on_wood(place, Vector3.RIGHT))
		shape._three(first, first + 1, first + 2)
		first += 3
	shape._coat = shape.PAINT
	for side in [-1, 1]:
		var slope := Basis(Vector3.RIGHT, side * atan2(0.17, 0.17))
		shape._box(Vector3(0, 0.905, side * 0.085), Vector3(0.38, 0.03, 0.27), RED, 0.008, slope)
	# The hole is a dark plate, a little before the wall.
	shape._turned([Vector2(0, 0.006), Vector2(0.06, 0.006), Vector2(0.06, 0)] as Array[Vector2], Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.74, 0.12)), BLACK, 18)

## As long as its cell, so that fences in a row are one.
static func _fence(shape: RefCounted) -> void:
	shape._coat = shape.BARE
	for y in [0.13, 0.27]:
		shape._box(Vector3(0, y, 0), Vector3(1, 0.065, 0.05), shape.WOOD, 0.01)
	shape._coat = shape.PAINT
	for x in [-1 / 3.0, 0, 1 / 3.0]:
		_picket(shape, Vector3(x, 0, 0))

static func _picket(shape: RefCounted, at: Vector3) -> void:
	shape._turned([Vector2(0, 0.46), Vector2(0.02, 0.45), Vector2(0.065, 0.38), Vector2(0.065, 0)] as Array[Vector2], Transform3D(Basis.IDENTITY, at), WHITE, 12)

## A post from which a fence goes toward these sides, each a bit by heading.
static func fence_around(shape: RefCounted, arms: int) -> void:
	for heading in 4:
		if arms & 1 << heading:
			var turn := Basis(Vector3.UP, -heading * PI / 2)
			shape._coat = shape.BARE
			for y in [0.13, 0.27]:
				shape._box(turn * Vector3(0.25, y, 0), Vector3(0.5, 0.065, 0.05), shape.WOOD, 0.01, turn)
			shape._coat = shape.PAINT
			_picket(shape, turn * Vector3(1 / 3.0, 0, 0))
	shape._coat = shape.PAINT
	shape._turned([Vector2(0, 0.56), Vector2(0.05, 0.545), Vector2(0.085, 0.48), Vector2(0.085, 0)] as Array[Vector2], Transform3D.IDENTITY, WHITE, 12)

## The rails of a fence along +x, one cell long. They are made shorter to reach from the side of a cell to a wall.
static func fence_link(shape: RefCounted) -> void:
	shape._coat = shape.BARE
	for y in [0.13, 0.27]:
		shape._box(Vector3(0.5, y, 0), Vector3(1, 0.065, 0.05), shape.WOOD, 0)

## With its leaves turned by this angle.
static func gate(shape: RefCounted, angle: float) -> void:
	gate_posts(shape)
	for on in gate_leaves(angle):
		gate_leaf(shape, on)

static func gate_posts(shape: RefCounted) -> void:
	shape._coat = shape.PAINT
	for side in [-1, 1]:
		shape._turned([Vector2(0.06, 0.66), Vector2(0.085, 0.64), Vector2(0.085, 0)] as Array[Vector2], Transform3D(Basis.IDENTITY, Vector3(side * HINGE, 0, 0)), WHITE, 12)
		_egg(shape, Vector3(side * HINGE, 0.7, 0), Vector3(0.07, 0.1, 0.07), GOLD, 10)

## Where the two leaves of a gate hang. Both swing to the same side.
static func gate_leaves(angle: float) -> Array:
	return [Transform3D(Basis(Vector3.UP, angle), Vector3(-HINGE, 0, 0)), Transform3D(Basis(Vector3.UP, PI - angle), Vector3(HINGE, 0, 0))]

## It hangs at the origin and goes along +x.
static func gate_leaf(shape: RefCounted, on := Transform3D.IDENTITY) -> void:
	shape._coat = shape.PAINT
	var long := LEAF_LONG - 0.09
	var middle := 0.09 + long / 2
	for y in [0.12, 0.42]:
		shape._box(on * Vector3(middle, y, 0), Vector3(long, 0.075, 0.05), RED, 0.01, on.basis)
	for x in [0.115, LEAF_LONG - 0.025]:
		shape._box(on * Vector3(x, 0.27, 0), Vector3(0.05, 0.38, 0.055), RED, 0.01, on.basis)
	shape._box(on * Vector3(middle, 0.27, 0), Vector3(0.4, 0.055, 0.04), WHITE, 0, on.basis * Basis(Vector3.BACK, atan2(0.3, long)))

static func _car(shape: RefCounted) -> void:
	shape._moves(shape.ROCK, Vector3(0, 0.1, 0))
	shape._coat = shape.WORN
	shape._box(Vector3(0, 0.2, 0), Vector3(0.84, 0.17, 0.42), SKY, 0.06)
	shape._box(Vector3(-0.06, 0.34, 0), Vector3(0.42, 0.18, 0.36), GLASS, 0.05)
	shape._box(Vector3(-0.06, 0.43, 0), Vector3(0.36, 0.06, 0.36), WHITE, 0.028)
	shape._coat = shape.PAINT
	for x in [-0.25, 0.25]:
		for side in [-1, 1]:
			var place := Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(x, ROAD_WHEELS.car, side * 0.2))
			shape._moves(shape.WHEEL, place.origin)
			shape._turned([Vector2(0.04, 0.03), Vector2(0.085, 0.03), Vector2(0.1, 0.015), Vector2(0.1, -0.03)] as Array[Vector2], place, BLACK, 14)
			shape._turned([Vector2(0, 0.036), Vector2(0.03, 0.036), Vector2(0.045, 0.028)] as Array[Vector2], place, WHITE, 10)
			shape._box(place * Vector3(0, 0.03, 0), Vector3(0.15, 0.01, 0.03), WHITE, 0, place.basis)
	shape._moves(shape.ROCK, Vector3(0, 0.1, 0))
	_pair(shape, Vector3(0.41, 0.22, 0.13), Vector3(0.03, 0.04, 0.04), STRAW, 8)
	_pair(shape, Vector3(-0.41, 0.22, 0.14), Vector3(0.02, 0.03, 0.03), RED, 8)
	shape._pennant(Vector3(-0.29, 0.27, -0.1), 0.29, 0.13, -1, RED)

## A lorry with a bonnet, and barrels and a crate on its bed.
static func _truck(shape: RefCounted) -> void:
	const PAINTED := Color("f5bd1f")
	const BOARDS := Color("bf332d")
	const IRON := Color("4a4d55")
	const BARREL := Color("2f66b0")
	const HOOP := Color("f2d27a")
	const LAMP := Color("ffd774")
	const BATTEN := Color("8a4a26")
	shape._moves(shape.ROCK, Vector3(0, 0.1, 0))
	shape._box(Vector3(0, 0.15, 0), Vector3(0.84, 0.07, 0.28), IRON, 0.015)
	shape._box(Vector3(0.425, 0.25, 0), Vector3(0.012, 0.11, 0.17), shape.STEEL, 0.004)
	for z in [-0.045, 0.0, 0.045]:
		shape._box(Vector3(0.43, 0.25, z), Vector3(0.01, 0.09, 0.014), IRON, 0)
	shape._box(Vector3(0.43, 0.13, 0), Vector3(0.03, 0.05, 0.42), shape.STEEL, 0.012)
	_pair(shape, Vector3(0.42, 0.265, 0.165), Vector3(0.022, 0.036, 0.036), LAMP)
	shape._box(Vector3(0.226, 0.42, 0), Vector3(0.006, 0.12, 0.32), GLASS, 0.002)
	for side in [-1, 1]:
		shape._box(Vector3(0.125, 0.42, side * 0.2), Vector3(0.13, 0.12, 0.006), GLASS, 0)
	shape._box(Vector3(0.12, 0.515, 0), Vector3(0.23, 0.04, 0.4), WHITE, 0.018)
	for x in [-0.398, -0.232]:
		shape._box(Vector3(x, 0.432, 0), Vector3(0.026, 0.012, 0.35), BATTEN, 0)
		for side in [-1, 1]:
			shape._box(Vector3(x, 0.335, side * 0.172), Vector3(0.026, 0.19, 0.012), BATTEN, 0)
	for z in [-0.1, 0.1]:
		var place := Transform3D(Basis.IDENTITY, Vector3(-0.115, 0, z))
		shape._turned([Vector2(0, 0.435), Vector2(0.066, 0.435), Vector2(0.07, 0.43), Vector2(0.08, 0.34), Vector2(0.07, 0.24)] as Array[Vector2], place, BARREL, 16)
		for y in [0.395, 0.29]:
			shape._turned([Vector2(0.074, y + 0.014), Vector2(0.082, y + 0.01), Vector2(0.083, y - 0.01), Vector2(0.076, y - 0.014)] as Array[Vector2], place, HOOP, 16)
	shape._coat = shape.WORN
	shape._box(Vector3(0.315, 0.255, 0), Vector3(0.22, 0.17, 0.27), PAINTED, 0.035)
	for side in [-1, 1]:
		shape._box(Vector3(0.3, 0.225, side * 0.175), Vector3(0.25, 0.05, 0.1), PAINTED.darkened(0.12), 0.02)
	shape._box(Vector3(0.12, 0.33, 0), Vector3(0.21, 0.35, 0.4), PAINTED, 0.03)
	for side in [-1, 1]:
		shape._box(Vector3(-0.215, 0.295, side * 0.205), Vector3(0.45, 0.12, 0.028), BOARDS, 0.01)
	for x in [-0.428, -0.004]:
		shape._box(Vector3(x, 0.295, 0), Vector3(0.028, 0.12, 0.43), BOARDS, 0.01)
	shape._coat = shape.BARE
	shape._box(Vector3(-0.215, 0.215, 0), Vector3(0.45, 0.05, 0.44), shape.WOOD, 0.012)
	shape._box(Vector3(-0.315, 0.335, 0), Vector3(0.19, 0.19, 0.34), shape.WOOD.darkened(0.12), 0.01)
	shape._coat = shape.PAINT
	for x in [-0.27, 0.29]:
		for side in [-1, 1]:
			var place := Transform3D(Basis(Vector3.RIGHT, side * PI / 2), Vector3(x, ROAD_WHEELS.truck, side * 0.18))
			shape._moves(shape.WHEEL, place.origin)
			shape._turned([Vector2(0.042, 0.04), Vector2(0.0903, 0.04), Vector2(0.105, 0.02), Vector2(0.105, -0.04)] as Array[Vector2], place, BLACK, 18)
			shape._turned([Vector2(0, 0.05), Vector2(0.0378, 0.048), Vector2(0.04725, 0.036)] as Array[Vector2], place, WHITE, 14)

## A sail stands across the boat at a slant, so that it is seen from above whichever way the boat goes.
static func _boat(shape: RefCounted) -> void:
	var start: int = shape._vertices.size()
	var outline := [Vector2(0.42, 0), Vector2(0.34, 0.1), Vector2(0.2, 0.18), Vector2(0, 0.215), Vector2(-0.22, 0.2), Vector2(-0.38, 0.15)]
	var edge := PackedVector2Array(outline)
	for i in range(outline.size() - 1, 0, -1):
		edge.append(outline[i] * Vector2(1, -1))
	for band in [[0.78, 0.0, 0.92, 0.09, RED], [0.92, 0.09, 1.0, 0.16, WHITE], [1.0, 0.16, 1.02, 0.2, RED]]:
		for i in edge.size():
			var ends := [edge[i], edge[(i + 1) % edge.size()]]
			var out: Vector2 = -(ends[1] - ends[0]).orthogonal().normalized()
			if out.dot(ends[0] + ends[1]) < 0:
				out = -out
			shape._quad([[ends[0], band[0], band[1]], [ends[0], band[2], band[3]], [ends[1], band[2], band[3]], [ends[1], band[0], band[1]]].map(func(at): return Vector3(at[0].x * at[1], at[2], at[0].y * at[1])), Vector3(out.x, 0.15, out.y).normalized(), band[4])
	shape._level(Transform2D(0, Vector2.ONE / 2) * (Transform2D.IDENTITY.scaled(Vector2.ONE * 1.02) * edge), 0.2, RED)
	shape._coat = shape.BARE
	shape._level(Transform2D(0, Vector2.ONE / 2) * (Transform2D.IDENTITY.scaled(Vector2.ONE * 0.84) * edge), 0.204, shape.WOOD)
	shape._box(Vector3(-0.24, 0.225, 0), Vector3(0.1, 0.05, 0.3), shape.WOOD.darkened(0.25), 0.012)
	shape._box(Vector3(0.05, 0.4, 0), Vector3(0.035, 0.42, 0.035), shape.WOOD.darkened(0.15), 0)
	shape._coat = shape.PAINT
	var slant := Basis(Vector3.UP, deg_to_rad(-38))
	var first: int = shape._normals.size()
	for sail in [[Vector3(-0.02, 0.26, 0), Vector3(-0.36, 0.28, 0), Vector3(-0.02, 0.6, 0), WHITE], [Vector3(0.03, 0.26, 0), Vector3(0.24, 0.27, 0), Vector3(0.03, 0.5, 0), GOLD]]:
		var corners: Array = sail.slice(0, 3).map(func(corner): return Vector3(0.05, 0, 0) + slant * corner)
		for side in [-1, 1]:
			var facing: Vector3 = slant * Vector3(0, 0, side)
			shape._quad([corners[0], corners[1], corners[2], corners[2]].map(func(corner): return corner + facing * 0.012), facing, sail[3])
	for i in range(first, shape._normals.size()):
		shape._normals[i] = SAIL_LIGHT
	shape._pennant(Vector3(0.05, 0.56, 0), 0.12, 0.13, -1, BLUE)
	for i in range(start, shape._vertices.size()):
		shape._vertices[i] *= BOAT_SIZE
		for axis in 3:
			shape._motions[i * 4 + 1 + axis] *= BOAT_SIZE

static func _tower(shape: RefCounted) -> void:
	shape._coat = shape.BARE
	shape._turned([Vector2(0.3, 0.12), Vector2(0.33, 0.1), Vector2(0.33, 0)] as Array[Vector2], Transform3D.IDENTITY, shape.WOOD.darkened(0.2))
	shape._coat = shape.PAINT
	shape._turned([Vector2(0.19, 1.0), Vector2(0.29, 0.1)] as Array[Vector2], Transform3D.IDENTITY, WHITE)
	shape._turned([Vector2(0, 1.27), Vector2(0.07, 1.245), Vector2(0.16, 1.14), Vector2(0.23, 1.0), Vector2(0.225, 0.97), Vector2(0.17, 0.97)] as Array[Vector2], Transform3D.IDENTITY, RED)
	for turn in 4:
		var facing := Basis(Vector3.UP, turn * PI / 2)
		shape._box(facing * Vector3(0, 0.62, 0.238), Vector3(0.1, 0.13, 0.04), BLUE, 0, facing)

static func _sails(shape: RefCounted, place: Transform3D) -> void:
	for blade in 4:
		var turn := place.basis * Basis(Vector3.BACK, blade * PI / 2 + 0.5)
		shape._coat = shape.BARE
		shape._box(place.origin + turn * Vector3(0, 0.22, 0), Vector3(0.04, 0.44, 0.035), shape.WOOD, 0, turn)
		shape._coat = shape.WORN
		shape._box(place.origin + turn * Vector3(0.075, 0.275, 0), Vector3(0.16, 0.33, 0.024), WHITE, 0.008, turn)
	shape._coat = shape.PAINT
	_egg(shape, place.origin, Vector3.ONE * 0.05, GOLD)

static func _pond(shape: RefCounted) -> void:
	var first: int = shape._vertices.size()
	shape._turned([Vector2(0.86, 0.05), Vector2(0.88, 0.075), Vector2(0.94, 0.075), Vector2(0.98, 0.05), Vector2(1, 0)] as Array[Vector2], Transform3D.IDENTITY, BANK, 36)
	shape._turned([Vector2(0, 0.05), Vector2(0.87, 0.05)] as Array[Vector2], Transform3D.IDENTITY, WATER, 36)
	for ring in [0.66, 0.36]:
		shape._moves(shape.RIPPLE, Vector3(ring, 0, 0))
		shape._turned([Vector2(ring, 0.052), Vector2(ring + 0.035, 0.052)] as Array[Vector2], Transform3D.IDENTITY, FOAM, 36)
	_reshape(shape, first, Vector3(0.94, 1, 0.42), Transform3D.IDENTITY)
	for i in range(first, shape._vertices.size()):
		shape._vertices[i].z += 0.06 * cos(shape._vertices[i].x * 3.4)

## The ridge lies along x, with a door below each end of it.
static func _barn(shape: RefCounted) -> void:
	var long := 0.76
	var knee := Vector2(0.44, 0.88)
	var eave := Vector2(0.62, 0.52)
	var ridge := Vector2(0, 1.08)
	shape._coat = shape.WORN
	shape._box(Vector3(0, eave.y / 2, 0), Vector3(long * 2, eave.y, eave.x * 2), RED)
	shape._coat = shape.PAINT
	for side in [-1, 1]:
		var gable := [Vector2(-eave.x, eave.y - 0.04), Vector2(-eave.x, eave.y), Vector2(-knee.x, knee.y), ridge, knee, eave, Vector2(eave.x, eave.y - 0.04)]
		var first: int = shape._vertices.size()
		for corner in gable:
			var place := Vector3(side * long, corner.y, corner.x)
			shape._point(place, Vector3(side, 0, 0), RED, shape._on_wood(place, Vector3.RIGHT))
		for i in range(1, gable.size() - 1):
			shape._three(first, first + i, first + i + 1)
		var facing := Basis(Vector3.UP, side * PI / 2)
		shape._box(Vector3(side * long, 0.24, 0), Vector3(0.52, 0.48, 0.03), WHITE, 0, facing)
		for half in [-0.12, 0.12]:
			shape._box(Vector3(side * long, 0.24, 0) + facing * Vector3(half, 0, 0.01), Vector3(0.19, 0.4, 0.03), RED.darkened(0.2), 0, facing)
			for lean in [-0.44, 0.44]:
				shape._box(Vector3(side * long, 0.24, 0) + facing * Vector3(half, 0, 0.022), Vector3(0.035, 0.42, 0.02), WHITE, 0, facing * Basis(Vector3.BACK, lean))
		shape._box(Vector3(side * long, 0.74, 0), Vector3(0.24, 0.22, 0.03), WHITE, 0, facing)
		shape._box(Vector3(side * long, 0.74, 0), Vector3(0.17, 0.15, 0.05), BLACK, 0, facing)
		for x in [-0.42, 0, 0.42]:
			shape._box(Vector3(x, 0.28, side * eave.x), Vector3(0.22, 0.24, 0.03), WHITE, 0)
			shape._box(Vector3(x, 0.28, side * eave.x), Vector3(0.15, 0.17, 0.05), GLASS, 0)
	shape._coat = shape.WORN
	for side in [-1, 1]:
		for part in [[ridge, knee], [knee, eave + (eave - knee) * 0.2]]:
			var down: Vector2 = part[1] - part[0]
			var middle: Vector2 = (part[0] + part[1]) / 2 + Vector2(-down.y, down.x).normalized() * 0.03
			shape._box(Vector3(0, middle.y, side * middle.x), Vector3(long * 2 + 0.18, 0.07, down.length() + 0.05), SLATE, 0.025, Basis(Vector3.RIGHT, -side * down.angle()))
	shape._box(Vector3(0, 1.14, 0), Vector3(0.24, 0.2, 0.24), WHITE)
	shape._box(Vector3(0, 1.26, 0), Vector3(0.32, 0.07, 0.32), RED)
	# The weathercock.
	shape._coat = shape.PAINT
	shape._box(Vector3(0.62, 1.17, 0), Vector3(0.025, 0.14, 0.025), BLACK, 0)
	shape._moves(shape.VANE, Vector3(0.62, 0, 0))
	shape._box(Vector3(0.62, 1.2, 0), Vector3(0.26, 0.02, 0.02), BLACK, 0)
	_egg(shape, Vector3(0.61, 1.25, 0), Vector3(0.075, 0.045, 0.03), GOLD, 8)
	_egg(shape, Vector3(0.68, 1.285, 0), Vector3(0.035, 0.032, 0.025), RED, 8)
	_egg(shape, Vector3(0.535, 1.275, 0), Vector3(0.045, 0.04, 0.018), GOLD, 8)

## Two pairs of pegs of bare wood, with painted hooves.
static func _legs(shape: RefCounted, along: Array, side: float, wide: float, high: float, hoof: Color, is_painted := false) -> void:
	for x in along:
		for z in [-side, side]:
			var place := Transform3D(Basis.IDENTITY, Vector3(x, 0, z))
			shape._moves(shape.LEG if x * z > 0 else shape.OTHER_LEG, Vector3(x, high, z))
			if is_painted:
				shape._turned([Vector2(wide, high), Vector2(wide, 0)] as Array[Vector2], place, hoof, 10)
				continue
			shape._coat = shape.BARE
			shape._turned([Vector2(wide, high), Vector2(wide, 0.05)] as Array[Vector2], place, shape.WOOD, 10)
			shape._coat = shape.PAINT
			shape._turned([Vector2(wide + 0.004, 0.05), Vector2(wide + 0.004, 0)] as Array[Vector2], place, hoof, 10)
	shape._moves(shape.STILL)

## The same egg on both sides.
static func _pair(shape: RefCounted, middle: Vector3, half: Vector3, color: Color, parts := 10) -> void:
	for side in [-1, 1]:
		_egg(shape, middle * Vector3(1, 1, side), half, color, parts)

static func _egg(shape: RefCounted, middle: Vector3, half: Vector3, color: Color, parts := 12) -> void:
	var line: Array[Vector2] = []
	var rows := maxi(3, parts / 2)
	for i in rows + 1:
		line.append(Vector2.from_angle(PI / 2 - PI * i / rows))
	var first: int = shape._vertices.size()
	shape._turned(line, Transform3D.IDENTITY, color, parts)
	_reshape(shape, first, half, Transform3D(Basis.IDENTITY, middle))

## Stretches what was added since `first`, and puts it in its place.
static func _reshape(shape: RefCounted, first: int, scale: Vector3, place: Transform3D) -> void:
	for i in range(first, shape._vertices.size()):
		shape._vertices[i] = place * (shape._vertices[i] * scale)
		shape._normals[i] = place.basis * (shape._normals[i] / scale).normalized()
		shape._places_on_wood[i] = shape._on_wood(shape._vertices[i], shape._normals[i])

## A round part through these stops, with round ends, where the paint wears off. Each stop is [middle, half of its height and of its width]. `aside` is the
## direction of the width.
static func _limb(shape: RefCounted, stops: Array, color: Color, parts := 12, aside := Vector3.BACK) -> void:
	var rings := []
	for i in stops.size():
		var ahead: Vector3 = (stops[mini(i + 1, stops.size() - 1)][0] - stops[maxi(i - 1, 0)][0]).normalized()
		rings.append([stops[i][0], stops[i][1], ahead])
	for end in 2:
		var last: Array = rings.back() if end else rings[0]
		for angle in [PI / 6, PI / 3, PI / 2]:
			var size: Vector2 = last[1]
			var ring := [last[0] + last[2] * minf(size.x, size.y) * sin(angle) * (1 if end else -1), size * cos(angle), last[2]]
			if end:
				rings.append(ring)
			else:
				rings.push_front(ring)
	var first: int = shape._vertices.size()
	var coat: Vector2 = shape._coat
	for i in rings.size():
		shape._coat = Vector2(coat.x, 0 if i in range(2, rings.size() - 2) else coat.y)
		for part in parts + 1:
			var out := Vector2.from_angle(part * TAU / parts)
			var place: Vector3 = _on_ring(rings[i], out, aside)
			var along: Vector3 = _on_ring(rings[mini(i + 1, rings.size() - 1)], out, aside) - _on_ring(rings[maxi(i - 1, 0)], out, aside)
			var around: Vector3 = _on_ring([Vector3.ZERO, rings[clampi(i, 1, rings.size() - 2)][1], rings[i][2]], out.orthogonal(), aside)
			var normal := along.cross(around).normalized()
			if normal.dot(_on_ring([Vector3.ZERO, Vector2.ONE, rings[i][2]], out, aside)) < 0:
				normal = -normal
			if i in [0, rings.size() - 1]:
				normal = rings[i][2] * (1 if i else -1)
			shape._point(place, normal, color, shape._on_wood(place, normal))
	shape._coat = coat
	for i in rings.size() - 1:
		for part in parts:
			var at := first + i * (parts + 1) + part
			shape._four([at, at + 1, at + parts + 2, at + parts + 1])

static func _on_ring(ring: Array, out: Vector2, aside: Vector3) -> Vector3:
	return ring[0] + aside.cross(ring[2]).normalized() * out.x * ring[1].x + aside * out.y * ring[1].y

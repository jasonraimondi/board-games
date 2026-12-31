extends RefCounted

## Where cars drive on a road, on the right. A lane leads through one cell from the side where a car comes in to the side where it
## leaves, both as headings, and is a straight or a quarter circle.

const Kinds := preload("res://kinds.gd")
## From the middle of the road to that of a lane.
const ASIDE := 0.22
## A toy car becomes this much smaller on a road, so that two can pass each other.
const SCALE := 0.55
const CAR := Vector2(0.89, 0.475) * SCALE

static func opposite(side: int) -> int:
	return (side + 2) % 4

static func length(from: int, to: int) -> float:
	match posmod(to - from - 2, 4):
		1:
			return (0.5 - ASIDE) * PI / 2
		3:
			return (0.5 + ASIDE) * PI / 2
	return 1.0

## The place on a lane this far from its begin, turned along it.
static func spot(cell: Vector2i, from: int, to: int, along: float) -> Transform2D:
	var place := Vector2(along - 0.5, ASIDE)
	var angle := 0.0
	var side: int = [0, 1, 0, -1][posmod(to - from - 2, 4)]
	if side:
		var radius := 0.5 - side * ASIDE
		angle = side * along / radius
		place = Vector2(-0.5, side * 0.5) + Vector2(sin(absf(angle)), -side * cos(angle)) * radius
	var quarter := opposite(from) * PI / 2
	return Transform2D(angle + quarter, place.rotated(quarter) + Vector2(cell) + Vector2(0.5, 0.5))

## Where a car on this lane is once it has turned round: this far along the lane beside it, which leads back.
static func back(from: int, to: int, along: float) -> float:
	return length(to, from) * (1 - along / length(from, to))

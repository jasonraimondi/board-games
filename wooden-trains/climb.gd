extends RefCounted

## The way of the train round the mountain: in on the ground, once round against the clock, over its own way in, and down to the ground
## again in the same line. Places are cells, from the corner of the first cell.

const RADIUS := 2.0
const IN := 2.5
const OUT := 3.5
const MIDDLE := Vector2(2.5, -1.5)
const ROUND := TAU * RADIUS
const LENGTH := IN + ROUND + OUT
## The part of the way that is a bridge over the way in.
const BRIDGE_FROM := IN + ROUND - 1.6
const BRIDGE_TO := 16.55
## By distance from the first end, the height of the track. Between them it is straight, and every corner is rounded.
const STOPS: Array[Vector2] = [Vector2(-1, 0), Vector2(3.7, 0), Vector2(11.0, 1.6), Vector2(12.6, 1.6), Vector2(16.35, 0.86), Vector2(18.2, 0), Vector2(20, 0)]
## The top of the mountain: its height, half of its width, and where its slope ends at the track.
const HILL := 1.3
const HILL_RADIUS := 1.18
const FOOT_OF_SLOPE := 1.7
## What a finger hits of the castle, as its models are: each tower with its place from the middle, the radius of its roof, and the heights
## at which that begins and ends, and the walls between them. The last two are the gate over the track.
const TOWERS := [[Vector2(-0.02, -0.14), 0.52, 2.46, 3.18], [Vector2(-0.84, 0.72), 0.32, 2.02, 2.6], [Vector2(0.84, 0.72), 0.32, 2.2, 2.78], [Vector2(0.84, -0.7), 0.32, 2.11, 2.69], [Vector2(-0.84, -0.7), 0.32, 2.3, 2.88],
	[Vector2(-1.63, -0.02), 0.19, 2.6, 3.02], [Vector2(-2.37, -0.03), 0.19, 2.6, 3.02]]
const WALLS := Vector2(0.9, 0.78)
const WALLS_TOP := 1.7
const CASTLE_TOP := 3.2
const TRACK_SIDE := 0.38
const TRACK_TOP := 0.1
const ROUNDING := 0.32
const PARTS := 6

static func _straight(along: float) -> float:
	for i in STOPS.size() - 1:
		if along <= STOPS[i + 1].x:
			return remap(along, STOPS[i].x, STOPS[i + 1].x, STOPS[i].y, STOPS[i + 1].y)
	return 0.0

static func height(along: float) -> float:
	var sum := 0.0
	for i in range(-PARTS, PARTS + 1):
		sum += _straight(along + i * ROUNDING / PARTS)
	return sum / (2 * PARTS + 1)

## How high the castle, the mountain or the track is at this place from the middle of the mountain, or -1 beside them.
static func top(from_middle: Vector2) -> float:
	for tower in TOWERS:
		var out: float = from_middle.distance_to(tower[0]) / tower[1]
		if out <= 1:
			return lerpf(tower[3], tower[2], out)
	if absf(from_middle.x) <= WALLS.x and absf(from_middle.y) <= WALLS.y:
		return WALLS_TOP
	if absf(from_middle.y - RADIUS) <= TRACK_SIDE and from_middle.x >= 0 and from_middle.x <= OUT:
		return height(IN + ROUND + from_middle.x) + TRACK_TOP
	var from := from_middle.length()
	if from <= HILL_RADIUS:
		return HILL
	var track := height(IN + fposmod(atan2(from_middle.x, from_middle.y), TAU) * RADIUS) + TRACK_TOP
	if from <= FOOT_OF_SLOPE:
		return maxf(track, remap(from, HILL_RADIUS, FOOT_OF_SLOPE, HILL, track))
	return track if from <= RADIUS + TRACK_SIDE else -1.0

## Whether a finger touches the castle at this place and height. Below the bridge one looks through to the way in.
static func has_point(from_middle: Vector2, up: float) -> bool:
	var highest := top(from_middle)
	return up <= highest and not (up < highest - TRACK_TOP and _is_on_bridge(from_middle))

static func _is_on_bridge(from_middle: Vector2) -> bool:
	if from_middle.x >= 0:
		return absf(from_middle.y - RADIUS) <= TRACK_SIDE and IN + ROUND + from_middle.x <= BRIDGE_TO
	return from_middle.length() > FOOT_OF_SLOPE and IN + fposmod(atan2(from_middle.x, from_middle.y), TAU) * RADIUS >= BRIDGE_FROM

## From the middle of the first cell, before the piece is turned.
static func spot(along: float) -> Transform2D:
	if along <= IN:
		return Transform2D(0, Vector2(along - 0.5, 0))
	if along >= IN + ROUND:
		return Transform2D(0, Vector2(along - ROUND - 0.5, 0))
	var angle := (along - IN) / RADIUS
	return Transform2D(-angle, MIDDLE - Vector2(0.5, 0.5) + Vector2(sin(angle), cos(angle)) * RADIUS)

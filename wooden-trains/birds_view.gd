extends RefCounted

## Draws the birds: one that sits is a shape of its own, and one that flies is a body and two wings.

const Birds := preload("res://birds.gd")
const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const COLORS: Array[Color] = [Color("3f8fd0"), Color("d8493a"), Color("f0b323")]
const BELLY := Color("f3ead8")
const BEAK := Color("4a3426")
## Where the wings begin, beside the middle of the body, and how far they go up and down.
const SHOULDER := Vector3(0, 0.125, 0.04)
const FLAP := 0.95
const FLAPS := 7.0
## One on the floor pecks a few times, and then looks around.
const PECK := 0.75
const PECKS := 2.2
## The seconds between two looks, and how far it turns.
const LOOKS := 2.3
const LOOK := 0.5
## As the wood shader moves a tree.
const SWAYS := ["tree", "round_tree"]
const SWAY := Vector3(0.8, 0, 0.5) * 0.06

var shapes := {}

## `make` is given a mesh.
func _init(make: Callable) -> void:
	for color in COLORS.size():
		shapes["sits %d" % color] = make.call(_bird(COLORS[color], true))
		shapes["flies %d" % color] = make.call(_bird(COLORS[color], false))
		shapes["wing %d" % color] = make.call(_wing(COLORS[color]))

func poses(hands: Hands) -> Dictionary:
	var found := {}
	for bird in hands.birds.all():
		var color: int = bird.number % COLORS.size()
		var clock: float = hands.motion.clock + bird.number * 1.7
		if not bird.flies:
			found.get_or_add("sits %d" % color, []).append(_sitting(hands, bird, clock))
			continue
		var pose := Transform3D(Basis(Vector3.UP, -bird.heading), bird.at)
		pose = pose.scaled_local(Sizes.of("bird"))
		found.get_or_add("flies %d" % color, []).append(pose)
		var angle := sin(clock * FLAPS * TAU) * FLAP
		for side in [1, -1]:
			# The same wing, turned round for the other side.
			var turn := Basis(Vector3.RIGHT, -side * angle) * Basis(Vector3.UP, 0.0 if side == 1 else PI)
			found.get_or_add("wing %d" % color, []).append(pose * Transform3D(turn, SHOULDER * Vector3(1, 1, side)))
	return found

static func _sitting(hands: Hands, bird: Birds.Bird, clock: float) -> Transform3D:
	var at := bird.at
	var settled := minf(1, bird.sits * 3)
	var turn := Basis(Vector3.UP, -bird.heading + LOOK * settled * sin(floorf(clock / LOOKS) * 2.4))
	if bird.perch == Birds.FLOOR:
		turn *= Basis(Vector3.BACK, -PECK * settled * maxf(0, sin(clock * PECKS * TAU)) * float(sin(clock * 0.9) > 0))
	elif hands.layout.pieces.has(bird.perch.x) and hands.layout.pieces[bird.perch.x].kind in SWAYS:
		var phase := Vector2(hands.layout.pieces[bird.perch.x].cell).dot(Vector2(1.3, 2.1)) + 0.5 * (1.3 + 2.1)
		at += SWAY * at.y * settled * (sin(hands.motion.clock * 1.4 + phase) + 0.4 * sin(hands.motion.clock * 3.1 + phase * 1.7))
	return Transform3D(turn, at).scaled_local(Sizes.of("bird"))

static func _bird(color: Color, sits: bool) -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	Scenery._egg(shape, Vector3(-0.005, 0.1, 0), Vector3(0.1, 0.07, 0.066), color)
	Scenery._egg(shape, Vector3(0.035, 0.088, 0), Vector3(0.072, 0.062, 0.058), BELLY)
	Scenery._egg(shape, Vector3(0.075, 0.172, 0), Vector3(0.056, 0.054, 0.052), color)
	Scenery._egg(shape, Vector3(0.138, 0.166, 0), Vector3(0.034, 0.014, 0.018), BEAK, 8)
	Scenery._pair(shape, Vector3(0.1, 0.187, 0.042), Vector3.ONE * 0.012, Scenery.BLACK, 6)
	Scenery._egg(shape, Vector3(-0.125, 0.115, 0), Vector3(0.07, 0.014, 0.03), color.darkened(0.3), 8)
	if sits:
		Scenery._pair(shape, Vector3(-0.025, 0.112, 0.06), Vector3(0.082, 0.045, 0.02), color.darkened(0.3))
		Scenery._pair(shape, Vector3(0.01, 0.02, 0.025), Vector3(0.011, 0.024, 0.011), BEAK, 6)
	return shape._finish()

static func _wing(color: Color) -> ArrayMesh:
	var shape := Shapes.new()
	shape._coat = Shapes.PAINT
	Scenery._egg(shape, Vector3(0, 0, 0.09), Vector3(0.058, 0.011, 0.1), color.darkened(0.3))
	return shape._finish()

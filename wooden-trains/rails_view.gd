extends RefCounted

## Draws what moves of the cranes, sheds, washes and musical tracks on the table: arms and hooks, shutters and the moon of a shed in which a train sleeps,
## brushes, drops, bubbles, foam and sparkles, and the crane on the rescue train. Nothing of it is a toy that can be touched or saved.

const Carousel := preload("res://carousel.gd")
const Chimes := preload("res://chimes.gd")
const Cranes := preload("res://cranes.gd")
const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Motion := preload("res://motion.gd")
const Rails := preload("res://rails.gd")
const Rescue := preload("res://rescue.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const PARTS := ["crane_arm", "crane_trolley", "crane_rope", "crane_hook", "shed_shutter", "wash_brush_pink", "wash_brush_yellow", "rescue_cab", "rescue_jib"]
const BUILDINGS := ["crane", "shed", "wash", "chimes", "carousel"]
## These cast no shadow and need no light.
const LIGHTS := ["shed_moon", "wash_drop", "wash_foam_high", "wash_foam_low", "sparkle"]
const DROPS := 26
const BUBBLES := 12
const SPARKLES := 3

var shapes := {}
var _poses := {}
## For each drop, bubble and sparkle where it is, as a part of its room, and when it begins, as a part of its time.
var _places: Array[Vector4] = []

## `make` is given a mesh, its material and the number of them.
func _init(make: Callable) -> void:
	var plain := Shapes.painted()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for name in PARTS:
		shapes[name] = make.call(Rails.piece(name), Shapes.wood())
	for bar in Rails.BARS.size():
		for part in ["chimes_bar %d", "chimes_note %d"]:
			shapes[part % bar] = make.call(Rails.piece(part % bar), Shapes.wood())
	for name in ["carousel_deck", "carousel_ponies"]:
		shapes[name] = make.call(Shapes.piece(name), Shapes.wood())
	for name in LIGHTS:
		shapes[name] = make.call(Rails.piece(name), plain)
	shapes.wash_bubble = make.call(Rails.piece("wash_bubble"), Rails.soap())
	for name in LIGHTS + ["wash_bubble"]:
		shapes[name].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i in DROPS:
		_places.append(Vector4(random.randf(), random.randf(), random.randf(), random.randf()))

## The poses of all parts, by name. `pieces` has the pose of each such piece that lies on the table, by its id. `eye` turns a thing to the camera.
func poses(hands: Hands, pieces: Dictionary, eye: Basis) -> Dictionary:
	_poses = {}
	for id in pieces:
		if hands.layout.pieces.has(id):
			match hands.layout.pieces[id].kind:
				"shed":
					_show_shed(hands, id, pieces[id])
				"wash":
					_show_wash(hands.motion, id, pieces[id])
				"chimes":
					_show_bars(hands.chimes, id, pieces[id])
				"carousel":
					_show_carousel(hands.carousel, id)
				"crane":
					_show_crane(hands.cranes.all.get(id), hands.cranes.mast(id))
	for note in hands.chimes.notes:
		_show_note(note, hands.chimes.clock - note.clock, eye)
	if hands.rescue.cars:
		_show_rescue_crane(hands.rescue)
	return _poses

func _add(name: String, pose: Transform3D) -> void:
	_poses.get_or_add(name, []).append(pose)

func _show_shed(hands: Hands, id: int, pose: Transform3D) -> void:
	var down: Vector2 = hands.motion.shutters.get(id, Vector2.ZERO)
	for end in 2:
		if down[end] > 0:
			_add("shed_shutter", pose * Transform3D(Basis.from_scale(Vector3(1, down[end], 1)), Vector3(Rails.SHUTTERS[end], Rails.SHUTTER_TOP, 0)))
	if hands.trains.sleeper_in(id):
		_add("shed_moon", pose * Rails.moon_pose() * Transform3D(Basis.from_scale(Vector3.ONE * (1 + 0.1 * sin(hands.motion.clock * 2.5))), Vector3(0, 0.05, 0)))

func _show_wash(motion: Motion, id: int, pose: Transform3D) -> void:
	var angle: float = motion.scrubs.get(id, 0.0)
	for i in Rails.BRUSHES.size():
		_add("wash_brush_pink" if i < 2 else "wash_brush_yellow", pose * Transform3D(Basis(Vector3.UP, angle if i % 2 else -angle), Rails.BRUSHES[i]))
	if not motion.washing.has(id):
		return
	for i in DROPS:
		var at := _places[i]
		var part := fposmod(motion.clock * 1.6 + at.w, 1)
		_add("wash_drop", pose * Transform3D(Basis.IDENTITY, Vector3(at.x * 2, 1 - 0.8 * part, at.y - 0.5)))
	for i in BUBBLES:
		var at := _places[i]
		var part := fposmod(motion.clock * 0.45 + at.w, 1)
		var size := (0.35 + 0.65 * at.z) * (0.4 + 0.6 * part)
		_add("wash_bubble", pose * Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3(at.y * 2.2 - 0.1 + 0.1 * sin(motion.clock * 3 + at.w * 9), 0.5 + 0.9 * part, at.x - 0.55)))

func _show_bars(chimes: Chimes, id: int, pose: Transform3D) -> void:
	for bar in Rails.BARS.size():
		var age: float = chimes.clock - chimes.rang.get(Vector2i(id, bar), -INF)
		var dip := Feel.CHIME_DIP * exp(-age * 5) * cos(age * 28) if age < Feel.CHIME_TIME else 0.0
		_add("chimes_bar %d" % bar, pose * Transform3D(Basis.IDENTITY, Rails.bar_place(bar) - Vector3(0, dip, 0)))

## The ponies between the first three are the same ones, a sixth further round.
func _show_carousel(carousel: Carousel, id: int) -> void:
	var middle := carousel.middle_of(id)
	var on := Transform3D(Basis(Vector3.UP, -carousel.angles.get(id, 0.0)), Vector3(middle.x, 0, middle.y))
	_add("carousel_deck", on)
	for group in 2:
		_add("carousel_ponies", on * Transform3D(Basis(Vector3.UP, -group * PI / 3), Vector3(0, carousel.rise(id, group), 0)))

## It pops up, sways while it rises, and shrinks at the end.
func _show_note(note: Dictionary, age: float, eye: Basis) -> void:
	var part := age / Feel.CHIME_TIME
	var size := 1.15 * minf(1, part * 7) * minf(1, (1 - part) * 4)
	if size > 0:
		var turn := eye * Basis(Vector3.BACK, 0.2 * sin(age * 9 + note.bar))
		_add("chimes_note %d" % note.bar, Transform3D(turn.scaled_local(Vector3.ONE * size), Vector3(note.at.x, 0.35 + part * Feel.CHIME_RISE, note.at.y)))

func _show_crane(crane: Cranes.Crane, mast: Vector2) -> void:
	if not crane:
		return
	var out := crane.at - mast
	var turn := Basis(Vector3.UP, -out.angle())
	_add("crane_arm", Transform3D(turn, Vector3(mast.x, 0, mast.y)))
	_add("crane_trolley", Transform3D(turn, Vector3(crane.at.x, 0, crane.at.y)))
	_add("crane_rope", Transform3D(Basis.from_scale(Vector3(1, Rails.ARM_HEIGHT - crane.up, 1)), Vector3(crane.at.x, crane.up, crane.at.y)))
	_add("crane_hook", Transform3D(turn, Vector3(crane.at.x, crane.up, crane.at.y)))

## On a ramp it stands upright.
func _show_rescue_crane(rescue: Rescue) -> void:
	var middle := rescue.cars[Rescue.WAGONS].origin
	var foot := Vector3(middle.x, (rescue.heights[Rescue.WAGONS].x + rescue.heights[Rescue.WAGONS].y) / 2, middle.y)
	var out := Vector2(rescue.hook.x, rescue.hook.z) - middle
	var turn := Basis(Vector3.UP, -out.angle())
	var longer := (out.length() - Rails.JIB_FOOT.x) / (Rails.JIB_TIP.x - Rails.JIB_FOOT.x)
	_add("rescue_cab", Transform3D(turn, foot))
	_add("rescue_jib", Transform3D(turn * Basis.from_scale(Vector3(longer, 1, 1)), foot + turn * Vector3(Rails.JIB_FOOT.x * (1 - longer), 0, 0)))
	_add("crane_rope", Transform3D(Basis.from_scale(Vector3(1, foot.y + Rails.JIB_TIP.y - rescue.hook.y, 1)), rescue.hook))
	_add("crane_hook", Transform3D(turn, rescue.hook))

## What is on a car besides its load. `on` is its pose.
func show_car(motion: Motion, train: Trains.Train, car: int, on: Transform3D) -> void:
	if motion.soapy.get(train, {}).has(car):
		_add("wash_foam_low" if train.kind(car) in [Stock.FLAT, Stock.OPEN_WAGON, Stock.COAL_CAR] else "wash_foam_high", on)
	var since: float = motion.shines.get(train, {}).get(car, INF)
	if since == INF:
		return
	for i in SPARKLES:
		var at := _places[(car * SPARKLES + i) % DROPS]
		var size := absf(sin((motion.clock + at.w) * 5)) * 1.3 * minf(1, (Feel.SHINE_TIME - motion.clock + since) * 2)
		if size > 0:
			var place := on * Vector3(at.x * 0.9 - 0.45, 0.5 + at.y * 0.5, at.z * 0.7 - 0.35)
			_add("sparkle", Transform3D(Basis(Vector3.RIGHT, 0.7).scaled(Vector3.ONE * size), place))

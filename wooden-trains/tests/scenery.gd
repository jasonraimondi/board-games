extends SceneTree

## The meshes of the scenery, and how it is touched, drawn and saved in the game.

const Cabinet := preload("res://cabinet.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Scenery := preload("res://scenery.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const View := preload("res://view.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const ANIMALS := ["cow", "horse", "sheep", "pig", "dog", "shepherd", "duck"]
const MOST_TRIANGLES := 1800
## The approved drawings of these have people, barrels, ladders and more.
const MOST_TRIANGLES_OF := {"truck": 3200, "fire_engine": 4300, "ambulance": 2200, "school_bus": 4500, "garbage_truck": 3400, "tractor": 4900,
	"tugboat": 5600, "sailboat": 2200, "ferry": 4500, "fishing_boat": 3400}
## By kind, how long those that drive on a road are, and boats, in cells.
const ON_ROAD := {"car": 0.48, "truck": 0.488, "fire_engine": 0.488, "ambulance": 0.479, "police_car": 0.482, "school_bus": 0.481, "garbage_truck": 0.488, "tractor": 0.45}
const ON_WATER := {"boat": 0.653, "tugboat": 0.645, "sailboat": 0.65, "ferry": 0.65, "fishing_boat": 0.64}

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	for kind in Scenery.ALL:
		_check_mesh(kind)
	for wanted in [["fence", 400], ["fence_corner", 620], ["fence_tee", 890], ["fence_four", 1170], ["fence_end", 340], ["gate", 1150]]:
		var triangles := Shapes.piece(wanted[0]).surface_get_array_index_len(0) / 3
		check.yes(triangles <= wanted[1], "%s: it has at most %d triangles, found %d" % [wanted[0], wanted[1], triangles])
	for wanted in [["pond", Vector2(0.5, 1)], ["barn", Vector2(0, 1)], ["cow", Vector2(0.5, 0.5)]]:
		check.yes(View._origin(wanted[0], 1).is_equal_approx(wanted[1]), "a turned %s is drawn in the middle of its cells" % wanted[0])
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://scenery-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	# A fence is drawn and never carried.
	for kind in Scenery.ALL.keys().filter(func(it): return it != "fence"):
		_touch_it(kind)
	_sizes()
	_one_of_each()
	_behind_a_cow()
	_beside_the_small_ones()
	_windmills()
	_controls_cover_all()
	_save_all()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Scenery")

func _check_mesh(kind: String) -> void:
	var mesh := Shapes.piece(kind)
	var arrays := mesh.surface_get_arrays(0)
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	check.yes(Array(normals).all(func(normal): return absf(normal.length() - 1) < 0.01), "%s: every normal has length 1" % kind)
	var outward := 0.0
	for i in range(0, indices.size(), 3):
		outward -= places[indices[i]].dot(places[indices[i + 1]].cross(places[indices[i + 2]])) / 6
	check.yes(outward > 0, "%s: its faces look outward" % kind)
	check.yes(indices.size() / 3 <= MOST_TRIANGLES_OF.get(kind, MOST_TRIANGLES), "%s: it is light, found %d triangles" % [kind, indices.size() / 3])
	var bounds := mesh.get_aabb()
	check.yes(absf(bounds.position.y) < 0.005, "%s: it stands on the floor, found %.3f" % [kind, bounds.position.y])
	var free := Rect2(-Kinds.middle(kind, 0), Vector2.ZERO)
	for cell in Kinds.ALL[kind].cells:
		free = free.merge(Rect2(Vector2(cell) - Kinds.middle(kind, 0), Vector2.ONE))
	check.yes(free.grow(0.001).encloses(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)), "%s: it stays in its cells, found %s" % [kind, bounds])
	var size := Kinds.tall(kind)
	bounds = View._standing(kind, Vector2i.ZERO, 0) * bounds
	check.yes(absf(size.y - bounds.size.y) < 0.12, "%s: a finger hits it as high as it is, %.2f and %.2f" % [kind, size.y, bounds.size.y])
	if kind in ANIMALS:
		var top: Vector3 = Array(places).reduce(func(best, place): return place if place.y > best.y else best)
		check.yes(top.x > 0.1, "%s: its head is at the front" % kind)

func _touch_it(kind: String) -> void:
	var layout: RefCounted = main.hands.layout
	layout.put(kind, Vector2i(6, 5), 0)
	_frame()
	var middle := Vector2(6, 5) + Kinds.middle(kind, 0)
	_tap(_seen(middle, Kinds.tall(kind).y * 0.9))
	# A tap gives a merry-go-round a push, and nobody would see it turn.
	var turn := 0 if kind == "carousel" else 1
	check.same([layout.pieces.values()[0].turn, main.hands.carousel.all.values().any(func(round): return round.speed > 0)], [turn, kind == "carousel"], "a tap near the top of a %s turns it" % kind)
	var piece: Dictionary = layout.pieces.values()[0]
	var finger := _down(_seen(Vector2(piece.cell) + Kinds.middle(kind, piece.turn)))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	check.same([main.hands.held.size(), _count(main.view._held, kind), _count(main.view._outline, kind)], [1, 1, 1], "a finger that rests on a %s lifts it, and its new place is shown" % kind)
	_touch(MOVED, finger, _seen(Vector2(11, 8)))
	_touch(ENDED, finger, _seen(Vector2(11, 8)))
	var lying: Array = layout.pieces.values()
	check.same(lying.map(func(it): return [it.kind, it.turn]), [[kind, turn]], "and puts it down, turned as it was")
	check.yes((Vector2(lying[0].cell) + Kinds.middle(kind, turn)).distance_to(Vector2(11, 8)) <= 1.2, "a %s lies near the finger, found %s" % [kind, lying[0].cell])
	main._press("clear")

## As they are drawn, in cells. A car of a train is 0.82 long.
func _sizes() -> void:
	var layout: RefCounted = main.hands.layout
	for kind in ON_ROAD:
		check.yes(absf(_drawn(kind).size.x - ON_ROAD[kind]) < 0.005, "a %s is %.2f cells long" % [kind, ON_ROAD[kind]])
	for wanted in [["horse", 0.44], ["cow", 0.43], ["pig", 0.35], ["sheep", 0.34], ["dog", 0.3], ["shepherd", 0.37], ["duck", 0.25], ["house", 1.76]]:
		check.yes(absf(_drawn(wanted[0]).size.x - wanted[1]) < 0.005, "a %s is %.2f cells long" % wanted)
	for wanted in [["farmer", 0.42], ["conductor", 0.43], ["girl", 0.34], ["boy", 0.325], ["red_haired_girl", 0.313], ["grandmother", 0.395], ["grandfather", 0.384], ["traveler", 0.413], ["house", 1.11], ["tree", 1.18]]:
		check.yes(absf(_drawn(wanted[0]).size.y - wanted[1]) < 0.005, "a %s is %.2f cells high" % wanted)
	check.same(snappedf(_drawn("fence").size.x, 0.001), 1.0, "fences in a row are one")
	layout.put("cow", Vector2i(6, 6), 0)
	_frame()
	check.yes(absf((main.view._walkers_shown.cow[0] * Shapes.piece("cow").get_aabb()).size.x - 0.43) < 0.005, "and a cow on the table is shorter")
	var in_drawer: MeshInstance3D = main.view._cabinet.toys.duck
	check.yes((in_drawer.transform * in_drawer.mesh.get_aabb()).size.x > 0.55, "the duck in the drawer is large")
	main._press("clear")

## Also after the floor slides, when every node of the view gets a new place.
func _one_of_each() -> void:
	var layout: RefCounted = main.hands.layout
	var kinds := ON_ROAD.keys() + ON_WATER.keys()
	for i in kinds.size():
		layout.put("street" if ON_ROAD.has(kinds[i]) else "water", Vector2i(i * 2 - 4, 3), 0, 100 + i * 10, 5 if ON_ROAD.has(kinds[i]) else 0)
		layout.put(kinds[i], Vector2i(i * 2 - 4, 3), 0)
	_frame()
	main.view.camera.look_at_floor(Vector2(9, 5), TableCamera.CELL)
	_frame()
	var shown: Dictionary = main.view._drivers_shown.merged(main.view._boats_shown)
	var nodes: Dictionary = main.view._drivers.merged(main.view._boats)
	for kind in kinds:
		var is_on_road := ON_ROAD.has(kind)
		var long: float = ON_ROAD[kind] if is_on_road else ON_WATER[kind]
		var pose: Transform3D = shown[kind][0]
		check.same([shown[kind].size(), _count(nodes, kind), nodes[kind].visible, _count(main.view._track, kind)], [1, 1, true, 0], "a %s on its %s is drawn once" % [kind, "road" if is_on_road else "water"])
		check.yes(nodes[kind].multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == Shapes.piece(kind).surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "a %s there looks like a %s" % [kind, kind])
		check.yes(absf(pose.basis.x.length() * Shapes.piece(kind).get_aabb().size.x - long) < 0.005, "a %s is as long there as beside it" % kind)
		check.yes(nodes[kind].multimesh.custom_aabb.get_center().is_equal_approx(Vector3(9, 1.5, 5)), "a %s is still seen after the floor slides" % kind)
	main.view.camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	main._press("clear")

func _drawn(kind: String) -> AABB:
	return View._standing(kind, Vector2i.ZERO, 0) * Shapes.piece(kind).get_aabb()

func _behind_a_cow() -> void:
	var layout: RefCounted = main.hands.layout
	for kind in ["cow", "horse"]:
		var track: int = layout.put("straight", Vector2i(6, 4), 0)
		var animal: int = layout.put(kind, Vector2i(6, 5), 0)
		_tap(_seen(Vector2(6.5, 4.7)))
		check.same([layout.pieces[track].turn, layout.pieces[animal].turn], [1, 0], "a tap on the track right behind a %s turns the track" % kind)
		main._press("clear")

func _beside_the_small_ones() -> void:
	var layout: RefCounted = main.hands.layout
	for kind in Scenery.WALKERS.keys() + ON_ROAD.keys():
		for x in range(4, 9):
			layout.put("street", Vector2i(x, 5), 0, 100 + x, 5)
		var id: int = layout.put(kind, Vector2i(6, 5), 0)
		var at: Vector2 = layout.cars[id].place().origin if layout.cars.has(id) else layout.walkers[id].at
		check.same([0.4, -0.4].map(func(aside): return layout.piece_at(at + Vector2(aside, 0))), [id, id], "on a road, a finger beside a %s takes it" % kind)
		check.same(layout.pieces[layout.piece_at(at + Vector2(0.7, 0))].kind, "street", "and one further away takes the road")
		main._press("clear")
	for kind in Scenery.WALKERS:
		var id: int = layout.put(kind, Vector2i(6, 5), 0)
		check.same([layout.piece_at(Vector2(7.05, 5.5)), layout.piece_at(Vector2(7.2, 5.5))], [id, 0], "on the floor, a finger half a cell beside a %s takes it" % kind)
		main._press("clear")
	var car: int = layout.put("car", Vector2i(6, 5), 0)
	check.same([layout.piece_at(Vector2(6.05, 5.05)), layout.piece_at(Vector2(7.2, 5.5))], [car, 0], "a finger takes a car on the floor anywhere in its cell")
	main._press("clear")

func _windmills() -> void:
	check.yes(main.view._cabinet.toys.windmill.mesh.get_aabb().size.y > 1.4, "the windmill in the drawer has its sails")
	var layout: RefCounted = main.hands.layout
	layout.put("windmill", Vector2i(4, 5), 0)
	layout.put("windmill", Vector2i(8, 5), 1)
	_frame()
	var before := _sails()
	check.same(before.size(), 2, "both windmills have sails")
	check.yes(absf(angle_difference(_sail_angle(before[0]) * 4, _sail_angle(before[1]) * 4)) > 0.4, "their sails do not turn in step")
	check.yes(before[0].basis.z.rotated(Vector3.UP, -PI / 2).is_equal_approx(before[1].basis.z), "a turned windmill has turned sails")
	_wait(1008)
	var after := _sails()
	for i in 2:
		var turned := angle_difference(_sail_angle(before[i]), _sail_angle(after[i]))
		check.yes(turned > TAU / 8 and turned < TAU / 6, "sails go round once in six to eight seconds, found %.3f in one" % turned)
		check.yes(before[i].origin.is_equal_approx(after[i].origin) and before[i].basis.z.is_equal_approx(after[i].basis.z), "round the hub, in the plane they stand in")
	var finger := _down(_seen(Vector2(4.5, 5.5)))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	_touch(MOVED, finger, _seen(Vector2(11, 8)))
	var lifted := _sails()
	check.same([_count(main.view._held, "windmill"), lifted.size()], [1, 2], "the sails go up with their windmill")
	_wait(1008)
	check.yes(_sails()[1].is_equal_approx(lifted[1]), "the sails of a windmill in a hand stand still")
	check.yes(not _sails()[0].is_equal_approx(lifted[0]), "and those on the table turn")
	_touch(ENDED, finger, _seen(Vector2(11, 8)))
	var down := _sails()
	check.yes(absf(angle_difference(_sail_angle(down[1]), _sail_angle(lifted[1]))) < 0.05, "put down, they go on from where they stood")
	_wait(1008)
	check.yes(absf(angle_difference(_sail_angle(down[1]), _sail_angle(_sails()[1]))) > TAU / 8, "and turn again")
	main._press("clear")
	_frame()
	check.same([_sails().size(), main.view._sails.visible], [0, false], "no sails stay without a windmill")

## Those on the table come first. Without a window, Godot does not give back what a MultiMesh got.
func _sails() -> Array:
	return main.view._sails_shown.duplicate()

## How far they have turned in their plane.
func _sail_angle(pose: Transform3D) -> float:
	return Vector3.UP.slide(pose.basis.z.normalized()).signed_angle_to(pose.basis.y, pose.basis.z)

func _controls_cover_all() -> void:
	var tallest: float = Kinds.ALL.keys().map(func(kind): return Shapes.piece(kind).get_aabb().end.y).max()
	for cell in [TableCamera.CELL_NEAR, TableCamera.CELL, TableCamera.CELL_FAR]:
		main.view.camera.look_at_floor(TableCamera.START, cell)
		_frame()
		var lowest: Vector3 = main.view._cabinet.global_transform * Cabinet.before_eye(Vector2(960, 1080))
		check.yes(lowest.y > tallest and main.view._bin_tray.position.y > tallest, "at %d pixels for a cell, no toy on the floor sticks out through a drawer or a bin" % cell)
		check.yes(Cabinet.DISTANCE - Cabinet.IN_HAND > tallest and Cabinet.IN_HAND - tallest > main.view.camera.near, "and there is room for a toy in a hand before the drawers")
		_held_over_the_controls("castle")

## The largest toy in a hand over the controls, each way round: the eye sees all of it, and it does not reach into the drawers.
func _held_over_the_controls(kind: String) -> void:
	var at := Fixture.slot(main.drawers, kind)
	main._down(70, at)
	main._move(70, at + Vector2(300, 0))
	_frame()
	for turn in 4:
		main.hands.held[70].piece.turn = turn
		main._move(70, Vector2(60, 300 + turn))
		_frame()
		var depths := [INF, -INF]
		for shown in main.view._above.filter(func(node): return node.visible):
			for vertex in shown.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var depth: float = -(main.view.camera.global_transform.affine_inverse() * shown.global_transform * vertex).z
				depths = [minf(depths[0], depth), maxf(depths[1], depth)]
		check.yes(depths[0] > 0.1 and depths[1] < Cabinet.DISTANCE, "a %s in a hand over the controls is not cut off, turned %d times, found %s" % [kind, turn, depths])
	main._up(70, Vector2(60, 300))
	_frame()
	main._press("show all")

func _save_all() -> void:
	var layout: RefCounted = main.hands.layout
	var kinds := Scenery.ALL.keys()
	for i in kinds.size():
		for turn in 1 if kinds[i] in Scenery.ONLY_ONE else 4:
			check.yes(layout.put(kinds[i], Vector2i(turn * 4, i * 4), turn) > 0, "there is room for a %s" % kinds[i])
	Saved.write(main.hands)
	check.same(Saved.read().layout.pieces, layout.pieces, "every toy in every turn is the same after save and load")

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _touch(phase: int, finger: int, at: Vector2) -> void:
	_frame([[finger, phase, at.x, at.y]])

func _down(at: Vector2) -> int:
	next_id += 1
	_touch(BEGAN, next_id, at)
	return next_id

func _tap(at: Vector2) -> void:
	var finger := _down(at)
	_wait(60)
	_touch(ENDED, finger, at)

func _seen(place: Vector2, height := 0.0) -> Vector2:
	return main.view.camera.unproject_position(Vector3(place.x, height, place.y))

func _count(shapes: Dictionary, shape: String) -> int:
	return shapes[shape].multimesh.visible_instance_count

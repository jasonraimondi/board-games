extends SceneTree

## The meshes of the scenery, and how it is touched, drawn and saved in the game.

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
const ANIMALS := ["cow", "horse", "sheep", "pig", "dog", "duck"]
const MOST_TRIANGLES := 1800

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
	for kind in Scenery.ALL:
		_touch_it(kind)
	_boxes_cover_all()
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
	check.yes(indices.size() / 3 <= MOST_TRIANGLES, "%s: it is light, found %d triangles" % [kind, indices.size() / 3])
	var bounds := mesh.get_aabb()
	check.yes(absf(bounds.position.y) < 0.005, "%s: it stands on the floor, found %.3f" % [kind, bounds.position.y])
	var free := Rect2(-Kinds.middle(kind, 0), Vector2.ZERO)
	for cell in Kinds.ALL[kind].cells:
		free = free.merge(Rect2(Vector2(cell) - Kinds.middle(kind, 0), Vector2.ONE))
	check.yes(free.grow(0.001).encloses(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)), "%s: it stays in its cells, found %s" % [kind, bounds])
	var size: Vector3 = Kinds.TALL[kind]
	check.yes(absf(size.y - bounds.size.y) < 0.12, "%s: a finger hits it as high as it is, %.2f and %.2f" % [kind, size.y, bounds.size.y])
	if kind in ANIMALS:
		var top: Vector3 = Array(places).reduce(func(best, place): return place if place.y > best.y else best)
		check.yes(top.x > 0.1, "%s: its head is at the front" % kind)

func _touch_it(kind: String) -> void:
	var layout: RefCounted = main.hands.layout
	layout.put(kind, Vector2i(6, 5), 0)
	_frame()
	var middle := Vector2(6, 5) + Kinds.middle(kind, 0)
	_tap(_seen(middle, Kinds.TALL[kind].y * 0.9))
	check.same(layout.pieces.values().map(func(piece): return piece.turn), [1], "a tap near the top of a %s turns it" % kind)
	var piece: Dictionary = layout.pieces.values()[0]
	var finger := _down(_seen(Vector2(piece.cell) + Kinds.middle(kind, piece.turn)))
	_wait(Feel.HOLD_TIME + 2 * FRAME)
	check.same([main.hands.held.size(), _count(main.view._held, kind), _count(main.view._outline, kind)], [1, 1, 1], "a finger that rests on a %s lifts it, and its new place is shown" % kind)
	_touch(MOVED, finger, _seen(Vector2(11, 8)))
	_touch(ENDED, finger, _seen(Vector2(11, 8)))
	var lying: Array = layout.pieces.values()
	check.same(lying.map(func(it): return [it.kind, it.turn]), [[kind, 1]], "and puts it down, turned as it was")
	check.yes((Vector2(lying[0].cell) + Kinds.middle(kind, 1)).distance_to(Vector2(11, 8)) <= 1.2, "a %s lies near the finger, found %s" % [kind, lying[0].cell])
	main._press("clear")

func _boxes_cover_all() -> void:
	var tallest: float = Kinds.ALL.keys().map(func(kind): return Shapes.piece(kind).get_aabb().end.y).max()
	for cell in [TableCamera.CELL_NEAR, TableCamera.CELL, TableCamera.CELL_FAR]:
		main.view.camera.look_at_floor(TableCamera.START, cell)
		_frame()
		check.yes(main.view._tray.position.y > tallest, "at %d pixels for a cell, no toy on the floor sticks out through a box" % cell)
	main._press("show all")

func _save_all() -> void:
	var layout: RefCounted = main.hands.layout
	var kinds := Scenery.ALL.keys()
	for i in kinds.size():
		for turn in 4:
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

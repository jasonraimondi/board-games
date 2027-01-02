extends Node3D

## The racks, the drawers and the shelf as they are seen. They and their toys are drawn once on a sheet, and again only if something on
## it changes, and lie as pictures before the camera. So an open drawer full of toys costs no more than one rectangle. It is a child of
## the camera, and its places are pixels.

const Drawers := preload("res://drawers.gd")
const Hands := preload("res://hands.gd")
const Paint := preload("res://paint.gd")
const Shapes := preload("res://shapes.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
## From the camera. At the nearest zoom, all toys on the floor are further away than the controls, and what a finger holds above these
## has room before them.
const DISTANCE := 9.2
const IN_HAND := 5.4
const LAYER := 2
const FLOOR := Color("7c5429")
const RIM := Color("9a6a3a")
const LINE := Color("5d3c1b")
## The floor of a box, and how much higher its sides are. In cells.
const FLOOR_HEIGHT := 0.1
const RIM_HEIGHT := 0.06
const RACK_RIM := 7.0
const DRAWER_RIM := 10.0
## The side of a front that looks to the people below the table, and the gap to the next one.
const FRONT_EDGE := 5.0
const FRONTS_APART := 4.0
const KNOB_ASIDE := 14.0
## An open front stands out so far, in a frame.
const FRONT_OUT := 9.0
const FRAME := Color("fff3d6")
const TOY_ROOM := Vector2(88, 84)
const WIDE_ROOM := Vector2(186, 84)
const FRONT_ROOM := Vector2(76, 66)
const TOOL_ROOM := Vector2(86, 68)
const PICKED_MARGIN := 4.0
## In the light it looks like Paint.PICKED.
const PICKED := Color("d3ae34")
## In a drawer, an open drawbridge shows what it does.
const IN_DRAWER := {"drawbridge": "drawbridge 1"}
const FRONT_COLOR := 1
## Between two things on the sheet, and its width unless one is wider.
const SHEET_APART := 8.0
const SHEET_WIDTH := 2040.0
const SHELF_HIGH := 120.0
## Around a picture, for its shadow.
const MARGIN := 22.0
## By inset from the edge of the screen, the color of the band up to the next one. INK stands for the color of the tool.
const EDGE := [[0.0, null], [11.0, Color("ffd23f")], [14.0, Color("4a2f17")], [15.0, null]]

var _mesh_of: Callable
var _car_mesh: Callable
var _sheet := SubViewport.new()
var _stage := Node3D.new()
var _wood := Shapes.wood()
var _pale := Shapes.pale()
## By name, where a thing lies on the sheet.
var _on_sheet := {}
var _sheet_size := Vector2(SHEET_WIDTH, 0)
## By toy, its node in a drawer, and by engine, those of its cars.
var toys := {}
var _engines: Array[Array] = []
## By tool, the bright floor below it while it is picked.
var _picks := {}
var _shelf := Node3D.new()
var _racks: Array[MeshInstance3D] = []
var _fronts := []
var _shelf_picture: MeshInstance3D
## One for each drawer that can be seen at once.
var _pulled: Array[MeshInstance3D] = []
var _edge := MeshInstance3D.new()
var _drawn_for := []
var _shown_for := []

## `mesh_of` gives the mesh of a toy by its name, and `car_mesh` that of a car by train, number and color.
func _init(mesh_of: Callable, car_mesh: Callable) -> void:
	_mesh_of = mesh_of
	_car_mesh = car_mesh

func _ready() -> void:
	_lay_out_sheet()
	_sheet.own_world_3d = true
	_sheet.size = _sheet_size
	_sheet.msaa_3d = Viewport.MSAA_4X
	add_child(_sheet)
	_sheet.add_child(_stage)
	_stage.position = -on_floor(_sheet_size / 2)
	_stage.add_child(_shelf)
	_sheet.add_child(_eye_on_sheet())
	Shapes.light(_sheet).shadow_enabled = true
	_draw_rack()
	for number in Drawers.DRAWERS.size():
		_draw_drawer(number)
		for side in Drawers.SIDES:
			_draw_front(side, number)
	for side in Drawers.SIDES:
		_racks.append(_picture("rack", 2, 9))
		_fronts.append(range(Drawers.DRAWERS.size()).map(func(number): return _picture("front %d %d" % [side, number], 2, 7)))
	_shelf_picture = _picture("shelf", 2, 9)
	for i in Drawers.SIDES * Drawers.DRAWERS.size():
		_pulled.append(_picture("drawer 0", 0, 14))
	# Below the pictures.
	_edge.position.z = -0.01
	_edge.layers = LAYER
	_edge.material_override = Shapes.painted()
	_edge.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_edge)

func _lay_out_sheet() -> void:
	var sizes := {"rack": Drawers.rack(0).size, "shelf": Vector2(TableCamera.SCREEN.x, SHELF_HIGH)}
	for number in Drawers.DRAWERS.size():
		sizes["drawer %d" % number] = Drawers.drawer_size(number)
		for side in Drawers.SIDES:
			sizes["front %d %d" % [side, number]] = Drawers.front(side, number).size - Vector2(0, FRONTS_APART)
	var next := Vector2.ZERO
	for name in sizes:
		if next.x + sizes[name].x > SHEET_WIDTH:
			next = Vector2(0, _sheet_size.y + SHEET_APART)
		_on_sheet[name] = Rect2(next, sizes[name])
		next.x += sizes[name].x + SHEET_APART
		_sheet_size.y = maxf(_sheet_size.y, ceilf(_on_sheet[name].end.y))

func _eye_on_sheet() -> Camera3D:
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = _sheet_size.y / TableCamera.CELL
	eye.near = 0.1
	eye.far = 40
	var turn := Basis(Vector3.RIGHT, TableCamera.TILT - PI / 2)
	eye.transform = Transform3D(turn, turn.z * 20)
	return eye

static func on_floor(at: Vector2, height := 0.0) -> Vector3:
	return Vector3(at.x, 0, at.y / cos(TableCamera.TILT)) / TableCamera.CELL + Vector3(0, height, height * tan(TableCamera.TILT))

## The size of a block whose top covers these pixels.
static func _block(size: Vector2, height: float) -> Vector3:
	var flat := on_floor(size)
	return Vector3(flat.x, height, flat.z)

static func add_mesh(onto: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	onto.add_child(node)
	return node

## A flat piece of wood whose top is seen here.
static func add_plate(onto: Node3D, place: Rect2, color: Color, height: float, material: Material, thickness := 0.05) -> MeshInstance3D:
	var node := add_mesh(onto, Shapes.box(_block(place.size, thickness), color), material)
	node.position = on_floor(place.get_center(), height) - Vector3(0, thickness, 0)
	return node

static func add_box(onto: Node3D, place: Rect2, rim: float, color: Color, material: Material) -> void:
	add_plate(onto, place.grow(-rim / 2), FLOOR, FLOOR_HEIGHT, material)
	for side in [Rect2(place.position, Vector2(place.size.x, rim)), Rect2(place.position.x, place.end.y - rim, place.size.x, rim),
			Rect2(place.position, Vector2(rim, place.size.y)), Rect2(place.end.x - rim, place.position.y, rim, place.size.y)]:
		add_plate(onto, side, color, FLOOR_HEIGHT + RIM_HEIGHT, material, RIM_HEIGHT + 0.02)

## Makes a toy fit into this room, with its middle, as it is seen, at a place.
func _add_toy(kind: String, at: Vector2, room: Vector2, height := FLOOR_HEIGHT) -> MeshInstance3D:
	var node := add_mesh(_stage, _mesh_of.call(IN_DRAWER.get(kind, kind)), _wood)
	var bounds := node.mesh.get_aabb()
	var seen := Vector2(bounds.size.x, bounds.size.z * cos(TableCamera.TILT) + bounds.size.y * sin(TableCamera.TILT)) * TableCamera.CELL
	var size := minf(room.x / seen.x, room.y / seen.y)
	var middle := bounds.get_center() * size
	node.scale = Vector3.ONE * size
	node.position = on_floor(at, height + 0.01) + Vector3(-middle.x, 0, middle.y * tan(TableCamera.TILT) - middle.z)
	return node

func _draw_rack() -> void:
	var rack := Drawers.rack(0)
	var place: Rect2 = _on_sheet.rack
	add_box(_stage, place, RACK_RIM, RIM, _wood)
	for name in Drawers.TOOLS:
		var tool := Drawers.tool(0, name)
		tool.position += place.position - rack.position
		add_plate(_stage, Rect2(tool.position.x + RACK_RIM, tool.end.y - 1.5, tool.size.x - 2 * RACK_RIM, 3), LINE, FLOOR_HEIGHT + 0.004, _wood)
		_picks[name] = add_plate(_stage, tool.grow(-PICKED_MARGIN), PICKED, FLOOR_HEIGHT + RIM_HEIGHT + 0.01, _wood)
		_add_toy(Drawers.TOOLS[name].picture, tool.get_center(), TOOL_ROOM, FLOOR_HEIGHT + RIM_HEIGHT)

func _draw_drawer(number: int) -> void:
	var place: Rect2 = _on_sheet["drawer %d" % number]
	add_box(_stage, place, DRAWER_RIM, Drawers.DRAWERS[number].paint, _wood)
	var slots := Drawers.slots(number)
	for toy in slots:
		var slot: Rect2 = slots[toy]
		slot.position += place.position
		for line in [Rect2(slot.end.x - 1, slot.position.y, 2, slot.size.y), Rect2(slot.position.x, slot.end.y - 1, slot.size.x, 2)]:
			add_plate(_stage, line, LINE, FLOOR_HEIGHT + 0.004, _wood)
		if toy in Drawers.ENGINES:
			_add_engine(slot.get_center())
		else:
			toys[toy] = _add_toy(toy, slot.get_center(), WIDE_ROOM if toy in Drawers.WIDE else TOY_ROOM)

func _add_engine(at: Vector2) -> void:
	var like := Hands.new_train(_engines.size())
	var size := WIDE_ROOM.x / TableCamera.CELL / like.length()
	_engines.append(range(like.wagons + 1).map(func(car):
		var node := add_mesh(_stage, null, _wood)
		node.scale = Vector3.ONE * size
		node.position = on_floor(at, FLOOR_HEIGHT + 0.01) + Vector3(like.length() / 2 - Trains.CARS[car], 0, Shapes.CAR_MIDDLE * tan(TableCamera.TILT)) * size
		return node))

func _draw_front(side: int, number: int) -> void:
	var it: Dictionary = Drawers.DRAWERS[number]
	var place: Rect2 = _on_sheet["front %d %d" % [side, number]]
	var top := place.grow_individual(0, 0, 0, -FRONT_EDGE)
	var height := 0.2
	add_plate(_stage, top, it.paint, height, _wood, height)
	# The knob is at the side of the table.
	var toward := 1 if side == 0 else -1
	var knob := Shapes.knob()
	add_mesh(_stage, knob, _wood).position = on_floor(Vector2(place.get_center().x + toward * (place.size.x / 2 - KNOB_ASIDE), top.get_center().y), height)
	var middle := top.get_center() - Vector2(toward * 8, 0)
	if it.front in Drawers.ENGINES:
		var engine := add_mesh(_stage, _car_mesh.call(Hands.new_train(Drawers.ENGINES.find(it.front)), 0, FRONT_COLOR), _wood)
		var size := FRONT_ROOM.x / TableCamera.CELL / Trains.CAR
		engine.scale = Vector3.ONE * size
		engine.position = on_floor(middle, height) + Vector3(0, 0, Shapes.CAR_MIDDLE * tan(TableCamera.TILT)) * size
	else:
		_add_toy(it.front, middle, FRONT_ROOM, height)

## A picture of a thing on the sheet.
func _picture(name: String, priority: int, radius: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = QuadMesh.new()
	node.layers = LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://panel.gdshader")
	material.render_priority = priority
	material.set_shader_parameter("sheet", _sheet.get_texture())
	material.set_shader_parameter("margin", MARGIN)
	material.set_shader_parameter("radius", radius)
	node.material_override = material
	add_child(node)
	_give(node, name)
	return node

func _give(node: MeshInstance3D, name: String) -> void:
	var place: Rect2 = _on_sheet[name]
	node.mesh.size = place.size + Vector2.ONE * 2 * MARGIN
	node.material_override.set_shader_parameter("size", place.size)
	node.material_override.set_shader_parameter("part", Vector4(place.position.x, place.position.y, place.size.x, place.size.y) / Vector4(_sheet_size.x, _sheet_size.y, _sheet_size.x, _sheet_size.y))

static func _put(node: MeshInstance3D, place: Rect2) -> void:
	node.position = before_eye(place.get_center())

static func before_eye(at: Vector2) -> Vector3:
	var aside := at - TableCamera.SCREEN / 2
	return Vector3(aside.x, -aside.y, 0)

## Must follow every change of the zoom.
func fit(cell: float) -> void:
	transform = Transform3D(Basis.from_scale(Vector3(1, 1, 1) / cell), Vector3(0, 0, -DISTANCE))

## Must be called once in every frame in which the controls are seen.
func present(drawers: Drawers, hands: Hands, shelf: Rect2) -> void:
	var colors := range(_engines.size()).map(hands.next_color)
	var away := toys.keys().filter(hands.is_out)
	var drawn := [drawers.picked, colors, away, shelf.size]
	if drawn != _drawn_for:
		_drawn_for = drawn
		_draw_again(drawers.picked, colors, away, shelf.size)
	var shown := [shelf, drawers.open.map(func(it): return [it.side, it.number, it.rail, it.out, it.closes])]
	if shown != _shown_for:
		_shown_for = shown
		_show(drawers, shelf)

func _draw_again(picked: String, colors: Array, away: Array, shelf: Vector2) -> void:
	for name in _picks:
		_picks[name].visible = name == picked
	for toy in toys:
		toys[toy].material_override = _pale if toy in away else _wood
	for engine in _engines.size():
		var like := Hands.new_train(engine)
		for car in _engines[engine].size():
			_engines[engine][car].mesh = _car_mesh.call(like, car, maxi(0, colors[engine]))
			_engines[engine][car].material_override = _wood if colors[engine] >= 0 else _pale
	for part in _shelf.get_children():
		part.free()
	add_box(_shelf, Rect2(_on_sheet.shelf.position, shelf), RACK_RIM, RIM, _wood)
	_on_sheet.shelf.size = shelf
	_give(_shelf_picture, "shelf")
	_edge.visible = picked != ""
	if picked:
		_edge.mesh = _frame_around(Drawers.TOOLS[picked].edge)
	refresh()

func refresh() -> void:
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

static func _frame_around(color: Color) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in EDGE.size() - 1:
		made.set_color(color if EDGE[band][1] == null else EDGE[band][1])
		var screen := Rect2(Vector2.ZERO, TableCamera.SCREEN)
		var outer := _corners(screen.grow(-EDGE[band][0]))
		var inner := _corners(screen.grow(-EDGE[band + 1][0]))
		for i in 4:
			for corner in [outer[i], outer[(i + 1) % 4], inner[i], inner[i], outer[(i + 1) % 4], inner[(i + 1) % 4]]:
				made.add_vertex(before_eye(corner))
	return made.commit()

static func _corners(rect: Rect2) -> Array:
	return [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]

func _show(drawers: Drawers, shelf: Rect2) -> void:
	_put(_shelf_picture, shelf)
	for side in Drawers.SIDES:
		_put(_racks[side], Drawers.rack(side))
		for number in Drawers.DRAWERS.size():
			var is_open: bool = drawers.open.any(func(it): return it.side == side and it.number == number and not it.closes)
			var place := Drawers.front(side, number).grow_individual(0, 0, 0, -FRONTS_APART)
			if is_open:
				place.position.x += FRONT_OUT if side == 0 else -FRONT_OUT
			_put(_fronts[side][number], place)
			_fronts[side][number].material_override.set_shader_parameter("frame", Color(FRAME, float(is_open)))
	for i in _pulled.size():
		_pulled[i].visible = i < drawers.open.size()
		if _pulled[i].visible:
			var it: Dictionary = drawers.open[i]
			_give(_pulled[i], "drawer %d" % it.number)
			_put(_pulled[i], Drawers.place_now(it))
			_pulled[i].material_override.render_priority = 0 if it.closes else 1

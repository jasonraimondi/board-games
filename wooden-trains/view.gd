extends Node3D

## Draws the table from the state of the game. It decides nothing.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const FLAT := 1
const STANDING := 2
const PICTURE := 4
const SUN := Vector3(0.55, -1, -0.4)
const LIFTED := 0.4
const PIECES := 176
## Each setting keeps the savings of the ones before it.
const SETTINGS := ["Everything on", "Less smoothing", "Small shadow map", "Painted shadows", "Flat parts as picture"]

var camera := TableCamera.new()
var sun := DirectionalLight3D.new()
var setting := 0
var _painted := Shapes.painted()
var _pale := Shapes.pale()
var _track := {}
var _preview := {}
var _trees: MultiMeshInstance3D
var _tree_blobs: MultiMeshInstance3D
var _car_blobs: MultiMeshInstance3D
var _cars: Array[MeshInstance3D] = []
var _car_count := 0
var _car_meshes := {}
var _boxes: Array[MeshInstance3D] = []
var _box_places: Array[Vector2] = []
var _shown := []
var _picture := SubViewport.new()

func _ready() -> void:
	add_child(camera)
	camera.make_current()
	_light()
	_ground()
	for kind in Kinds.ALL:
		var mesh := Shapes.track(kind)
		_track[kind] = _many(mesh, _painted, PIECES, FLAT)
		_preview[kind] = _many(mesh, _pale, PIECES, STANDING)
		_preview[kind].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trees = _many(Shapes.tree(), _painted, 40, STANDING)
	_tree_blobs = _blobs(40, FLAT)
	_car_blobs = _blobs(24, STANDING)
	_picture_of_flat_parts()
	use(0)

func _light() -> void:
	sun.look_at_from_position(Vector3.ZERO, SUN)
	sun.light_color = Color("fff1dc")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = camera.far
	sun.shadow_opacity = 0.75
	add_child(sun)
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = Color("5a6c5b")
	around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.environment.ambient_light_color = Color("cfd8e6")
	around.environment.ambient_light_energy = 0.45
	add_child(around)

func _ground() -> void:
	var field := Vector2(Kinds.SIZE)
	_flat(Shapes.box(Vector3(26, 0.01, 18), Color("5a6c5b")), Vector3(field.x / 2, -0.03, field.y / 2))
	_flat(Shapes.box(Vector3(field.x, 0.01, field.y), Color("7f9a78")), Vector3(field.x / 2, -0.01, field.y / 2))

func _flat(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _painted
	node.position = at
	node.layers = FLAT
	add_child(node)
	return node

func _many(mesh: Mesh, material: Material, most: int, layer: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = most
	node.multimesh.visible_instance_count = 0
	node.multimesh.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(24, 3, 20))
	node.material_override = material
	node.layers = layer
	add_child(node)
	return node

func _blobs(most: int, layer: int) -> MultiMeshInstance3D:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1, 0.5)
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0, 0, 0, 0.55))
	fade.gradient.set_color(1, Color(0, 0, 0, 0))
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = fade
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE
	var node := _many(flat, material, most, layer)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _picture_of_flat_parts() -> void:
	_picture.size = Vector2i(TableCamera.SCREEN)
	_picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_picture.msaa_3d = Viewport.MSAA_2X
	add_child(_picture)
	var eye := TableCamera.new()
	eye.cull_mask = FLAT
	_picture.add_child(eye)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _picture.get_texture()
	var backdrop := MeshInstance3D.new()
	backdrop.mesh = QuadMesh.new()
	backdrop.mesh.size = TableCamera.SCREEN / TableCamera.CELL
	backdrop.material_override = material
	backdrop.position.z = 0.5 - camera.far
	backdrop.layers = PICTURE
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(backdrop)

func use(new_setting: int) -> void:
	setting = new_setting
	get_viewport().msaa_3d = Viewport.MSAA_4X if setting < 1 else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(2048 if setting < 2 else 1024, true)
	sun.shadow_enabled = setting < 3
	# The Compatibility renderer adds a light with shadows in a pass of its own, which comes out brighter.
	sun.light_energy = 0.5 if sun.shadow_enabled else 1.3
	_tree_blobs.visible = setting >= 3
	_car_blobs.visible = setting >= 3
	camera.cull_mask = FLAT | STANDING if setting < 4 else STANDING | PICTURE
	_refresh_picture()

func _refresh_picture() -> void:
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE if setting >= 4 else SubViewport.UPDATE_DISABLED

func add_boxes(on_screen: Array[Rect2]) -> void:
	for place in on_screen:
		var middle := TableCamera.screen_to_ground(place.get_center())
		var size := TableCamera.screen_to_ground(place.end) - TableCamera.screen_to_ground(place.position)
		_box_places.append(middle)
		_boxes.append(_flat(Shapes.box(Vector3(size.x, 0.12, size.y), Shapes.GROOVE), Vector3(middle.x, -0.02, middle.y)))
		_boxes.append(_flat(Shapes.box(Vector3(size.x - 0.12, 0.01, size.y - 0.12), Color("7c5429")), Vector3(middle.x, 0.1, middle.y)))

func set_trees(places: Array) -> void:
	_trees.multimesh.visible_instance_count = places.size()
	_tree_blobs.multimesh.visible_instance_count = places.size()
	for i in places.size():
		_trees.multimesh.set_instance_transform(i, _pose(Transform2D(0, places[i])))
		_tree_blobs.multimesh.set_instance_transform(i, _blob_pose(Transform2D(0, places[i]), Vector2(0.75, 0.75), 0.105))
	_refresh_picture()

func present(hands: Hands, with_boxes := true) -> void:
	_show_track(hands)
	_car_count = 0
	for i in hands.trains.all.size():
		_show_train(hands.trains.cars(hands.trains.all[i]), i, 0.0, _painted)
	for finger in hands.carried:
		var at: Vector2 = hands.carried[finger]
		_show_train(_lone_train(at), 0, LIFTED, _painted)
		var landing := hands.trains.landing(at)
		if landing:
			_show_train(hands.trains.cars(landing), 0, 0.0, _pale)
	if with_boxes and hands.has_train_in_box():
		for place in _box_places:
			_show_train(_lone_train(place), 0, 0.05, _painted)
	for box in _boxes:
		box.visible = with_boxes
	for i in range(_car_count, _cars.size()):
		_cars[i].visible = false
	_car_blobs.multimesh.visible_instance_count = _car_count

func _show_track(hands: Hands) -> void:
	var leaving := {}
	var coming := []
	for stroke in hands.strokes.values():
		var plan: Dictionary = stroke.plan()
		if plan:
			for id in plan.take:
				leaving[id] = true
			coming.append_array(plan.put)
	var now := [hands.layout.get_instance_id(), hands.layout.version, leaving, coming]
	if now == _shown:
		return
	_shown = now
	var lying := []
	for id in hands.layout.pieces:
		if not leaving.has(id):
			var piece: Dictionary = hands.layout.pieces[id]
			lying.append([piece.kind, piece.cell, piece.turn])
	_fill(_track, lying)
	_fill(_preview, coming)
	_refresh_picture()

func _fill(kinds: Dictionary, pieces: Array) -> void:
	for kind in kinds:
		var many: MultiMesh = kinds[kind].multimesh
		var count := 0
		for piece in pieces:
			if piece[0] == kind and count < many.instance_count:
				many.set_instance_transform(count, _pose(Transform2D(piece[2] * PI / 2, Vector2(piece[1]) + Vector2(0.5, 0.5))))
				count += 1
		many.visible_instance_count = count

static func _lone_train(middle: Vector2) -> Array[Transform2D]:
	var cars: Array[Transform2D] = []
	for place in Trains.CARS:
		cars.append(Transform2D(PI / 2, middle + Vector2(0, Trains.LENGTH / 2 - place)))
	return cars

func _show_train(cars: Array[Transform2D], color: int, height: float, material: Material) -> void:
	for i in cars.size():
		if _car_count == _cars.size():
			var made := MeshInstance3D.new()
			made.layers = STANDING
			add_child(made)
			_cars.append(made)
		var node := _cars[_car_count]
		node.visible = true
		node.mesh = _car_mesh(i, color)
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if material == _pale else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.transform = _pose(cars[i], height)
		_car_blobs.multimesh.set_instance_transform(_car_count, _blob_pose(cars[i], Vector2(1.15, 0.7), 0.11))
		_car_count += 1

func _car_mesh(car: int, color: int) -> ArrayMesh:
	var key := Vector2i(car, color if car == 0 else 0)
	if not _car_meshes.has(key):
		_car_meshes[key] = Shapes.engine(Shapes.TRAIN_COLORS[color]) if car == 0 else Shapes.wagon(Shapes.WAGONS[car - 1])
	return _car_meshes[key]

static func _pose(at: Transform2D, height := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -at.get_rotation()), Vector3(at.origin.x, height, at.origin.y))

static func _blob_pose(at: Transform2D, size: Vector2, height: float) -> Transform3D:
	var pose := _pose(at, height)
	pose.origin += Vector3(0.1, 0, -0.07)
	pose.basis = pose.basis.scaled_local(Vector3(size.x, 1, size.y))
	return pose

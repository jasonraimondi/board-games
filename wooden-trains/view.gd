extends Node3D

## Draws the table from the state of the game. It decides nothing.

const Bins := preload("res://bins.gd")
const BirdsView := preload("res://birds_view.gd")
const Cabinet := preload("res://cabinet.gd")
const Drawers := preload("res://drawers.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Heart := preload("res://heart.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Motion := preload("res://motion.gd")
const Night := preload("res://night.gd")
const Paint := preload("res://paint.gd")
const Rails := preload("res://rails.gd")
const RailsView := preload("res://rails_view.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
## In a coach only the head of a person is seen, at the window on the side toward the eye, this much smaller than the model.
const RIDER_SIZE := 0.5
const RIDER_PLACES := {Stock.COACH: Vector3(0.085, 0.42, 0.18), Stock.SALON: Vector3(0, 0.42, 0.175), Stock.BULLET_COACH: Vector3(0.085, 0.42, 0.18),
	Stock.ELECTRIC_COACH: Vector3(0.085, 0.42, 0.18)}
enum {WHOLE, HEAD, SEATED}
## The shapes of the two cars of the rescue train, from its engine.
const RESCUE_CARS := ["rescue_engine", "rescue_wagon"]
const OPEN := 1
const FLAT := 1
const STANDING := Cabinet.LAYER
const PICTURE := 4
## Pixels of the picture of a saved table. It is cut off below the part of the screen in which a whole layout is shown, so nothing is missing.
const SMALL := Vector2i(480, 270)
const SMALL_HEIGHT := 236
static var RAISED := ["castle", "bridge", "long_bridge", "end_stop", "tunnel", "road", "station", "crane", "shed", "wash", "chimes", "tree", "house"] + Scenery.ALL.keys()
## Of these only the part that stands still is drawn as a piece of the table.
const MOVING_PARTS := ["windmill", "crane", "wash", "chimes", "carousel"]
## Shapes that are no kind of their own: two straights that cross, and switches that are set to another way than their first.
const OTHER_SHAPES := ["crossing", "switch_right 1", "switch_left 1", "switch_y 1", "switch_three 1", "switch_three 2", "turntable 1", "drawbridge 1", "gate 1"]
## The shapes of a road that turns or ends, and a level crossing.
static var ROAD_SHAPES := Shapes.STREETS.keys().slice(1) + ["level"]
static var FENCE_SHAPES := Shapes.FENCES.keys().slice(1)
## What lies on water, or between it and what goes over it.
static var OVER_WATER := ["waves", "railing"] + Kinds.ALL.keys().filter(func(kind): return Kinds.paths[kind] and not _spans_water(kind)).map(func(kind): return "planks " + kind)
## A turntable, a drawbridge and a gate on the table are drawn as these, and the rails from a fence to a wall.
const PARTS := ["tray", "deck", "banks", "banks 1", "leaf", "arm", "gate_posts", "fence_link"]
## So long that it is pressed together above a bin, or its shape could not be seen.
const PRESSED := {"bridge": Vector3(0.4, 1, 1), "long_bridge": Vector3(0.34, 1, 1)}
const LIFTED := 0.4
const BRIDGE_ANGLE := deg_to_rad(74)
## These have lamps that blink while they are closed.
const CROSSINGS := ["road", "level"]
## The rails of a fence go so far into a wall, so that no gap is seen.
const INTO_WALL := 0.02
## In cells, so that the wagons of a train do not rock in step.
const WAGONS_APART := 0.6
## How far a toy that walks leans with each step, and how high it hops.
const SWING := 0.1
const SWING_HOP := 0.05
## In cells from the eye: right behind the racks, so that no tower of the castle sticks out through a bin.
const BINS_FROM_EYE := Cabinet.DISTANCE + 0.01
## A piece in the hand is drawn this much larger, and so is its shadow.
const LIFTED_SIZE := 1.12
## The erasers slant toward the middle of the table. In a hand they are smaller, so that a piece is seen on both sides of them.
const ERASER_TURN := 0.58
const ERASER_AT_REST := 0.85
const ERASER_IN_HAND := 0.7
## From the middle of the place of a bin to the middle of its bucket, in cells of the first zoom.
const BUCKET := Vector3(-0.22, 0.1, 0.18)
## Above the opening of the bucket hangs what would fall into it, this large. A small toy is drawn at most this much larger than its model.
const ABOVE_BUCKET := 0.6
const BUCKET_ROOM := 0.72
const BUCKET_LARGER := 1.5
## Corn is yellow for all animals, and its grains are larger than in nature, so that they are seen. The hearts over the animals have this
## part of the size of that over the shepherd.
const CORN := Color("ffc21f")
const GRAIN_RADIUS := 0.055
const SMALL_HEART := 0.55

## By kind, where its lamps shine: each with its place from the middle of the first cell and its height, in cells, the radius of its light and
## its strength.
const LAMPS := {
	"castle": [[Vector2(2, -0.9), 0.0, 1.9, 0.5], [Vector2(2, -2), 1.3, 1.9, 0.75], [Vector2(0, -2), 1.8, 1.0, 0.6], [Vector2(1.6, 0.2), 0.0, 1.2, 0.5]],
	"house": [[Vector2(0, 0.6), 0.0, 1.5, 0.85]],
	"barn": [[Vector2(0, 0.7), 0.0, 1.3, 0.7]],
	"station": [[Vector2(0.2, -0.2), 0.0, 1.5, 0.8], [Vector2(1.8, -0.2), 0.0, 1.5, 0.8]],
	"crane": [[Vector2(1, -0.2), 0.0, 1.9, 0.8], [Vector2(1, -1), 1.2, 0.7, 0.5]],
	"shed": [[Vector2(-0.6, 0), 0.0, 0.9, 0.7], [Vector2(2.6, 0), 0.0, 0.9, 0.7], [Vector2(1, 0.6), 0.2, 1.4, 0.6]],
	"wash": [[Vector2(-0.3, 0), 0.0, 0.9, 0.6], [Vector2(2.3, 0), 0.0, 0.9, 0.6], [Vector2(1, 0), 0.6, 1.2, 0.6]],
	"windmill": [[Vector2(0, 0.5), 0.0, 1.0, 0.7]],
	"tunnel": [[Vector2(-0.6, 0), 0.0, 0.8, 0.6], [Vector2(1.6, 0), 0.0, 0.8, 0.6]],
	"end_stop": [[Vector2(0.2, 0), 0.3, 0.6, 0.6]],
	"road": [[Vector2(0, 0), 0.0, 0.9, 0.5]],
	"drawbridge": [[Vector2(1, 0), 0.0, 1.3, 0.5]],
	"turntable": [[Vector2(1, 0), 0.0, 1.6, 0.4]],
}
## On an engine, and how far and how wide its light shines.
const HEADLIGHT := Vector3(0.44, 0.33, 0)
const BEAM := Vector2(3.4, 1.15)
const HAND_LIGHT := 2.0
## The first frame draws the night once, too pale to see. The first time takes long, and that frame is long anyway.
const TRIED_AT := 0.001
## Pixels.
const FINGER_LIGHT := 190.0

var camera := TableCamera.new()
var night := Night.new()
## By the node of a toy, the node of what shines on it. Filled at the first dusk.
var _glows := {}
## The nodes of toys that were not yet searched for glass.
var _unsearched := []
var _shining := ShaderMaterial.new()
var _headlights: MultiMeshInstance3D
var _heart_light := MeshInstance3D.new()
var _was_tried := false
var sun: DirectionalLight3D
## 0 to 4. Each keeps the savings of the ones before it.
var setting := 0
## Holds still, in a hand and in a drawer. The other two have the clock.
var _painted := Shapes.wood()
var _alive := Shapes.wood()
var _lying := Shapes.wood(true)
var _smoky := ShaderMaterial.new()
var _pale := Shapes.pale()
var _track := {}
var _preview := {}
var _outline := {}
var _held := {}
var _marks: MultiMeshInstance3D
var _trees: MultiMeshInstance3D
var _tree_blobs: MultiMeshInstance3D
var _car_blobs: MultiMeshInstance3D
## By its key in _car_meshes, all cars of a kind on the floor and the track. Those elsewhere are the nodes below.
var _rolling := {}
var _cars: Array[MeshInstance3D] = []
var _car_count := 0
## The poses of all cars in this frame.
var _cars_shown: Array[Transform3D] = []
var _car_meshes := {}
## By kind, what rides on flat wagons, the heads of those in a coach, and those who sit on an open wagon.
var _loads := {}
var _riders := {}
var _seated := {}
## Of the open wagons that have one open. Their other cars are in _rolling with the shade OPEN.
var _doors: MultiMeshInstance3D
var _doors_shown := []
var _ground: MeshInstance3D
## The racks, drawers and shelf, which stay where they are on the screen.
var _cabinet: Cabinet
## What fingers hold above these.
var _above: Array[MeshInstance3D] = []
var _above_count := 0
var _covers: Array[Rect2] = []
var _erasers: Array[MeshInstance3D] = []
## Apart from the cabinet, since the bins also come while that is hidden.
var _bin_tray := Node3D.new()
var _bins: Array[Node3D] = []
## The bright floor of each bin while a toy is above it.
var _bin_lights: Array[MeshInstance3D] = []
var _in_bins: Array[MeshInstance3D] = []
var _shown := []
## By shape, the poses of the pieces that were drawn last, without animals and cars on roads.
var _lying_shown := {}
## By kind, the poses of the animals and people that were drawn last.
var _walkers_shown := {}
## By kind, the cars on roads.
var _drivers := {}
var _drivers_shown := {}
## By kind, the boats on water.
var _boats := {}
var _boats_shown := {}
var _wakes: MultiMeshInstance3D
## By cell of a low bridge over water, what of _track lies there, each as [shape, number, pose], and how far each was open that was
## drawn last. An open one is moved there, so that the rest of the table need not be drawn again.
var _bridges := {}
var _lifts_shown := {}
## By id of a gate, where it stands, and how far each was open when its leaves were drawn last.
var _gates := {}
var _gates_shown := {}
var _leaves_shown := []
var _leaves: MultiMeshInstance3D
var _sails: MultiMeshInstance3D
## By id, the poses of the windmills on the table.
var _mills := {}
## By id, the poses of the cranes, sheds, washes and musical tracks on the table.
var _buildings := {}
var _rails_view: RailsView
var _birds_view: BirdsView
## The poses of all sails, on the table and in a hand, that were drawn last.
var _sails_shown := []
## By shape of a level crossing, the ids of those that are drawn, and the ids of all that were closed when they were drawn last.
var _crossings := {}
var _closed := []
var _heart := Heart.new()
var _small_hearts: MultiMeshInstance3D
var _grains: MultiMeshInstance3D
var _smoke: MultiMeshInstance3D
var _smoke_of: Motion
var _puffs_shown := 0
var _picture := SubViewport.new()
var _picture_eye := TableCamera.new()
var _backdrop := MeshInstance3D.new()
var _seen_from := []
var _small: SubViewport
var _small_eye: TableCamera

func _ready() -> void:
	add_child(camera)
	camera.make_current()
	sun = Shapes.light(self)
	# A camera that does not see the layer of a light draws without it.
	sun.layers = FLAT | STANDING
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	_ground = _flat(floor_mesh)
	_ground.material_override = Shapes.floorboards()
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	add_child(_bin_tray)
	for kind in Kinds.ALL.keys() + OTHER_SHAPES + ROAD_SHAPES + FENCE_SHAPES:
		var mesh := Shapes.piece(kind)
		var is_line: bool = kind in Kinds.LINES or kind.begins_with("street")
		# The grain comes from the place, so it would run over a toy that walks.
		_track[kind] = _many(_still_part(kind) if kind in MOVING_PARTS else mesh, _alive if kind in Scenery.WALKERS else _lying, 256 if is_line else 16, STANDING if kind in RAISED + ["level"] + FENCE_SHAPES else FLAT, kind in Scenery.WALKERS or kind in CROSSINGS)
		if kind != "crossing":
			_preview[kind] = _many(mesh, _pale, 16, STANDING)
			_preview[kind].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind in Kinds.ALL:
			_outline[kind] = _many(Shapes.outline(kind) if Kinds.ALL[kind].has("length") else Shapes.frame(kind), _pale, 16, STANDING)
			_outline[kind].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind != "crossing":
			_held[kind] = _many(mesh if kind in ["crane", "wash", "chimes", "carousel"] else _track[kind].multimesh.mesh, _painted, 16, STANDING)
	for shape in Shapes.water_shapes():
		_track[shape] = _many(Shapes.piece(shape), _alive, 16, FLAT)
		_track[shape].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_preview[shape] = _many(_track[shape].multimesh.mesh, _pale, 16, STANDING)
		_preview[shape].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for shape in OVER_WATER:
		_track[shape] = _many(Shapes.piece(shape), _alive if shape == "waves" else _lying, 16, FLAT)
	for part in PARTS:
		_track[part] = _many(Shapes.piece(part), _lying, 16, STANDING)
	for kind in Stock.LOADS:
		_loads[kind] = _many(_track[kind].multimesh.mesh, _alive, 16, STANDING, true)
	for kind in Scenery.PEOPLE:
		_riders[kind] = _many(Shapes.head(kind), _alive, 16, STANDING, true)
		_seated[kind] = _many(Shapes.seated(kind), _alive, 16, STANDING, true)
	for kind in Scenery.DRIVERS:
		_drivers[kind] = _many(_track[kind].multimesh.mesh, _alive, 16, STANDING, true)
	for kind in Scenery.BOATS:
		_boats[kind] = _many(_track[kind].multimesh.mesh, _alive, 16, STANDING)
	_leaves = _many(Shapes.piece("gate_leaf"), _lying, 16, STANDING)
	_wakes = _many(Shapes.wake(), _alive, 16, STANDING)
	_wakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sails = _many(Shapes.piece("sails"), _painted, 16, STANDING)
	_rails_view = RailsView.new(func(mesh, material): return _many(mesh, material, 16, STANDING))
	_birds_view = BirdsView.new(func(mesh): return _many(mesh, _painted, 16, STANDING))
	_smoky.shader = preload("res://smoke.gdshader")
	_smoke = _many(QuadMesh.new(), _smoky, Motion.PUFFS, STANDING)
	_smoke.multimesh.mesh.size = Vector2(2, 2)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_small_hearts = _many(_heart.mesh, _heart.material_override, 16, STANDING)
	_grains = _many(_grain(), null, 32, STANDING)
	_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart.layers = STANDING
	add_child(_heart)
	var plain := Shapes.painted()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marks = _many(Shapes.mark(), plain, 32, STANDING)
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Made now, because the first train of a kind and color must not cost a frame.
	for kind in Stock.NAMES.size():
		for shade in Stock.shades(kind):
			var colors := Shapes.TRAIN_COLORS.slice(0, 1) if Stock.has_own_color(kind) else Shapes.TRAIN_COLORS
			var made := Stock.meshes(kind, colors.map(Stock.in_shade.bind(shade)))
			for color in made.size():
				var key := Vector3i(kind, color, shade)
				_car_meshes[key] = made[color]
				_rolling[key] = _many(made[color], _alive, 16, STANDING, true)
	var open := Vector3i(Stock.OPEN_WAGON, 0, OPEN)
	_car_meshes[open] = Stock.without_doors()
	_rolling[open] = _many(_car_meshes[open], _alive, 16, STANDING, true)
	for name in RESCUE_CARS:
		_rolling[name] = _many(Rails.piece(name), _alive, 16, STANDING, true)
	_doors = _many(Stock.door(), _alive, 16, STANDING)
	_trees = _many(Shapes.tree(), _lying, 40, STANDING)
	_tree_blobs = _blobs(40, FLAT)
	# Eight trains in the air, each with its landing place, are the most.
	_car_blobs = _blobs(Trains.MOST * 2 * Trains.CARS.size(), STANDING)
	_picture_of_flat_parts()
	_add_cabinet()
	_add_bins()
	_add_lights()
	use(0)

static func _still_part(kind: String) -> Mesh:
	return Shapes.piece({"windmill": "tower", "carousel": "carousel_base"}[kind]) if kind in ["windmill", "carousel"] else Rails.piece({"crane": "crane_base", "wash": "wash_frame", "chimes": "chimes_frame"}[kind])

func _flat(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _painted
	node.layers = FLAT
	return node

func _many(mesh: Mesh, material: Material, most: int, layer: int, has_extra := false) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = has_extra
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = most
	node.multimesh.visible_instance_count = 0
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

func _add_lights() -> void:
	camera.add_child(night)
	_shining.shader = preload("res://glow.gdshader")
	_unsearched = _held.values() + _track.values() + _rolling.values() + _drivers.values() + _boats.values() + _rails_view.shapes.values() + [_small_hearts]
	var ball := Shapes.new()
	ball._ball(Vector3.ZERO, 0.055, Color("fff3c4"), Shapes.STILL, 8)
	_headlights = _glow_of(ball._finish())
	_heart_light.mesh = _heart.mesh
	_heart_light.material_override = _shining
	_heart_light.layers = Night.LAYER
	_heart_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heart_light.visible = false
	_heart.add_child(_heart_light)

func _glow_of(mesh: Mesh) -> MultiMeshInstance3D:
	var node := _many(mesh, _shining, 16, Night.LAYER)
	node.multimesh.custom_aabb = _ground_seen()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	return node

## Searches the next toy for glass. All at once would be a long frame, and at the start of the dusk nobody sees which window shines first.
func find_glass() -> bool:
	if _unsearched.is_empty():
		return false
	var many: MultiMeshInstance3D = _unsearched.pop_back()
	var mesh: ArrayMesh = many.multimesh.mesh if many == _small_hearts or many == _rails_view.shapes.shed_moon else Shapes.glow(many.multimesh.mesh)
	if mesh:
		_glows[many] = _glow_of(mesh)
		_set_poses({0: _glows[many]}, {0: range(many.multimesh.visible_instance_count).map(many.multimesh.get_instance_transform)})
	return true

## From 0 by day to 1 at night. Must be called after present(). `fingers` are places on the screen.
func show_night(level: float, hands: Hands, fingers := []) -> void:
	if not _was_tried:
		_was_tried = true
		night.present(TRIED_AT, [[Vector2.ZERO, Vector2.ONE, 0.0, 1.0, true]], camera.cell)
		_set_poses({"headlight": _headlights}, {"headlight": [Transform3D(Basis.IDENTITY, _ground.position)]})
		_shining.set_shader_parameter("night", TRIED_AT)
		return
	if level == 0 and not night.visible:
		return
	if level > 0:
		find_glass()
	night.present(level, _lamps(hands, fingers), camera.cell)
	_shining.set_shader_parameter("night", level)
	for many in _glows:
		_glows[many].visible = many.visible and level > 0
	_heart_light.visible = level > 0
	_headlights.visible = level > 0 and _headlights.multimesh.visible_instance_count > 0

## As Night.Map has them. Also puts the headlights onto the engines.
func _lamps(hands: Hands, fingers: Array) -> Array:
	var found := []
	var flat := Vector2(1, cos(TableCamera.TILT)) * camera.cell
	var add := func(at: Vector2, up: float, wide: float, strength: float) -> void:
		found.append([camera.ground_to_screen(at, up), flat * wide, 0.0, strength, false])
	for piece in hands.layout.pieces.values():
		for lamp in LAMPS.get(piece.kind, []):
			var middle: Vector2 = Vector2(piece.cell) + _origin(piece.kind, piece.turn)
			add.call(middle + lamp[0].rotated(piece.turn * PI / 2), lamp[1], lamp[2], lamp[3])
	# The shepherd is black, and could not be found on the dark floor.
	var shepherd := hands.layout.find("shepherd")
	if shepherd:
		add.call(hands.layout.walkers[shepherd].at, 0.1, 0.8, 0.5)
	var rows := [[hands.rescue.cars, hands.rescue.heights]] if hands.rescue.cars else []
	for train in hands.trains.all + hands.trains.loose:
		if train.tumbles == 0 and not hands.rescue.in_air(train):
			rows.append([hands.trains.cars(train), hands.trains.heights(train)])
	var fronts := []
	for row in rows:
		var cars: Array[Transform2D] = row[0]
		var heights: Array[Vector2] = row[1]
		for i in cars.size():
			add.call(cars[i].origin, heights[i].x + 0.2, 0.95 if i else 1.1, 0.34)
		var front: Vector2 = cars[0] * Vector2(HEADLIGHT.x, 0)
		var up: float = heights[0].x + HEADLIGHT.y
		var from := camera.ground_to_screen(front, up)
		var ahead := camera.ground_to_screen(front + cars[0].x * BEAM.x, up * 0.6) - from
		found.append([from, Vector2(ahead.length(), BEAM.y * camera.cell), ahead.angle(), 0.95, true])
		fronts.append(Transform3D(Basis.IDENTITY, Vector3(front.x, up, front.y)))
	for it in hands.held.values() + hands.carried.values():
		add.call(it.at, 0.4, HAND_LIGHT, 0.8)
	for at in fingers:
		found.append([at, Vector2.ONE * FINGER_LIGHT, 0.0, 0.6, false])
	_set_poses({"headlight": _headlights}, {"headlight": fronts})
	return found

func _picture_of_flat_parts() -> void:
	_picture.size = Vector2i(TableCamera.SCREEN)
	_picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_picture.msaa_3d = Viewport.MSAA_2X
	add_child(_picture)
	_picture_eye.cull_mask = FLAT
	_picture.add_child(_picture_eye)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _picture.get_texture()
	_backdrop.mesh = QuadMesh.new()
	_backdrop.material_override = material
	_backdrop.layers = PICTURE
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_backdrop)

func use(new_setting: int) -> void:
	setting = new_setting
	get_viewport().msaa_3d = Viewport.MSAA_4X if setting < 1 else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(2048 if setting < 2 else 1024, true)
	sun.shadow_enabled = setting < 3
	# The Compatibility renderer adds a light with shadows in a pass of its own, which comes out brighter.
	sun.light_energy = Shapes.LIGHT if sun.shadow_enabled else 1.3
	_tree_blobs.visible = setting >= 3
	_car_blobs.visible = setting >= 3
	camera.cull_mask = (FLAT | STANDING if setting < 4 else STANDING | PICTURE) | Night.LAYER
	_refresh_picture()

func _refresh_picture() -> void:
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE if setting >= 4 else SubViewport.UPDATE_DISABLED

func _add_cabinet() -> void:
	_cabinet = Cabinet.new(func(kind): return _preview[kind].multimesh.mesh, func(train, car, color): return _car_meshes[_car_key(train, car, color)])
	camera.add_child(_cabinet)
	for side in Eraser.PLACES.size():
		var eraser := _flat(Shapes.eraser())
		eraser.layers = STANDING
		eraser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eraser)
		_erasers.append(eraser)

func _add_bins() -> void:
	for place in Bins.PLACES:
		var bin := Node3D.new()
		bin.position = -Cabinet.on_floor(TableCamera.SCREEN / 2)
		_bin_tray.add_child(bin)
		_bins.append(bin)
		Cabinet.add_box(bin, place, Cabinet.RACK_RIM, Cabinet.RIM, _painted)
		_bin_lights.append(Cabinet.add_plate(bin, place.grow(-Cabinet.RACK_RIM), Paint.PICKED, Cabinet.FLOOR_HEIGHT + 0.01, _painted))
		Cabinet.add_mesh(bin, Shapes.bin(), _painted).position = Cabinet.on_floor(place.get_center()) + BUCKET
		_in_bins.append(Cabinet.add_mesh(bin, null, _painted))
		for node in bin.get_children():
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A toy above a bin is drawn in it, and not at the finger.
func show_bins(shown: Array, hands: Hands) -> void:
	for bin in _bins.size():
		_bins[bin].visible = bin in shown
		_bin_lights[bin].visible = bin in hands.over_bin.values()
		_in_bins[bin].visible = _bin_lights[bin].visible
	for finger in hands.over_bin:
		var bin: int = hands.over_bin[finger]
		if hands.held.has(finger):
			var piece: Dictionary = hands.held[finger].piece
			_put_in_bin(bin, _preview[_shape_of(piece)].multimesh.mesh, Sizes.of(piece.kind) * PRESSED.get(piece.kind, Vector3.ONE), piece.turn)
		elif hands.carried.has(finger):
			# Of a long train, all cars would be too small to see.
			var it: Dictionary = hands.carried[finger]
			_put_in_bin(bin, _car_meshes[_car_key(it.get("train", it.get("new")), 0, it.color)], Vector3.ONE, 0)

func _put_in_bin(bin: int, mesh: Mesh, size: Vector3, turn: int) -> void:
	var bounds := mesh.get_aabb()
	var room := bounds.size * size
	size *= minf(BUCKET_LARGER, BUCKET_ROOM / room[room.max_axis_index()])
	var turned := Basis(Vector3.UP, -turn * PI / 2) * Basis.from_scale(size)
	_in_bins[bin].mesh = mesh
	_in_bins[bin].transform = Transform3D(turned, Cabinet.on_floor(Bins.PLACES[bin].get_center()) + BUCKET + Vector3(0, ABOVE_BUCKET, 0) - turned * bounds.get_center())

func show_erasers(eraser: Eraser) -> void:
	for side in _erasers.size():
		var is_out := eraser.is_in_hand(side)
		var turn := Basis(Vector3.UP, [ERASER_TURN, PI - ERASER_TURN][side])
		_erasers[side].transform = before_eye(eraser.middle(side), turn.scaled(Vector3.ONE * camera.zoomed_out() * (ERASER_IN_HAND if is_out else ERASER_AT_REST)))

## Stands so near to the eye that its middle is seen here on the screen, above the controls.
func before_eye(at: Vector2, pose := Basis.IDENTITY) -> Transform3D:
	var place := Cabinet.before_eye(at) / camera.cell
	return Transform3D(pose, camera.position + camera.basis * (place + Vector3(0, 0, -Cabinet.IN_HAND)))

## Board can lose pictures while another app is in front.
func refresh() -> void:
	_cabinet.refresh()
	_refresh_picture()

func show_controls(drawers: Drawers, hands: Hands, shelf: Rect2) -> void:
	_covers = drawers.covers()
	_cabinet.present(drawers, hands, shelf)

func _follow_camera() -> void:
	var now := [camera.middle, camera.cell]
	if now == _seen_from:
		return
	_seen_from = now
	var middle := Vector3(camera.middle.x, 0, camera.middle.y)
	var out := camera.zoomed_out()
	_ground.position = middle - Vector3(0, 0.01, 0)
	_cabinet.fit(camera.cell)
	_bin_tray.transform = Transform3D(Basis.from_scale(Vector3.ONE * out), camera.position - camera.basis.z * BINS_FROM_EYE)
	sun.directional_shadow_max_distance = camera.far
	var seen := _ground_seen()
	for many in _track.values() + _preview.values() + _outline.values() + _held.values() + _rolling.values() + _loads.values() + _riders.values() + _seated.values() + _drivers.values() + _boats.values() + _rails_view.shapes.values() + _birds_view.shapes.values() + [_doors, _wakes, _leaves, _sails, _smoke, _marks, _trees, _tree_blobs, _car_blobs, _headlights] + _glows.values():
		many.multimesh.custom_aabb = seen
	_backdrop.mesh.size = TableCamera.SCREEN / camera.cell
	_backdrop.position.z = 0.5 - camera.far
	_picture_eye.look_at_floor(camera.middle, camera.cell)
	_refresh_picture()

func _ground_seen() -> AABB:
	return AABB(Vector3(camera.middle.x - 30, -1, camera.middle.y - 30), Vector3(60, 5, 60))

## A picture of these cells of the table without any controls, as Show all shows them, or null if there is no screen.
func picture_of(hands: Hands, cells: Array) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	if not _small:
		_small = SubViewport.new()
		_small.size = SMALL
		_small.msaa_3d = Viewport.MSAA_4X
		_small_eye = TableCamera.new()
		_small_eye.cull_mask = FLAT | STANDING
		_small.add_child(_small_eye)
		add_child(_small)
	var before := [camera.middle, camera.cell]
	camera.show_all(cells)
	_small_eye.look_at_floor(camera.middle, camera.cell)
	show_bins([], hands)
	present(hands, false)
	# It is drawn before the frame ends, when Godot would do this by itself.
	for node: Node3D in [camera, _small_eye, _ground]:
		node.force_update_transform()
	_small.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	camera.look_at_floor(before[0], before[1])
	return _small.get_texture().get_image().get_region(Rect2i(0, 0, SMALL.x, SMALL_HEIGHT))

func set_trees(places: Array) -> void:
	_trees.multimesh.visible_instance_count = places.size()
	_tree_blobs.multimesh.visible_instance_count = places.size()
	for i in places.size():
		_trees.multimesh.set_instance_transform(i, _pose(Transform2D(0, places[i])))
		_tree_blobs.multimesh.set_instance_transform(i, _blob_pose(Transform2D(0, places[i]), Vector2(0.75, 0.75), 0.105))
	_refresh_picture()

func present(hands: Hands, with_controls := true) -> void:
	_follow_camera()
	_cabinet.visible = with_controls
	for eraser in _erasers:
		eraser.visible = with_controls
	_above_count = 0
	_show_track(hands)
	_show_walkers(hands)
	_heart.present(hands, camera.basis)
	_show_feeding(hands)
	_show_drivers(hands)
	_show_boats(hands)
	_show_bridges(hands.layout)
	_show_gates(hands.motion.gates.open)
	_show_motion(hands.motion)
	_sails_shown = _mills.keys().map(func(id): return _mills[id] * Scenery.sails(hands.mills.angle(id)))
	_show_held(hands)
	_set_poses({"sails": _sails}, {"sails": _sails_shown})
	_show_marks(hands)
	var moving := _rails_view.poses(hands, _buildings, camera.basis)
	_car_count = 0
	_cars_shown.clear()
	var poses := {}
	var angles := {}
	var on_wagons := [{}, {}, {}]
	_doors_shown.clear()
	for train in hands.trains.all + hands.trains.loose:
		if train.tumbles > 0:
			_show_tumble(train)
			continue
		var cars := hands.trains.cars(train)
		var heights := hands.trains.heights(train)
		var in_air := hands.rescue.in_air(train)
		for i in cars.size():
			var key := _car_key(train, i, train.color)
			poses.get_or_add(key, []).append(_place_car(in_air[i][0], in_air[i][2], in_air[i][1]) if in_air else _place_car(cars[i], 0.0, heights[i]))
			angles.get_or_add(key, []).append(_wheel_angle(train.gone + i * WAGONS_APART, Shapes.WHEEL_RADIUS))
			_rails_view.show_car(hands.motion, train, i, poses[key].back())
			if key == Vector3i(Stock.OPEN_WAGON, 0, OPEN):
				for side in [-1, 1]:
					var angle: float = -side * smoothstep(0, 1, train.doors.get(Vector2i(i, side), {}).get("open", 0.0)) * Stock.Bodies.DOOR_ANGLE
					_doors_shown.append(poses[key].back() * Transform3D(Basis(Vector3.UP, angle), Stock.Bodies.hinge(side)))
			for place in train.places_on(i):
				on_wagons[_rides_as(train, place)].get_or_add(train.loads[place].kind, []).append(_load_pose(poses[key].back(), train, place))
	for i in hands.rescue.cars.size():
		poses[RESCUE_CARS[i]] = [_place_car(hands.rescue.cars[i], 0.0, hands.rescue.heights[i])]
		angles[RESCUE_CARS[i]] = [_wheel_angle(hands.rescue.away, Shapes.WHEEL_RADIUS)]
	_set_poses(_rolling, poses)
	for key in angles:
		_set_extras(_rolling[key], angles[key])
	_set_poses(_rails_view.shapes, moving)
	_set_poses(_birds_view.shapes, _birds_view.poses(hands))
	_set_poses({"door": _doors}, {"door": _doors_shown})
	_show_loads(_loads, on_wagons[WHOLE])
	_show_loads(_riders, on_wagons[HEAD])
	_show_loads(_seated, on_wagons[SEATED])
	for finger in hands.carried:
		if hands.over_bin.has(finger):
			continue
		var held: Dictionary = hands.carried[finger]
		var in_hand: Trains.Train = held.get("train", held.get("new"))
		var is_above := _is_above_controls(held.at)
		_show_train(_lone_train(held.at, in_hand), in_hand, held.color, LIFTED, _painted, Transform3D(Basis.IDENTITY, _to_hand(held.at)) if is_above else Transform3D.IDENTITY)
		if is_above:
			continue
		var landing := hands.train_landing(finger)
		if landing:
			_show_train(hands.trains.cars(landing), landing, held.color, 0.0, _pale, Transform3D.IDENTITY, hands.trains.heights(landing))
	for i in range(_car_count, _cars.size()):
		_cars[i].visible = false
	for i in range(_above_count, _above.size()):
		_above[i].visible = false
	_car_blobs.multimesh.visible_instance_count = _cars_shown.size()

func _show_loads(shapes: Dictionary, poses: Dictionary) -> void:
	_set_poses(shapes, poses)
	for kind in poses:
		_set_extras(shapes[kind], poses[kind].map(func(_pose): return 0.0))

## Whether that one is between the floor and a seat.
static func _is_on_foot(load: Dictionary) -> bool:
	return load.get("walks", 0.0) > 0

static func _rides_as(train: Trains.Train, place: Vector2i) -> int:
	match train.kind(place.x):
		Stock.FLAT:
			return WHOLE
		Stock.OPEN_WAGON:
			return WHOLE if _is_on_foot(train.loads[place]) else SEATED
	return HEAD

## Where a thing is drawn that rides on this wagon. `on` is the pose of the wagon.
func _load_pose(on: Transform3D, train: Trains.Train, place: Vector2i) -> Transform3D:
	var load: Dictionary = train.loads[place]
	var pose := on * Transform3D(Basis.from_scale(_size_on_wagon(load.kind)), Stock.LOAD_PLACE)
	# Where the train turns round, a head in a coach goes to the other side through it.
	var side := clampf(on.basis.z.z * 5, -1, 1)
	if train.kind(place.x) == Stock.OPEN_WAGON:
		pose = on * Transform3D(Basis(Vector3.UP, Stock.Bodies.LOOKING * side).scaled(Vector3.ONE * Stock.Bodies.SITTER), Vector3(Stock.seat(Stock.OPEN_WAGON, place.y) + 0.004, Stock.Bodies.CUSHION, 0))
		if _is_on_foot(load):
			pose = on * _on_foot(load, on, place)
	elif train.kind(place.x) != Stock.FLAT:
		var window: Vector3 = RIDER_PLACES[train.kind(place.x)]
		pose = on * Transform3D(Basis(Vector3.UP, -side).scaled(Vector3.ONE * RIDER_SIZE), window * Vector3(1, 1, side))
	if load.has("hangs"):
		pose = Transform3D(pose.basis, load.hangs - Vector3(0, Kinds.tall(load.kind).y, 0))
	var part: float = load.get("jumps", 0.0) / Feel.JUMP_TIME
	if part > 0:
		if load.has("from"):
			pose.origin = pose.origin.lerp(Vector3(load.from.x, 0, load.from.y), part)
		pose.origin.y += 4 * part * (1 - part) * Feel.JUMP_HOP
	return pose

## On the wagon, standing between its door and the seat. That one looks where it goes, and is as large as on the floor until it is in.
static func _on_foot(load: Dictionary, on: Transform3D, place: Vector2i) -> Transform3D:
	var way: float = load.walks / Feel.RIDER_WALKS
	var beside: Vector2 = load.get("leaves", load.get("from", Vector2.ZERO))
	var side := signf((on.affine_inverse() * Vector3(beside.x, 0, beside.y)).z)
	var turn := side * way * PI / 2 * (-1 if load.has("leaves") else 1)
	var size := lerpf(Stock.Bodies.SITTER, Sizes.of(load.kind).x, load.get("jumps", 0.0) / Feel.JUMP_TIME)
	var at := Vector3(Stock.seat(Stock.OPEN_WAGON, place.y), Stock.Bodies.CUSHION, 0).lerp(Vector3(Stock.Bodies.DOOR, Stock.Bodies.DECK, 0), way)
	at.y += 4 * way * (1 - way) * Feel.WALK_HOP
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)

func _size_on_wagon(kind: String) -> Vector3:
	var size := Sizes.of(kind)
	var room: Vector3 = Stock.LOAD_ROOM / (_loads[kind].multimesh.mesh.get_aabb().size * size)
	return size * minf(1, room[room.min_axis_index()])

func _is_above_controls(at: Vector2) -> bool:
	var on_screen := camera.ground_to_screen(at)
	return _cabinet.visible and _covers.any(func(cover): return cover.has_point(on_screen))

## From a place on the floor straight toward the eye, until it is before the controls.
func _to_hand(at: Vector2) -> Vector3:
	return camera.basis.z * ((camera.position - Vector3(at.x, 0, at.y)).dot(camera.basis.z) - Cabinet.IN_HAND)

func _show_above(mesh: Mesh, pose: Transform3D) -> void:
	if _above_count == _above.size():
		var made := _flat(null)
		made.layers = STANDING
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(made)
		_above.append(made)
	_above[_above_count].mesh = mesh
	_above[_above_count].transform = pose
	_above[_above_count].visible = true
	_above_count += 1

## A jump with a roll, and a small one after it.
func _show_tumble(train: Trains.Train) -> void:
	var part := 1 - train.tumbles / Feel.TUMBLE_TIME
	var first := minf(1, part / 0.7)
	var second := maxf(0, (part - 0.7) / 0.3)
	var cars: Array[Transform2D] = []
	var heights: Array[Vector2] = []
	for i in train.stands.size():
		var from := train.fell_from[i]
		var to := train.stands[i]
		cars.append(Transform2D(lerp_angle(from.get_rotation(), to.get_rotation(), first), from.origin.lerp(to.origin, first)))
		heights.append(train.fell_heights[i] * (1 - first))
	var hop := Feel.TUMBLE_HOP * (4 * first * (1 - first) + 0.6 * second * (1 - second))
	_show_train(cars, train, train.color, hop, _painted, Transform3D.IDENTITY, heights, TAU * first)

func _show_track(hands: Hands) -> void:
	var leaving := {}
	var coming := []
	for stroke in hands.strokes.values():
		var plan: Dictionary = stroke.plan()
		if plan:
			for id in plan.take:
				leaving[id] = true
			coming.append_array(plan.put)
	for finger in hands.held:
		var drop := hands.drop_of(finger)
		coming.append_array(drop.put)
		for id in drop.take:
			var piece: Dictionary = hands.layout.pieces[id]
			leaving[id] = true
			coming.append(_lies(hands, id))
	for id in hands.fading:
		if hands.layout.pieces.has(id) and not leaving.has(id):
			leaving[id] = true
			coming.append(_lies(hands, id))
	var now := [hands.layout.get_instance_id(), hands.layout.version, hands.layout.ways_version, leaving, coming, hands.layout.moves.duplicate(), Sizes.shown]
	if now == _shown:
		return
	_shown = now
	var lying := []
	_mills.clear()
	_buildings.clear()
	_crossings.clear()
	_gates.clear()
	_gates_shown = {0: -1.0}
	_closed = [-1]
	for id in hands.layout.pieces:
		if not leaving.has(id) and not hands.layout.walkers.has(id) and not hands.layout.cars.has(id) and not hands.layout.boats.has(id):
			var piece: Dictionary = hands.layout.pieces[id]
			lying.append_array(_over_water(hands.layout, id))
			if piece.kind == "water":
				# A drawbridge has water of its own.
				if hands.layout.owner_of(piece.cell) == id or hands.layout.pieces[hands.layout.owner_of(piece.cell)].kind != "drawbridge":
					lying.append(_lies(hands, id))
				continue
			if piece.kind in Kinds.MOVING:
				var pose := _pose(Transform2D(piece.turn * PI / 2, Vector2(piece.cell) + Vector2(0.5, 0.5)))
				for part in Shapes.parts(piece.kind, piece.way, hands.layout.left_to_move(id)):
					lying.append([part[0], piece.cell, piece.turn, pose * part[1]])
				continue
			if piece.kind in Kinds.FENCES:
				lying.append_array(_fence_parts(hands, id))
				if piece.kind == "gate" or hands.layout.through_fence(piece.cell):
					_gates[id] = _standing("gate_posts", piece.cell, piece.turn)
				continue
			if piece.kind == "windmill":
				_mills[id] = _pose(Transform2D(piece.turn * PI / 2, Vector2(piece.cell) + Vector2(0.5, 0.5)))
			if piece.kind in RailsView.BUILDINGS:
				_buildings[id] = _standing(piece.kind, piece.cell, piece.turn)
			if piece.kind == "street":
				if not _is_level(hands.layout, piece.cell, leaving):
					lying.append(_lies(hands, id))
				continue
			if piece.kind in ["straight", "road"] and _is_level(hands.layout, piece.cell, leaving):
				_crossings.get_or_add("level", []).append(id)
				lying.append(["level", piece.cell, piece.turn])
				continue
			if piece.kind == "road":
				_crossings.get_or_add("road", []).append(id)
			var across := hands.layout.across(id)
			if across == 0 or leaving.has(across):
				lying.append([_shape_of(piece), piece.cell, piece.turn])
			elif id < across:
				# Turned so that both of its pegs are where those of the two straights are.
				var turns := [piece.turn, hands.layout.pieces[across].turn]
				lying.append(["crossing", piece.cell, turns[0] if (turns[0] + 1) % 4 == turns[1] else turns[1]])
	_lying_shown = _fill(_track, lying)
	_find_bridges(hands.layout, lying)
	_walkers_shown.clear()
	_fill(_preview, coming)
	_refresh_picture()

## A gate in a fence, or one that is there because a road or track goes through, has its leaves apart from these.
static func _fence_parts(hands: Hands, id: int) -> Array:
	var layout := hands.layout
	var piece: Dictionary = layout.pieces[id]
	var found := [["gate_posts", piece.cell, piece.turn] if piece.kind == "gate" or layout.through_fence(piece.cell) else _lies(hands, id)]
	for heading in 4:
		if layout.fence_arms(piece.cell) & 1 << heading and layout.wall_beside(piece.cell, heading):
			var side := _sized(_pose(Transform2D(heading * PI / 2, Vector2(piece.cell) + Vector2(0.5, 0.5) + Vector2(Kinds.STEPS[heading]) / 2)), "fence")
			found.append(["fence_link", piece.cell, 0, side.scaled_local(Vector3(layout.gap_to_wall(piece.cell, heading) + INTO_WALL, 1, 1))])
	return found

static func _spans_water(kind: String) -> bool:
	return Kinds.DECKS.has(kind) or kind == "drawbridge" or kind in Kinds.DRY

## The waves on open water, and what carries a piece that goes over it, as _fill() takes them.
static func _over_water(layout: Layout, id: int) -> Array:
	var piece: Dictionary = layout.pieces[id]
	if piece.kind == "water":
		return [["waves", piece.cell, posmod(piece.cell.x + piece.cell.y, 2) * 2]] if layout.owners_of(piece.cell).size() == 1 and layout.berth(piece.cell) == Vector2(piece.cell) + Vector2(0.5, 0.5) and posmod(piece.cell.x + 2 * piece.cell.y, 5) < 3 else []
	if not layout.cells_of(id).any(func(cell): return layout.water_at(cell) > 0):
		return []
	if piece.kind == "street":
		return [["railing", piece.cell, piece.turn]] if piece.turn < 2 and not layout.track_across(piece.cell) else []
	return [["planks " + piece.kind, piece.cell, piece.turn]] if Kinds.paths[piece.kind] and not _spans_water(piece.kind) else []

func _show_walkers(hands: Hands) -> void:
	var poses := {}
	var steps := {}
	for id in hands.layout.walkers:
		if not hands.fading.has(id):
			var kind: String = hands.layout.pieces[id].kind
			poses.get_or_add(kind, []).append(_ball_pose(hands, id) if kind == "ball" else _walker_pose(hands.layout, hands.layout.walkers[id], kind))
			steps.get_or_add(kind, []).append(_step_of(hands.layout.walkers[id]))
	for kind in Scenery.WALKERS:
		var now: Array = poses.get(kind, [])
		if now != _walkers_shown.get(kind, []):
			_walkers_shown[kind] = now
			_set_poses({kind: _track[kind]}, poses)
			_set_extras(_track[kind], steps.get(kind, []))

func _show_feeding(hands: Hands) -> void:
	var grains := hands.feeding.grains().map(func(at): return Transform3D(Basis.IDENTITY, at + Vector3(0, GRAIN_RADIUS * 0.7, 0)))
	var hearts := hands.feeding.hearts.map(func(heart):
		var size := maxf(0.01, SMALL_HEART * Heart.size_at(heart.age, Feel.SMALL_HEART_TIME))
		return Transform3D(camera.basis.scaled_local(Vector3.ONE * size), _small_heart_at(heart)))
	for shown in [[_grains, grains], [_small_hearts, hearts]]:
		if shown[1] or shown[0].visible:
			_set_poses({"": shown[0]}, {"": shown[1]})

static func _small_heart_at(heart: Dictionary) -> Vector3:
	var height: float = Scenery.ALL[heart.kind].size.y * Sizes.of(heart.kind).y
	return Vector3(heart.it.at.x, height + 0.2 + 0.1 * heart.age, heart.it.at.y)

static func _grain() -> SphereMesh:
	var grain := SphereMesh.new()
	grain.radius = GRAIN_RADIUS
	grain.height = GRAIN_RADIUS * 1.5
	grain.radial_segments = 8
	grain.rings = 4
	var corn := StandardMaterial3D.new()
	corn.albedo_color = CORN
	corn.roughness = 0.5
	grain.material = corn
	return grain

func _show_drivers(hands: Hands) -> void:
	var poses := {}
	var angles := {}
	for id in hands.layout.cars:
		if not hands.fading.has(id):
			var kind: String = hands.layout.pieces[id].kind
			poses.get_or_add(kind, []).append(driver_pose(hands.layout, hands.layout.cars[id].place()))
			angles.get_or_add(kind, []).append(_wheel_angle(hands.layout.cars[id].gone, Scenery.ROAD_WHEELS[kind] * Lanes.SCALE))
	if poses != _drivers_shown:
		_drivers_shown = poses
		_set_poses(_drivers, poses)
		for kind in angles:
			_set_extras(_drivers[kind], angles[kind])

func _show_boats(hands: Hands) -> void:
	var ids := hands.layout.boats.keys().filter(func(id): return not hands.fading.has(id))
	var poses := {}
	for id in ids:
		var kind: String = hands.layout.pieces[id].kind
		poses.get_or_add(kind, []).append(boat_pose(hands.layout.boats[id], kind, hands.motion.clock + id))
	if poses == _boats_shown:
		return
	_boats_shown = poses
	var wakes := []
	for id in ids:
		var boat: Layout.Boat = hands.layout.boats[id]
		if boat.speed > 0.2 and boat.jumps == 0:
			wakes.append(_pose(Transform2D(boat.heading, boat.at)).scaled_local(Vector3(1, 1, minf(1, boat.speed / Feel.BOAT_SPEED))))
	_set_poses(_boats, poses)
	_set_poses({"wake": _wakes}, {"wake": wakes})

## A boat rocks a little. One that jumps aside flies over.
static func boat_pose(boat: Layout.Boat, kind: String, clock := 0.0) -> Transform3D:
	var part := boat.jumps / Feel.JUMP_TIME
	var pose := _pose(Transform2D(boat.heading, boat.at.lerp(boat.from, part)), 4 * part * (1 - part) * Feel.JUMP_HOP)
	pose.basis *= Basis(Vector3.RIGHT, 0.06 * sin(clock * 1.7)) * Basis(Vector3.BACK, 0.03 * sin(clock * 1.1))
	return _sized(pose, kind)

func _find_bridges(layout: Layout, lying: Array) -> void:
	_bridges.clear()
	_lifts_shown.clear()
	var counts := {}
	for piece in lying:
		var number: int = counts.get(piece[0], 0)
		counts[piece[0]] = number + 1
		if not piece[0].begins_with("water") and piece[0] != "waves" and piece.size() == 3 and layout.passage(piece[1]) >= 0:
			_bridges.get_or_add(piece[1], []).append([piece[0], number, _pose_of(piece)])

## A low bridge swings up about one of its ends.
func _show_bridges(layout: Layout) -> void:
	if layout.lifts == _lifts_shown:
		return
	for cell in layout.lifts.keys() + _lifts_shown.keys():
		var up: float = smoothstep(0, 1, layout.lifts.get(cell, 0.0)) * BRIDGE_ANGLE
		var swing := Transform3D(Basis(Vector3.BACK, up), Vector3(-0.5, 0, 0)) * Transform3D(Basis.IDENTITY, Vector3(0.5, 0, 0))
		for part in _bridges.get(cell, []):
			_track[part[0]].multimesh.set_instance_transform(part[1], part[2] * swing)
	_lifts_shown = layout.lifts.duplicate()
	_refresh_picture()

## Drawn apart from the posts, so that one that swings costs no more than itself.
func _show_gates(open: Dictionary) -> void:
	var now := {}
	for id in _gates:
		now[id] = open.get(id, 0.0)
	if now == _gates_shown:
		return
	_gates_shown = now
	_leaves_shown.clear()
	for id in _gates:
		for on in Scenery.gate_leaves(smoothstep(0, 1, now[id]) * Scenery.GATE_ANGLE):
			_leaves_shown.append(_gates[id] * on)
	_set_poses({"gate_leaf": _leaves}, {"gate_leaf": _leaves_shown})

func _show_motion(motion: Motion) -> void:
	for material in [_lying, _alive]:
		material.set_shader_parameter("clock", motion.clock)
		material.set_shader_parameter("knocks", motion.knocks)
	if motion.closed.keys() != _closed:
		_closed = motion.closed.keys()
		for shape in _crossings:
			_set_extras(_track[shape], _crossings[shape].map(func(id): return float(motion.closed.has(id))))
	_smoky.set_shader_parameter("clock", motion.clock)
	if motion != _smoke_of:
		_smoke_of = motion
		_puffs_shown = 0
	for i in range(maxi(_puffs_shown, motion.puffed - Motion.PUFFS), motion.puffed):
		var puff: Dictionary = motion.puffs[i % Motion.PUFFS]
		_smoke.multimesh.set_instance_transform(i % Motion.PUFFS, Transform3D(Vector3(puff.clock, puff.size, 0), Vector3.ZERO, Vector3.ZERO, puff.at))
	_puffs_shown = motion.puffed
	_smoke.multimesh.visible_instance_count = motion.puffs.size()
	_smoke.visible = motion.puffs.size() > 0

## What the wood shader calls `gone`.
static func _set_extras(many: MultiMeshInstance3D, values: Array) -> void:
	for i in values.size():
		many.multimesh.set_instance_color(i, Color(1, 1, 1, 1 + values[i]))

## After eight turns, all that hangs on it is as at the start.
static func _wheel_angle(gone: float, radius: float) -> float:
	return fposmod(gone / radius, 8 * TAU)

## Or, below 0, how far the body leans down to play.
static func _step_of(it: Layout.Walker) -> float:
	return -_lean(it) if it.bow > 0 else it.gone / Feel.WALK_STEP * PI

static func _lean(it: Layout.Walker) -> float:
	return smoothstep(0, 1, it.bow) * Feel.BOW

## A car on a road, which goes up and down over the track in a level crossing.
static func driver_pose(layout: Layout, at: Transform2D) -> Transform3D:
	var heights := [-1, 1].map(func(side): return _road_height(layout, at.origin + at.x * side * Lanes.CAR.x * 0.3))
	var pose := _pose(at, (heights[0] + heights[1]) / 2)
	pose.basis *= Basis(Vector3.BACK, atan2(heights[1] - heights[0], Lanes.CAR.x * 0.6))
	pose.basis = pose.basis.scaled_local(Vector3.ONE * Lanes.SCALE)
	return pose

static func _road_height(layout: Layout, at: Vector2) -> float:
	var cell := Vector2i(at.floor())
	if not layout.track_across(cell):
		return Shapes.STREET_HEIGHT
	var along := (at - Vector2(cell) - Vector2(0.5, 0.5))[layout.pieces[layout.street_at(cell)].turn]
	return clampf(remap(absf(along), 0.22, 0.5, Shapes.PAINT_ON_TOP, Shapes.STREET_HEIGHT), Shapes.STREET_HEIGHT, Shapes.PAINT_ON_TOP)

static func _floor_height(layout: Layout, at: Vector2) -> float:
	return Shapes.STREET_HEIGHT if layout.street_at(Vector2i(at.floor())) else 0.0

## Four legs rock forward and back, and two waddle from side to side.
static func _walker_pose(layout: Layout, it: Layout.Walker, kind: String) -> Transform3D:
	var swing := sin(_step_of(it)) if it.bow == 0 else 0.0
	var part := it.jumps / Feel.JUMP_TIME
	var pose := _pose(Transform2D(it.heading, it.at.lerp(it.from, part)), _floor_height(layout, it.at) + it.up + absf(swing) * SWING_HOP * Sizes.of(kind).y + 4 * part * (1 - part) * Feel.JUMP_HOP)
	pose.basis *= Basis(Vector3.BACK if kind in Scenery.FOUR_LEGS else Vector3.RIGHT, swing * SWING)
	if it.eats > 0:
		pose.basis *= Basis(Vector3.BACK, -Feel.NOD * minf(1, it.eats * 4) * (1 + 0.6 * sin(it.eats * 9)))
	if it.bow > 0:
		var hip := Scenery.HIP * Sizes.of(kind)
		pose *= Transform3D(Basis.IDENTITY, hip) * Transform3D(Basis(Vector3.BACK, -_lean(it)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hip)
	return _sized(pose, kind)

static func _ball_pose(hands: Hands, id: int) -> Transform3D:
	var it: Layout.Walker = hands.layout.walkers[id]
	var middle := Vector3(0, Kinds.tall("ball").y / 2, 0)
	var place := _pose(Transform2D(0, it.at), _floor_height(hands.layout, it.at)).origin + middle
	# A hook can have taken the dog since the ball was last looked at.
	if hands.layout.walkers.has(it.carrier):
		var kind: String = hands.layout.pieces[it.carrier].kind
		place = _walker_pose(hands.layout, hands.layout.walkers[it.carrier], kind) * Scenery.MOUTHS[kind] + Vector3.RIGHT.rotated(Vector3.UP, -it.heading) * Kinds.tall("ball").x * Feel.BALL_IN_MOUTH
	var part := it.jumps / Feel.JUMP_TIME
	place = place.lerp(Vector3(it.from.x, middle.y, it.from.y), part) + Vector3.UP * 4 * part * (1 - part) * Feel.JUMP_HOP * 0.5
	var turn: Basis = hands.ball.turned.get(id, Basis.IDENTITY)
	return _sized(Transform3D(turn, place - turn * middle), "ball")

## A piece as _fill() takes it.
static func _lies(hands: Hands, id: int) -> Array:
	var piece: Dictionary = hands.layout.pieces[id]
	if piece.kind == "street":
		var street := Shapes.street_of(hands.layout.arms(piece.cell))
		return [street[0], piece.cell, street[1]]
	if piece.kind == "water":
		var water := Shapes.water_of(hands.layout.shores(piece.cell))
		return [water[0], piece.cell, water[1]]
	if piece.kind == "fence" and hands.layout.through_fence(piece.cell):
		return ["gate", piece.cell, piece.turn]
	if piece.kind == "fence":
		var fence := Shapes.fence_of(piece.way)
		return [fence[0], piece.cell, fence[1]]
	var found := [_shape_of(piece), piece.cell, piece.turn]
	if hands.layout.boats.has(id):
		found.append(boat_pose(hands.layout.boats[id], hands.layout.pieces[id].kind))
	if hands.layout.cars.has(id):
		found.append(driver_pose(hands.layout, hands.layout.cars[id].place()))
	if hands.layout.walkers.has(id):
		found.append(_sized(_pose(Transform2D(hands.layout.walkers[id].heading, hands.layout.walkers[id].at), _floor_height(hands.layout, hands.layout.walkers[id].at)), piece.kind))
	return found

## Whether track and a road cross in this cell, and none of the two is about to go.
static func _is_level(layout: Layout, cell: Vector2i, leaving: Dictionary) -> bool:
	return layout.track_across(cell) > 0 and not leaving.has(layout.track_across(cell)) and not leaving.has(layout.street_at(cell))

static func _shape_of(piece: Dictionary) -> String:
	return piece.kind + (" %d" % piece.way if piece.get("way", 0) else "")

func _show_held(hands: Hands) -> void:
	var lifted := {}
	var places := []
	for finger in hands.held:
		if hands.over_bin.has(finger):
			continue
		var it: Dictionary = hands.held[finger]
		var place := hands.landing(finger)
		var shown: Dictionary = place if place else it.piece
		var middle := hands.middle_in_hand(finger, shown.turn)
		var pose := _pose(Transform2D(shown.turn * PI / 2, middle + (_origin(shown.kind, shown.turn) - Kinds.middle(shown.kind, shown.turn)) * LIFTED_SIZE), LIFTED)
		pose.basis = pose.basis.scaled(Vector3.ONE * LIFTED_SIZE)
		# There the piece is put away.
		if _is_above_controls(it.at):
			pose.origin += _to_hand(it.at)
			_show_above(_preview[_shape_of(shown)].multimesh.mesh, _sized(pose, shown.kind))
			continue
		if shown.kind == "carousel":
			pose.basis *= Basis(Vector3.UP, -hands.carousel.angles.get(it.id, 0.0))
		lifted.get_or_add(_shape_of(shown), []).append(_sized(pose, shown.kind))
		if shown.kind == "windmill":
			_sails_shown.append(pose * Scenery.sails(hands.mills.angle(it.id)))
		var wagon: Array = hands.drop_of(finger).get("wagon", [])
		if wagon:
			var on: Transform2D = hands.trains.cars(wagon[0])[wagon[1].x]
			var below: Vector2 = hands.trains.heights(wagon[0])[wagon[1].x]
			var size := Transform3D(Basis.from_scale(Vector3(0.9, 1, 0.5)), Stock.LOAD_PLACE - Vector3(0, Shapes.OUTLINE_HEIGHT - 0.02, 0))
			if wagon[0].kind(wagon[1].x) == Stock.OPEN_WAGON:
				size = Transform3D(Basis.from_scale(Vector3(0.24, 1, 0.34)), Vector3(Stock.seat(Stock.OPEN_WAGON, wagon[1].y), Stock.Bodies.CUSHION + 0.02 - Shapes.OUTLINE_HEIGHT, 0))
			places.append(["bush", Vector2i.ZERO, 0, _pose(on, (below.x + below.y) / 2) * size])
		if place:
			places.append([place.kind, place.cell, place.turn])
			if place.kind in Scenery.DRIVERS and hands.layout.street_at(place.cell):
				places.back().append(driver_pose(hands.layout, hands.layout.spot_on_road(place.cell, place.turn)))
	for id in hands.fading:
		if hands.layout.pieces.has(id):
			var place := _lies(hands, id)
			place[0] = hands.layout.pieces[id].kind
			places.append(place)
	_set_poses(_held, lifted)
	_fill(_outline, places)

func _show_marks(hands: Hands) -> void:
	var joins := hands.joins().slice(0, _marks.multimesh.instance_count)
	for i in joins.size():
		_marks.multimesh.set_instance_transform(i, _pose(Transform2D(0, Kinds.place_of(joins[i])), 0.12))
	_marks.multimesh.visible_instance_count = joins.size()

## Each piece is [shape, cell, turn], and for one that has left its cell or moves also its pose.
func _fill(shapes: Dictionary, pieces: Array) -> Dictionary:
	var poses := {}
	for piece in pieces:
		poses.get_or_add(piece[0], []).append(_pose_of(piece))
	_set_poses(shapes, poses)
	return poses

static func _pose_of(piece: Array) -> Transform3D:
	return piece[3] if piece.size() > 3 else _standing(piece[0], piece[1], piece[2])

## What a piece covers of the screen.
func rect_of(hands: Hands, id: int) -> Rect2:
	var piece := _lies(hands, id)
	var room: AABB = _pose_of(piece) * _preview[piece[0]].multimesh.mesh.get_aabb()
	var rect := Rect2(camera.unproject_position(room.position), Vector2.ZERO)
	for corner in 8:
		rect = rect.expand(camera.unproject_position(room.get_endpoint(corner)))
	return rect

## A piece that stands in its cell.
static func _standing(shape: String, cell: Vector2i, turn: int) -> Transform3D:
	return _sized(_pose(Transform2D(turn * PI / 2, Vector2(cell) + _origin(shape, turn))), shape)

static func _sized(pose: Transform3D, kind: String) -> Transform3D:
	return pose * Transform3D(Basis.from_scale(Sizes.of(kind)), Vector3.ZERO)

func _set_poses(shapes: Dictionary, poses: Dictionary) -> void:
	for shape in shapes:
		var many: MultiMesh = shapes[shape].multimesh
		var shown: Array = poses.get(shape, [])
		if shown.size() > many.instance_count:
			many.instance_count = nearest_po2(shown.size())
		for i in shown.size():
			many.set_instance_transform(i, shown[i])
		many.visible_instance_count = shown.size()
		# An empty one still costs time.
		shapes[shape].visible = shown.size() > 0
		if _glows.has(shapes[shape]):
			_set_poses({shape: _glows[shapes[shape]]}, {shape: shown})
			_glows[shapes[shape]].visible = shown.size() > 0 and night.visible

## From the corner of a piece's first cell to the origin of its mesh.
static func _origin(shape: String, turn: int) -> Vector2:
	return Kinds.middle(shape, turn) if Kinds.ALL.has(shape) and Kinds.ALL[shape].ends.is_empty() else Vector2(0.5, 0.5)

static func _lone_train(middle: Vector2, train := Trains.Train.new()) -> Array[Transform2D]:
	var cars: Array[Transform2D] = []
	for place in Trains.CARS.slice(0, train.wagons + 1):
		cars.append(Transform2D(PI / 2, middle + Vector2(0, train.length() / 2 - place)))
	return cars

func _show_train(cars: Array[Transform2D], train: Trains.Train, color: int, height: float, material: Material, on := Transform3D.IDENTITY,
		heights: Array[Vector2] = [], roll := 0.0) -> void:
	var has_shadow := material != _pale and on == Transform3D.IDENTITY
	for i in cars.size():
		var pose := _place_car(cars[i], height, heights[i] if heights else Vector2.ZERO, on, roll)
		_show_car(_car_meshes[_car_key(train, i, color)], material, has_shadow, pose)
		for place in train.places_on(i):
			var shapes: Dictionary = [_loads, _riders, _seated][_rides_as(train, place)]
			_show_car(shapes[train.loads[place].kind].multimesh.mesh, material, has_shadow, _load_pose(pose, train, place))

func _show_car(mesh: Mesh, material: Material, has_shadow: bool, pose: Transform3D) -> void:
	if _car_count == _cars.size():
		var made := MeshInstance3D.new()
		made.layers = STANDING
		add_child(made)
		_cars.append(made)
	var node := _cars[_car_count]
	node.visible = true
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if has_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.transform = pose
	_car_count += 1

## Where a car is drawn, with its shadow below it. `below` has the heights of its axles.
func _place_car(at: Transform2D, height: float, below: Vector2, on := Transform3D.IDENTITY, roll := 0.0) -> Transform3D:
	var up := (below.x + below.y) / 2
	var pose := _pose(at, height + up)
	pose.basis *= Basis(Vector3.BACK, atan2(below.x - below.y, 2 * Trains.AXLE)) * Basis(Vector3.RIGHT, roll)
	_car_blobs.multimesh.set_instance_transform(_cars_shown.size(), on * _blob_pose(at, Vector2(1.15, 0.7), 0.11 + up))
	_cars_shown.append(on * pose)
	return _cars_shown.back()

## Wagons of a kind with two shades are lighter by turns. A caboose has colors of its own, and so one mesh for all trains.
static func _car_key(train: Trains.Train, car: int, color: int) -> Vector3i:
	var kind := train.kind(car)
	if kind == Stock.OPEN_WAGON and (train.doors.has(Vector2i(car, 1)) or train.doors.has(Vector2i(car, -1))):
		return Vector3i(kind, 0, OPEN)
	return Vector3i(kind, 0 if Stock.has_own_color(kind) else color, (car - 1) % Stock.shades(kind) if car else 0)

static func _pose(at: Transform2D, height := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -at.get_rotation()), Vector3(at.origin.x, height, at.origin.y))

static func _blob_pose(at: Transform2D, size: Vector2, height: float) -> Transform3D:
	var pose := _pose(at, height)
	pose.origin += Vector3(0.1, 0, -0.07)
	pose.basis = pose.basis.scaled_local(Vector3(size.x, 1, size.y))
	return pose

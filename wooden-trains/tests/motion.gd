extends SceneTree

## The small motions of the toys: which part moves, when smoke comes and lamps blink, and that nothing but the picture changes.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Motion := preload("res://motion.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const FRAME := 16
const STEP := 1 / 60.0
## These move only when a piece is put down beside them.
const PLAIN := ["straight", "curve", "bend_right", "bend_left", "tight_curve", "short_right", "short_left", "wide_curve", "switch_right", "switch_left", "switch_y", "switch_three", "cross", "street", "fence", "gate", "house", "shed", "wash", "chimes", "ball", "birdhouse", "carousel", "windmill", "tugboat", "sailboat", "ferry", "fishing_boat"]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	_every_kind()
	_wheels_of_the_truck()
	_wheels_of_the_tractor()
	_seated_heads()
	_numbers()
	_smoke_from_engines()
	_smoke_in_a_tunnel()
	_smoke_from_houses()
	_crossing("road")
	_crossing("street")
	_wheels()
	_knocks()
	_saved()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://motion-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_paused()
	_still_toys()
	_touch_a_tree()
	_new_table()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Motion")

func _motions(shape: String) -> Array:
	var found := {}
	var custom: Variant = Shapes.piece(shape).surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	for i in range(0, custom.size() if custom else 0, 4):
		found[int(custom[i])] = true
	found.erase(Shapes.STILL)
	return found.keys()

func _every_kind() -> void:
	for kind in Kinds.ALL:
		check.same(_motions(kind).is_empty(), kind in PLAIN, "%s: whether a part of it moves by itself" % kind)
	check.same(_motions("street_corner") + _motions("crossing"), [], "roads and crossings lie still")
	for kind in ["cow", "horse", "pig", "sheep", "dog", "shepherd"]:
		check.yes([Shapes.NOD, Shapes.LEG, Shapes.OTHER_LEG].all(func(motion): return motion in _motions(kind)), "a %s moves its head and its legs" % kind)
	check.same([_motions("drawbridge").has(Shapes.LAMP), _motions("banks 1").has(Shapes.LAMP)], [false, true], "the lamps of a drawbridge blink only while it is open")

## The points about which the parts with this motion turn.
func _centers(mesh: ArrayMesh, motion: int) -> Array:
	var custom: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	var found := {}
	for i in range(0, custom.size(), 4):
		if int(custom[i]) == motion:
			found[Vector3(custom[i + 1], custom[i + 2], custom[i + 3]).snappedf(0.001)] = true
	var centers := found.keys()
	centers.sort()
	return centers

func _wheels_of_the_truck() -> void:
	var wanted := [Vector3(-0.27, 0.105, -0.18), Vector3(-0.27, 0.105, 0.18), Vector3(0.29, 0.105, -0.18), Vector3(0.29, 0.105, 0.18)]
	check.same(_centers(Shapes.piece("truck"), Shapes.WHEEL), wanted.map(func(center): return center.snappedf(0.001)), "the four wheels of a truck turn, each about its middle")

## All roll and none slides: the small front ones turn as the road goes by below them, and the large ones so much slower as they are larger.
func _wheels_of_the_tractor() -> void:
	var mesh := Shapes.piece("tractor")
	check.same([_centers(mesh, Shapes.WHEEL), _centers(mesh, Shapes.REAR_WHEEL)],
		[[Vector3(0.27, 0.131, -0.155), Vector3(0.27, 0.131, 0.155)], [Vector3(-0.19, 0.206, -0.172), Vector3(-0.19, 0.206, 0.172)]].map(func(pair): return pair.map(func(center): return center.snappedf(0.001))), "the wheels of a tractor turn, each about its middle")
	var arrays := mesh.surface_get_arrays(0)
	for wanted in [[Shapes.WHEEL, 0.125], [Shapes.REAR_WHEEL, 0.2]]:
		var tread := 0.0
		var lugs := 0.0
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			if int(arrays[Mesh.ARRAY_CUSTOM0][i * 4]) != wanted[0]:
				continue
			var from: Vector3 = arrays[Mesh.ARRAY_VERTEX][i] - Vector3(arrays[Mesh.ARRAY_CUSTOM0][i * 4 + 1], arrays[Mesh.ARRAY_CUSTOM0][i * 4 + 2], 0)
			var far := Vector2(from.x, from.y).length()
			if arrays[Mesh.ARRAY_COLOR][i].is_equal_approx(Color("2b2624")):
				tread = maxf(tread, far)
			lugs = maxf(lugs, far)
		check.yes(absf(tread - wanted[1]) < 0.0005 and lugs - tread > 0.005 and lugs - tread < 0.007, "a wheel of %.3f has lugs that turn with it, found %.4f and %.4f" % [wanted[1], tread, lugs])
	var factor := RegEx.create_from_string("motion == REAR_WHEEL\\) \\{[^}]*angle = -way \\* ([0-9.]+);").search(load("res://wood.gdshader").code)
	check.same(factor.get_string(1) if factor else "", "0.625", "the rear wheels turn five times for eight of the front ones")
	check.same(Shapes.Scenery.ROAD_WHEELS.tractor, 0.125, "which turn as their radius wants it")

func _seated_heads() -> void:
	for kind in ["farmer", "conductor", "girl", "boy", "red_haired_girl", "grandmother", "grandfather", "traveler"]:
		var centers := _centers(Shapes.seated(kind), Shapes.HEAD)
		check.yes(centers.size() == 1 and absf(centers[0].y - 0.335) < 0.002, "the head of a %s who sits turns just above the short body, found %s" % [kind, centers])

## The shader has its own copy of the numbers.
func _numbers() -> void:
	var code: String = load("res://wood.gdshader").code
	var found := {}
	for line in RegEx.create_from_string("const int (\\w+) = (\\d+);").search_all(code):
		found[line.get_string(1)] = int(line.get_string(2))
	var wanted := {}
	for name in found:
		wanted[name] = (Shapes as Script).get_script_constant_map().get(name)
	check.same(found, wanted, "the shader and the meshes mean the same by each number")
	check.same(found.size(), Shapes.REAR_WHEEL, "and the shader knows all of them")
	for shader in ["wood", "smoke"]:
		check.yes(not RegEx.create_from_string("\\bTIME\\b").search(load("res://%s.gdshader" % shader).code), "%s has the clock of the game, which stops with it" % shader)

func _line(length: int, kinds := {}) -> Hands:
	var hands := Hands.new()
	for x in length:
		if hands.layout.is_free(Vector2i(x, 0)):
			hands.layout.put(kinds.get(x, "straight"), Vector2i(x, 0), 0)
	return hands

func _train(hands: Hands, x: float, pace := 2) -> Trains.Train:
	var train := hands.trains.landing(Vector2(x, 0.5))
	hands.trains.add(train)
	train.pace = pace
	return train

func _advance(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		hands.trains.advance(STEP)
		hands.motion.advance(STEP)

func _puffs_in(hands: Hands, seconds: float) -> int:
	var before := hands.motion.puffed
	_advance(hands, seconds)
	return hands.motion.puffed - before

func _smoke_from_engines() -> void:
	var found := []
	for pace in [1, 2, 3]:
		var hands := _line(60)
		var train := _train(hands, 3, pace)
		check.same(_puffs_in(hands, 3), 0, "a parked train makes no smoke")
		train.goes = true
		_advance(hands, 2)
		found.append(_puffs_in(hands, 4))
		var puff: Dictionary = hands.motion.puffs.back()
		var funnel := hands.trains.cars(train)[0] * Vector2(Shapes.FUNNEL.x, 0)
		check.yes(Vector2(puff.at.x, puff.at.z).distance_to(funnel) < Feel.PUFF_STEP + 0.01 and absf(puff.at.y - Shapes.FUNNEL.y) < 0.001, "smoke comes out of the funnel")
		train.goes = false
		_advance(hands, 2)
		check.same([train.speed, _puffs_in(hands, 3)], [0.0, 0], "and none once the train stands again")
	check.yes(found[0] >= 7 and found[1] > found[0] * 1.6 and found[2] > found[1] * 1.5, "a faster train makes more smoke, found %s" % [found])

func _smoke_in_a_tunnel() -> void:
	var hands := _line(30, {10: "tunnel", 12: "tunnel", 14: "tunnel"})
	_train(hands, 3).goes = true
	_advance(hands, 10)
	var places := hands.motion.puffs.map(func(puff): return puff.at.x)
	check.yes(places.any(func(x): return x < 10) and places.any(func(x): return x > 16), "a train smokes before and behind a tunnel")
	check.same(places.filter(func(x): return x > 10 and x < 16), [], "but not through its hill")

func _smoke_from_houses() -> void:
	var hands := Hands.new()
	hands.layout.put("house", Vector2i(3, 3), 1)
	hands.layout.put("barn", Vector2i(8, 3), 0)
	_advance(hands, 8)
	check.yes(hands.motion.puffed in [9, 10, 11], "a house smokes slowly, found %d puffs" % hands.motion.puffed)
	var chimney: Vector3 = preload("res://view.gd")._standing("house", Vector2i(3, 3), 1) * Shapes.CHIMNEY
	check.yes(hands.motion.puffs.all(func(puff): return puff.at.distance_to(chimney) < 0.001), "out of its chimney, also when it is turned")
	_advance(hands, 400)
	check.same(hands.motion.puffs.size(), Motion.PUFFS, "old smoke makes room for new")

func _crossing(kind: String) -> void:
	var hands := _line(40, {20: "road"} if kind == "road" else {})
	if kind == "street":
		preload("res://tests/roads.gd").draw(hands, [Vector2i(20, -2), Vector2i(20, 2)])
	var crossing := hands.layout.owner_of(Vector2i(20, 0))
	var train := _train(hands, 4)
	_advance(hands, 1)
	check.same(hands.motion.closed, {}, "%s: a parked train far away closes no crossing" % kind)
	train.goes = true
	var seen := []
	for i in 160:
		_advance(hands, 0.1)
		var nose := hands.trains.cars(train)[0].origin.x
		seen.append([hands.motion.closed.keys() == [crossing], nose, nose - train.length()])
	var closed := seen.filter(func(it): return it[0])
	check.yes(closed.size() > 0 and closed[0][1] < 18 and closed[0][1] > 13, "%s: it closes before the train comes" % kind)
	check.yes(seen.all(func(it): return it[0] or it[1] < 19.5 or it[2] > 20), "%s: it is closed as long as a train is on it" % kind)
	check.yes(not seen.back()[0] and seen.back()[2] > 22, "%s: it opens behind the train" % kind)

func _wheels() -> void:
	var hands := _line(30)
	var train := _train(hands, 10)
	train.goes = true
	_advance(hands, 2)
	var from := hands.trains.cars(train)[0].origin.x
	var gone := train.gone
	_advance(hands, 1)
	check.yes(absf(train.gone - gone - (hands.trains.cars(train)[0].origin.x - from)) < 0.001, "the wheels turn as far as the train goes")
	hands.trains.reverse(train)
	_advance(hands, 2)
	gone = train.gone
	_advance(hands, 1)
	check.yes(train.gone < gone - 1, "and back when it goes back")
	hands = Hands.new()
	for x in 9:
		hands.layout.join_street(Vector2i(x, 0), 0)
	var car: Layout.Car = hands.layout.cars[hands.layout.put("car", Vector2i(1, 0), 0)]
	for i in 120:
		hands.cars.advance(STEP)
	check.yes(absf(car.gone - (car.place().origin.x - 1.5)) < 0.001 and car.gone > 1, "those of a car too")

func _knocks() -> void:
	var hands := Hands.new()
	_advance(hands, 5)
	hands.bring(1, "tree", Vector2(4.4, 4.4))
	hands.up(1, Vector2(4.4, 4.4))
	check.same(hands.motion.knocks[-1], Vector3(4.5, 4.5, hands.motion.clock), "a piece that is put down shakes what is beside it")
	var before := hands.motion.knocks.duplicate()
	hands.down(1, Vector2(8.5, 8.5))
	hands.move(1, Vector2(12.5, 8.5))
	hands.up(1, Vector2(12.5, 8.5))
	check.same([hands.layout.pieces.size() > 3, hands.motion.knocks], [true, before], "a line that is drawn does not")
	hands.bring(1, "tree", Vector2(6.4, 4.4))
	hands.cancel(1)
	check.same(hands.motion.knocks, before, "nor does a toy that goes back into its box")

func _saved() -> void:
	var hands := _line(20)
	hands.layout.put("house", Vector2i(3, 3), 1)
	hands.layout.put("tree", Vector2i(7, 3), 1)
	_train(hands, 6)
	var parked := Saved.to_text(hands)
	_advance(hands, 5)
	check.same([hands.motion.puffed > 0, Saved.to_text(hands)], [true, parked], "sway and smoke do not change a table")
	hands.trains.all[0].goes = true
	_advance(hands, 2)
	hands.trains.all[0].goes = false
	_advance(hands, 2)
	# JSON may lose the last digit of any other number.
	hands.trains.all[0].at = 0.25
	var text := Saved.to_text(hands)
	check.same(Saved.to_text(Saved.from_text(text)), text, "a table that is saved and loaded is the same")
	check.yes(not "gone" in text and not "puff" in text, "and says nothing about motion")

func _paused() -> void:
	main.hands.layout.put("house", Vector2i(3, 3), 0)
	main.hands.layout.put("tree", Vector2i(7, 5), 0)
	_wait(3000)
	var seen := func(): return [main.view._lying.get_shader_parameter("clock"), main.view._alive.get_shader_parameter("clock"), main.view._smoky.get_shader_parameter("clock"), main.view._puffs_shown]
	var before: Array = seen.call()
	check.yes(before[0] > 2.9 and before.slice(0, 3) == [before[0], before[0], before[0]] and before[3] > 0, "the toys and the smoke move with one clock, found %s" % [before])
	for i in 20:
		main._process(0.0)
	check.same(seen.call(), before, "and stand still with the game")
	_wait(1000)
	check.yes(seen.call()[0] > before[0] + 0.9, "and go on with it")

func _still_toys() -> void:
	check.same([main.view._painted.get_shader_parameter("clock"), main.view._cabinet.toys.tree.material_override.get_shader_parameter("clock")], [null, null], "without a clock, toys hold still")
	for kind in ["tree", "cow", "pond"]:
		check.same([main.view._held[kind].material_override == main.view._painted, main.view._track[kind].material_override in [main.view._lying, main.view._alive]], [true, true], "a %s holds still in a hand, and moves on the table" % kind)

## A finger takes the same things however far a tree leans.
func _touch_a_tree() -> void:
	var seen := {}
	var drawn := {}
	for moment in 12:
		_wait(370)
		var hit := []
		for x in range(-10, 11):
			for y in range(-20, 6):
				hit.append(main.hands.layout.piece_at(Vector2(7.5, 5.5) + Vector2(x, y) / 10.0) > 0)
		seen[hit] = true
		drawn[str(main.view._lying_shown.tree)] = true
	check.same([seen.size(), drawn.size()], [1, 1], "a tree that sways is touched in the same place, and does not leave its own")
	check.yes(seen.keys()[0].count(true) in range(40, 200), "which is as large as a tree")

func _new_table() -> void:
	main._press("clear")
	_wait(100)
	main._press("speed")
	_wait(3000)
	check.yes(main.view._smoke_of == main.speed.hands.motion and main.view._puffs_shown == main.speed.hands.motion.puffed and main.speed.hands.motion.puffed > 20, "the speed test has its own smoke")
	main._press("back")
	_wait(FRAME)
	check.same([main.view._smoke_of == main.hands.motion, main.view._smoke.multimesh.visible_instance_count], [true, main.hands.motion.puffs.size()], "which goes with it")

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)

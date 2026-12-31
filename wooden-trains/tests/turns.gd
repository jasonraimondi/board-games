extends SceneTree

## The tight curve, the short bends and the wide curve: how they join, how trains run on them, and when a line gets a tight curve.

const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Traffic := preload("res://tests/traffic.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
const NEW := ["tight_curve", "short_right", "short_left", "wide_curve"]
## By kind, where it leads from the middle of the west side of the cell (0, 0), as it is made: the place, and the way out.
const LEADS := {"tight_curve": [Vector2(0.5, 1), Vector2.DOWN], "short_right": [Vector2(2, 1.5), Vector2.RIGHT],
	"short_left": [Vector2(2, -0.5), Vector2.RIGHT], "wide_curve": [Vector2(2.5, 3), Vector2.DOWN]}

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	_ends()
	_there_and_back()
	_ring_of_tight_curves()
	_loop_through_a_cross()
	_side_by_side()
	_shared_cell()
	_tight_only_without_room()
	_no_tight_on_bare_floor()
	_no_loop_too_soon()
	_gap()
	_from_the_box()
	_two_trains()
	_saved()
	_followed()
	check.finish(self, "Turns")

func _ends() -> void:
	for kind in NEW:
		var ends := Kinds.ends(kind, Vector2i.ZERO, 0)
		check.same([Kinds.place_of(ends[0]), ends[0].z, Kinds.place_of(ends[1]), Vector2(Kinds.STEPS[ends[1].z])], [Vector2(0, 0.5), 2, LEADS[kind][0], LEADS[kind][1]], "where a %s leads" % kind)
		for turn in 4:
			var layout := Layout.new()
			var id := layout.put(kind, Vector2i(5, 5), turn)
			for end in layout.ends(id):
				var beside := layout.put("straight", Kinds.cell_ahead(end), end.z)
				check.yes(beside > 0 and layout.next(end).x == beside and layout.is_joined(id), "a straight joins each end of a %s that is turned by %d" % [kind, turn])

## Lays pieces one after the other from this joint on. "-" before a kind means that it is entered through its second end.
func _line(layout: Layout, kinds: Array, joint: Vector3i) -> Vector3i:
	for name: String in kinds:
		var first := 1 if name.begins_with("-") else 0
		var kind := name.trim_prefix("-")
		for turn in 4:
			var end := Kinds.ends(kind, Vector2i.ZERO, turn)[first]
			if end.z == (joint.z + 2) % 4:
				var cell := Vector2i(joint.x - end.x, joint.y - end.y) / 2
				if not layout.put(kind, cell, turn):
					check.yes(false, "there is room for a %s" % name)
				joint = Kinds.ends(kind, cell, turn)[1 - first]
				break
	return joint

const FOUR := ["straight", "straight", "straight", "straight"]

func _there_and_back() -> void:
	for middle in [["tight_curve"], ["-tight_curve"], ["short_right"], ["-short_right"], ["short_left"], ["-short_left"], ["wide_curve"], ["-wide_curve"],
			["tight_curve", "tight_curve"], ["tight_curve", "-tight_curve"], ["-tight_curve", "tight_curve"], ["short_right", "short_left"], ["short_left", "short_right"]]:
		for heading in 4:
			var hands := Hands.new()
			var from := Vector3i(0, 1, 0) if heading % 2 == 0 else Vector3i(1, 0, 1)
			from.z = heading
			_line(hands.layout, FOUR + middle + FOUR, from)
			check.same(hands.layout.loose_ends().size(), 2, "%s make one line" % [middle])
			var train := hands.trains.landing(Kinds.place_of(from) + Vector2(Kinds.STEPS[heading]) * 1.4)
			hands.trains.add(train)
			train.goes = true
			_ride(hands, train, middle)

func _ride(hands: Hands, train: Trains.Train, what: Array) -> void:
	var ids := hands.layout.pieces.keys()
	var ends := [ids[0], ids[-1]]
	var bumps := []
	var last := hands.trains.cars(train)
	var most := {"jump": 0.0, "swing": 0.0, "off the track": 0.0, "apart": 0.0, "into another": 0.0}
	for i in 60 * 40:
		var was_waiting := train.waits > 0
		hands.trains.advance(STEP)
		if train.waits > 0 and not was_waiting:
			bumps.append(train.track[0].x if train.way > 0 else train.track.back().x)
		if bumps.size() == 4:
			break
		var cars := hands.trains.cars(train)
		for car in 3:
			most.jump = maxf(most.jump, cars[car].origin.distance_to(last[car].origin))
			most.swing = maxf(most.swing, absf(angle_difference(cars[car].get_rotation(), last[car].get_rotation())))
			for axle in [-Trains.AXLE, Trains.AXLE]:
				most["off the track"] = maxf(most["off the track"], _off(hands.layout, train, cars[car] * Vector2(axle, 0)))
		for car in [1, 2]:
			most.apart = maxf(most.apart, (cars[car] * Vector2(0.41, 0)).distance_to(cars[car - 1] * Vector2(-0.41, 0)))
			for shared in Geometry2D.intersect_polygons(Trains._outline(cars[car]), Trains._outline(cars[car - 1])):
				most["into another"] = maxf(most["into another"], _area(shared))
		last = cars
	check.yes(bumps.size() == 4 and ends.all(func(id): return id in bumps) and bumps[0] != bumps[1] and bumps[0] == bumps[2], "a train runs through %s to both ends, twice, found %s" % [what, bumps])
	check.yes(most.jump <= Feel.CRUISE * STEP + 0.001 and most.swing <= 0.08, "without a jump or a jerk on %s, found %s" % [what, most])
	check.yes(most["off the track"] < 0.02 and most.apart < 0.5 and most["into another"] < 0.003, "and its wagons stay on the track, together and out of each other on %s, found %s" % [what, most])

static func _area(polygon: PackedVector2Array) -> float:
	var twice := 0.0
	for i in polygon.size():
		twice += polygon[i - 1].cross(polygon[i])
	return absf(twice) / 2

## From here to the middle line of the nearest track.
func _off(layout: Layout, train: Trains.Train, at: Vector2) -> float:
	var nearest := INF
	for entry in train.track:
		var parts := ceili(layout.length(entry.x) / 0.02)
		for i in parts + 1:
			nearest = minf(nearest, at.distance_to(layout.spot(entry.x, layout.length(entry.x) * i / parts).origin))
	return nearest

## The smallest ring, only a little longer than a train.
func _ring_of_tight_curves() -> void:
	var hands := Hands.new()
	_line(hands.layout, ["tight_curve", "tight_curve", "tight_curve", "tight_curve"], Vector3i(0, 1, 0))
	check.same([hands.layout.pieces.size(), hands.layout.loose_ends()], [4, []], "four tight curves close in two by two cells")
	for crashes in [false, true]:
		hands.trains.let_crash(crashes)
		hands.trains.clear()
		var train := hands.trains.landing(Vector2(0.5, 0.1))
		hands.trains.add(train)
		train.goes = true
		var gone := 0.0
		var touched := 0
		for i in 600:
			var before := hands.trains.cars(train)[0].origin
			hands.trains.advance(STEP)
			gone += before.distance_to(hands.trains.cars(train)[0].origin)
			touched += int(_touches_itself(hands, train))
		check.yes(hands.trains.all == [train] and gone > 15 and touched == 0, "a train goes round on it and does not touch itself, crashes %s, found %.1f cells" % [crashes, gone])

func _touches_itself(hands: Hands, train: Trains.Train) -> bool:
	var cars := hands.trains.cars(train)
	return Traffic._touch([cars[0]] as Array[Transform2D], [cars[2]] as Array[Transform2D])

## A train that comes back to a cross while its last wagon has only just left it.
func _loop_through_a_cross() -> void:
	for crashes in [false, true]:
		var hands := Hands.new()
		hands.trains.let_crash(crashes)
		_line(hands.layout, FOUR + ["cross", "tight_curve", "tight_curve", "tight_curve"], Vector3i(-8, 1, 0))
		_line(hands.layout, FOUR, Vector3i(1, 0, 3))
		check.same(hands.layout.loose_ends().size(), 2, "three tight curves lead back to a cross")
		var train := hands.trains.landing(Vector2(-2.5, 0.5))
		hands.trains.add(train)
		train.goes = true
		var ends := {}
		var touched := 0
		for i in 60 * 30:
			hands.trains.advance(STEP)
			touched += int(_touches_itself(hands, train))
			if train.waits > 0:
				ends[train.track[0].x if train.way > 0 else train.track.back().x] = true
		check.same([ends.size(), touched, hands.trains.all.size()], [2, 0, 1], "a train runs through the loop both ways and does not touch itself, crashes %s" % crashes)

## A wide curve around a curve in every turn, with a train on each, that start together and meet.
func _side_by_side() -> void:
	for turn in 4:
		for crashes in [false, true]:
			var hands := Hands.new()
			hands.trains.let_crash(crashes)
			var ahead := Vector2i(Kinds.STEPS[turn])
			var aside := Vector2i(Kinds.STEPS[(turn + 1) % 4])
			var outer := hands.layout.put("wide_curve", Vector2i.ZERO, turn)
			var inner := hands.layout.put("curve", aside, turn)
			check.yes(outer > 0 and inner > 0, "a curve fits into the wide one, turned by %d" % turn)
			var nearest := INF
			for i in 41:
				for j in 41:
					nearest = minf(nearest, hands.layout.spot(outer, hands.layout.length(outer) * i / 40).origin.distance_to(hands.layout.spot(inner, hands.layout.length(inner) * j / 40).origin))
			check.yes(absf(nearest - 1) < 0.01, "their tracks stay one cell apart, found %.3f" % nearest)
			var trains := []
			for id in [outer, inner]:
				for end in hands.layout.ends(id):
					_line(hands.layout, FOUR, end)
			for row in [Vector2i.ZERO, aside]:
				var at := Vector2(row - ahead * 2) + Vector2(0.5, 0.5)
				var train := hands.trains.landing(at)
				train.goes = true
				hands.trains.add(train)
				trains.append(train)
			if turn % 2:
				hands.trains.reverse(trains[1])
			var touched := 0
			var beside := 0
			for i in 60 * 30:
				hands.trains.advance(STEP)
				var cars := trains.map(hands.trains.cars)
				touched += int(Traffic._touch(cars[0], cars[1]))
				beside += int(trains[0].track.any(func(entry): return entry.x == outer) and trains[1].track.any(func(entry): return entry.x == inner))
			check.yes(touched == 0 and hands.trains.loose.is_empty() and beside > 60, "two trains pass on them without touching, for %d frames" % beside)

func _shared_cell() -> void:
	for turn in 4:
		var layout := Layout.new()
		var wide := layout.put("wide_curve", Vector2i.ZERO, turn)
		var shared := Kinds.turned(Vector2i(1, 1), turn)
		var fitting := []
		for kind in Kinds.ALL:
			if not kind in Kinds.Scenery.WALKERS and kind != "water":
				for other in 4:
					for cell in Kinds.cells(kind, Vector2i.ZERO, other):
						if layout.fits(kind, shared - cell, other):
							fitting.append([kind, shared - cell, other])
		var aside := Vector2i(Kinds.STEPS[(turn + 1) % 4])
		check.same(fitting, [["curve", aside, turn]], "only the curve inside fits into the cell that the wide curve passes through")
		check.yes(not layout.is_free(shared), "which is not free")
		var curve := layout.put("curve", aside, turn)
		var corner := Vector2(shared) + Vector2(0.5, 0.5)
		var out := (Vector2(0.4, -0.4)).rotated(turn * PI / 2)
		check.same([layout.piece_at(corner + out), layout.piece_at(corner - out)], [wide, curve], "a finger there takes the nearer of the two")
		layout.take(curve)
		check.same([layout.piece_at(corner - out), layout.is_free(shared)], [wide, false], "without the curve, the wide one")
		layout.take(wide)
		check.same([layout.is_free(shared), layout._owners.size()], [true, 0], "and nothing stays behind")

func _draw(hands: Hands, points: Array) -> void:
	hands.down(1, points[0])
	for i in range(1, points.size()):
		for step in 30:
			hands.move(1, points[i - 1].lerp(points[i], (step + 1) / 30.0))

func _count(layout: Layout, kind: String) -> int:
	return layout.pieces.values().filter(func(piece): return piece.kind == kind).size()

## A finger that goes four cells ahead and then turns off, to both sides and in every direction.
func _tight_only_without_room() -> void:
	for heading in 4:
		for side in [1, -1]:
			var place := func(x: float, y: float) -> Vector2: return Vector2(0.5, 0.5) + Vector2(x, y * side).rotated(heading * PI / 2)
			var cell := func(x: int, y: int) -> Vector2i: return Vector2i(place.call(x, y).floor())
			for case in ["on a bare floor", "between trees with room for a curve", "in front of a track beside it"]:
				var hands := Hands.new()
				if "trees" in case:
					for tree in [[3, 1], [5, 1], [3, 2], [5, 2], [5, 0]]:
						hands.layout.put("tree", cell.call(tree[0], tree[1]), 0)
				elif "track" in case:
					for x in range(-1, 9):
						hands.layout.put("straight", cell.call(x, 1), heading)
				_draw(hands, [place.call(0, 0), place.call(4, 0), place.call(4, 6)])
				var turns := [_count(hands.layout, "tight_curve"), _count(hands.layout, "curve"), _count(hands.layout, "tree")]
				var wanted: Array = {"on a bare floor": [0, 1, 0], "between trees with room for a curve": [0, 1, 5], "in front of a track beside it": [1, 0, 0]}[case]
				check.same([turns, hands.strokes[1].end()], [wanted, _joint(place.call(4, 5.5), (heading + side + 4) % 4)], "a line that turns %s, heading %d, side %d" % [case, heading, side])
				hands.up(1, place.call(4, 6))

func _joint(at: Vector2, heading: int) -> Vector3i:
	return Vector3i(roundi(at.x * 2), roundi(at.y * 2), heading)

func _no_tight_on_bare_floor() -> void:
	seed(41)
	var tight := 0
	var curves := 0
	for i in 300:
		var hands := Hands.new()
		var points := [Vector2.ZERO]
		# Always outward, so that the line never meets itself.
		for leg in 6:
			points.append(points[-1] + (Vector2.RIGHT if leg % 2 == 0 else Vector2.DOWN) * randf_range(2.5, 6))
		_draw(hands, points.map(func(at): return at + Vector2(randfn(0, 0.2), randfn(0, 0.2))))
		tight += _count(hands.layout, "tight_curve")
		curves += _count(hands.layout, "curve")
	check.yes(tight == 0 and curves > 1000, "a line on bare floor turns with curves alone, found %d and %d tight ones" % [curves, tight])

## A line that turns tightly soon comes back near its start, where nobody means a loop yet.
func _no_loop_too_soon() -> void:
	for before in 3:
		for after in range(1, 6):
			var hands := Hands.new()
			# The last straight is drawn, so that the line can go on from it.
			var end := _line(hands.layout, FOUR.slice(0, before) + ["tight_curve"], Vector3i(-2 * before, 1, 0))
			var at := Kinds.place_of(end)
			var laid := hands.layout.pieces.size()
			_draw(hands, [at + Vector2(0, 0.4), at + Vector2(0, after)])
			hands.up(1, at + Vector2(0, after))
			check.same([_count(hands.layout, "straight") + 1, hands.layout.loose_ends().size()], [hands.layout.pieces.size(), 2], "%d straights, a tight curve and %d more straights stay a line" % [before, after])
			check.yes(hands.layout.pieces.size() > laid, "which was drawn")

## Two ends that no curve can join: the game adds a tight one, but a curve wherever that fits.
func _gap() -> void:
	for case in [[Vector3i(1, 2, 3), "tight_curve"], [Vector3i(3, 4, 3), "curve"], [Vector3i(1, 0, 1), "tight_curve"], [Vector3i(3, -2, 1), "curve"]]:
		var hands := Hands.new()
		_line(hands.layout, FOUR, Vector3i(-8, 1, 0))
		var other: Vector3i = case[0]
		_line(hands.layout, FOUR, Kinds.opposite(other))
		var before := hands.layout.pieces.size()
		# Only touches the floor beside the first end and moves a little, as a person does who wants to join them.
		_draw(hands, [Vector2(0.1, 0.5), Vector2(0.5, 0.5)])
		var plan: Dictionary = hands.strokes[1].plan()
		check.same([plan.take.size(), plan.put.map(func(piece): return piece[0])], [_count(hands.layout, "straight") - 8, [case[1]]], "the game offers a %s between the ends" % case[1])
		hands.up(1, Vector2(0.5, 0.5))
		check.same([hands.layout.pieces.size(), hands.layout.loose_ends().size()], [before + 1, 2], "and lays it")

## A toy that is held near an end joins it, and in a gap both.
func _from_the_box() -> void:
	seed(7)
	for kind in NEW:
		var joined := 0
		for i in 100:
			var hands := Hands.new()
			_line(hands.layout, FOUR, Vector3i(-8, 1, 0))
			var at := Vector2(0, 0.5) + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 1.5)
			hands.bring(1, kind, at)
			hands.up(1, at)
			joined += int(hands.layout.next(Vector3i(0, 1, 0)) != Vector2i.ZERO)
		check.same(joined, 100, "a %s that is dropped within 1.5 cells of an end joins it" % kind)
		for turn in 4:
			var hands := Hands.new()
			for end in Kinds.ends(kind, Vector2i.ZERO, turn):
				_line(hands.layout, FOUR, end)
			var middle := Kinds.middle(kind, turn)
			hands.bring(1, kind, middle + Vector2(0.3, 0.2))
			hands.up(1, middle + Vector2(0.3, 0.2))
			check.same([_count(hands.layout, kind), hands.layout.pieces.size(), hands.layout.loose_ends().size()], [1, 9, 2], "a %s that is dropped into its gap, turned by %d, joins both ends" % [kind, turn])

func _two_trains() -> void:
	for kind in NEW:
		for crashes in [false, true]:
			var hands := Hands.new()
			hands.trains.let_crash(crashes)
			var end := _line(hands.layout, FOUR + FOUR + [kind] + FOUR + FOUR, Vector3i(0, 1, 0))
			for at in [Vector2(1.4, 0.5), Kinds.place_of(end) - Vector2(Kinds.STEPS[end.z]) * 1.4]:
				var train := hands.trains.landing(at)
				train.color = hands.next_color()
				hands.trains.add(train)
			var turned: int = hands.layout.pieces.keys()[8]
			for i in 2:
				var train: Trains.Train = hands.trains.all[i]
				# Whichever way it lies, it goes to the other one.
				var front := hands.trains.cars(train)[0].origin
				var back := hands.trains.cars(train)[2].origin
				var goal := hands.trains.cars(hands.trains.all[1 - i])[1].origin
				if front.distance_to(goal) > back.distance_to(goal):
					hands.trains.reverse(train)
				train.goes = true
			var touched := 0
			var on_it := 0
			for i in 60 * 20:
				hands.trains.advance(STEP)
				if hands.trains.all.size() < 2:
					break
				var cars := hands.trains.all.map(hands.trains.cars)
				touched += int(Traffic._touch(cars[0], cars[1]))
				on_it += int(hands.trains.all.any(func(train): return train.track.any(func(entry): return entry.x == turned)))
			if crashes:
				check.same([hands.trains.all.size(), hands.trains.loose.size()], [0, 2], "two trains that meet at a %s fall off with crashes on" % kind)
			else:
				check.yes(touched == 0 and hands.trains.all.size() == 2 and on_it > 100, "and wait for each other without")

func _saved() -> void:
	var hands := Hands.new()
	_line(hands.layout, FOUR + ["tight_curve", "short_left", "straight", "-short_right", "-tight_curve", "straight", "wide_curve"] + FOUR, Vector3i(0, 1, 0))
	var wide: int = hands.layout.pieces.keys().filter(func(id): return hands.layout.pieces[id].kind == "wide_curve")[0]
	var piece: Dictionary = hands.layout.pieces[wide]
	var curve := hands.layout.put("curve", piece.cell + Kinds.STEPS[(piece.turn + 1) % 4], piece.turn)
	for end in hands.layout.ends(curve):
		_line(hands.layout, ["straight", "straight"], end)
	for id in [wide, curve]:
		var train := hands.trains.landing(hands.layout.spot(id, hands.layout.length(id) / 2).origin)
		train.color = hands.next_color()
		hands.trains.add(train)
	var again := Saved.from_text(Saved.to_text(hands))
	check.same([again.layout.pieces, again.trains.all.map(func(train): return [train.track, train.at])], [hands.layout.pieces, hands.trains.all.map(func(train): return [train.track, train.at])], "a table with all of them, and trains side by side, is the same after a restart")

func _followed() -> void:
	root.size = Vector2i(1920, 1080)
	Saved.path = "user://turns-test.json"
	DirAccess.remove_absolute(Saved.path)
	var main: Node2D = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	_line(main.hands.layout, ["straight", "straight", "tight_curve", "straight", "straight", "tight_curve", "short_right", "tight_curve", "straight", "tight_curve"], Vector3i(6, 9, 0))
	check.same(main.hands.layout.loose_ends(), [], "a ring of tight curves with a short bend closes")
	var train: Trains.Train = main.hands.trains.landing(Vector2(4, 4.5))
	train.goes = true
	main.hands.trains.add(train)
	main._press("follow 0")
	for i in 90:
		main._process(STEP)
	var furthest := 0.0
	for i in 600:
		main._process(STEP)
		var middle: Vector3 = Vector3(main.hands.trains.cars(train)[0].origin.x, 0, main.hands.trains.cars(train)[0].origin.y)
		furthest = maxf(furthest, main.view.camera.unproject_position(middle).distance_to(Vector2(960, 540)))
	check.yes(main.follow.train == train and furthest < 1, "the screen keeps the engine in the middle through tight turns, found %.1f pixels" % furthest)
	main.free()
	DirAccess.remove_absolute(Saved.path)

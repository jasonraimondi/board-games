extends SceneTree

## The birds of a birdhouse: that there are always six, where they sit, what scares them, and that none jumps or is lost when it moves or goes.

const Birds := preload("res://birds.gd")
const BirdsView := preload("res://birds_view.gd")
const Climb := preload("res://climb.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const OnFloor := preload("res://tests/ball.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const View := preload("res://view.gd")
const STEP := 1 / 60.0
const FRAME := 16
const BEGAN := 1
const ENDED := 3
## In cells for each frame. That is 18 cells in a second.
const FASTEST := 0.3
const PICTURE := Rect2(-6, -4, 28, 16)

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
## Everything that went wrong in a long run, each once.
var wrong := {}
var _before := {}

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(3)
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	_opens_with_them()
	_from_a_drawer()
	_on_the_wood()
	_in_sight()
	_on_the_board()
	_change_places()
	_scared()
	_trains_and_the_rescue_train()
	_horn()
	_people()
	_moves()
	_goes_and_comes_back()
	_colors()
	_loses_its_place()
	_below_a_control()
	_finger_stays()
	_no_room()
	_over_the_toys()
	_over_the_castle()
	_behind_the_castle()
	_all_at_once()
	_ten_minutes()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://birds-test.json"
	DirAccess.remove_absolute(Saved.path)
	_open()
	_touches()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Birds")

func _tick(hands: Hands, pointers := [], delta := STEP) -> void:
	hands.trains.advance(delta)
	hands.walkers.advance(delta, pointers)
	hands.move_birds(delta, pointers)
	_look(hands, delta)

func _for(hands: Hands, seconds: float, pointers := []) -> void:
	for i in roundi(seconds / STEP):
		_tick(hands, pointers)

## The seconds until this is so, or INF.
func _until(hands: Hands, done: Callable, pointers := [], most := 30.0) -> float:
	for i in roundi(most / STEP):
		if done.call():
			return i * STEP
		_tick(hands, pointers)
	return INF

## What must be so in every frame.
func _look(hands: Hands, delta: float) -> void:
	var now := {}
	for bird in hands.birds.all():
		now[bird] = bird.at
		if _before.has(bird) and _before[bird].distance_to(bird.at) > FASTEST * delta / STEP:
			wrong["a bird jumps"] = _before[bird].distance_to(bird.at)
		if not bird.flies and not _sits_well(hands, bird):
			wrong["a bird sits on %s" % _below(hands, bird)] = bird.at
	_before = now
	for id in hands.layout.pieces:
		if hands.layout.pieces[id].kind == "birdhouse" and (not hands.birds.flocks.has(id) or hands.birds.flocks[id].birds.size() != 6):
			wrong["a birdhouse without its six"] = true

func _sits_well(hands: Hands, bird: Birds.Bird) -> bool:
	if bird.perch == Birds.FLOOR:
		return bird.at.y == 0 and _below(hands, bird).is_empty()
	return hands.layout.pieces.has(bird.perch.x) and bird.at.is_equal_approx(Birds.perch_on(hands.layout.pieces[bird.perch.x], bird.perch.y))

## The kinds of all pieces whose cells have the bird, also of a bridge over it.
func _below(hands: Hands, bird: Birds.Bird) -> Array:
	var cell := Vector2i(floori(bird.at.x), floori(bird.at.z))
	return hands.layout.pieces.keys().filter(func(id): return not hands.layout.walkers.has(id) and cell in hands.layout.cells_of(id) + hands.layout.deck_cells_of(id)).map(func(id): return hands.layout.pieces[id].kind)

func _nothing_wrong(what: String) -> void:
	check.same(wrong, {}, what)
	wrong.clear()

static func _table(pieces: Array) -> Hands:
	var hands := Hands.new()
	hands.trains.seen_floor = func(): return [PICTURE, []]
	for piece in pieces:
		hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3] if piece.size() > 3 else 0)
	return hands

static func _village() -> Hands:
	return _table([["birdhouse", 8, 4], ["tree", 6, 3], ["house", 10, 3], ["round_tree", 9, 7], ["barn", 4, 5]])

static func _sitting(hands: Hands) -> Array:
	return hands.birds.all().filter(func(bird): return not bird.flies)

func _one_on_the_floor(hands: Hands) -> Birds.Bird:
	var on_floor := func(): return _sitting(hands).filter(func(bird): return bird.perch == Birds.FLOOR)
	_until(hands, func(): return on_floor.call().size() > 0, [], 300)
	return on_floor.call()[0]

static func _beside(hands: Hands, bird: Birds.Bird, kind: String, away: float) -> Vector2:
	var places := range(8).map(func(i): return _flat(bird.at) + Vector2.from_angle(i * PI / 4) * away)
	return places.filter(func(at): return hands.layout.fits(kind, Vector2i(at.floor()), 0) and hands.layout.is_open(kind, at))[0]

static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

func _opens_with_them() -> void:
	var hands := _village()
	_tick(hands)
	check.same([hands.birds.all().size(), _sitting(hands).size()], [6, 6], "a table that opens has six birds, and all sit")
	var again := Saved.from_text(Saved.to_text(hands))
	_tick(again)
	check.same([again.birds.all().size(), again.layout.pieces.size()], [6, 5], "after a restart too, and they are no pieces")
	var alone := _table([["birdhouse", 3, 3]])
	_tick(alone)
	check.same(_sitting(alone).size(), 6, "a birdhouse and nothing else")
	var places := _sitting(alone).map(func(bird): return bird.at)
	check.yes(places.all(func(one): return places.filter(func(other): return other.distance_to(one) < 0.15).size() == 1), "and none sits in another one")
	_tick(_table([["birdhouse", 3, 3], ["birdhouse", 5, 3]]))
	_nothing_wrong("a table opens")

func _from_a_drawer() -> void:
	var hands := _table([["tree", 6, 3]])
	_tick(hands)
	check.same(hands.birds.all().size(), 0, "no birdhouse, no birds")
	hands.bring(1, "birdhouse", Vector2(8.5, 4.5))
	_tick(hands)
	check.same(hands.birds.all().size(), 0, "nor for one in a hand that was never on the table")
	hands.up(1, Vector2(8.5, 4.5))
	hands.move_birds(STEP, [])
	var birds := hands.birds.all()
	check.yes(birds.size() == 6 and birds.all(func(bird): return not PICTURE.has_point(Birds._seen_at(bird.at))), "six come from outside the picture, at %s" % [birds.map(func(bird): return bird.at)])
	check.yes(_until(hands, func(): return _sitting(hands).size() == 6) < 15, "and settle")
	_nothing_wrong("new birds")

## Each place on a toy is on the wood that is drawn there.
func _on_the_wood() -> void:
	for scale in Sizes.SCALES:
		Sizes.show(scale)
		for kind in Birds.PERCHES:
			for turn in 4:
				var pose := View._standing(kind, Vector2i(3, 2), turn)
				var faces := (Shapes.tree() if kind == "tree" else Shapes.piece(kind)).get_faces()
				for number in Birds.PERCHES[kind].size():
					var at := Birds.perch_on({"kind": kind, "cell": Vector2i(3, 2), "turn": turn}, number)
					var top := 0.0
					for i in range(0, faces.size(), 3):
						var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(at.x, 9, at.z), Vector3.DOWN, pose * faces[i], pose * faces[i + 1], pose * faces[i + 2])
						if hit != null:
							top = maxf(top, hit.y)
					if absf(top - at.y) > 0.035:
						check.same(at.y, top, "%s: place %d on a %s, turned %d" % [scale, number, kind, turn])
	Sizes.show(Sizes.USUAL)
	var hands := _village()
	_tick(hands)
	var on_house := _sitting(hands).filter(func(bird): return bird.perch != Birds.FLOOR).size()
	Sizes.show("smaller")
	_for(hands, 20)
	Sizes.show(Sizes.USUAL)
	check.yes(on_house > 0, "some sat on toys")
	_nothing_wrong("another size of the toys makes them fly to the new places")

## Behind a tree and behind a bridge only the top of its head would be seen.
func _in_sight() -> void:
	var hands := _table([["birdhouse", 8, 4], ["tree", 7, 6], ["bridge", 9, 6]])
	var cells := {}
	for i in 5000:
		var at := hands.birds._on_bare_floor(Vector2(8.5, 4.5))
		if at.is_finite():
			cells[Vector2i(_flat(at).floor())] = true
	check.same(range(5, 12).map(func(x): return cells.has(Vector2i(x, 5))), [true, true, false, true, false, false, false], "nobody lands right behind a tree or a bridge, but beside them")

func _on_the_board() -> void:
	var found := []
	for turn in 4:
		var hands := _table([["birdhouse", 8, 4, turn]])
		found.append(_until(hands, func(): return _sitting(hands).any(func(bird): return bird.at.y > 0.5 and bird.at.y < 0.8), [], 200) < 200)
	check.same(found, [true, true, false, true], "a bird sits on the board of a birdhouse, but not if that is turned round and the roof hides it")
	_nothing_wrong("the board")

func _change_places() -> void:
	var hands := _village()
	_tick(hands)
	var seen := {}
	var flew := 0
	for i in 300 * 60:
		_tick(hands)
		for bird in hands.birds.all():
			if not bird.flies:
				seen[hands.layout.pieces[bird.perch.x].kind if bird.perch != Birds.FLOOR else "floor"] = true
				if _flat(bird.at).distance_to(Vector2(8.5, 4.5)) > 5:
					wrong["too far away"] = bird.at
		flew += int(_sitting(hands).size() < 6)
	var kinds := seen.keys()
	kinds.sort()
	check.same(kinds, ["barn", "birdhouse", "floor", "house", "round_tree", "tree"], "in five minutes they have sat everywhere")
	check.yes(flew > 500 and flew < 300 * 60 * 0.6, "and now and then one flies, in %d of 18000 frames" % flew)
	_nothing_wrong("five minutes")

## A finger is near a bird where the bird is seen, not where it stands.
func _scared() -> void:
	var hands := _village()
	_tick(hands)
	var high := []
	_until(hands, func():
		high.assign(_sitting(hands).filter(func(bird): return bird.at.y > 0.9))
		return not high.is_empty(), [], 300)
	var finger := Birds._seen_at(high[0].at) - Vector2(0, 1)
	check.yes(_until(hands, func(): return high[0].flies, [finger], 1) < 0.15, "a finger beside the place where it is seen makes it fly up at once")
	for kind in ["dog", "shepherd"]:
		hands = _table([["birdhouse", 8, 4]])
		_tick(hands)
		var bird: Birds.Bird = _one_on_the_floor(hands)
		var dog := OnFloor.animal(hands, kind, _beside(hands, bird, kind, 1.1))
		for i in 12:
			hands.move_birds(STEP, [])
		check.yes(not bird.flies, "%s: one that stands there scares nobody" % kind)
		hands.layout.walkers[dog].goal = hands.layout.walkers[dog].at + Vector2(-0.2, 0)
		for i in 7:
			hands.move_birds(STEP, [])
		check.yes(bird.flies, "%s: one that walks does" % kind)
	hands = _table([["birdhouse", 8, 4]])
	for x in range(0, 17):
		hands.layout.put("straight", Vector2i(x, 5), 0)
	_tick(hands)
	var train := hands.trains.landing(Vector2(2, 5.5), Trains.Train.new())
	hands.trains.add(train)
	_for(hands, 1)
	check.same(_sitting(hands).size(), 6, "a train that stands scares nobody")
	var beside := _one_on_the_floor(hands)
	beside.at = Vector3(12.5, 0, 6.4)
	beside.rest = 99
	_before.clear()
	train.goes = true
	var nearest := INF
	var flew := false
	for i in 8 * 60:
		_tick(hands)
		flew = flew or _sitting(hands).size() < 6
		for car in hands.trains.cars(train):
			for bird in _sitting(hands):
				nearest = minf(nearest, car.origin.distance_to(_flat(bird.at)))
	check.yes(beside.flies or beside.at != Vector3(12.5, 0, 6.4), "the one beside the track has gone")
	check.yes(flew and nearest > 0.7, "but one that drives does, and comes no nearer than %.2f to one that sits" % nearest)
	_nothing_wrong("a scare")

func _trains_and_the_rescue_train() -> void:
	var hands := _table([["birdhouse", 8, 4]])
	for x in range(0, 17):
		hands.layout.put("straight", Vector2i(x, 5), 0)
	var train := hands.trains.landing(Vector2(3, 5.5), Trains.Train.new())
	hands.trains.add(train)
	train.goes = true
	_until(hands, func(): return hands.trains.cars(train)[0].origin.x > 8)
	train.goes = false
	_for(hands, 3)
	var bird := _one_on_the_floor(hands)
	bird.at = Vector3(hands.trains.cars(train)[0].origin.x, 0, 6.4)
	bird.rest = 99
	_before.clear()
	_for(hands, 1)
	check.yes(not bird.flies, "a train that has stopped scares nobody any more")
	hands.rescue.cars.assign([Transform2D(0, _flat(bird.at) - Vector2(0, 0.9))])
	_for(hands, 0.2)
	check.yes(bird.flies, "the rescue train does")
	_nothing_wrong("a train that stops, and the rescue train")

func _horn() -> void:
	var hands := _table([["birdhouse", 8, 4]])
	for x in range(0, 17):
		hands.layout.put("straight", Vector2i(x, 7), 0)
	var train := hands.trains.landing(Vector2(8, 7.5), Trains.Train.new())
	hands.trains.add(train)
	_tick(hands)
	hands.birds.hear("bell", train)
	check.same(_sitting(hands).size(), 6, "a bell scares nobody")
	hands.birds.hear("horn", null)
	check.same(_sitting(hands).size(), 6, "nor does a horn without a train")
	var engine := hands.trains.cars(train)[0].origin
	var near := _sitting(hands).filter(func(bird): return _flat(bird.at).distance_to(engine) < 4).size()
	hands.birds.hear("horn", train)
	check.yes(near > 2 and _sitting(hands).size() <= 6 - near, "the horn makes those near the engine fly up")
	check.yes(_until(hands, func(): return _sitting(hands).size() == 6) < 15, "and they settle again")
	_nothing_wrong("the horn")

## Whoever walks has the way, and nobody walks around a bird.
func _people() -> void:
	var hands := _table([["birdhouse", 8, 4]])
	_tick(hands)
	var bird: Birds.Bird = _one_on_the_floor(hands)
	var at := _flat(bird.at)
	check.yes(hands.layout.is_open("girl", at) and not hands.layout.is_crowded(0.25, at, at, 0), "a bird takes no room")
	OnFloor.animal(hands, "girl", _beside(hands, bird, "girl", 0.5))
	for i in 7:
		hands.move_birds(STEP, [])
	check.yes(bird.flies, "and makes way for a girl")
	_nothing_wrong("people")

func _moves() -> void:
	var hands := _table([["birdhouse", 1, 1], ["tree", 3, 1], ["house", 17, 9], ["tree", 15, 10]])
	_tick(hands)
	var birds := hands.birds.all()
	hands._pick_up(1, hands.layout.find("birdhouse"), Vector2(1.5, 1.5))
	_tick(hands)
	check.yes(hands.birds.all() == birds and birds.all(func(bird): return bird.flies or _below(hands, bird) == ["tree"] or bird.perch == Birds.FLOOR), "all are there while a finger holds it")
	for i in 120:
		hands.move(1, Vector2(1.5, 1.5).lerp(Vector2(16.5, 7.5), i / 119.0))
		_tick(hands)
	check.yes(birds.all(func(bird): return _flat(bird.at).distance_to(Vector2(1.5, 1.5)) < 7), "they wait where it was")
	_until(hands, func(): return _sitting(hands).size() == 6)
	for bird in birds:
		bird.rest = 99
	hands.up(1, Vector2(16.5, 7.5))
	_tick(hands)
	check.same(hands.birds.all(), birds, "the same six belong to it where it is put down")
	var arrives := _until(hands, func(): return birds.all(func(bird): return not bird.flies and _flat(bird.at).distance_to(Vector2(16.5, 7.5)) <= 5))
	check.yes(arrives < 15, "and follow it there, in %.1f s" % arrives)
	hands._pick_up(1, hands.layout.find("birdhouse"), Vector2(16.5, 7.5))
	_for(hands, 0.5)
	hands.cancel(1)
	_tick(hands)
	check.same(hands.birds.all(), birds, "they stay with one that goes back to its place")
	_nothing_wrong("a birdhouse moves")

func _goes_and_comes_back() -> void:
	for how in ["eraser", "bin"]:
		var hands := _village()
		_tick(hands)
		var birds := hands.birds.all()
		var id := hands.layout.find("birdhouse")
		if how == "eraser":
			hands.erase(id)
		else:
			hands._pick_up(1, id, Vector2(8.5, 4.5))
			hands.throw_away(1)
		_tick(hands)
		check.same([hands.birds.all() == birds, _sitting(hands).size()], [true, 0], "%s: all fly off" % how)
		var last_seen := []
		for i in 20 * 60:
			var there := hands.birds.all()
			_tick(hands)
			for bird in there:
				if bird not in hands.birds.all():
					last_seen.append(PICTURE.has_point(Birds._seen_at(bird.at)))
		check.same(last_seen, [false, false, false, false, false, false], "%s: each is gone only outside the picture" % how)
		hands.take_back()
		_tick(hands)
		check.same(hands.birds.all().size(), 6, "%s: taken back, six come again" % how)
		check.yes(_until(hands, func(): return _sitting(hands).size() == 6) < 15, "%s: and settle" % how)
		birds = hands.birds.all()
		hands.erase(hands.layout.find("birdhouse"))
		_for(hands, 0.5)
		hands.take_back()
		_tick(hands)
		check.same(hands.birds.all(), birds, "%s: those who were on their way turn round" % how)
		hands.clear()
		_for(hands, 1)
		hands.trains.seen_floor = func(): return [PICTURE.grow(8), []]
		while hands.birds.all():
			var there := hands.birds.all()
			_tick(hands)
			for bird in there:
				if bird not in hands.birds.all() and PICTURE.grow(8).has_point(Birds._seen_at(bird.at)):
					wrong["a bird is gone in the picture"] = true
		check.same(hands.birds.all().size(), 0, "%s: an empty table has none" % how)
	_nothing_wrong("a birdhouse goes")

## Two of each color, also when some have gone and some have come back.
func _colors() -> void:
	var hands := _village()
	var drawn := BirdsView.new(func(_mesh): return null)
	_tick(hands)
	hands.erase(hands.layout.find("birdhouse"))
	_tick(hands)
	hands.birds.leaving[0].birds.remove_at(0)
	hands.birds.leaving[0].birds.remove_at(2)
	var shown := drawn.poses(hands)
	check.same(["flies 0", "flies 1", "flies 2"].map(func(shape): return shown.get(shape, []).size()), [0, 2, 2], "nobody changes color when another one has gone")
	hands.take_back()
	_tick(hands)
	shown = drawn.poses(hands)
	check.same(["flies 0", "flies 1", "flies 2"].map(func(shape): return shown.get(shape, []).size()), [2, 2, 2], "and new ones have the colors that are missing")

func _loses_its_place() -> void:
	var hands := _table([["birdhouse", 8, 4], ["tree", 7, 2]])
	var tree := hands.layout.find("tree")
	check.yes(_until(hands, func(): return _sitting(hands).any(func(bird): return bird.perch.x == tree), [], 300) < 300, "one sits on the tree")
	var bird: Birds.Bird = _sitting(hands).filter(func(one): return one.perch.x == tree)[0]
	hands._pick_up(1, tree, Vector2(7.5, 2.5))
	_tick(hands)
	check.yes(bird.flies, "it flies up when a hand takes the tree")
	hands.cancel(1)
	check.yes(_until(hands, func(): return _sitting(hands).size() == 6) < 15, "all sit")
	bird.to = Birds.perch_on(hands.layout.pieces[hands.layout.find("tree")], 0)
	bird.perch = Vector2i(hands.layout.find("tree"), 0)
	hands.birds._set_out(bird, bird.to, true)
	_until(hands, func(): return bird.time - bird.age < 0.1)
	hands.erase(bird.perch.x)
	_for(hands, 0.5)
	check.yes(bird.flies, "and turns round if the tree goes just before it lands")
	check.yes(_until(hands, func(): return _sitting(hands).size() == 6) < 15, "all sit again")
	var low: Birds.Bird = _one_on_the_floor(hands)
	hands.layout.put("street", Vector2i(_flat(low.at).floor()), 0)
	_tick(hands)
	check.yes(low.flies, "one on the floor flies up from a road that is drawn there")
	hands = _table([["birdhouse", 8, 4]])
	for kind in Kinds.ALL:
		if kind in Hands.Scenery.WALKERS:
			continue
		var table := _table([[kind, 5, 5]])
		for cell in table.layout.cells_of(1) + table.layout.deck_cells_of(1):
			if table.birds._is_bare(cell):
				check.yes(false, "%s: nobody lands in %s" % [kind, cell])
	_nothing_wrong("places go")

func _below_a_control() -> void:
	var hands := _village()
	_tick(hands)
	var low: Birds.Bird = _one_on_the_floor(hands)
	low.rest = 60
	var below := Rect2(Birds._seen_at(low.at) - Vector2.ONE * 0.2, Vector2.ONE * 0.4)
	hands.trains.seen_floor = func(): return [PICTURE, [below]]
	var leaves := _until(hands, func(): return low.flies)
	check.yes(leaves > 1 and leaves < 5, "one that a drawer covers flies to another place, after %.1f s" % leaves)
	var drawer := Rect2(2, 0, 5.5, 9)
	hands.trains.seen_floor = func(): return [PICTURE, [drawer]]
	_for(hands, 30)
	var longest := 0.0
	var since := {}
	for i in 90 * 60:
		_tick(hands)
		for bird in hands.birds.all():
			since[bird] = since.get(bird, 0) + 1 if not bird.flies and drawer.has_point(Birds._seen_at(bird.at)) else 0
			longest = maxf(longest, since[bird] * STEP)
	check.yes(longest < 1, "nobody sits below an open drawer, longest %.1f s" % longest)
	hands = _table([["birdhouse", 8, 4]])
	hands.trains.seen_floor = func(): return [PICTURE, [Rect2(-20, -20, 60, 60)]]
	_tick(hands)
	check.same(_sitting(hands).size(), 6, "but if all is covered, they sit")
	_nothing_wrong("controls")

func _finger_stays() -> void:
	var hands := _table([["birdhouse", 8, 4], ["tree", 11, 4]])
	_tick(hands)
	var finger := Vector2(8.5, 4)
	_for(hands, 10, [finger])
	check.yes(_until(hands, func(): return _sitting(hands).size() == 6, [finger]) < 20, "with a finger on the birdhouse they settle around it")
	check.yes(_sitting(hands).all(func(bird): return finger.distance_to(Birds._seen_at(bird.at)) >= 1.2), "but not near it")
	_nothing_wrong("a finger that stays")

## Water all around, so that only the three places on the birdhouse are left.
func _no_room() -> void:
	var hands := _table([["birdhouse", 8, 4]])
	for x in range(0, 18):
		for y in range(-4, 13):
			if Vector2i(x, y) != Vector2i(8, 4):
				hands.layout.put("water", Vector2i(x, y), 0)
	_for(hands, 30)
	check.same([hands.birds.all().size(), _sitting(hands).size()], [6, 3], "three sit, and three stay in the air")
	check.yes(hands.birds.all().all(func(bird): return _flat(bird.at).distance_to(Vector2(8.5, 4.5)) < 5), "near it")
	hands.layout.take(hands.layout.water_at(Vector2i(7, 5)))
	hands.layout.take(hands.layout.water_at(Vector2i(9, 5)))
	hands.layout.take(hands.layout.water_at(Vector2i(9, 4)))
	check.yes(_until(hands, func(): return _sitting(hands).size() == 6, [], 60) < 60, "until there is room")
	_nothing_wrong("no room")

## Above whatever it passes, apart from where it sets out and lands.
func _over_the_toys() -> void:
	var hands := _table([["birdhouse", 8, 4], ["crane", 5, 6], ["windmill", 7, 3], ["barn", 9, 2], ["house", 5, 2], ["tree", 6, 4], ["shed", 9, 7], ["bridge", 4, 8]])
	_tick(hands)
	var passes := {}
	for i in 120 * 60:
		if i % 600 == 0:
			for flock in hands.birds.flocks.values():
				for bird in flock.birds:
					if not bird.flies:
						hands.birds._fly_up(bird, flock, Vector2(8, 4))
		_tick(hands)
		for bird in hands.birds.all():
			if bird.flies and _flat(bird.at).distance_to(_flat(bird.from)) > 0.6 and _flat(bird.at).distance_to(_flat(bird.to)) > 0.6:
				for id in hands.layout.owners_of(Vector2i(_flat(bird.at).floor())):
					var kind: String = hands.layout.pieces[id].kind
					passes[kind] = true
					if Kinds.TALL.has(kind) and bird.at.y < Kinds.tall(kind).y:
						wrong["a bird flies into a %s" % kind] = bird.at.y
	check.yes(passes.size() >= 6, "they flew over %s" % [passes.keys()])
	_nothing_wrong("over the toys")

## Their birdhouse goes from one side of the castle to the other and back, and a few trees are there to sit on.
func _over_the_castle() -> void:
	var hands := _table([["castle", 6, 7], ["birdhouse", 2, 5], ["tree", 3, 3], ["tree", 13, 6], ["house", 13, 3]])
	var middle := Vector2(8.5, 5.5)
	_tick(hands)
	var over := 0
	var highest_far := 0.0
	for i in 20:
		var to := Vector2(13.5, 5.5) if i % 2 == 0 else Vector2(2.5, 5.5)
		var id := hands.layout.find("birdhouse")
		hands._pick_up(1, id, Vector2(hands.layout.pieces[id].cell) + Vector2(0.5, 0.5))
		hands.up(1, to)
		for k in 5 * 60:
			_tick(hands)
			for bird in hands.birds.all().filter(func(bird): return bird.flies):
				var from := _flat(bird.at) - middle
				var top := Climb.top(from)
				if top > 2:
					over += 1
					if bird.at.y < top + 0.3:
						wrong["a bird flies into the castle"] = bird.at
				elif from.length() > 5:
					highest_far = maxf(highest_far, bird.at.y)
	check.yes(over > 100, "they flew over its towers, in %d frames" % over)
	check.yes(highest_far < 2.3, "and no higher than over other toys where it is not, found %.2f" % highest_far)
	_nothing_wrong("over the castle")

## With its gate at the back, which hides the floor for two cells. On the way from a bird to the eye there must be no castle.
func _behind_the_castle() -> void:
	var hands := _table([["castle", 6, 3, 1], ["birdhouse", 8, 1], ["tree", 6, 1], ["house", 10, 0], ["round_tree", 5, 2]])
	var castle := TriangleMesh.new()
	castle.create_from_faces(View._standing("castle", Vector2i(6, 3), 1) * Shapes.piece("castle").get_faces())
	var hidden := {}
	var seen := {}
	for i in 240 * 60:
		_tick(hands)
		for bird in _sitting(hands):
			if not seen.has(bird.at):
				seen[bird.at] = true
				if castle.intersect_ray(bird.at + Vector3(0, 0.1, 0), Vector3(0, 1, Layout.lean.y).normalized()):
					hidden[bird.at] = bird.perch
	check.yes(seen.size() > 30, "they sat in %d places" % seen.size())
	check.same(hidden, {}, "and nobody behind the castle")
	_nothing_wrong("behind the castle")

## Two in a frame look for a place, so that no frame costs much.
func _all_at_once() -> void:
	var houses := []
	for i in 8:
		houses.append(["birdhouse", 1 + i % 4 * 4, 1 + i / 4 * 5])
	var hands := _table(houses)
	_tick(hands)
	for flock in hands.birds.flocks.values():
		for bird in flock.birds:
			if not bird.flies:
				hands.birds._fly_up(bird, flock, Vector2(8, 4))
	var most := 0
	for i in 20 * 60:
		_tick(hands)
		most = maxi(most, hands.birds._searches)
	check.same([most, hands.birds.all().size()], [2, 48], "eight birdhouses, and all fly up at once")
	check.yes(_sitting(hands).size() > 40, "then most of them sit again")
	_nothing_wrong("eight birdhouses")

## Trains that go round, dogs, people, fingers and pieces that come and go, at 30 frames in a second.
func _ten_minutes() -> void:
	var hands := _table([["birdhouse", 8, 5], ["birdhouse", 3, 5], ["tree", 6, 4], ["house", 10, 4], ["round_tree", 10, 6], ["bridge", 13, 10]])
	for x in range(2, 14):
		for y in [1, 8]:
			hands.layout.put("straight", Vector2i(x, y), 0)
	for curve in [[14, 1, 0], [14, 7, 1], [1, 8, 2], [0, 2, 3]]:
		hands.layout.put("curve", Vector2i(curve[0], curve[1]), curve[2])
	for y in range(3, 7):
		for x in [0, 15]:
			hands.layout.put("straight", Vector2i(x, y), 1)
	for x in [3, 8]:
		var train := hands.trains.landing(Vector2(x, 1.5), Trains.Train.new())
		if train:
			train.color = x % 7
			hands.trains.add(train)
			train.goes = true
	check.yes(hands.trains.all.size() > 0, "a train drives")
	for toy in [["dog", 5.5, 6.5], ["shepherd", 9.5, 3.5], ["girl", 4.5, 3.5], ["sheep", 12.5, 5.5]]:
		OnFloor.animal(hands, toy[0], Vector2(toy[1], toy[2]))
	var fingers := []
	var sat := 0
	for i in 600 * 30:
		if i % 45 == 0:
			fingers = [Vector2(randf_range(0, 16), randf_range(0, 10))] if randf() < 0.5 else []
		if i % 400 == 0:
			var cell := Vector2i(randi_range(1, 13), randi_range(3, 6))
			var id := hands.layout.owner_of(cell)
			if hands.layout.pieces.has(id) and hands.layout.pieces[id].kind != "birdhouse":
				hands.erase(id)
			else:
				hands.layout.put(["tree", "house", "street", "water", "round_tree"].pick_random(), cell, 0)
		_tick(hands, fingers, 1 / 30.0)
		sat += _sitting(hands).size()
	check.same(hands.birds.all().size(), 12, "twelve birds after ten minutes")
	check.yes(sat > 600 * 30 * 12 * 0.5, "they sit more than they fly, %d %%" % (sat * 100 / (600 * 30 * 12)))
	_nothing_wrong("ten minutes")

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_wait(200)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		clock += FRAME
		main._process(FRAME / 1000.0)

func _touch(phase: int, at: Vector2) -> void:
	board.report([[50, phase, at.x, at.y]])
	_wait(FRAME)

func _touches() -> void:
	var camera: TableCamera = main.view.camera
	main.hands.layout.put("birdhouse", Vector2i(8, 4), 0)
	main.hands.layout.put("tree", Vector2i(6, 4), 0)
	for i in 60:
		_wait(500)
		if i > 4 and _sitting(main.hands).size() == 6:
			break
	check.same(_sitting(main.hands).size(), 6, "six sit on the table of the game")
	var drawn := 0
	for shape in main.view._birds_view.shapes:
		if shape.begins_with("sits"):
			drawn += main.view._birds_view.shapes[shape].multimesh.visible_instance_count
	check.same(drawn, 6, "and six are drawn")
	var bird: Birds.Bird = _one_on_the_floor(main.hands)
	var count: int = main.hands.layout.pieces.size()
	var place := camera.unproject_position(bird.at)
	_touch(BEGAN, place)
	_wait(150)
	check.yes(bird.flies, "a finger makes one fly up")
	_wait(900)
	_touch(ENDED, place)
	check.same([main.hands.layout.pieces.size(), main.hands.held.size()], [count, 0], "and does not take it")
	for cell in [TableCamera.CELL_NEAR, TableCamera.CELL, TableCamera.CELL_FAR]:
		camera.look_at_floor(TableCamera.START, cell)
		# At the lower edge of the screen, the upper side of a bird is nearest to the eye.
		var highest := Feel.BIRD_OVER_CASTLE + 0.22
		var lowest := camera.screen_to_ground(Vector2(960, 1080), highest)
		var away := -(camera.transform.affine_inverse() * Vector3(lowest.x, highest, lowest.y)).z
		check.yes(away > main.view.BINS_FROM_EYE + 0.5, "at %d pixels for a cell, a bird flies %.2f from the eye, behind the bins" % [cell, away])
	camera.look_at_floor(TableCamera.START, TableCamera.CELL)
	for x in range(4, 13):
		main.hands.layout.put("straight", Vector2i(x, 6), 0)
	var train: Trains.Train = main.hands.trains.landing(Vector2(8, 6.5), Trains.Train.new())
	main.hands.trains.add(train)
	main.follow.selected = train
	for i in 60:
		_wait(500)
		if _sitting(main.hands).size() == 6:
			break
	_touch(BEGAN, main.follow.buttons(main.hands.trains.all).horn.get_center())
	check.yes(_sitting(main.hands).size() < 4, "the button of the horn makes them fly up")
	_wait(3000)
	check.yes(Saved.to_text(main.hands).find("bird\"") < 0, "no file has a bird")

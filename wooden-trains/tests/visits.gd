extends SceneTree

## The shepherd in long games: she visits the people near her, stretches down to play, a heart pops up over her, and nothing that happens
## at the same time gets in the way.

const Bins := preload("res://bins.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fences := preload("res://tests/fences.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Sound := preload("res://sound.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const STEP := 1 / 30.0
## How far the mesh of each reaches from its middle, at the nose or the tail, also when the shepherd plays.
const REACH := {"cow": 0.48, "horse": 0.48, "sheep": 0.393, "pig": 0.424, "dog": 0.39, "shepherd": 0.471, "duck": 0.321, "farmer": 0.193, "conductor": 0.176, "girl": 0.206, "boy": 0.186, "grandmother": 0.172, "grandfather": 0.17, "traveler": 0.246, "red_haired_girl": 0.188}
## The moments of a visit.
const PHASES := ["runs", "goes down", "is down", "has a heart", "gets up"]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(7)
	_one_visit()
	_everyone()
	_far_away()
	_around_a_fence()
	_no_way()
	_plays_with_the_dog()
	_returns_home()
	_new_street_below()
	_busy_table()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://visits-test.json"
	Sound.path = "user://visits-test.cfg"
	board.bound = true
	for test in [_drawn, _heart_in_every_size, _lifted, _thrown_away, _thrown_away_while_she_woofs, _erased, _touched, _shown, _saved, _track_on_top, _person_lifted]:
		_forget()
		main = load("res://main.tscn").instantiate()
		main.now = func(): return clock
		root.add_child(main)
		main.set_process(false)
		test.call()
		main.free()
	_forget()
	check.finish(self, "Visits")

func _forget() -> void:
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

func _put(hands: Hands, kind: String, x: int, y: int, turn := 0) -> Layout.Walker:
	return hands.layout.walkers[hands.layout.put(kind, Vector2i(x, y), turn)]

func _step(hands: Hands) -> void:
	hands.trains.advance(STEP)
	hands.walkers.advance(STEP)
	hands.visits.advance(STEP)
	hands.cars.advance(STEP, [])
	hands.motion.advance(STEP)
	hands.woofs.advance(STEP)

func _her(hands: Hands) -> Layout.Walker:
	return hands.layout.walkers.get(hands.layout.find("shepherd"))

func _has_heart(hands: Hands) -> bool:
	return hands.visits.heart < 2.5

## Each time that she is all the way down, as {time, kind, id, away, heart}, with the one before her nose.
func _bows(hands: Hands, seconds: float) -> Array:
	var found := []
	var was_down := false
	for i in roundi(seconds / STEP):
		_step(hands)
		var her := _her(hands)
		if her.bow == 1 and not was_down:
			var before := 0
			for id in hands.layout.walkers:
				var it: Layout.Walker = hands.layout.walkers[id]
				if it != her and absf(angle_difference(her.heading, (it.at - her.at).angle())) < 0.05 and (not before or it.at.distance_to(her.at) < hands.layout.walkers[before].at.distance_to(her.at)):
					before = id
			found.append({"time": i * STEP, "kind": hands.layout.pieces[before].kind if before else "", "id": before,
				"away": hands.layout.walkers[before].at.distance_to(her.at) if before else INF, "heart": _has_heart(hands)})
		was_down = her.bow == 1
	return found

func _one_visit() -> void:
	var hands := Hands.new()
	var her := _put(hands, "shepherd", 5, 5)
	var girl := _put(hands, "girl", 9, 5, 1)
	var ran := 0.0
	var steepest := 0.0
	var log := {}
	for i in 30 * 12:
		var from := her.at
		var heading := her.heading
		_step(hands)
		ran = maxf(ran, from.distance_to(her.at) / STEP)
		steepest = maxf(steepest, absf(angle_difference(heading, her.heading)))
		if her.bow > 0:
			log.get_or_add("down", i * STEP)
		if her.bow == 1:
			log.get_or_add("low", i * STEP)
			log.get_or_add("away", her.at.distance_to(girl.at))
			log.get_or_add("looks", [absf(angle_difference(her.heading, (girl.at - her.at).angle())) < 0.05, absf(angle_difference(girl.heading, (her.at - girl.at).angle())) < 0.05])
			log.stays = log.get("stays", her.at) if log.get("stays", her.at) == her.at else Vector2.INF
		if _has_heart(hands):
			log.get_or_add("heart", i * STEP)
			log.heart_ends = i * STEP
		elif log.has("heart") and her.bow == 0:
			log.get_or_add("up", i * STEP)
	check.yes(ran > 1.5 and ran < 2.5, "she runs to a girl, faster than the 0.8 cells in a second of a walk, found %.2f" % ran)
	check.yes(log.get("low", INF) < 7 and log.get("away", INF) > 0.7 and log.get("away", INF) < 1.15, "and soon plays beside her, found %s" % [log])
	check.same(log.get("looks"), [true, true], "the two look at each other")
	check.yes(steepest < 0.2, "and nobody turns with a jerk, found %.2f in a frame" % steepest)
	check.yes(log.get("low", 0.0) - log.get("down", 0.0) > 0.2 and log.get("low", 0.0) - log.get("down", 0.0) < 0.6, "she goes down smoothly")
	check.yes(log.get("heart", -INF) >= log.get("low", INF), "the heart comes when she is down")
	check.yes(log.get("heart_ends", 0.0) - log.get("heart", INF) > 2 and log.get("heart_ends", 0.0) - log.get("heart", INF) < 3, "stays for two or three seconds, and goes")
	check.yes(log.has("up") and log.get("stays") != Vector2.INF, "then she is up again, and has not slid while she was down")

## Three people, of whom each gets a turn, and the times between two visits to the same one.
func _everyone() -> void:
	var hands := Hands.new()
	_put(hands, "shepherd", 6, 5)
	for toy in [["girl", 8, 3], ["farmer", 4, 7], ["conductor", 9, 7]]:
		_put(hands, toy[0], toy[1], toy[2])
	var all := _bows(hands, 600)
	check.yes(all.size() > 30 and all.all(func(bow): return bow.heart and bow.away < 1.15), "in ten minutes she visits people again and again, each with a heart, found %d" % all.size())
	var first := {}
	for bow in all.slice(0, 3):
		first[bow.kind] = true
	check.same([first.size(), all[2].time < 25], [3, true], "first one after the other, found %s" % [all.slice(0, 3)])
	var last := {}
	var least := INF
	for bow in all:
		least = minf(least, bow.time - last.get(bow.id, -INF))
		last[bow.id] = bow.time
	check.yes(least > 19, "and not the same one again within 20 seconds, found %.1f" % least)
	hands = Hands.new()
	var her := _put(hands, "shepherd", 6, 5)
	_put(hands, "farmer", 8, 5)
	var strolls := 0
	var last_at := her.at
	for i in 30 * 300:
		_step(hands)
		strolls += int(her.at != last_at and her.at.distance_to(last_at) < 0.9 * STEP)
		last_at = her.at
	check.yes(strolls > 30 * 40, "with only one person she strolls around most of the time, found %d seconds of 300" % (strolls * STEP))

func _far_away() -> void:
	var hands := Hands.new()
	_put(hands, "shepherd", 5, 5)
	_put(hands, "girl", 15, 5)
	_put(hands, "cow", 7, 5)
	check.same(_bows(hands, 120), [], "nobody far away is visited, and no cow")
	_put(hands, "farmer", 5, 8)
	check.yes(_bows(hands, 12).size() == 1, "someone who is put down near her is, and soon")

func _around_a_fence() -> void:
	var hands := Hands.new()
	for y in range(3, 8):
		hands.layout.put("fence", Vector2i(7, y), 1)
	_put(hands, "shepherd", 5, 5)
	_put(hands, "girl", 9, 5)
	check.yes(_bows(hands, 90).size() >= 1, "she finds a way around a fence")

func _no_way() -> void:
	var hands := Hands.new()
	for x in range(-4, 20):
		hands.layout.put("straight", Vector2i(x, 5), 0)
	var her := _put(hands, "shepherd", 6, 6)
	_put(hands, "girl", 6, 3)
	var walked := 0.0
	for i in 30 * 120:
		var from := her.at
		_step(hands)
		walked += from.distance_to(her.at)
		if her.bow > 0 or _has_heart(hands):
			check.yes(false, "she plays behind the track")
			break
	check.yes(walked > 10, "to someone behind track no way leads, and she walks on, found %.1f cells" % walked)
	check.yes(_put(hands, "farmer", 9, 7) != null and _bows(hands, 60).size() > 0, "and still visits others")

func _plays_with_the_dog() -> void:
	var hands := Hands.new()
	_put(hands, "shepherd", 5, 5)
	_put(hands, "dog", 8, 5)
	var all := _bows(hands, 600)
	check.yes(all.size() >= 5 and all.size() <= 14, "now and then she plays in front of the other dog, found %d times in ten minutes" % all.size())
	check.yes(all.all(func(bow): return bow.kind == "dog" and not bow.heart and bow.away < 1.3), "beside it, and without a heart")

func _returns_home() -> void:
	var hands := Hands.new()
	var her := _put(hands, "shepherd", 5, 5)
	_put(hands, "girl", 10, 5)
	var furthest := 0.0
	var near := 0
	for i in 30 * 600:
		_step(hands)
		furthest = maxf(furthest, her.at.distance_to(Vector2(5.5, 5.5)))
		near += int(her.at.distance_to(Vector2(5.5, 5.5)) < 1.9)
	check.yes(furthest > 3 and near > 30 * 200, "after a visit she goes back to where she was put, found %d of 600 seconds there" % (near * STEP))
	# Track cuts her off from there.
	her.at = Vector2(10.5, 8.5)
	her.goal = her.at
	for y in range(-6, 24):
		hands.layout.put("straight", Vector2i(8, y), 1)
	var walked := 0.0
	for i in 30 * 120:
		var from := her.at
		_step(hands)
		walked += from.distance_to(her.at) if from.distance_to(her.at) < 0.9 * STEP else 0.0
	check.yes(walked > 10 and her.at.x > 9, "or lives where she is if no way leads back, found %.1f cells" % walked)

func _new_street_below() -> void:
	var hands := Hands.new()
	var her := _put(hands, "shepherd", 5, 5)
	_put(hands, "girl", 7, 5)
	for i in 30 * 20:
		_step(hands)
		if her.bow == 1:
			break
	check.same(her.bow, 1.0, "she plays")
	for y in range(3, 9):
		hands.layout.put("street", Vector2i(int(floorf(her.at.x)), y), 1, 200 + y, 10)
	check.yes(hands.layout.is_on_road("shepherd", her.at), "and a road is laid below her")
	for i in 30:
		_step(hands)
	check.same(her.bow, 0.0, "then she gets up at once, since cars wait")

## Everything at once: trains, cars, someone who builds, and many animals. In every frame nobody is where nobody may be.
func _busy_table() -> void:
	var hands := Hands.new()
	var layout := hands.layout
	for x in range(-1, 18):
		layout.put("straight", Vector2i(x, 1), 0)
	preload("res://tests/roads.gd").draw(hands, [Vector2i(0, 8), Vector2i(16, 8), Vector2i(16, 11), Vector2i(0, 11), Vector2i(0, 8)])
	for x in [3, 7, 11]:
		layout.put("car", Vector2i(x, 8), 0)
	for piece in [["house", 3, 3], ["pond", 11, 4], ["tree", 8, 6]]:
		layout.put(piece[0], Vector2i(piece[1], piece[2]), 0)
	var train := hands.trains.landing(Vector2(5, 1.5))
	hands.trains.add(train)
	train.goes = true
	_put(hands, "shepherd", 7, 4)
	for toy in [["girl", 5, 5], ["farmer", 10, 6], ["conductor", 7, 9], ["dog", 9, 3], ["cow", 6, 3], ["horse", 13, 6], ["sheep", 5, 7], ["pig", 4, 9], ["duck", 11, 3]]:
		_put(hands, toy[0], toy[1], toy[2])
	var wrong := [0, 0, 0, 0]
	var bows := 0
	var was := 0.0
	var added := []
	for i in 30 * 60 * 15:
		if i % 150 == 0:
			if added.size() > 5:
				layout.take(added.pop_front())
			var id := layout.put(["straight", "curve", "house", "fence"].pick_random(), Vector2i(randi_range(0, 16), randi_range(2, 10)), randi_range(0, 3))
			if id:
				added.append(id)
		_step(hands)
		var her := _her(hands)
		bows += int(her.bow == 1 and was < 1)
		was = her.bow
		if her.bow == 1 and i % 150 > 2:
			wrong[0] += int(_is_over(hands, her, "shepherd", ["street"]))
		for id in layout.walkers if i % 3 == 0 else []:
			var it: Layout.Walker = layout.walkers[id]
			var kind: String = layout.pieces[id].kind
			wrong[1] += int(_is_over(hands, it, kind, Kinds.ALL.keys().filter(func(below): return below not in ["street"] + Kinds.FENCES and not (kind == "duck" and below == "pond"))) or Fences.away(layout, it.at) < REACH[kind])
			for other in layout.walkers:
				wrong[2] += int(other < id and it.at.distance_to(layout.walkers[other].at) < REACH[kind] + REACH[layout.pieces[other].kind])
			for car in layout.cars.values():
				wrong[3] += int(it.at.distance_to(car.place().origin) < 0.3 and it.jumps == 0)
	check.same(wrong, [0, 0, 0, 0], "in 15 minutes she never plays on a road, and nobody is on track or in a thing, touches another animal or is hit by a car")
	check.same(layout.walkers.size(), 10, "nobody gets lost")
	check.yes(bows > 40, "while she plays %d times" % bows)

func _is_over(hands: Hands, it: Layout.Walker, kind: String, things: Array) -> bool:
	for x in range(-1, 2):
		for y in range(-1, 2):
			var cell := Vector2i(it.at.floor()) + Vector2i(x, y)
			if it.at.distance_to(it.at.clamp(cell, cell + Vector2i.ONE)) < REACH[kind] and hands.layout.owners_of(cell).any(func(id): return hands.layout.pieces[id].kind in things):
				return true
	return false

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

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

## Puts her down with a girl beside her, and waits for this moment of a visit.
func _wait_for(phase: String) -> Layout.Walker:
	main._press("clear")
	main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
	var her := _put(main.hands, "shepherd", 6, 5)
	_put(main.hands, "girl", 9, 5)
	var last := 0.0
	for i in 1000:
		_frame()
		var found := ""
		if her.pace > 1 and her.at.x > 7:
			found = "runs"
		elif her.bow > 0.3 and her.bow < 1:
			found = "goes down" if her.bow > last else "gets up"
		elif her.bow == 1:
			found = "has a heart" if main.hands.visits.heart > 1 and main.hands.visits.heart < 2 else "is down"
		if found == phase:
			return her
		last = her.bow
	check.yes(false, "the moment comes in which she %s" % phase)
	return her

func _drawn() -> void:
	var her := _wait_for("runs")
	check.yes(her.bow == 0 and not main.view._heart.visible, "on the way she neither plays nor has a heart")
	var level: Transform3D = main.view._walkers_shown.shepherd[0]
	check.yes(absf(level.basis.x.normalized().y) < 0.12, "and is level")
	_wait_for("is down")
	var pose: Transform3D = main.view._walkers_shown.shepherd[0]
	var extra: float = main.view._step_of(_her(main.hands))
	check.yes(pose.basis.x.normalized().y < -0.5, "when she plays, she leans forward by more than 30 degrees")
	var hip := pose * Vector3(-0.2, 0.31, 0)
	var chest := pose * Vector3(0.13, 0.31, 0)
	check.yes(chest.y < hip.y * 0.45, "so that her chest is low and her bottom high, found %.3f and %.3f" % [chest.y, hip.y])
	check.yes(absf(extra + 0.65) < 0.01, "and the shader knows by how much, found %.3f" % extra)
	_wait_for("has a heart")
	_frame()
	var heart: MeshInstance3D = main.view._heart
	her = _her(main.hands)
	check.yes(heart.visible and Vector2(heart.position.x, heart.position.z).distance_to(her.at) < 0.01 and heart.position.y > 0.6, "the heart is over her")
	_wait(5000)
	check.same([heart.visible, _her(main.hands).bow], [false, 0.0], "later all of this is over")

func _heart_in_every_size() -> void:
	for scale in ["in scale", "smaller", "big"]:
		Sizes.show(scale)
		_wait_for("has a heart")
		_frame()
		var room: AABB = main.view._heart.transform * main.view._heart.mesh.get_aabb()
		var top: Vector2 = main.view.camera.unproject_position(room.position)
		var end: Vector2 = main.view.camera.unproject_position(room.end)
		check.yes(absf(end.x - top.x) > 50 and absf(end.x - top.x) < 90, "%s: the heart is 14 to 25 mm wide on Board, found %.0f pixels" % [scale, absf(end.x - top.x)])
	Sizes.show("in scale")

func _lifted() -> void:
	for phase in PHASES:
		var her := _wait_for(phase)
		var finger := _down(_seen(her.at))
		_wait(Feel.HOLD_TIME + 100)
		_touch(MOVED, finger, _seen(Vector2(6.5, 8.5)))
		_wait(200)
		check.same([main.hands.held.size(), _her(main.hands), main.view._heart.visible, main.hands.visits.partner], [1, null, false, null], "while she %s, a finger lifts her, and no heart stays behind" % phase)
		_touch(ENDED, finger, _seen(Vector2(6.5, 8.5)))
		her = _her(main.hands)
		check.same([main.hands.held.size(), her.bow, her.at], [0, 0.0, Vector2(6.5, 8.5)], "and puts her down, where she stands")
		var plays := false
		for i in 2400:
			_frame()
			plays = plays or her.bow == 1
		check.yes(plays, "and then she visits the girl again")

func _throw(at: Vector2) -> void:
	var finger := _down(_seen(at))
	_wait(Feel.HOLD_TIME + 100)
	_touch(MOVED, finger, Bins.PLACES[0].get_center())
	check.same([main.hands.over_bin.size(), main.view._heart.visible], [1, false], "she is above a bin without a heart")
	_touch(ENDED, finger, Bins.PLACES[0].get_center())

func _thrown_away() -> void:
	for phase in PHASES:
		var her := _wait_for(phase)
		_throw(her.at)
		check.same([_her(main.hands), main.hands.is_out("shepherd"), main.hands.visits.partner, main.view._heart.visible], [null, false, null, false], "while she %s, she is thrown away" % phase)
		var girl: Layout.Walker = main.hands.layout.walkers[main.hands.layout.find("girl")]
		var from := girl.at
		var walks := false
		for i in 1000:
			_frame()
			walks = walks or girl.at != from
		check.same([walks, main.view._heart.visible, Saved.read().layout.pieces.size()], [true, false, 1], "the girl walks on alone, also in the file")
		main.hands.take_back()
		_frame()
		check.yes(main.hands.is_out("shepherd") and _her(main.hands).bow == 0, "and the arrow brings the shepherd back upright")
		var plays := false
		for i in 1500:
			_frame()
			plays = plays or _her(main.hands).bow == 1
		check.yes(plays, "to visit the girl again")

func _thrown_away_while_she_woofs() -> void:
	main._press("clear")
	main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
	var her := _put(main.hands, "shepherd", 7, 5)
	for cell in [[6, 4], [8, 4], [6, 6], [8, 6]]:
		_put(main.hands, "sheep", cell[0], cell[1])
	_frame()
	main.hands.woofs._rest = 0.2
	var finger := _down(_seen(her.at))
	var before: int = main.hands.woofs.count
	for i in 60:
		if main.hands.woofs.count == before:
			_frame()
	check.same([main.hands.woofs.count, main.hands.woofs._alarmed.size() > 0], [before + 1, true], "she woofs below the finger that is about to lift her")
	_touch(MOVED, finger, Bins.PLACES[1].get_center())
	_touch(ENDED, finger, Bins.PLACES[1].get_center())
	check.same([_her(main.hands), main.hands.is_out("shepherd")], [null, false], "and goes into the bin")
	_wait(3000)
	check.same([main.hands.woofs._alarmed, main.hands.layout.walkers.size()], [[], 4], "the sheep walk away as after any woof")
	_wait(roundi(Feel.WOOF_MOST * 1000) + 1000)
	check.same(main.hands.woofs.count, before + 1, "and nobody woofs any more")

func _erased() -> void:
	for phase in PHASES:
		var her := _wait_for(phase)
		var finger := _down(Eraser.PLACES[0].get_center())
		_touch(MOVED, finger, _seen(her.at))
		_wait(100)
		_touch(MOVED, finger, _seen(her.at))
		_wait(Feel.ERASE_TIME + 100)
		_touch(ENDED, finger, Vector2(900, 200))
		_wait(100)
		check.same([_her(main.hands), main.view._heart.visible, main.hands.layout.walkers.size()], [null, false, 1], "while she %s, the eraser takes her with her heart" % phase)
		main.hands.take_back()
		_wait(500)
		check.same([_her(main.hands) != null, _her(main.hands).bow if _her(main.hands) else -1.0], [true, 0.0], "and she comes back upright")

## A tap turns her, as it does every toy, and a finger beside her on her way stops her.
func _touched() -> void:
	for phase in PHASES.slice(1):
		var her := _wait_for(phase)
		var before := her.heading
		var finger := _down(_seen(her.at))
		_touch(ENDED, finger, _seen(her.at))
		check.yes(absf(absf(angle_difference(before, her.heading)) - PI / 2) < 0.3, "while she %s, a tap turns her" % phase)
		_wait(6000)
		check.yes(her.bow == 0 or main.hands.visits.partner != null, "and the visit goes on or ends")
	var her := _wait_for("runs")
	var ahead := her.at + Vector2(0.9, 0.7)
	var finger := _down(_seen(ahead))
	_wait(100)
	var at := her.at
	_wait(1000)
	check.same([her.at, her.bow], [at, 0.0], "a finger that lies near her makes her stand still")
	_touch(ENDED, finger, _seen(ahead))
	var plays := false
	for i in 800:
		_frame()
		plays = plays or her.bow == 1
	check.yes(plays, "and after it she goes on to the girl")

func _shown() -> void:
	for phase in PHASES:
		var her := _wait_for(phase)
		main.view.camera.look_at_floor(Vector2(20, 5.5), 104)
		var slot := Fixture.slot(main.drawers, "shepherd")
		var finger := _down(slot)
		_wait(60)
		_touch(ENDED, finger, slot)
		var hops := false
		for i in 120:
			_frame()
			hops = hops or her.jumps > 0
		check.same([hops, main.hands.layout.pieces.values().filter(func(piece): return piece.kind == "shepherd").size()], [true, 1], "while she %s, a second tap in the box makes her hop, and there is still one" % phase)
		check.yes(absf(_seen(her.at).x - 960) < 300, "and the picture has moved to her")

func _saved() -> void:
	for phase in PHASES:
		var her := _wait_for(phase)
		var text := Saved.to_text(main.hands)
		check.yes(not "bow" in text and not "heart" in text and not "pace" in text, "a table saved while she %s says nothing about it" % phase)
		var again := Saved.from_text(text)
		check.yes(again != null and _her(again).at.distance_to(her.at) < 0.001 and _her(again).bow == 0, "and has her where she was, upright")
		check.yes(_bows(again, 30).size() >= 1, "from where she visits the girl")

func _track_on_top() -> void:
	for phase in PHASES:
		var her := _wait_for(phase)
		var cell := Vector2i(her.at.floor())
		var before := her.at
		main.hands.layout.put("straight", cell, 0)
		_wait(50)
		check.yes(her.at != before and her.jumps > 0, "while she %s, new track makes her jump aside" % phase)
		_wait(500)
		check.yes(her.bow == 0 and main.hands.layout.is_open("shepherd", her.at), "and she stands beside it")

func _person_lifted() -> void:
	for phase in PHASES.slice(0, 4):
		var her := _wait_for(phase)
		var girl: Layout.Walker = main.hands.layout.walkers[main.hands.layout.find("girl")]
		main.hands.erase(main.hands.layout.find("girl"))
		_wait(3500)
		check.same([her.bow, main.hands.visits.partner, main.view._heart.visible], [0.0, null, false], "while she %s, the girl goes, and she gets up" % phase)
		check.same(main.hands.layout.walkers.values().has(girl), false, "and the girl is gone")

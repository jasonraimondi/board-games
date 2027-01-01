extends SceneTree

## The shepherd: that there is only one, that a second one shows the first, and when she woofs, and who walks away then. Of the girl with
## red hair there is only one too.

const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const FRAME := 16
const STEP := 1 / 60.0
const MIDDLE := Vector2(960, 540)

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100
## The one of which there is no second.
var only := "shepherd"

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(3)
	_pauses()
	_animals_walk_away()
	_stays_on_the_floor()
	_turns_to_the_dog()
	_never_stops_on_a_road()
	for kind in ["red_haired_girl", "shepherd"]:
		only = kind
		_saved()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://shepherd-test.json"
	Sound.path = "user://shepherd-test.cfg"
	board.bound = true
	var of_each := [_from_the_box, _shows_her, _from_far_away, _leaves_a_train, _two_at_once, _in_a_hand, _erased, _pale]
	var tests := of_each + [_both, _while_someone_draws, _someone_slides, _heard, _held_is_silent] + of_each
	for i in tests.size():
		var test: Callable = tests[i]
		only = "red_haired_girl" if i >= tests.size() - of_each.size() else "shepherd"
		_forget()
		main = load("res://main.tscn").instantiate()
		main.now = func(): return clock
		root.add_child(main)
		main.set_process(false)
		_wait(100)
		test.call()
		main.free()
	_forget()
	check.finish(self, "Shepherd")

func _forget() -> void:
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)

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
	_touch(ENDED, finger, at + Vector2(3, 0))

func _slot(box := 0) -> Vector2:
	return Fixture.slot(main.drawers, only, box)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

func _drag(from: Vector2, to: Vector2) -> void:
	var finger := _down(from)
	_touch(MOVED, finger, to)
	_touch(ENDED, finger, to)

func _shepherds(hands: Hands) -> int:
	return hands.layout.pieces.values().filter(func(piece): return piece.kind == only).size()

func _her(hands: Hands) -> Layout.Walker:
	return hands.layout.walkers.get(hands.layout.find(only))

## Stands there and does not walk, but may turn.
func _stand(hands: Hands, kind: String, at: Vector2) -> Layout.Walker:
	var it: Layout.Walker = hands.layout.walkers[hands.layout.put(kind, Vector2i(at.floor()), 0)]
	_pin(it, at)
	return it

func _pin(it: Layout.Walker, at: Vector2) -> void:
	it.at = at
	it.goal = at
	it.rest = 1000.0
	it.is_new = false

## The seconds at which she woofs in this time. With `all`, everything moves as in the game.
func _listen(hands: Hands, seconds: float, all := false) -> Array:
	var found := []
	for i in roundi(seconds / STEP):
		var before: int = hands.woofs.count
		_step(hands, all)
		if hands.woofs.count > before:
			check.same(hands.woofs.count, before + 1, "one woof at a time")
			found.append(i * STEP)
	return found

func _step(hands: Hands, all := false) -> void:
	hands.walkers.advance(STEP)
	if all:
		hands.visits.advance(STEP)
	hands.woofs.advance(STEP)

func _gaps(times: Array) -> Array:
	return range(1, times.size()).map(func(i): return times[i] - times[i - 1])

## Alone, and among people and animals that keep her busy.
func _pauses() -> void:
	for toys in [[], [["girl", 8, 5], ["farmer", 3, 6], ["dog", 6, 8], ["cow", 5, 3]]]:
		var hands := Hands.new()
		hands.layout.put("shepherd", Vector2i(5, 5), 0)
		for toy in toys:
			hands.layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)
		var woofs := _listen(hands, 3600, true)
		var gaps := _gaps(woofs)
		check.yes(woofs[0] >= 30 and woofs[0] <= 60, "with %d others, she woofs for the first time after 30 to 60 seconds, found %.1f" % [toys.size(), woofs[0]])
		check.yes(gaps.min() >= 30 and gaps.max() <= 60, "and then every 30 to 60 seconds in an hour, found %.1f to %.1f" % [gaps.min(), gaps.max()])
		check.yes(gaps.max() - gaps.min() > 15 and gaps.filter(func(gap): return gap < 45).size() in range(gaps.size() / 5, gaps.size() * 4 / 5), "not always after the same time")
	var none := Hands.new()
	none.layout.put("dog", Vector2i(5, 5), 0)
	check.same(_listen(none, 120), [], "a dog without her is silent")

## Two of each animal, one near her and one far away, then all of them around her.
func _animals_walk_away() -> void:
	for kind in ["cow", "horse", "sheep", "pig", "dog", "duck"]:
		var hands := Hands.new()
		var her := _stand(hands, "shepherd", Vector2(5.5, 5.5))
		var near := _stand(hands, kind, Vector2(7.5, 5.5))
		var far := _stand(hands, kind, Vector2(11.5, 5.5))
		var person := _stand(hands, "girl", Vector2(5.5, 7.5))
		while hands.woofs.count == 0:
			_step(hands)
		var from := her.at.distance_to(near.at)
		var fastest := 0.0
		for i in 60 * 5:
			var before := near.at
			_step(hands)
			fastest = maxf(fastest, before.distance_to(near.at) / STEP)
		check.yes(her.at.distance_to(near.at) > from + 2, "five seconds after a woof a %s near her is further away, found %.1f and %.1f cells" % [kind, from, her.at.distance_to(near.at)])
		check.yes(fastest > 0.7 and fastest < 0.9, "it walked and did not run, found %.2f" % fastest)
		check.same([far.at, person.at], [Vector2(11.5, 5.5), Vector2(5.5, 7.5)], "one far away does not care, and nor does a girl")
	var hands := Hands.new()
	_stand(hands, "shepherd", Vector2(5.5, 5.5))
	var all := []
	for i in 6:
		all.append(_stand(hands, ["cow", "horse", "sheep", "pig", "dog", "duck"][i], Vector2(5.5, 5.5) + Vector2.from_angle(i * TAU / 6) * 2))
	while hands.woofs.count == 0:
		_step(hands)
	for i in 60 * 5:
		_step(hands)
	check.yes(all.all(func(it): return it.at.distance_to(Vector2(5.5, 5.5)) > 3), "all six around her walk away at once")

func _stays_on_the_floor() -> void:
	# In a pen of fences.
	var hands := Hands.new()
	_stand(hands, "shepherd", Vector2(5.5, 7.5))
	var pig := _stand(hands, "pig", Vector2(5.5, 5.5))
	for cell in [[4, 4], [5, 4], [6, 4], [4, 5], [6, 5], [4, 6], [5, 6], [6, 6]]:
		hands.layout.put("fence", Vector2i(cell[0], cell[1]), 0)
	while hands.woofs.count == 0:
		_step(hands)
	for i in 60 * 5:
		_step(hands)
	check.same(pig.at, Vector2(5.5, 5.5), "a pig in a pen has no way out and stays")
	# Between her and track, with a road on one side.
	var wrong := [0, 0]
	var moved := 0
	for i in 40:
		hands = Hands.new()
		for x in range(-2, 14):
			hands.layout.put("straight", Vector2i(x, 3), 0)
		for y in range(4, 12):
			hands.layout.put("street", Vector2i(8, y), 1, 300 + y, 10)
		_stand(hands, "shepherd", Vector2(5.5, 7.5))
		var cow := _stand(hands, "cow", Vector2(randf_range(4, 7), randf_range(4.6, 6)))
		var from := cow.at
		while hands.woofs.count == 0:
			_step(hands)
		for frame in 60 * 5:
			_step(hands)
			wrong[0] += int(cow.at.y < 4.48)
		wrong[1] += int(absf(cow.at.x - 8.5) < 0.98)
		moved += int(cow.at.distance_to(Vector2(5.5, 7.5)) > from.distance_to(Vector2(5.5, 7.5)) + 0.5)
	check.same(wrong, [0, 0], "a cow never walks onto track, nor stops on a road")
	check.yes(moved >= 36, "and mostly finds another way, found %d of 40" % moved)

func _turns_to_the_dog() -> void:
	var hands := Hands.new()
	var her := _stand(hands, "shepherd", Vector2(5.5, 5.5))
	_stand(hands, "dog", Vector2(3.5, 5.5))
	hands.woofs._rest = 2.0
	her.goal = Vector2(6.7, 5.5)
	her.rest = 0
	var most := 0.0
	for i in 600:
		var before := her.heading
		_step(hands)
		most = maxf(most, absf(angle_difference(before, her.heading)))
		if hands.woofs.count:
			break
	check.same([hands.woofs.count, hands.woofs.at], [1, her.at], "she stops on her walk and woofs where she is")
	check.yes(absf(angle_difference(her.heading, PI)) < 0.02, "and looks at the dog")
	check.yes(most < 0.1, "to which she has turned smoothly")
	var stood := her.at
	for i in 60 * 15:
		_step(hands)
		if her.at != stood:
			break
	check.yes(her.at != stood, "afterwards she walks on")

func _never_stops_on_a_road() -> void:
	var hands := Hands.new()
	for y in range(2, 9):
		hands.layout.put("street", Vector2i(5, y), 1, 100 + y, 10)
	var her := _stand(hands, "shepherd", Vector2(3.5, 5.5))
	_stand(hands, "dog", Vector2(3.5, 7.5))
	hands.woofs._rest = 2.5
	her.goal = Vector2(7.7, 5.5)
	her.rest = 0
	var stops := 0
	while hands.woofs.count == 0:
		var before := her.at
		_step(hands)
		stops += int(her.at == before and hands.layout.is_on_road("shepherd", her.at))
	check.yes(stops == 0 and hands.layout.is_on_road("shepherd", her.at), "on a road, where cars wait for her, she woofs without a stop")

func _saved() -> void:
	var one := '{"id": %d, "kind": "%s", "cell": [%d, 3], "turn": 0}'
	var found := Saved.from_text('{"format": 1, "pieces": [%s, {"id": 3, "kind": "dog", "cell": [9, 3], "turn": 0}, %s], "trains": []}' % [one % [1, only, 2], one % [2, only, 6]])
	check.same(found != null, true, "a table with two of her loads")
	check.same([_shepherds(found), found.layout.pieces.size(), _her(found).at], [1, 2, Vector2(2.5, 3.5)], "with the first of them, and with all else")
	var again := Saved.from_text(Saved.to_text(found))
	check.same([_shepherds(again), _her(again).at], [1, Vector2(2.5, 3.5)], "a table with one keeps her")
	for name in ["073bded", "18ff237", "3214462", "3498c14", "4a7c467", "4c15113", "f16b131", "f541bd6", "fe38ab3"]:
		var old := Saved.from_text(FileAccess.get_file_as_string("res://tests/table-%s.json" % name))
		check.same(old != null and old.layout.pieces.size() > 0 and _shepherds(old) == 0, true, "the old table %s still loads" % name)

func _from_the_box() -> void:
	for box in 2:
		main._press("clear")
		var place := _seen(Vector2(6.5 + 3 * box, 5.5))
		_drag(_slot(box), place)
		check.same([_shepherds(main.hands), main.hands.held.size()], [1, 0], "box %d gives her" % box)
		for other in 2:
			_drag(_slot(other), place + Vector2(200, 0))
			check.same([_shepherds(main.hands), main.hands.layout.pieces.size(), main.hands.held.size()], [1, 1, 0], "and then no box gives a second one by a drag")
			_tap(_slot(other))
			check.same([_shepherds(main.hands), main.hands.layout.pieces.size(), main.hands.held.size()], [1, 1, 0], "nor by a tap")
	main._press("clear")
	_tap(_slot())
	check.same(main.hands.layout.pieces.size(), 0, "while she is in the box, a tap on her does as little as on other toys")
	_drag(Fixture.slot(main.drawers, "dog"), _seen(Vector2(6.5, 5.5)))
	_drag(Fixture.slot(main.drawers, "dog"), _seen(Vector2(9.5, 5.5)))
	check.same(main.hands.layout.pieces.size(), 2, "of the other dog there can be more")

## Waits until the floor is still, and returns the longest way that it went in a frame, in pixels.
func _until_still() -> float:
	var most := 0.0
	for i in 90:
		var before := _seen(Vector2.ZERO)
		_frame()
		most = maxf(most, _seen(Vector2.ZERO).distance_to(before))
	return most

func _shows_her() -> void:
	for way in ["tap", "drag"]:
		for box in 2:
			main._press("clear")
			var her := _stand(main.hands, only, Vector2(20.5, 9.5))
			main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
			# Far from her cell, as after a long walk.
			_pin(her, Vector2(22.1, 10.4))
			var slot := _slot(box)
			if way == "tap":
				_tap(slot)
			else:
				_drag(slot, Vector2(900, 500))
			var begins := _seen(her.at).distance_to(MIDDLE)
			check.yes(begins > 1000, "a %s in box %d does not make the picture jump" % [way, box])
			var most := _until_still()
			check.yes(most > 5 and most < 90, "it moves there smoothly, found %.1f pixels in a frame" % most)
			check.yes(_seen(her.at).distance_to(MIDDLE) < 1, "to where she is now")
			check.same(main.view.camera.cell, 104.0, "with the same zoom")
			var before: Vector2 = main.view.camera.middle
			_pin(her, her.at + Vector2(1, 0))
			_wait(500)
			check.same(main.view.camera.middle, before, "and it does not follow her from then on")
	main._press("clear")
	var walker := _stand(main.hands, only, Vector2(14.5, 5.5))
	main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
	walker.rest = 0
	walker.goal = Vector2(16.0, 5.5)
	_tap(_slot())
	var hops := false
	for i in 90:
		_frame()
		hops = hops or walker.jumps > 0 and _seen(walker.at).distance_to(MIDDLE) < 1
		if walker.jumps > 0:
			break
	check.yes(walker.at.x > 15 and hops, "the picture also finds her while she walks, and then she hops")

func _from_far_away() -> void:
	for wanted in [[40.0, 104.0], [150.0, 150.0]]:
		main._press("clear")
		_stand(main.hands, only, Vector2(14.5, 5.5))
		main.view.camera.look_at_floor(Vector2(8, 5.5), wanted[0])
		_tap(_slot())
		_until_still()
		check.yes(absf(main.view.camera.cell - wanted[1]) < 0.01, "from a zoom of %d the picture ends at %d" % wanted)

func _leaves_a_train() -> void:
	for x in 30:
		main.hands.layout.put("straight", Vector2i(x, 2), 0)
	main.hands.carry(1, Vector2(1, 1))
	main.hands.up(1, Vector2(5.5, 2.5))
	main.hands.trains.all[0].goes = true
	var her := _stand(main.hands, only, Vector2(20.5, 9.5))
	main._press("follow 1")
	_wait(1500)
	check.same(main.follow.train, main.hands.trains.all[0], "the picture follows a train")
	_tap(_slot())
	_until_still()
	check.same([main.follow.train, _shepherds(main.hands)], [null, 1], "a tap on her in the box leaves it")
	check.yes(_seen(her.at).distance_to(MIDDLE) < 1, "and shows her")

func _two_at_once() -> void:
	var slots := [_slot(0), _slot(1)]
	var goals := [Vector2(700, 400), Vector2(1200, 600)]
	for step in [[BEGAN, slots], [MOVED, goals], [MOVED, goals]]:
		_frame([[1, step[0], step[1][0].x, step[1][0].y], [2, step[0], step[1][1].x, step[1][1].y]])
	check.same(main.hands.held.size(), 1, "of two people who take her at the same moment, one has her")
	_frame([[1, ENDED, 700, 400], [2, ENDED, 1200, 600]])
	_wait(100)
	check.same([_shepherds(main.hands), main.hands.held.size()], [1, 0], "and only one lies on the table")

func _in_a_hand() -> void:
	for from_table in [false, true]:
		main._press("clear")
		main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
		var finger := 0
		if from_table:
			_stand(main.hands, only, Vector2(6.5, 5.5))
			finger = _down(_seen(Vector2(6.5, 5.5)))
			_wait(Feel.HOLD_TIME + 100)
		else:
			finger = _down(_slot(0))
		_touch(MOVED, finger, Vector2(700, 300))
		check.same(main.hands.held.size(), 1, "someone holds her")
		var before := [main.hands.held.keys(), 0, main.view.camera.middle]
		_drag(_slot(1), Vector2(1200, 600))
		_tap(_slot(1))
		_wait(1000)
		check.same([main.hands.held.keys(), _shepherds(main.hands), main.view.camera.middle], before, "then nobody gets a second one, and the picture stays, since she is on it")
		_touch(ENDED, finger, Vector2(700, 300))
		check.same([_shepherds(main.hands), main.hands.held.size()], [1, 0], "she comes back alone")

func _erased() -> void:
	_drag(_slot(), _seen(Vector2(7.5, 5.5)))
	_pin(_her(main.hands), Vector2(7.5, 5.5))
	var finger := _down(Eraser.PLACES[0].get_center())
	_touch(MOVED, finger, _seen(Vector2(7.5, 5.5)))
	_wait(Feel.ERASE_TIME + 100)
	_touch(ENDED, finger, Vector2(900, 200))
	check.same(_shepherds(main.hands), 0, "the eraser takes her")
	_tap(Fixture.button(main, "take back"))
	check.same(_shepherds(main.hands), 1, "the arrow brings her back")
	main.hands.erase(main.hands.layout.find(only))
	_drag(_slot(1), _seen(Vector2(9.5, 5.5)))
	check.same(_shepherds(main.hands), 1, "and once erased she can be taken from the box again")
	_tap(Fixture.button(main, "take back"))
	check.same([_shepherds(main.hands), main.hands.can_take_back()], [1, false], "then the arrow brings no second one")
	main.hands.erase(main.hands.layout.find(only))
	finger = _down(_slot())
	_touch(MOVED, finger, Vector2(900, 500))
	main.hands.take_back()
	_touch(ENDED, finger, Vector2(900, 500))
	check.same(_shepherds(main.hands), 1, "nor while a new one is in a hand")

func _pale() -> void:
	var cabinet: Node3D = main.view._cabinet
	_frame()
	check.yes(cabinet.toys[only].material_override == cabinet._wood, "she lies in her drawer")
	_drag(_slot(), _seen(Vector2(7.5, 5.5)))
	_frame()
	check.yes(cabinet.toys[only].material_override == cabinet._pale, "and while she is out, she is pale there")

func _both() -> void:
	_drag(_slot(), _seen(Vector2(7.5, 5.5)))
	_drag(Fixture.slot(main.drawers, "red_haired_girl"), _seen(Vector2(10.5, 5.5)))
	check.same(main.hands.layout.pieces.values().map(func(piece): return piece.kind), ["shepherd", "red_haired_girl"], "the girl with red hair is there beside the shepherd")

func _while_someone_draws() -> void:
	var her := _stand(main.hands, "shepherd", Vector2(20.5, 9.5))
	main.drawers.picked = "track"
	var finger := _down(_seen(Vector2(5.5, 5.5)))
	_wait(200)
	for x in 4:
		_touch(MOVED, finger, _seen(Vector2(5.5 + x, 5.5)))
	check.yes(main.hands.is_drawing(), "someone draws")
	var before: Vector2 = main.view.camera.middle
	_tap(_slot())
	check.same([main.view.camera.middle, _shepherds(main.hands), her.jumps > 0], [before, 1, true], "then the floor does not move away under the line, but she hops")

func _someone_slides() -> void:
	_stand(main.hands, "shepherd", Vector2(20.5, 9.5))
	_tap(_slot())
	_wait(200)
	main.view.camera.pull(Vector2(900, 500), Vector2(950, 500))
	var before: Vector2 = main.view.camera.middle
	_wait(1000)
	check.same(main.view.camera.middle, before, "whoever slides the floor on the way to her has it")

func _heard() -> void:
	var player: AudioStreamPlayer2D = main.sound.players.woof
	for x in [0, 1920]:
		main._press("clear")
		var her := _stand(main.hands, "shepherd", Vector2(8.5, 5.5))
		main.hands.woofs._rest = 0.3
		# Away from her cell.
		_pin(her, Vector2(10.1, 5.5))
		_stand(main.hands, "dog", Vector2(10.1, 7.5))
		main.view.camera.look_at_floor(Vector2(10.1, 5.5), 104)
		main.view.camera.pull(MIDDLE, Vector2(x, 540))
		player.stop()
		var heard := false
		for i in 120:
			_frame()
			if player.playing:
				heard = true
				break
		check.same([heard, player.position.round()], [true, Vector2(x, 540)], "a woof is heard from where she stands, at %d" % x)
	main.sound.toggle()
	main.hands.woofs._rest = 0.0
	var before: int = main.hands.woofs.count
	_wait(3000)
	check.same([main.hands.woofs.count > before, player.playing], [true, false], "with the sound off she is silent")

func _held_is_silent() -> void:
	main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
	_stand(main.hands, "shepherd", Vector2(6.5, 5.5))
	main.hands.woofs._rest = 5.0
	var finger := _down(_seen(Vector2(6.5, 5.5)))
	_wait(Feel.HOLD_TIME + 100)
	check.same(main.hands.held.size(), 1, "a finger holds her")
	var before: int = main.hands.woofs.count
	_touch(MOVED, finger, _seen(Vector2(7.5, 6.5)))
	_wait(70000)
	check.same(main.hands.woofs.count, before, "then there is no woof, however long")
	_touch(ENDED, finger, _seen(Vector2(7.5, 6.5)))
	_wait(3000)
	check.same(main.hands.woofs.count, before, "nor one right when she is put down")
	_wait(3000)
	check.same(main.hands.woofs.count, before + 1, "but after the rest of the time")

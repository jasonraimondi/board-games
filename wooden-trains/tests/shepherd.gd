extends SceneTree

## The shepherd: that there is only one, that a second one shows the first, and when she woofs.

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

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	seed(3)
	_near_and_far()
	_pauses()
	_turns_to_the_dog()
	_never_on_a_road()
	_saved()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://shepherd-test.json"
	Sound.path = "user://shepherd-test.cfg"
	board.bound = true
	for test in [_from_the_box, _shows_her, _from_far_away, _leaves_a_train, _two_at_once, _in_a_hand, _erased, _while_someone_draws, _someone_slides, _heard, _held_is_silent]:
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
	return Fixture.slot(main.boxes, "shepherd", box)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

func _drag(from: Vector2, to: Vector2) -> void:
	var finger := _down(from)
	_touch(MOVED, finger, to)
	_touch(ENDED, finger, to)

func _shepherds(hands: Hands) -> int:
	return hands.layout.pieces.values().filter(func(piece): return piece.kind == "shepherd").size()

func _her(hands: Hands) -> Layout.Walker:
	return hands.layout.walkers.get(hands.layout.find("shepherd"))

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

## The seconds at which she woofs in this time.
func _listen(hands: Hands, seconds: float) -> Array:
	var found := []
	for i in roundi(seconds / STEP):
		var before: int = hands.woofs.count
		for it in hands.layout.walkers.values():
			_pin(it, it.at)
		hands.walkers.advance(STEP)
		hands.woofs.advance(STEP)
		if hands.woofs.count > before:
			found.append(i * STEP)
	return found

func _near_and_far() -> void:
	for wanted in [["dog", 2.9, true], ["dog", 1.0, true], ["dog", 3.2, false], ["cow", 1.0, false], ["girl", 1.0, false]]:
		var hands := Hands.new()
		_stand(hands, "shepherd", Vector2(5.5, 5.5))
		_stand(hands, wanted[0], Vector2(5.5 + wanted[1], 5.5))
		check.same(_listen(hands, 30).size() > 0, wanted[2], "whether she woofs at a %s %.1f cells away" % [wanted[0], wanted[1]])
	var alone := Hands.new()
	_stand(alone, "dog", Vector2(5.5, 5.5))
	_stand(alone, "dog", Vector2(6.5, 5.5))
	check.same(_listen(alone, 30), [], "two dogs without her are silent")

func _pauses() -> void:
	var hands := Hands.new()
	_stand(hands, "shepherd", Vector2(5.5, 5.5))
	var dog := _stand(hands, "dog", Vector2(7.5, 5.5))
	var woofs := _listen(hands, 600)
	var groups := [1]
	var pauses := []
	for i in range(1, woofs.size()):
		if woofs[i] - woofs[i - 1] < 1:
			groups[-1] += 1
		else:
			groups.append(1)
			pauses.append(woofs[i] - woofs[i - 1])
	check.same([groups.min(), groups.max()], [1, 2], "she woofs once or twice")
	check.yes(groups.size() > 45 and groups.size() < 105, "and again as long as the dog stays, found %d times in ten minutes" % groups.size())
	check.yes(pauses.min() >= 5.9 and pauses.max() <= 12.5 and pauses.max() - pauses.min() > 3, "after 6 to 12 seconds, not always the same, found %.1f to %.1f" % [pauses.min(), pauses.max()])
	# A dog that comes and goes gives no reason to woof more often.
	woofs.clear()
	for i in 200:
		dog.at = Vector2(7.5 if i % 2 else 12.5, 5.5)
		for time in _listen(hands, 0.5):
			woofs.append(i * 0.5 + time)
	var gaps := range(1, woofs.size()).map(func(i): return woofs[i] - woofs[i - 1])
	check.yes(gaps.size() >= 5 and gaps.all(func(gap): return gap < 0.6 or gap > 5.9), "a dog that comes and goes all the time does not make her woof sooner, found %s" % [gaps])

func _turns_to_the_dog() -> void:
	var hands := Hands.new()
	var her := _stand(hands, "shepherd", Vector2(5.5, 5.5))
	_stand(hands, "dog", Vector2(3.5, 5.5))
	her.goal = Vector2(6.7, 5.5)
	her.rest = 0
	var most := 0.0
	for i in 600:
		var before := her.heading
		hands.walkers.advance(STEP)
		hands.woofs.advance(STEP)
		most = maxf(most, absf(angle_difference(before, her.heading)))
		if hands.woofs.count:
			break
	check.same([hands.woofs.count, hands.woofs.at], [1, her.at], "she stops on her walk and woofs where she is")
	check.yes(absf(angle_difference(her.heading, PI)) < 0.02, "and looks at the dog")
	check.yes(most < 0.1, "to which she has turned smoothly")
	for i in 60 * 5:
		hands.walkers.advance(STEP)
		hands.woofs.advance(STEP)
	var stood := her.at
	for i in 60 * 30:
		hands.walkers.advance(STEP)
		hands.woofs.advance(STEP)
		if her.at != stood:
			break
	check.yes(her.at != stood, "afterwards she walks on")

func _never_on_a_road() -> void:
	var hands := Hands.new()
	for x in range(2, 9):
		hands.layout.put("street", Vector2i(x, 5), 0, 100 + x, 5)
	_stand(hands, "shepherd", Vector2(5.5, 5.5))
	_stand(hands, "dog", Vector2(5.5, 7.5))
	check.same(_listen(hands, 20), [], "on a road, where cars wait for her, she does not stop for a dog")

func _saved() -> void:
	var one := '{"id": %d, "kind": "shepherd", "cell": [%d, 3], "turn": 0}'
	var found := Saved.from_text('{"format": 1, "pieces": [%s, {"id": 3, "kind": "dog", "cell": [9, 3], "turn": 0}, %s], "trains": []}' % [one % [1, 2], one % [2, 6]])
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
	_drag(Fixture.slot(main.boxes, "dog"), _seen(Vector2(6.5, 5.5)))
	_drag(Fixture.slot(main.boxes, "dog"), _seen(Vector2(9.5, 5.5)))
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
			var her := _stand(main.hands, "shepherd", Vector2(20.5, 9.5))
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
	var walker := _stand(main.hands, "shepherd", Vector2(14.5, 5.5))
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
		_stand(main.hands, "shepherd", Vector2(14.5, 5.5))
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
	var her := _stand(main.hands, "shepherd", Vector2(20.5, 9.5))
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
			_stand(main.hands, "shepherd", Vector2(6.5, 5.5))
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
	_tap(main.TAKE_BACK.get_center())
	check.same(_shepherds(main.hands), 1, "the arrow brings her back")
	main.hands.erase(main.hands.layout.find("shepherd"))
	_drag(_slot(1), _seen(Vector2(9.5, 5.5)))
	check.same(_shepherds(main.hands), 1, "and once erased she can be taken from the box again")
	_tap(main.TAKE_BACK.get_center())
	check.same([_shepherds(main.hands), main.hands.can_take_back()], [1, false], "then the arrow brings no second one")
	main.hands.erase(main.hands.layout.find("shepherd"))
	finger = _down(_slot())
	_touch(MOVED, finger, Vector2(900, 500))
	main.hands.take_back()
	_touch(ENDED, finger, Vector2(900, 500))
	check.same(_shepherds(main.hands), 1, "nor while a new one is in a hand")

func _while_someone_draws() -> void:
	var her := _stand(main.hands, "shepherd", Vector2(20.5, 9.5))
	main.boxes.is_track_picked = true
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
		main.hands.woofs._rest = 0.3
		var her := _stand(main.hands, "shepherd", Vector2(8.5, 5.5))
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
	for kind in ["shepherd", "dog"]:
		main._press("clear")
		main.view.camera.look_at_floor(Vector2(8, 5.5), 104)
		main.hands.woofs._rest = 1.0
		_stand(main.hands, "shepherd", Vector2(6.5, 5.5))
		_stand(main.hands, "dog", Vector2(8.5, 5.5))
		var finger := _down(_seen(Vector2(6.5 if kind == "shepherd" else 8.5, 5.5)))
		_wait(Feel.HOLD_TIME + 100)
		check.same(main.hands.held.size(), 1, "a finger holds the %s" % kind)
		var before: int = main.hands.woofs.count
		_touch(MOVED, finger, _seen(Vector2(7.5, 6.5)))
		_wait(15000)
		check.same(main.hands.woofs.count, before, "then there is no woof")
		_touch(ENDED, finger, _seen(Vector2(7.5, 6.5)))
		_wait(3000)
		check.yes(main.hands.woofs.count > before, "and after it there is")

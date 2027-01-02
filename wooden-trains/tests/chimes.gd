extends "res://tests/stops.gd"

## The musical track: which bars a train and a finger ring, and when they are silent. It lies from x = 20 to 23.

const UP := [0, 1, 2, 3, 4, 5, 6, 7]
const DOWN := [7, 6, 5, 4, 3, 2, 1, 0]

var next_finger := 100

func _run() -> void:
	seed(3)
	_every_car()
	_turned_piece()
	_two_in_a_row()
	_back_on_the_bars()
	_no_train_moves()
	_rescue_train()
	_loose_below()
	_stroke()
	_rest()
	_two_fingers()
	_play_or_take()
	_tap_turns()
	_notes()
	_file()
	tables.map(func(hands): hands.trains.clear())
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://chimes-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_touches()
	main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Chimes")

## All that rings in this time, or until `done`.
func _hear(hands: Hands, seconds: float, step := STEP, done := func(): return false) -> Array:
	var found := []
	for i in roundi(seconds / step):
		if done.call():
			break
		hands.trains.advance(step)
		hands.chimes.advance(step, {})
		found.append_array(hands.chimes.heard.duplicate())
	return found

func _bars(heard: Array, level := 0.0) -> Array:
	return heard.filter(func(ring): return level == 0 or ring.level == level).map(func(ring): return ring.bar)

func _every_car() -> void:
	for wagons in [0, 2, 5, 15]:
		for pace in [1, 2, 3]:
			for way in WAYS:
				for step in [STEP, 0.05]:
					var hands := _line_with("chimes", 70)
					var train := _train(hands, Vector2(1 if way > 0 else 66, 0.5) if wagons < 15 else Vector2(8 if way > 0 else 50, 0.5), wagons, pace, way)
					var heard := _hear(hands, 90, step, func(): return _ends(hands, train).x > 24 if way > 0 else _ends(hands, train).y < 19)
					var what := "a train with %d wagons at step %d, way %d, in frames of %.3f s" % [wagons, pace, way, step]
					check.same(_bars(heard, 1.0), UP if way > 0 else DOWN, "the engine rings all bars in order, %s" % what)
					check.same(UP.map(func(bar): return _bars(heard, 0.5).count(bar)), UP.map(func(_bar): return wagons), "and each wagon rings each once, softer, %s" % what)

func _turned_piece() -> void:
	for turn in 4:
		var hands := Hands.new()
		tables.append(hands)
		hands.layout.put("chimes", [Vector2i(20, 0), Vector2i(0, 20), Vector2i(22, 0), Vector2i(0, 22)][turn], turn)
		for along in 60:
			hands.layout.put("straight", Vector2i(along, 0) if turn % 2 == 0 else Vector2i(0, along), turn % 2)
		var train := _train(hands, Vector2(10, 0.5) if turn % 2 == 0 else Vector2(0.5, 10))
		train.way = 1
		var from: Vector2 = hands.trains.cars(train)[0].origin
		var heard := _hear(hands, 20)
		var is_ahead: bool = hands.trains.cars(train)[0].origin.length() > from.length()
		check.same(_bars(heard, 1.0), UP if is_ahead == (turn < 2) else DOWN, "turned %d, it plays from its own first bar or from its last one" % turn)

func _two_in_a_row() -> void:
	var hands := _line_with("chimes", 23)
	hands.layout.put("chimes", Vector2i(23, 0), 0)
	for x in range(26, 60):
		hands.layout.put("straight", Vector2i(x, 0), 0)
	_train(hands, Vector2(10, 0.5))
	var places := _hear(hands, 20).filter(func(ring): return ring.level == 1.0).map(func(ring): return ring.at.x)
	check.same(places, [20.1875, 20.5625, 20.9375, 21.3125, 21.6875, 22.0625, 22.4375, 22.8125, 23.1875, 23.5625, 23.9375, 24.3125, 24.6875, 25.0625, 25.4375, 25.8125], "the bars of two pieces are all as far apart")

func _back_on_the_bars() -> void:
	var hands := _line_with("chimes")
	var train := _train(hands, Vector2(15, 0.5), 0)
	var there := _bars(_hear(hands, 20, STEP, func(): return hands.trains.cars(train)[0].origin.x > 21.5))
	hands.trains.reverse(train)
	var back := _bars(_hear(hands, 10))
	var turned_at: int = back.rfind(back.max())
	check.same([there, back.slice(turned_at)], [[0, 1, 2, 3], range(back.max(), -1, -1)], "a train that goes back on it plays back down")

func _no_train_moves() -> void:
	var hands := _line_with("chimes")
	var train := _train(hands, Vector2(22, 0.5), 2)
	train.goes = false
	check.same(_hear(hands, 2), [], "a train that is put onto it and stands rings nothing")
	var again := Saved.from_text(Saved.to_text(hands))
	tables.append(again)
	check.same(_hear(again, 1), [], "nor does one on a table that opens")
	again.trains.all[0].goes = true
	check.yes(_hear(again, 1).size() > 1, "which plays when it starts")
	hands.trains.remove(train)
	_hear(hands, 0.1)
	_train(hands, Vector2(20, 0.5), 2).goes = false
	check.same(_hear(hands, 1), [], "nor one that is put there after another one")

func _rescue_train() -> void:
	var hands := _line_with("chimes")
	var found := []
	for i in 200:
		hands.rescue.cars.assign([Transform2D(0, Vector2(19 + i * 0.03, 0.5)), Transform2D(0, Vector2(18 + i * 0.03, 0.5))])
		hands.chimes.advance(STEP, {})
		found.append_array(hands.chimes.heard.duplicate())
	check.same([_bars(found, 1.0), UP.map(func(bar): return _bars(found, 0.5).count(bar))], [UP, [1, 1, 1, 1, 1, 1, 1, 1]], "the rescue train plays too")

func _loose_below() -> void:
	var hands := _line_with("chimes")
	var id := hands.layout.owner_of(Vector2i(20, 0))
	_train(hands, Vector2(15, 0.5))
	_hear(hands, 20, STEP, func(): return hands.chimes.rang.size() > 3)
	check.yes(hands.chimes.rang.keys().all(func(bar): return bar.x == id), "the bars that rang are those of this piece")
	hands.trains.free_piece(id)
	hands.layout.take(id)
	check.same([_hear(hands, 3), hands.chimes.rang], [[], {}], "when it is taken away below a train, all is silent")

func _finger(hands: Hands, places: Array, finger := 1) -> Array:
	var found := []
	for place in places:
		hands.chimes.advance(STEP, {finger: place})
		found.append_array(_bars(hands.chimes.heard, 1.0))
	return found

func _stroke() -> void:
	for turn in 4:
		var hands := Hands.new()
		tables.append(hands)
		var id := hands.layout.put("chimes", Vector2i(20, 20), turn)
		var on := Transform2D(turn * PI / 2, Vector2(20.5, 20.5))
		var line := func(from: Vector2, to: Vector2, steps: int): return range(steps + 1).map(func(i): return on * from.lerp(to, float(i) / steps))
		check.same(_finger(hands, line.call(Vector2(-1, 0), Vector2(3, 0), 100)), UP, "a finger that strokes along rings each bar once, turned %d" % turn)
		check.same(_finger(hands, line.call(Vector2(3, 0.3), Vector2(-1, -0.3), 1), 2), DOWN, "also one that is so fast that it is never seen on it")
		check.same(_finger(hands, line.call(Vector2(1.15, -2), Vector2(1.15, 2), 60), 3), [4], "one that goes across rings the bar there")
		check.same(_finger(hands, line.call(Vector2(-1, 0.8), Vector2(3, 0.8), 50), 4), [], "and one beside it none")
		check.same(_finger(hands, [on * Vector2(-0.3, 0)], 5) + _finger(hands, [on * Vector2(2.3, 0.45)], 6), [0, 7], "one that comes down on a bar rings it")
		check.yes(hands.chimes.rang.keys().all(func(bar): return bar.x == id), "all on this piece")

func _rest() -> void:
	var hands := _line_with("chimes")
	# The first two bars meet at 20.375.
	check.same(_finger(hands, range(120).map(func(i): return Vector2(20.375 + 0.03 * (-1) ** i, 0.5))).size(), 1, "a finger that rests between two bars and trembles rings one of them once")
	check.same(_finger(hands, [Vector2(21, 0.5), Vector2(21, 3), Vector2(21, 0.5)], 2), [2, 2], "one that comes back rings again")

func _two_fingers() -> void:
	var hands := _line_with("chimes")
	hands.chimes.advance(STEP, {1: Vector2(20.2, 0.5), 2: Vector2(22.8, 0.5)})
	check.same(_bars(hands.chimes.heard), [0, 7], "two fingers play at once")
	hands.chimes.advance(STEP, {2: Vector2(22.8, 0.5)})
	check.same(hands.chimes.heard, [], "when one lifts, the other one rings nothing")
	hands.chimes.advance(STEP, {1: Vector2(21.3, 0.5), 2: Vector2(22.8, 0.5)})
	check.same(_bars(hands.chimes.heard), [3], "and when it comes down elsewhere, only the bar there rings")

## On a piece that is not joined, along is to play and across is to take.
func _play_or_take() -> void:
	for turn in 4:
		for wanted in [[Vector2(1, 0.2), false, 0], [Vector2(-1, 0), false, 0], [Vector2(0.2, 1), true, 0], [Vector2(0, -1), true, 0], [Vector2(1, 0), true, 1]]:
			var hands := Hands.new()
			tables.append(hands)
			var id := hands.layout.put("chimes", Vector2i(5, 5), turn)
			var at: Vector2 = hands.layout.spot(id, 1.5).origin
			var way: Vector2 = wanted[0].rotated(turn * PI / 2)
			hands.down(1, at, at, false)
			if wanted[2]:
				hands.hold(1, at)
			hands.move(1, at + way * 0.5)
			hands.move(1, at + way)
			check.same([hands.held.has(1), not wanted[1] and hands.is_on_floor(1)], [wanted[1], false], "a finger that goes %s on a loose one, turned %d, rested %d: whether it takes it" % [wanted[0], turn, wanted[2]])
			if not wanted[1]:
				hands.move(1, at + way.rotated(PI / 2) * 2)
				check.yes(not hands.held.has(1), "and one that plays does not take it later")
				hands.up(1, at + way)
				check.same(hands.layout.pieces[id].turn, turn, "nor does it turn it")
	var joined := _line_with("chimes")
	joined.down(1, Vector2(21.5, 0.5), Vector2(21.5, 0.5), false)
	joined.move(1, Vector2(21.5, 2.5))
	check.same(joined.held, {}, "one in a line stays whatever way a finger goes")

func _tap_turns() -> void:
	var hands := Hands.new()
	tables.append(hands)
	var id := hands.layout.put("chimes", Vector2i(5, 5), 0)
	var turns := []
	for i in 4:
		var at: Vector2 = hands.layout.spot(id, 1.5).origin
		hands.down(1, at, at, false)
		hands.up(1, at)
		turns.append(hands.layout.pieces[id].turn)
	check.same(turns, [1, 2, 3, 0], "a tap turns a loose one to each of four sides, since its two ends are not the same")

func _notes() -> void:
	var hands := _line_with("chimes")
	_train(hands, Vector2(15, 0.5), 5)
	var most := 0
	var bars := {}
	for i in 1200:
		_hear(hands, STEP)
		most = maxi(most, hands.chimes.notes.size())
		for note in hands.chimes.notes:
			bars[[note.bar, note.at]] = true
	check.same([bars.size(), most > 0 and most <= 8, hands.chimes.notes], [8, true, []], "one note rises from each bar when the engine comes, and none for the wagons, and all go again")

func _file() -> void:
	var hands := _line_with("chimes")
	hands.layout.put("chimes", Vector2i(5, 9), 3)
	_train(hands, Vector2(15, 0.5))
	_hear(hands, 3)
	var text := Saved.to_text(hands)
	check.same(JSON.parse_string(text).pieces.filter(func(piece): return piece.kind == "chimes").map(func(piece): return [piece.cell, piece.turn, piece.keys()]),
		[[[20.0, 0.0], 0.0, ["id", "kind", "cell", "turn"]], [[5.0, 9.0], 3.0, ["id", "kind", "cell", "turn"]]], "the file has the pieces alone")
	var again := Saved.from_text(text)
	tables.append(again)
	check.same(again.layout.pieces, hands.layout.pieces, "and they come back")
	var id := again.layout.owner_of(Vector2i(5, 9))
	again.erase(id)
	check.same(_count(again, "chimes"), 1, "one can be erased")
	again.take_back()
	check.same([_count(again, "chimes"), again.layout.pieces[again.layout.owner_of(Vector2i(5, 9))].turn], [2, 3], "and taken back")

func _frame(contacts := []) -> Array:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)
	return main.hands.chimes.heard.map(func(ring): return ring.bar)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

## All that rings while a finger comes down, waits, goes along these places on the screen and lifts.
func _go(places: Array, waits := 200) -> Array:
	next_finger += 1
	var found := _frame([[next_finger, 1, places[0].x, places[0].y]])
	for i in waits / FRAME:
		found.append_array(_frame())
	for i in range(1, places.size()):
		for step in 20:
			var at: Vector2 = places[i - 1].lerp(places[i], (step + 1) / 20.0)
			found.append_array(_frame([[next_finger, 2, at.x, at.y]]))
	found.append_array(_frame([[next_finger, 3, places[-1].x, places[-1].y]]))
	return found

func _touches() -> void:
	var layout: RefCounted = main.hands.layout
	main.view.camera.look_at_floor(Vector2(6, 5), 104)
	for x in range(0, 12):
		if x < 5 or x > 7:
			layout.put("straight", Vector2i(x, 5), 0)
	layout.put("chimes", Vector2i(5, 5), 0)
	_frame()
	var left := _seen(Vector2(5.19, 5.5))
	var right := _seen(Vector2(7.81, 5.5))
	check.same(_go([left, right]), UP, "a finger on the screen plays all bars")
	check.same(_go([right, left], 300), DOWN, "also back")
	check.same([layout.pieces.size(), layout.owner_of(Vector2i(5, 5)) > 0], [10, true], "and the table is as before")
	layout.put("tree", Vector2i(3, 2), 0)
	check.same(_go([_seen(Vector2(3.5, 2.5)), _seen(Vector2(3.5, 5.5)), right, _seen(Vector2(9.5, 2.5))]), [], "one that carries a toy over it does not play")
	check.same(layout.pieces[layout.owner_of(Vector2i(9, 2))].kind, "tree", "and puts it down behind it")
	var eraser: Vector2 = main.Drawers.eraser(0).get_center()
	check.same(_go([eraser, _seen(Vector2(3, 3)), _seen(Vector2(5.2, 3)), _seen(Vector2(7.8, 3))]), [], "nor one beside it")
	main.drawers.picked = "track"
	check.same(_go([_seen(Vector2(3, 9.5)), _seen(Vector2(6, 9.5)), _seen(Vector2(6, 5.5)), _seen(Vector2(7.5, 5.5))]), [], "nor one that draws")
	main.drawers.picked = ""
	var pieces: int = layout.pieces.size()
	check.same(_go([_seen(Vector2(3, 2.5)), _seen(Vector2(6, 5.5)), _seen(Vector2(7.5, 5.5))]), [], "nor one that slides the floor")
	check.same(layout.pieces.size(), pieces, "which changes nothing")
	_fast()
	_draws_from_a_bar()
	_hand_or_players()
	_floor_moves_below()
	_rests_on_bars()
	_rests_while_the_floor_follows()

## Board can report that a finger lifts before the game has drawn a frame with it.
func _fast() -> void:
	var left := _seen(Vector2(5.19, 5.5))
	var right := _seen(Vector2(7.81, 5.5))
	var found := _frame([[1, 1, left.x, left.y]])
	board.report([[1, 2, right.x, right.y], [1, 3, right.x, right.y]])
	found.append_array(_frame())
	check.same(found + _frame(), UP, "a stroke that ends in the second frame plays all bars")
	board.report([[1, 1, left.x, left.y], [1, 3, left.x, left.y]])
	check.same([_frame(), _frame()], [[0], []], "a tap within one frame rings its bar")
	var loose: int = main.hands.layout.put("chimes", Vector2i(5, 1), 0)
	var bar := _seen(Vector2(7.81, 1.5))
	board.report([[1, 1, bar.x, bar.y], [1, 3, bar.x, bar.y]])
	check.same([_frame(), main.hands.layout.pieces[loose].turn], [[7], 1], "also on a loose one, which it turns")
	main.hands.layout.take(loose)
	_wait(500)

func _draws_from_a_bar() -> void:
	main.drawers.picked = "track"
	check.same(_go([_seen(Vector2(6.3, 5.5)), _seen(Vector2(6.3, 8.5))]), [], "a finger that draws from a bar rings none")
	main.drawers.picked = ""

## Two fingers come down soon after each other and move along. All that rings, and whether the floor has moved.
func _pair(from: Vector2, to: Vector2) -> Array:
	var start: Vector2 = main.view.camera.middle
	var size: float = main.view.camera.cell
	var first := _seen(from)
	var second := _seen(to)
	var found := _frame([[1, 1, first.x, first.y]])
	for i in 4:
		found.append_array(_frame())
	found.append_array(_frame([[2, 1, second.x, second.y]]))
	for i in range(1, 11):
		found.append_array(_frame([[1, 2, first.x - i * 2, first.y], [2, 2, second.x + i * 2, second.y]]))
	found.append_array(_frame([[1, 3, first.x - 20, first.y]]))
	found.append_array(_frame([[2, 3, second.x + 20, second.y]]))
	var has_moved: bool = main.view.camera.middle != start or main.view.camera.cell != size
	main.view.camera.look_at_floor(start, size)
	_wait(500)
	return [found, has_moved]

func _wait(time: int) -> void:
	for i in time / FRAME:
		_frame()

func _hand_or_players() -> void:
	check.same(_pair(Vector2(5.9375, 5.5), Vector2(7.0625, 5.5)), [[2, 5], false], "two fingers that come down on bars play, and the floor stays")
	check.same(_pair(Vector2(5.9375, 7.5), Vector2(7.0625, 5.5)), [[], true], "one on a bar and one on the floor are a hand, which rings nothing")
	check.same(_pair(Vector2(7.0625, 5.5), Vector2(5.9375, 7.5)), [[5], true], "but for the bar on which its first finger came down before the other one")
	main.drawers.picked = "track"
	check.same(_pair(Vector2(5.9375, 5.5), Vector2(7.0625, 5.5)), [[2, 5], false], "two fingers on bars play also while the track piece is picked")
	main.drawers.picked = ""

func _floor_moves_below() -> void:
	var start: Vector2 = main.view.camera.middle
	var bar := _seen(Vector2(7.81, 5.5))
	var hand := [_seen(Vector2(3, 8.5)), _seen(Vector2(5, 8.5))]
	_frame([[1, 1, hand[0].x, hand[0].y], [2, 1, hand[1].x, hand[1].y]])
	_wait(200)
	var found := _frame([[3, 1, bar.x, bar.y]])
	for i in range(1, 16):
		found.append_array(_frame([[1, 2, hand[0].x + i * 12, hand[0].y], [2, 2, hand[1].x + i * 12, hand[1].y], [3, 2, bar.x + i % 2, bar.y]]))
	found.append_array(_frame([[3, 3, bar.x, bar.y]]))
	_frame([[1, 3, hand[0].x + 180, hand[0].y], [2, 3, hand[1].x + 180, hand[1].y]])
	check.same([found, main.view.camera.middle.distance_to(start) > 1.5], [[7], true], "a finger that rests on a bar while the floor moves below it rings no other one")

func _chimes() -> Array:
	return main.hands.layout.pieces.values().filter(func(piece): return piece.kind == "chimes").map(func(piece): return piece.cell)

func _held() -> Array:
	return main.hands.held.values().map(func(it): return it.piece.kind)

## A finger comes down and goes this way on the screen, in pixels in a second. All that rings until it lifts, and what it held then.
func _slowly(from: Vector2, speed: Vector2, seconds: float) -> Array:
	var found := _frame([[1, 1, from.x, from.y]])
	var at := from
	for i in roundi(seconds * 1000 / FRAME):
		at += speed * FRAME / 1000.0
		found.append_array(_frame([[1, 2, at.x, at.y]]))
	var held := _held()
	_frame([[1, 3, at.x, at.y]])
	return [found, held]

## Rests and then goes four cells across the bars. What the finger holds after the rest, and after that way.
func _pulls_out(from: Vector2) -> Array:
	_frame([[1, 1, from.x, from.y]])
	_wait(1000)
	var rested := _held()
	for i in range(1, 11):
		_frame([[1, 2, from.x, from.y - i * 35]])
	var pulled := _held()
	_frame([[1, 3, from.x, from.y - 350]])
	return [rested, pulled]

func _put_back() -> void:
	var layout: RefCounted = main.hands.layout
	for id in layout.pieces.keys():
		if layout.pieces[id].kind == "chimes":
			layout.take(id)
	layout.put("chimes", Vector2i(5, 5), 0)
	_wait(500)

## The piece lies in a line.
func _rests_on_bars() -> void:
	main.view.camera.look_at_floor(Vector2(6, 5), 104)
	_put_back()
	var trains: RefCounted = main.hands.trains
	var train: Trains.Train = trains.landing(Vector2(5.6, 5.5), Trains.Train.new())
	trains.add(train)
	_wait(100)
	check.same(_slowly(_seen(Vector2(7.4375, 5.5)), Vector2.ZERO, 1), [[6], []], "a finger that stays on a bar plays it and lifts nothing")
	check.same([_chimes(), trains.all, trains.loose], [[Vector2i(5, 5)], [train], []], "and a train on the piece stays on the track")
	trains.remove(train)
	for speed in [20, 30, 40]:
		check.same(_slowly(_seen(Vector2(5.1875, 5.5)), Vector2(speed, 0), 117.0 / speed), [[0, 1, 2, 3], []], "a stroke of %d pixels a second only plays" % speed)
		check.same(_slowly(_seen(Vector2(7.8125, 5.5)), Vector2(-speed, 0), 117.0 / speed), [[7, 6, 5, 4], []], "also back")
	check.same(_chimes(), [Vector2i(5, 5)], "and the piece lies where it was")
	check.same([_pulls_out(_seen(Vector2(6.5, 5.5))), _chimes()], [[[], ["chimes"]], [Vector2i(5, 1)]], "a rest and then a way across the bars takes the piece out of the line")
	_put_back()
	main.drawers.picked = "track"
	check.same(_slowly(_seen(Vector2(5.1875, 5.5)), Vector2(30, 0), 3.9), [[0, 1, 2, 3], []], "with the track piece picked, a slow stroke plays too")
	check.same([_pulls_out(_seen(Vector2(6.5, 5.5))), _chimes()], [[[], ["chimes"]], [Vector2i(5, 1)]], "and a rest and a way across takes it out")
	main.drawers.picked = ""
	_put_back()

func _rests_while_the_floor_follows() -> void:
	var trains: RefCounted = main.hands.trains
	for x in range(-4, 24):
		main.hands.layout.put("straight", Vector2i(x, 8), 0)
	var train: Trains.Train = trains.landing(Vector2(0, 8.5), Trains.Train.new())
	train.set_step(1)
	trains.add(train)
	main.follow.selected = train
	main.follow.start(train, trains, main.view.camera)
	_wait(2000)
	var start: Vector2 = main.view.camera.middle
	check.same(_slowly(_seen(Vector2(5.1875, 5.5)), Vector2(30, 0), 1.3)[1], [], "a slow stroke lifts nothing while the floor follows a train")
	check.same([_pulls_out(_seen(Vector2(5.5625, 5.5))), _chimes().size()], [[[], ["chimes"]], 1], "but a rest and then a way across does")
	check.same([main.follow.train, main.view.camera.middle.x > start.x + 2], [train, true], "and the floor followed all the time")

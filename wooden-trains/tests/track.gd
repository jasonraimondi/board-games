extends SceneTree

const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Laying := preload("res://laying.gd")
const Trains := preload("res://trains.gd")
const Hands := preload("res://hands.gd")

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_pieces()
	_smallest_loop()
	_drawing()
	_unsteady_lines()
	_closing_rule()
	_rough_ovals()
	_unfinished_lines()
	_train_on_a_loop()
	_nearest_train()
	_train_at_an_end()
	_random_tables()
	check.finish(self, "Track")

func _pieces() -> void:
	check.same(Kinds.cells("curve", Vector2i(4, 2), 0), [Vector2i(4, 2), Vector2i(5, 2), Vector2i(5, 3)] as Array[Vector2i], "a curve's cells")
	check.same(Kinds.cells("curve", Vector2i(5, 4), 1), [Vector2i(5, 4), Vector2i(5, 5), Vector2i(4, 5)] as Array[Vector2i], "a turned curve's cells")
	var wrong := 0
	for kind in Kinds.ALL:
		for turn in 4:
			for path in Kinds.paths[kind].size():
				wrong += _wrong_places(kind, turn, path)
	check.same(wrong, 0, "every path runs from end to end, inside its cells, with its stated length")
	var layout := Layout.new()
	var id := layout.put("curve", Vector2i(3, 3), 0)
	check.same([id > 0, layout.put("straight", Vector2i(4, 4), 0), layout.put("straight", Vector2i(3, 4), 0) > 0], [true, 0, true], "one owner for each cell")
	layout.busy[id] = true
	check.same([layout.take(id), layout.owner_of(Vector2i(4, 4))], [false, id], "a piece under a train stays")
	layout.busy.clear()
	check.same([layout.take(id), layout.is_free(Vector2i(4, 4))], [true, true], "a piece can be taken")

func _wrong_places(kind: String, turn: int, path: int) -> int:
	var wrong := 0
	var cell := Vector2i(7, 5)
	var way: Array = Kinds.paths[kind][path]
	var ends := Kinds.ends(kind, cell, turn)
	var length: float = way[3]
	# The path of an end stop ends at its beam, and not at a joint.
	for side in 2 if way[1] < ends.size() else 1:
		var end := ends[way[side]]
		var spot := Kinds.spot(kind, cell, turn, length * side, path)
		var out := Vector2.RIGHT.rotated(end.z * PI / 2) * (1 if side else -1)
		if spot.origin.distance_to(Vector2(end.x, end.y) / 2) > 0.0001 or spot.x.distance_to(out) > 0.0001:
			wrong += 1
		if Kinds.cell_ahead(Kinds.opposite(end)) not in Kinds.cells(kind, cell, turn):
			wrong += 1
	for i in 400:
		var before := Kinds.spot(kind, cell, turn, length * i / 400.0, path)
		var after := Kinds.spot(kind, cell, turn, length * (i + 1) / 400.0, path)
		if absf(before.origin.distance_to(after.origin) - length / 400) > 0.001:
			wrong += 1
		var middle := before.origin.lerp(after.origin, 0.5)
		# The side of a curve touches its fourth cell.
		for side in [0.0] if way[2].begins_with("curve") else [-0.22, 0.0, 0.22]:
			if Vector2i((middle + before.x.orthogonal() * side).floor()) not in Kinds.cells(kind, cell, turn):
				wrong += 1
	return wrong

## The example in the plan.
func _smallest_loop() -> void:
	var layout := Layout.new()
	for piece in [[Vector2i(4, 2), 0], [Vector2i(5, 4), 1], [Vector2i(3, 5), 2], [Vector2i(2, 3), 3]]:
		layout.put("curve", piece[0], piece[1])
	check.same([layout.pieces.size(), _loop(layout).size(), layout.open_ends().size()], [4, 4, 0], "four curves close")
	var from := layout.put("straight", Vector2i(10, 5), 0)
	check.same([layout.open_ends().size(), layout.next(layout.ends(from)[1])], [2, Vector2i.ZERO], "a lone straight has two open ends")

## The ids from the first piece on, if they lead back to it, and otherwise nothing.
func _loop(layout: Layout) -> Array:
	var first: int = layout.pieces.keys()[0]
	var entry := Vector2i(first, 1)
	var ids := []
	while entry.x and entry.x not in ids:
		ids.append(entry.x)
		entry = layout.next(layout.ends(entry.x)[1 if entry.y > 0 else 0])
	return ids if entry == Vector2i(first, 1) else []

func _kinds(layout: Layout) -> Array:
	return layout.pieces.values().map(func(piece): return [piece.kind, piece.cell, piece.turn])

func _draw(hands: Hands, finger: int, points: Array) -> void:
	hands.down(finger, points[0])
	for point in points.slice(1):
		hands.move(finger, point)

func _drawing() -> void:
	var hands := Hands.new()
	_draw(hands, 1, [Vector2(2.5, 2.5), Vector2(2.8, 2.5)])
	check.same(hands.layout.pieces.size(), 0, "nothing before the finger has gone 0.35 cell")
	hands.move(1, Vector2(5.4, 2.6))
	check.same(_kinds(hands.layout), [["straight", Vector2i(2, 2), 0], ["straight", Vector2i(3, 2), 0], ["straight", Vector2i(4, 2), 0]], "straights follow the finger")
	hands.move(1, Vector2(6.5, 4.0))
	check.same(_kinds(hands.layout).back(), ["curve", Vector2i(5, 2), 0], "a curve follows a turn and ends at the finger")
	hands.move(1, Vector2(5.2, 2.6))
	hands.move(1, Vector2(3.1, 2.5))
	check.same(_kinds(hands.layout), [["straight", Vector2i(2, 2), 0]], "a finger that goes back takes its pieces up")
	hands.move(1, Vector2(4.1, 2.5))
	check.same(hands.strokes[1].plan(), {}, "a short straight does not offer a loop")
	hands.up(1, Vector2(4.1, 2.5))
	check.same(hands.layout.pieces.size(), 2, "nor lays one")
	_draw(hands, 2, [Vector2(4.6, 2.9), Vector2(7.0, 2.5)])
	check.same([_kinds(hands.layout).slice(2), hands.strokes[2].goes_on], [[["straight", Vector2i(4, 2), 0], ["straight", Vector2i(5, 2), 0], ["straight", Vector2i(6, 2), 0]], true], "a drag near an open end goes on from it")
	hands.cancel(2)
	check.same([hands.layout.pieces.size(), hands.strokes.size()], [5, 0], "a canceled touch leaves its track")
	_draw(hands, 3, [Vector2(4.5, 2.5), Vector2(4.5, 6.5)])
	check.same(hands.layout.pieces.size(), 5, "a drag from the middle of a track lays nothing")
	_draw(hands, 4, [Vector2(5.5, 6.5), Vector2(5.5, 0.5)])
	check.same([hands.layout.pieces.size(), hands.layout.owners_of(Vector2i(5, 2)).size()], [11, 2], "track crosses a straight")
	hands.clear()
	hands.layout.put("curve", Vector2i(5, 2), 0)
	_draw(hands, 4, [Vector2(2.5, 3.5), Vector2(6.5, 3.5)])
	check.same(_kinds(hands.layout).slice(1), range(2, 6).map(func(x): return ["straight", Vector2i(x, 3), 0]), "and stops in front of a curve")
	hands.move(4, Vector2(9.5, 3.5))
	check.same([hands.layout.pieces.values()[0].kind, hands.strokes[4].end()], ["curve", Vector3i(18, 9, 0)], "until the finger is far enough past it to go around")
	hands.clear()
	check.same([hands.layout.pieces.size(), hands.layout.open_ends().size()], [0, 0], "the table is empty")
	_draw(hands, 1, [Vector2(3.5, 5.5), Vector2(8.0, 5.5)])
	_draw(hands, 2, [Vector2(6.5, 2.5), Vector2(6.5, 8.0)])
	check.same([hands.strokes[1].laid.size(), hands.layout.pieces[hands.strokes[1].laid[3][0]].cell, hands.layout.owners_of(Vector2i(6, 5)).size()], [5, Vector2i(6, 5), 2], "a finger that crosses the line of another takes nothing from it")

## A finger that means a straight line: it begins anywhere in a cell, leans by up to 3 degrees, and sways.
func _unsteady_lines() -> void:
	var crooked := []
	for heading in 4:
		var ahead := Vector2(Kinds.STEPS[heading])
		for beside in [-0.4, 0.0, 0.4]:
			for lean in [-0.6, 0.0, 0.6]:
				for phase in 4:
					var hands := Hands.new()
					_draw(hands, 1, range(121).map(func(step):
						var sway := 0.12 * (sin(phase * PI / 2 + step / 25.0) - sin(phase * PI / 2))
						return Vector2(0.5, 0.5) + ahead * step / 10.0 + ahead.orthogonal() * (beside + lean * step / 120.0 + sway)))
					if hands.layout.pieces.values().any(func(piece): return piece.kind != "straight" or piece.turn != heading):
						crooked.append([heading, beside, lean, phase])
	check.same(crooked, [], "an unsteady finger lays a straight line")
	var hands := Hands.new()
	_draw(hands, 1, [Vector2(0.5, 0.5), Vector2(4.4, 0.5), Vector2(9.4, 2.0)])
	check.same(_kinds(hands.layout).slice(-2), [["straight", Vector2i(5, 0), 0], ["bend_right", Vector2i(6, 0), 0]], "a line that the finger leaves slowly moves over by one cell")
	hands.clear()
	for x in 4:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	var before := hands.layout.pieces.keys()
	_draw(hands, 1, range(5, 41).map(func(tenths): return Vector2(4.5, tenths / 10.0)))
	check.same([hands.layout.pieces.size() > 4, hands.layout.pieces.keys().slice(0, 4)], [true, before], "a turn right after the end of older track leaves that track alone")

func _closing_rule() -> void:
	var hands := Hands.new()
	var path := [Vector2(4.5, 2.5), Vector2(9.0, 2.5), Vector2(10.5, 4.0), Vector2(10.5, 6.0), Vector2(9.0, 7.5), Vector2(4.0, 7.5), Vector2(2.5, 6.0), Vector2(2.5, 4.9)]
	_draw(hands, 1, path)
	var drawn := hands.layout.pieces.size()
	var plan: Dictionary = hands.strokes[1].plan().duplicate()
	check.same([plan.get("take"), plan.get("put", []).size() > 0], [[], true], "the missing pieces show before the lift")
	check.same(hands.layout.pieces.size(), drawn, "and are not laid yet")
	hands.up(1, path.back())
	check.same([_loop(hands.layout).size(), hands.layout.open_ends().size()], [hands.layout.pieces.size(), 0], "a lift near the start closes the loop")
	check.same(hands.layout.pieces.size(), drawn + plan.get("put", []).size(), "with the pieces that were shown")
	hands.clear()
	_draw(hands, 1, path.slice(0, -2))
	hands.move(1, Vector2(3.0, 7.5))
	hands.up(1, Vector2(3.0, 7.5))
	check.same(hands.layout.open_ends().size(), 2, "a lift more than four cells from the start closes nothing")
	hands.clear()
	_draw(hands, 1, [Vector2(1.5, 5.5), Vector2(5.0, 5.5)])
	hands.up(1, Vector2(5.0, 5.5))
	_draw(hands, 2, [Vector2(12.5, 5.5), Vector2(7.0, 5.5)])
	hands.up(2, Vector2(7.0, 5.5))
	check.same([hands.layout.pieces.size(), hands.layout.open_ends().size()], [12, 2], "a lift near another track joins it")

func _rough_ovals() -> void:
	seed(1)
	var closed := 0
	var broken := 0
	var longest := 0
	for i in 1000:
		var hands := Hands.new()
		var half := Vector2(randf_range(1.8, 7), randf_range(1.8, 4.75))
		# All around the origin, so that most ovals have negative cells or cross where the field once ended.
		var middle := Vector2(randf_range(-20, 20), randf_range(-20, 20))
		var begin := randf_range(0, TAU)
		var side: int = [1, -1].pick_random()
		var stop := randf_range(0.92, 1.0)
		var waves := range(6).map(func(_wave): return randfn(0, 0.6))
		var points := []
		for step in 241:
			var angle := step / 240.0 * stop * TAU
			var rough := Vector2.ZERO
			for wave in 3:
				rough += Vector2(waves[wave], waves[wave + 3]) * sin((wave + 1) * angle)
			points.append(middle + half * Vector2.from_angle(begin + side * angle) + rough * 0.3)
		_draw(hands, 1, points)
		if not hands.strokes.has(1) or hands.layout.pieces.is_empty():
			continue
		var began := Time.get_ticks_usec()
		hands.strokes[1].plan()
		longest = maxi(longest, Time.get_ticks_usec() - began)
		hands.up(1, points.back())
		var loop := _loop(hands.layout)
		if loop.size() == hands.layout.pieces.size():
			closed += 1
		var cells := 0
		for id in hands.layout.pieces:
			cells += Kinds.layers(hands.layout.pieces[id].kind, hands.layout.pieces[id].cell, hands.layout.pieces[id].turn).size()
		if cells != hands.layout._owners.size():
			broken += 1
	print("%d of 1000 rough ovals closed; the longest search took %.1f ms" % [closed, longest / 1000.0])
	check.yes(closed >= 950, "at least 950 of 1000 rough ovals close, found %d" % closed)
	check.same(broken, 0, "no cell has two owners")

func _is_loop(hands: Hands) -> bool:
	return _loop(hands.layout).size() == hands.layout.pieces.size()

## What a player does after a line that did not close.
func _unfinished_lines() -> void:
	seed(9)
	var gone_on := 0
	var gone_past := 0
	for i in 300:
		var half := Vector2(randf_range(3, 7), randf_range(3, 6))
		var begin := randf_range(0, TAU)
		var around := func(part: float): return half * Vector2.from_angle(begin + part * TAU)
		var hands := Hands.new()
		_draw(hands, 1, range(61).map(func(step): return around.call(step / 100.0)))
		hands.up(1, around.call(0.6))
		var ends: Array = hands.layout.open_ends().map(Kinds.place_of)
		ends.sort_custom(func(a, b): return a.distance_to(around.call(0.6)) < b.distance_to(around.call(0.6)))
		_draw(hands, 1, [ends[0] + Vector2.from_angle(randf_range(0, TAU)) * 1.4] + range(64, 97).map(func(step): return around.call(step / 100.0)))
		hands.up(1, around.call(0.96))
		gone_on += int(_is_loop(hands))
		hands = Hands.new()
		var past := randf_range(1.0, 1.1)
		_draw(hands, 1, range(101).map(func(step): return around.call(step / 100.0 * past)))
		hands.up(1, around.call(past))
		gone_past += int(_is_loop(hands))
	print("Of 300 loops, %d closed in two strokes and %d past their start" % [gone_on, gone_past])
	check.yes(gone_on >= 285, "a second stroke from beside the end finishes the loop, found %d of 300" % gone_on)
	check.yes(gone_past >= 285, "a finger that goes on past the start closes the loop, found %d of 300" % gone_past)
	var hands := Hands.new()
	for bend in [[Vector2(7.5, 3.5), Vector2(11.5, -0.5)], [Vector2(5.5, 3.5), Vector2(8.5, 7.5)], [Vector2(6.5, -3.5), Vector2(8.5, -5.5)]]:
		_draw(hands, 1, [Vector2(0.5, 0.5), Vector2(6.5, 0.5)] + bend)
		var behind: float = bend[1].distance_to(Kinds.place_of(hands.strokes[1].end()))
		check.yes(behind < 2, "a line that hooks into itself finds the way to the finger again, found %.1f cells behind" % behind)
		hands.clear()
	_draw(hands, 1, [Vector2(6.5, -7.5), Vector2(6.5, 8.5)])
	hands.up(1, Vector2(6.5, 8.5))
	_draw(hands, 1, [Vector2(-1.5, 0.5), Vector2(5.9, 0.5)])
	hands.up(1, Vector2(5.9, 0.5))
	var stuck := hands.layout.pieces.size()
	check.same(hands.layout.open_ends().size(), 3, "a line that runs into another one has a dead end")
	hands.down(1, Vector2(5.5, 0.5))
	check.same(hands.strokes[1].plan(), {}, "a finger that rests on it offers nothing")
	hands.move(1, Vector2(5.7, 0.5))
	check.same(hands.layout.pieces.size(), stuck, "and a small movement takes nothing up")
	hands.move(1, Vector2(2.5, 0.5))
	check.yes(hands.layout.pieces.size() <= stuck - 3, "a new drag back along the line takes track up")
	hands.move(1, Vector2(4.4, 2.4))
	hands.move(1, Vector2(4.4, 5.5))
	hands.cancel(1)
	check.same(hands.layout.open_ends().size(), 4, "and the line goes on another way")
	hands.clear()
	_draw(hands, 1, [Vector2(0.5, 0.5), Vector2(5.0, 0.5)])
	_draw(hands, 2, [Vector2(0.5, 0.5), Vector2(-4.0, 0.5)])
	var first: Array = hands.strokes[1].laid.duplicate()
	hands.move(2, Vector2(3.0, 0.5))
	check.same([hands.strokes[1].laid, first.all(func(entry): return hands.layout.pieces.has(entry[0]))], [first, true], "two fingers draw both ends of one line, and neither takes up what the other drew")

## The distance from the middle line of a track of 8 by 5 cells with corners of 1.5 cells, around (6.5, 5).
static func _off_the_line(at: Vector2) -> float:
	var out := (at - Vector2(6.5, 5)).abs() - Vector2(2.5, 1.0)
	return absf(out.max(Vector2.ZERO).length() + minf(maxf(out.x, out.y), 0) - 1.5)

func _ring() -> Hands:
	var hands := Hands.new()
	_draw(hands, 1, [Vector2(4.5, 2.5), Vector2(9.0, 2.5), Vector2(10.5, 4.0), Vector2(10.5, 6.0), Vector2(9.0, 7.5), Vector2(4.0, 7.5), Vector2(2.5, 6.0), Vector2(2.5, 4.9)])
	hands.up(1, Vector2(2.5, 4.9))
	return hands

func _train_on_a_loop() -> void:
	var hands := _ring()
	check.same(hands.layout.pieces.values().filter(func(piece): return piece.kind == "curve").size(), 4, "the ring for the train has four curves")
	hands.carry(1, Vector2(-1, 3))
	hands.up(1, Vector2(13, 9))
	check.same([hands.trains.all.size(), hands.next_color() >= 0], [0, true], "a train dropped beside the track goes back into its box")
	hands.carry(1, Vector2(-1, 3))
	check.same([hands.carried[1].color, hands.next_color()], [1, 2], "the box offers the next color while the first train is carried")
	hands.up(1, Vector2(6, 3.1))
	var train: Trains.Train = hands.trains.all[0]
	var before := hands.trains.cars(train)
	hands.trains.advance(1.0)
	check.same(hands.trains.cars(train), before, "the train stands until a tap")
	hands.down(1, before[0].origin)
	hands.up(1, before[0].origin + Vector2(0.1, 0))
	check.yes(train.goes, "a tap starts it")
	var length := 4 * (1.5 * PI / 2) + 2 * (5 + 2)
	var worst := 0.0
	var jump := 0.0
	var turned := 0.0
	var spacing := 0.0
	var laps_at := 0.0
	var time := 0.0
	var last := before
	var side := 1 if before[0].x.x > 0 else -1
	while turned < 3 * TAU and time < 60:
		hands.trains.advance(1 / 60.0)
		time += 1 / 60.0
		var cars := hands.trains.cars(train)
		for car in 3:
			for axle in [-Trains.AXLE, Trains.AXLE]:
				worst = maxf(worst, _off_the_line(cars[car] * Vector2(axle, 0)))
			jump = maxf(jump, cars[car].origin.distance_to(last[car].origin))
		spacing = maxf(spacing, absf(cars[0].origin.distance_to(cars[1].origin) - 0.94))
		turned += (last[0].origin - Vector2(6.5, 5)).angle_to(cars[0].origin - Vector2(6.5, 5)) * side
		last = cars
		laps_at = time
	check.yes(turned >= 3 * TAU, "three laps")
	print("Three laps in %.1f s, no axle more than %.5f cell off the middle of the track" % [laps_at, worst])
	check.yes(worst < 0.01, "every axle stays within 0.01 cell of the middle of the track, found %.4f" % worst)
	check.yes(jump < 2.0 / 60 + 0.001, "no car jumps, found %.4f" % jump)
	check.yes(spacing < 0.03, "the cars keep their distance, found %.4f" % spacing)
	check.yes(absf(laps_at - (3 * length / 2 + 1.0 / 3)) < 0.3, "at two cells a second, found %.2f s" % laps_at)
	hands.down(1, last[1].origin)
	hands.up(1, last[1].origin)
	hands.trains.advance(1.0)
	var stopped := hands.trains.cars(train)
	hands.trains.advance(1.0)
	check.same([train.goes, train.speed, hands.trains.cars(train) == stopped], [false, 0.0, true], "a second tap stops it")
	hands.down(1, stopped[0].origin)
	hands.move(1, stopped[0].origin + Vector2(1, 0))
	hands.up(1, stopped[0].origin)
	check.same([train.goes, hands.trains.all.size(), hands.trains.all[0].goes, hands.trains.all[0].color], [false, 1, false, 1], "a drag from a train is not a tap: it moves the train along the track")
	hands.down(1, hands.trains.cars(hands.trains.all[0])[0].origin)
	hands.move(1, Vector2(30, 30))
	check.same([hands.trains.all.size(), hands.layout.busy, hands.carried.size()], [0, {}, 1], "a train that is lifted leaves its track free")
	hands.up(1, Vector2(30, 30))
	check.same([hands.trains.all.size(), hands.next_color()], [0, 1], "and goes back into the box if it is put down beside the track")

func _nearest_train() -> void:
	var hands := Hands.new()
	for y in 2:
		for x in 6:
			hands.layout.put("straight", Vector2i(x, y), 0)
		hands.carry(1, Vector2(3, y + 0.5))
		hands.up(1, Vector2(3, y + 0.5))
	var nose := hands.trains.cars(hands.trains.all[1])[0].origin
	hands.down(1, nose - Vector2(0, 0.45))
	hands.up(1, nose - Vector2(0, 0.45))
	check.same(hands.trains.all.map(func(train): return train.goes), [false, true], "a tap between two trains is for the nearer one")

func _train_at_an_end() -> void:
	var hands := Hands.new()
	_draw(hands, 1, [Vector2(3.5, 5.5), Vector2(4.9, 5.5)])
	hands.cancel(1)
	check.same(hands.trains.landing(Vector2(4, 5.5)), null, "two cells of track are too short for a train")
	_draw(hands, 1, [Vector2(4.9, 5.5), Vector2(9.9, 5.5)])
	hands.cancel(1)
	hands.carry(1, Vector2(-1, 3))
	hands.up(1, Vector2(9.8, 6.0))
	var train: Trains.Train = hands.trains.all[0]
	check.yes(hands.trains.cars(train).all(func(car): return car.origin.x > 3 and car.origin.x < 10), "a train dropped at the end fits on the track")
	train.goes = true
	var ends := []
	var still := 0
	var most := -INF
	var least := INF
	for i in 1200:
		var before := hands.trains.cars(train)
		hands.trains.advance(1 / 60.0)
		var cars := hands.trains.cars(train)
		most = maxf(most, cars.map(func(car): return car.origin.x).max())
		least = minf(least, cars.map(func(car): return car.origin.x).min())
		if cars == before:
			still += 1
		elif still:
			ends.append(still)
			still = 0
	check.yes(ends.size() >= 4 and ends.slice(1).all(func(frames): return absi(frames - 60) <= 2), "it waits a second at each end, found %s" % [ends])
	check.yes(absf(most - 9.59) < 0.01 and absf(least - 3.41) < 0.01, "it uses all of the track and no more, found %.3f to %.3f" % [least, most])

## Fingers that draw, go back, lift, tap and move trains at random, while the trains run.
func _random_tables() -> void:
	seed(5)
	var wrong := 0
	var rides := 0
	var most := 0
	for i in 60:
		var hands := Hands.new()
		var at := {}
		for step in 1500:
			var finger := randi_range(1, 4)
			if not at.has(finger):
				at[finger] = Vector2(randf_range(0, 16), randf_range(0, 11))
				if hands.next_color() >= 0 and randf() < 0.3:
					hands.carry(finger, at[finger])
				else:
					hands.down(finger, at[finger])
			elif randf() < 0.04:
				hands.up(finger, at[finger])
				at.erase(finger)
			else:
				at[finger] = (at[finger] + Vector2.from_angle(randf_range(0, TAU)) * 0.9).clamp(Vector2.ZERO, Vector2(15.9, 10.9))
				hands.move(finger, at[finger])
			var trains := hands.trains.all.duplicate()
			var places := trains.map(hands.trains.cars)
			hands.trains.advance(1 / 30.0)
			var owners := {}
			most = maxi(most, trains.size())
			for i_train in trains.size():
				var train: Trains.Train = trains[i_train]
				train.goes = true
				for entry in train.track:
					# On a small ring of tight curves, a train can reach its own last piece.
					if owners.get(entry.x, train) != train or not hands.layout.pieces.has(entry.x):
						wrong += 1
					owners[entry.x] = train
				var before: Array = places[i_train]
				var cars := hands.trains.cars(train)
				rides += 1
				for car in 3:
					if before[car].origin.distance_to(cars[car].origin) > 0.07 or hands.layout.owner_of(Vector2i(cars[car].origin.floor())) == 0:
						wrong += 1
			var cells := 0
			for id in hands.layout.pieces:
				cells += Kinds.layers(hands.layout.pieces[id].kind, hands.layout.pieces[id].cell, hands.layout.pieces[id].turn).size()
			if cells != hands.layout._owners.size() or hands.layout._ends.size() != hands.layout.pieces.size() * 2:
				wrong += 1
	check.yes(rides > 100000 and most == Trains.MOST, "up to %d trains made %d steps" % [most, rides])
	check.same(wrong, 0, "no overlap, no jump, no piece with two trains and none taken from under one")

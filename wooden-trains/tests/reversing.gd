extends SceneTree

## Trains that someone sends the other way.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Saved := preload("res://saved.gd")
const Trains := preload("res://trains.gd")
const Traffic := preload("res://tests/traffic.gd")
const STEP := 1 / 60.0
## A closed line over a bridge, and through a switch and a cross.
const RING := [["curve", 14, 0, 0], ["curve", 15, 7, 1], ["curve", 1, 8, 2], ["curve", 0, 1, 3],
	["straight", 0, 2, 1], ["straight", 0, 3, 1], ["straight", 0, 4, 1], ["straight", 0, 5, 1], ["straight", 0, 6, 1],
	["straight", 15, 2, 1], ["straight", 15, 3, 1], ["straight", 15, 4, 1], ["straight", 15, 5, 1], ["straight", 15, 6, 1],
	["straight", 2, 0, 0], ["straight", 3, 0, 0], ["bridge", 4, 0, 0], ["switch_right", 9, 0, 0], ["straight", 11, 0, 0], ["straight", 12, 0, 0], ["straight", 13, 0, 0],
	["straight", 2, 8, 0], ["straight", 3, 8, 0], ["straight", 4, 8, 0], ["straight", 5, 8, 0], ["cross", 6, 8, 0], ["straight", 7, 8, 0], ["straight", 8, 8, 0], ["straight", 9, 8, 0],
	["straight", 10, 8, 0], ["straight", 11, 8, 0], ["straight", 12, 8, 0], ["straight", 13, 8, 0]]

var check := preload("res://tests/check.gd").new()
var jumps := 0

func _init() -> void:
	_driving()
	_standing()
	_twice()
	_at_an_end_stop()
	_blocked()
	_into_another()
	_everywhere()
	_beside_a_loose_train()
	check.finish(self, "Reversing")

func _line(length: int) -> Hands:
	var hands := Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return hands

func _place(hands: Hands, at: Vector2, goes := false) -> Trains.Train:
	var train := hands.trains.landing(at)
	train.color = hands.next_color()
	train.goes = goes
	hands.trains.add(train)
	return train

## Drives on, and counts the cars that move further in one step than a train can.
func _drive(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		var before := hands.trains.all.map(hands.trains.cars)
		var trains := hands.trains.all.duplicate()
		hands.trains.advance(STEP)
		for t in trains.size():
			if trains[t] in hands.trains.all:
				var cars := hands.trains.cars(trains[t])
				for c in cars.size():
					jumps += int(cars[c].origin.distance_to(before[t][c].origin) > 2 * STEP + 0.001 or absf(cars[c].x.angle_to(before[t][c].x)) > 0.1)

func _x(hands: Hands, train: Trains.Train) -> float:
	return hands.trains.cars(train)[0].origin.x

func _driving() -> void:
	var hands := _line(30)
	var train := _place(hands, Vector2(10, 0.5), true)
	_drive(hands, 2)
	var from := _x(hands, train)
	hands.trains.reverse(train)
	check.same([train.heads(), train.way], [-1, 1], "a driving train is told to go back, and brakes first")
	_drive(hands, 0.6)
	var furthest := _x(hands, train)
	check.yes(furthest > from + 0.3 and furthest < from + 0.6, "within half a cell, found %.2f" % (furthest - from))
	_drive(hands, 2)
	check.yes(_x(hands, train) < from - 1.5 and train.goes, "then it goes back")
	check.yes(hands.trains.cars(train)[0].x.x > 0.99, "with the engine behind, for no car turns around")
	hands.trains.reverse(train)
	_drive(hands, 3)
	check.same([train.way, train.goes, jumps], [1, true, 0], "and the next time forward again, without a jump")

func _standing() -> void:
	var hands := _line(30)
	var train := _place(hands, Vector2(15, 0.5))
	var before := hands.trains.cars(train)
	hands.trains.reverse(train)
	check.same(train.heads(), -1, "a train that stands is set the other way")
	_drive(hands, 3)
	check.same([hands.trains.cars(train), train.goes], [before, false], "and still stands")
	train.goes = true
	_drive(hands, 2)
	check.yes(_x(hands, train) < before[0].origin.x - 2, "a tap starts it in the new direction")
	train.goes = false
	hands.trains.reverse(train)
	_drive(hands, 2)
	check.same([train.speed, train.way], [0.0, 1], "one that is braking turns too, and stays there")
	hands.trains.reverse(train)
	var again := Saved.from_text(Saved.to_text(hands))
	check.same(again.trains.all[0].way, -1, "a saved table keeps the direction")
	train.goes = true
	_drive(hands, 1)
	hands.trains.reverse(train)
	again = Saved.from_text(Saved.to_text(hands))
	check.same([train.way, again.trains.all[0].way], [-1, 1], "also that of a train that still brakes")
	hands.trains.free_piece(train.track[0].x)
	check.same([train.way, train.turns, hands.trains.loose.size()], [1, false, 1], "and so does one that loses its track meanwhile")

func _twice() -> void:
	var hands := _line(30)
	var train := _place(hands, Vector2(10, 0.5), true)
	_drive(hands, 1)
	hands.trains.reverse(train)
	_drive(hands, 0.2)
	hands.trains.reverse(train)
	var from := _x(hands, train)
	_drive(hands, 2)
	check.yes(train.way == 1 and _x(hands, train) > from + 3, "a second tap while it brakes sends it on")

func _at_an_end_stop() -> void:
	for stops_first in [false, true]:
		var hands := _line(12)
		hands.layout.put("end_stop", Vector2i(12, 0), 0)
		var train := _place(hands, Vector2(8, 0.5), true)
		while train.waits <= 0:
			_drive(hands, STEP)
		var at_end := _x(hands, train)
		_drive(hands, 0.3)
		train.goes = not stops_first
		hands.trains.reverse(train)
		_drive(hands, 0.4)
		check.same([train.way, _x(hands, train) < at_end - 0.1], [-1, not stops_first], "at an end stop a train goes back at once, unless it is stopped")
		_drive(hands, 2)
		check.same([train.way, _x(hands, train) < at_end - 1], [-1, not stops_first], "and does not turn by itself after that")
		if stops_first:
			hands.trains.reverse(train)
			train.goes = true
			_drive(hands, 0.5)
			check.yes(absf(_x(hands, train) - at_end) < 0.001 and train.waits > 0, "sent into the stop again, it bumps and stays on the track")

func _blocked() -> void:
	var hands := _line(20)
	var train := _place(hands, Vector2(3, 0.5), true)
	_place(hands, Vector2(12, 0.5))
	while train.waits <= 0:
		_drive(hands, STEP)
	check.yes(train.waits > 1.9, "a train waits for another one")
	hands.trains.reverse(train)
	var from := _x(hands, train)
	_drive(hands, 1)
	check.yes(train.way == -1 and _x(hands, train) < from - 1, "a tap sends it back at once")

func _into_another() -> void:
	for crashes in [false, true]:
		var hands := _line(30)
		hands.trains.let_crash(crashes)
		var last := _place(hands, Vector2(6, 0.5))
		var train := _place(hands, Vector2(12, 0.5), true)
		_drive(hands, 1)
		hands.trains.reverse(train)
		var overlaps := 0
		for i in 300:
			_drive(hands, STEP)
			if hands.trains.all.size() == 2:
				overlaps += int(Traffic._touch(hands.trains.cars(last), hands.trains.cars(train)))
		check.same([hands.trains.loose.size(), overlaps], [2 if crashes else 0, 0], "wagons that are pushed into another train %s" % ("crash" if crashes else "stop before it"))

## A train is sent back again and again on its way around the ring, so also between two pieces of every kind.
func _everywhere() -> void:
	jumps = 0
	for crashes in [false, true]:
		var hands := Hands.new()
		for piece in RING:
			check.yes(hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3]) > 0, "a %s fits" % piece[0])
		hands.trains.let_crash(crashes)
		var train := _place(hands, Vector2(3, 8.5), true)
		var seen := {}
		var off := 0
		var lost := 0
		for turn in 700:
			# It goes further forward than back.
			_drive(hands, 0.8 if turn % 2 else 1.1)
			var heads := train.heads()
			hands.trains.reverse(train)
			for i in 40:
				_drive(hands, STEP)
				for entry in train.track:
					seen[hands.layout.pieces[entry.x].kind] = true
					lost += int(hands.layout.busy.get(entry.x) != train)
				off += int(not hands.trains.is_on_track(train))
			check.same(train.way, -heads, "it goes the other way after turn %d" % turn)
		check.same([jumps, off, lost, train.track.size() <= 5], [0, 0, 0, true], "no car jumps, leaves the track or loses its piece")
		check.yes(["bridge", "switch_right", "cross", "curve"].all(func(kind): return seen.has(kind)), "on a bridge, a switch, a cross and curves")

func _beside_a_loose_train() -> void:
	var hands := Hands.new()
	var curve := hands.layout.put("curve", Vector2i(15, 3), 1)
	hands.layout.put("straight", Vector2i(13, 4), 0)
	var lies := _place(hands, Vector2(15.5, 3))
	hands.trains.free_piece(curve)
	hands.layout.take(curve)
	for y in range(-1, 3):
		hands.layout.put("straight", Vector2i(15, y), 3)
	check.same(hands.trains.loose, [lies] as Array[Trains.Train], "a train lies where the curve was")
	var train := _place(hands, Vector2(15.5, 0.5), true)
	var overlaps := 0
	var bumps := 0
	for i in 60 * 20:
		var waited := train.waits > 0
		_drive(hands, STEP)
		bumps += int(train.waits > 0 and not waited)
		overlaps += int(Traffic._touch(hands.trains.cars(lies), hands.trains.cars(train)))
	check.yes(bumps >= 4, "another one comes to the end of the track there")
	check.same(overlaps, 0, "and does not touch it")

extends SceneTree

## The castle as a piece of track: the way over it, what a finger takes, how it joins, and how trains wait for each other there.

const Castle := preload("res://castle.gd")
const Climb := preload("res://climb.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
const Trains := preload("res://trains.gd")
const STEP := 1 / 60.0
## From the floor to the eye.
const TO_EYE := Vector3(0, 0.766044, 0.642788)

var check := preload("res://tests/check.gd").new()
var mesh: TriangleMesh

func _init() -> void:
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	mesh = Castle.piece().generate_triangle_mesh()
	for name in ["way", "rides", "is_seen", "touch", "touch_cars", "hidden_behind", "joins", "waits", "lifted", "put_over_a_wreck", "moved_by_a_tower", "saved"]:
		if OS.get_cmdline_user_args().is_empty() or name in OS.get_cmdline_user_args():
			call("_" + name)
	check.finish(self, "Castle")

## A castle whose ends are joined. `beside` is a piece right behind its climb.
static func loop(hands: Hands, right := 10, beside := "") -> int:
	var id: int = hands.layout.put("castle", Vector2i(4, 9), 0)
	if beside:
		hands.layout.put(beside, Vector2i(10, 9), 0)
	for x in range(10, right):
		hands.layout.put("straight", Vector2i(x, 9), 0)
	hands.layout.put("curve", Vector2i(right, 9), 0)
	hands.layout.put("straight", Vector2i(right + 1, 11), 1)
	hands.layout.put("curve", Vector2i(right + 1, 12), 1)
	for x in range(4, right):
		hands.layout.put("straight", Vector2i(x, 13), 0)
	hands.layout.put("curve", Vector2i(3, 13), 2)
	hands.layout.put("straight", Vector2i(2, 11), 1)
	hands.layout.put("curve", Vector2i(2, 10), 3)
	return id

static func flat_train(wagons: int, pace := 2) -> Trains.Train:
	var train := Trains.Train.new()
	train.wagons = wagons
	train.kinds.assign(range(wagons).map(func(_i): return Stock.FLAT))
	train.pace = pace
	return train

static func place(hands: Hands, at: Vector2, wagons: int, pace := 2) -> Trains.Train:
	var train: Trains.Train = hands.trains.landing(at, flat_train(wagons, pace))
	train.color = hands.trains.all.size()
	hands.trains.add(train)
	train.goes = true
	return train

## On the castle, with its front so far from the first end.
static func on_castle(hands: Hands, id: int, at: float, wagons: int) -> Trains.Train:
	var train := flat_train(wagons)
	train.track.assign([Vector2i(id, 1)])
	train.at = at
	train.color = hands.trains.all.size()
	hands.trains.add(train)
	return train

static func is_on(train: Trains.Train, id: int) -> bool:
	return train.track.any(func(entry): return entry.x == id)

func _way() -> void:
	var steepest := 0.0
	for i in 1857:
		steepest = maxf(steepest, absf(Climb.height(i * 0.01 + 0.01) - Climb.height(i * 0.01)) / 0.01)
	check.yes(steepest < 0.5, "the climb has no step and is no steeper than a bridge, found %.2f" % steepest)
	check.same([Climb.height(0), snappedf(Climb.height(11.8), 0.01), Climb.height(Climb.LENGTH)], [0.0, 1.6, 0.0], "it goes from the floor to 1.6 cells and back to the floor")
	var room := INF
	for i in range(0, 600):
		for j in range(1300, 1857):
			if Climb.spot(i * 0.01).origin.distance_to(Climb.spot(j * 0.01).origin) < 0.4:
				room = minf(room, Climb.height(j * 0.01) - Climb.height(i * 0.01))
	check.yes(room > 0.72, "where it crosses its own way in, there is more room than below a bridge, found %.2f" % room)

func _rides() -> void:
	for wagons in [0, 2, 5, 12]:
		for pace in [1, 2, 3]:
			for way in [1, -1]:
				var hands := Hands.new()
				var id := loop(hands)
				var train := place(hands, Vector2(8, 13.5), wagons, pace)
				train.way = way
				var top := 0.0
				var stood := 0
				var turned := 0
				var came := false
				var left := false
				for frame in 60 * 60:
					hands.trains.advance(STEP)
					turned += int(train.way != way)
					came = came or is_on(train, id)
					stood += int(came and train.speed < 0.9)
					top = maxf(top, hands.trains.heights(train)[0].x)
					if came and not is_on(train, id):
						left = true
						break
				check.same([left, top > 1.55, stood, turned], [true, true, 0, 0], "%d wagons drive over the castle at lever step %d, way %d, found a top of %.2f" % [wagons, pace, way, top])

## Whether the castle hides this place from the eye. It is from the middle of its first cell, before it is turned.
func _is_hidden(at: Vector3, turn: int) -> bool:
	return not mesh.intersect_ray(at, TO_EYE.rotated(Vector3.UP, turn * PI / 2)).is_empty()

## On its way in it drives below the bridge, as through a tunnel. The climb begins after that.
func _is_seen() -> void:
	for turn in 4:
		var longest := 0.0
		var hidden := 0.0
		for i in range(370, 1858, 5):
			var along := i * 0.01
			var on := Climb.spot(along).origin
			hidden = hidden + 0.05 if _is_hidden(Vector3(on.x, Climb.height(along) + 0.5, on.y), turn) else 0.0
			longest = maxf(longest, hidden)
		check.yes(longest < Trains.CAR, "turned %d times, no car on the climb is hidden for its whole length, found %.2f" % [turn, longest])

## The castle in cell (5, 9), and what a finger takes at many places around it, by what is drawn there.
func _touch() -> void:
	for turn in 4:
		var hands := Hands.new()
		var id: int = hands.layout.put("castle", Vector2i(5, 9), turn)
		var wrong := []
		var on_castle := 0
		var beside := 0
		for x in range(-20, 120):
			for y in range(0, 190):
				var at := Vector2(x, y) * 0.1
				var is_drawn := [Vector2.ZERO, Vector2(0.08, 0), Vector2(-0.08, 0), Vector2(0, 0.08), Vector2(0, -0.08)].map(func(aside):
					var from_first: Vector2 = (at + aside - Vector2(5.5, 9.5)).rotated(-turn * PI / 2)
					return _is_hidden(Vector3(from_first.x, 0.001, from_first.y), turn))
				if true not in is_drawn and hands.layout.owner_of(Vector2i(at.floor())) != id:
					beside += 1
					if hands.layout.piece_at(at) != 0 and hands.layout.castle_over(at) > 2.9:
						wrong.append(at)
				elif false not in is_drawn:
					on_castle += 1
					if hands.layout.piece_at(at) != id:
						wrong.append(at)
		check.yes(on_castle > 1500 and beside > 5000, "many places are on the castle and beside it, found %d and %d" % [on_castle, beside])
		check.same(wrong.size(), 0, "turned %d times, a finger on the castle takes the castle, wrong at %s" % [turn, wrong.slice(0, 8)])

func _touch_cars() -> void:
	for turn in 4:
		var hands := Hands.new()
		var id: int = hands.layout.put("castle", Vector2i(5, 9), turn)
		var missed := []
		var tried := 0
		for i in range(10, 180, 2):
			var train := on_castle(hands, id, i * 0.1, 0)
			var ups := hands.trains.heights(train)[0]
			var up := (ups.x + ups.y) / 2
			var car := hands.trains.cars(train)[0]
			var is_seen := [Vector2.ZERO, Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.12), Vector2(0, -0.12)].all(func(aside):
				var from_first: Vector2 = (car * aside - Vector2(5.5, 9.5)).rotated(-turn * PI / 2)
				return not _is_hidden(Vector3(from_first.x, up + 0.33, from_first.y), turn))
			# A finger points at the middle of the car, as main.gd gives it.
			if is_seen:
				tried += 1
				if hands.trains.train_at(car.origin - Layout.lean * up) != train:
					missed.append(i * 0.1)
			hands.trains.remove(train)
		check.yes(tried > 55, "most cars are seen, found %d" % tried)
		check.same(missed, [], "turned %d times, a finger on a car on the climb takes its train" % turn)

## Track right behind the mountain, whose trains nobody sees.
func _hidden_behind() -> void:
	var hands := Hands.new()
	var id: int = hands.layout.put("castle", Vector2i(5, 9), 0)
	for x in range(0, 15):
		hands.layout.put("straight", Vector2i(x, 4), 0)
		hands.layout.put("straight", Vector2i(x, 11), 0)
	var behind := place(hands, Vector2(2, 4.5), 2)
	behind.way = 1 if hands.trains.cars(behind)[0].x.x > 0 else -1
	for frame in 60 * 10:
		if hands.trains.cars(behind)[1].origin.x < 7.5:
			hands.trains.advance(STEP)
	behind.goes = false
	var before := place(hands, Vector2(8, 11.5), 2)
	var car := hands.trains.cars(behind)[1].origin
	check.same([car.y, snappedf(car.x, 0.1)], [4.5, 7.5], "a train stands behind the mountain")
	check.same([hands.trains.train_at(car), hands.layout.piece_at(car - Layout.lean * 0.33)], [null, id], "a finger on the mountain takes the castle and not the train that it hides")
	check.same(hands.trains.train_at(hands.trains.cars(before)[1].origin), before, "one that stands before it is taken")

func _joins() -> void:
	# The end of the line is at (2, 9.5), and the middle of a castle that joins it at (4.5, 7.5).
	for at in [Vector2(4.5, 7.5), Vector2(4.5, 6.5), Vector2(4.5, 5.5), Vector2(5.5, 7.5), Vector2(6, 7), Vector2(3.5, 8.5)]:
		var hands := Hands.new()
		for x in range(-3, 2):
			hands.layout.put("straight", Vector2i(x, 9), 0)
		hands.bring(1, "castle", Vector2(-20, -20))
		hands.move(1, at)
		check.same(hands.landing(1), {"kind": "castle", "cell": Vector2i(2, 9), "turn": 0}, "a castle from the drawer at %s joins the end of a line" % at)
		hands.up(1, at)
		check.same(hands.layout.next(Vector3i(4, 19, 0)) != Vector2i.ZERO, true, "and lies there")

func _waits() -> void:
	for wagons in [[0, 0], [2, 2], [0, 0, 0]]:
		for pace in [1, 2]:
			var hands := Hands.new()
			var id := loop(hands)
			var trains: Array = range(wagons.size()).map(func(i): return place(hands, Vector2(4.6 + 2.4 * i if wagons.size() > 2 else 5.0 + 4 * i, 13.5), wagons[i], pace))
			var turned := 0
			var stands: Array = trains.map(func(_train): return 0.0)
			var longest := 0.0
			var overlaps := 0
			var both := 0
			var climbs := 0
			var was: Array = trains.map(func(_train): return false)
			for frame in 60 * 600:
				hands.trains.advance(STEP)
				var on: Array = trains.map(is_on.bind(id))
				both += int(on.count(true) > 1)
				overlaps += hands.trains._touching().size()
				for i in trains.size():
					turned += int(trains[i].way != 1)
					stands[i] = stands[i] + STEP if trains[i].speed == 0 else 0.0
					longest = maxf(longest, stands[i])
					climbs += int(was[i] and not on[i])
				was = on
			check.same([turned, both, overlaps], [0, 0, 0], "%s wagons at step %d: for ten minutes nobody turns back, one at a time is on the castle, and no cars touch" % [wagons, pace])
			check.yes(longest > 1 and longest < (9 if pace == 2 else 18), "nobody waits long for the castle, found %.1f s" % longest)
			check.yes(climbs > (40 if pace == 2 else 20), "and all go on, found %d times over the castle" % climbs)

func _things(hands: Hands, kind: String) -> int:
	return (hands.trains.all + hands.trains.loose).map(func(train): return train.loads.size()).reduce(func(sum, more): return sum + more, 0) + hands.layout.pieces.values().filter(func(piece): return piece.kind == kind).size()

func _lifted() -> void:
	for turn in 4:
		for at in [6.0, 11.0, 16.0]:
			var hands := Hands.new()
			var id: int = hands.layout.put("castle", Vector2i(5, 9), turn)
			var train := on_castle(hands, id, at, 3)
			check.yes(hands.trains.put_on(train, Vector2i(1, 0), {"kind": "sheep"}), "a sheep stands on a wagon")
			var finger := Vector2(5, 9) + Kinds.middle("castle", turn) - Layout.lean * 2
			hands.down(1, finger, finger + Layout.lean * 0.33, false)
			hands.hold(1, finger)
			check.same([hands.held.has(1), hands.trains.all.size(), hands.trains.loose, train.tumbles > 0], [true, 0, [train] as Array[Trains.Train], true], "a castle that is lifted throws its train off")
			hands.up(1, finger)
			id = hands.layout.find("castle")
			check.same([hands.layout.pieces[id].cell, hands.layout.pieces[id].turn], [Vector2i(5, 9), turn], "it stands at its place again")
			for frame in 120:
				hands.trains.advance(STEP)
			var below := hands.layout.cells_of(id).filter(func(cell): return hands.trains.cars(train).any(func(car): return Vector2i(car.origin.floor()) == cell))
			check.same([below, hands.trains.heights(train).max(), _things(hands, "sheep")], [[] as Array[Vector2i], Vector2.ZERO, 1], "no car is inside the mountain, and the sheep is there once")

## Cars that lie where a castle is put would be hidden in the mountain.
func _put_over_a_wreck() -> void:
	var hands := Hands.new()
	for x in range(5, 10):
		hands.layout.put("straight", Vector2i(x, 7), 0)
	var train := place(hands, Vector2(7.5, 7.5), 2)
	for id in hands.layout.pieces.keys():
		hands.trains.free_piece(id)
		hands.layout.take(id)
	check.same(hands.trains.loose, [train] as Array[Trains.Train], "a train lies on the floor")
	hands.bring(1, "castle", Vector2(-20, -20))
	hands.up(1, Vector2(7.5, 7.5))
	var id := hands.layout.find("castle")
	hands.trains.advance(STEP)
	var below := hands.layout.cells_of(id).filter(func(cell): return hands.trains.cars(train).any(func(car): return Vector2i(car.origin.floor()) == cell))
	check.same([hands.trains.loose, below], [[train] as Array[Trains.Train], [] as Array[Vector2i]], "it jumps out from below the castle")

## The castle stays under the finger, wherever that took it.
func _moved_by_a_tower() -> void:
	var hands := Hands.new()
	hands.layout.put("castle", Vector2i(5, 9), 0)
	var tower := Vector2(7.5, 7.5) - Layout.lean * 2.4
	hands.down(1, tower, tower + Layout.lean * 0.33, false)
	hands.hold(1, tower)
	hands.move(1, tower + Vector2(0.9, 0))
	check.same(hands.landing(1).cell, Vector2i(6, 9), "a castle that is taken by a tower goes as far as the finger")
	hands.move(1, tower + Vector2(-3.1, 2))
	check.same(hands.landing(1).cell, Vector2i(2, 11), "on and on")

func _saved() -> void:
	var hands := Hands.new()
	var id := loop(hands)
	on_castle(hands, id, 12.5, 3)
	var back: Hands = Saved.from_text(Saved.to_text(hands))
	var train := back.trains.all[0]
	check.same([back.layout.pieces.size(), back.layout.pieces[train.track[0].x].kind, snappedf(train.at, 0.01), snappedf(back.trains.heights(train)[0].x, 0.1)], [hands.layout.pieces.size(), "castle", 12.5, 1.6], "a train at the top is there after a restart")

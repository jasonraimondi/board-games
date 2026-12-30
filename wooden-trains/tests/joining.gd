extends SceneTree

## How often a person who wants to join two tracks succeeds: the end of one line lies at every place within six cells of the end of
## another and points every way. A smooth curve with some unrest stands for the finger. It knows nothing of the pieces.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Trains := preload("res://trains.gd")
const AROUND := 6
## The end of the first line. It points east.
const FIRST := Vector3i(0, 1, 0)
const TURNS: Array[float] = [1.5, 2.0, 3.0]
const STEP := 1 / 60.0

var check := preload("res://tests/check.gd").new()
var line := 10
## By what was tried, how often it worked and how often it was tried.
var counts := {}
var rides := 0
var stuck := 0
var jumps := 0

func _init() -> void:
	seed(17)
	for length in [10, 3]:
		line = length
		_draw_all(true)
		_draw_all(false)
	_drop_near()
	_drop_between()
	for what in counts:
		print("%s: %d of %d, %.1f%%" % [what, counts[what][0], counts[what][1], 100.0 * counts[what][0] / counts[what][1]])
	for what in counts:
		if "within 1.5" in what:
			check.yes(counts[what][1] >= 100 and counts[what][0] >= counts[what][1] * (0.85 if "detour" in what else 0.95), "%s works" % what)
	print("%d trains drove through a new join" % rides)
	check.same([rides > 500, stuck, jumps], [true, 0, 0], "a train drives through every new join, without a jump")
	_beside_a_track()
	_track_in_use()
	check.finish(self, "Joining")

func _note(what: String, worked: bool) -> void:
	if not counts.has(what):
		counts[what] = [0, 0]
	counts[what][0] += int(worked)
	counts[what][1] += 1

## Lays straights that end with this joint. Returns false if other track is in the way.
func _line(layout: Layout, end: Vector3i) -> bool:
	for i in line:
		var cell := Kinds.cell_ahead(Kinds.opposite(end)) - Kinds.STEPS[end.z] * i
		if not layout.put("straight", cell, end.z):
			return false
	return true

func _far_end(end: Vector3i) -> Vector3i:
	var step := Kinds.STEPS[end.z] * line * 2
	return Kinds.opposite(Vector3i(end.x - step.x, end.y - step.y, end.z))

func _others() -> Array:
	var found := []
	for heading in 4:
		for x in range(-AROUND, AROUND + 1):
			for y in range(-AROUND, AROUND + 1):
				found.append(Vector3i(x * 2, y * 2 + 1, heading) if heading % 2 == 0 else Vector3i(x * 2 + 1, y * 2, heading))
	return found

## Returns null if the ends already meet or one of them is blocked.
func _table(second: Vector3i, with_first: bool) -> Hands:
	var hands := Hands.new()
	if second == Kinds.opposite(FIRST) or with_first and not _line(hands.layout, FIRST) or not _line(hands.layout, second):
		return null
	if not hands.layout.is_free(Kinds.cell_ahead(FIRST)) or not hands.layout.is_free(Kinds.cell_ahead(second)):
		return null
	return hands

func _draw_all(with_first: bool) -> void:
	for second in _others():
		var hands := _table(second, with_first)
		if not hands:
			continue
		var way := _way(hands.layout, Kinds.place_of(FIRST), 0.0, Kinds.place_of(second), second.z * PI / 2 + PI)
		if way.is_empty() or not with_first and hands.layout.loose_ends().any(func(end): return Kinds.place_of(end).distance_to(way[0]) < Feel.REACH_END + 1):
			continue
		for lift in [0.0, 0.5, 1.0, 1.45, 2.0, 3.0]:
			hands = _table(second, with_first)
			_follow(hands, way, lift)
			var joined := _leads(hands.layout, second, _far_end(FIRST)) if with_first else hands.layout.next(second) != Vector2i.ZERO
			var what := "%s, lines of %d, lifted %s" % ["From end to end" if with_first else "From the floor to an end", line, "within 1.5 cells" if lift < 1.5 else "at %d cells" % lift]
			_note(what, joined)
			var laid := -line * (2.0 if with_first else 1.0)
			for id in hands.layout.pieces:
				laid += hands.layout.length(id)
			_note(what + ", no detour", joined and laid < way.size() * 0.13 + 1.5)
			if lift == 1.0 and joined and with_first:
				_ride(hands, second)

## Whether a train that leaves one line through its end comes to this far end of another.
func _leads(layout: Layout, from: Vector3i, to: Vector3i) -> bool:
	var joint := from
	for i in 100:
		var entry := layout.next(joint)
		if entry == Vector2i.ZERO:
			break
		joint = layout.ends(entry.x)[1 if entry.y > 0 else 0]
	return joint == to

func _ride(hands: Hands, second: Vector3i) -> void:
	var start := Kinds.place_of(_far_end(FIRST)) + Vector2(1.4, 0)
	hands.carry(1, start)
	hands.up(1, start)
	var train: Trains.Train = hands.trains.all[0]
	train.goes = true
	var goal := hands.layout.owner_of(Kinds.cell_ahead(Kinds.opposite(_far_end(second))))
	var last := hands.trains.cars(train)
	for i in 3600:
		hands.trains.advance(STEP)
		var cars := hands.trains.cars(train)
		for car in 3:
			jumps += int(cars[car].origin.distance_to(last[car].origin) > 2 * STEP + 0.001)
		last = cars
		# A train that landed on the join may face the other way, and then its last car comes first.
		if goal in [train.track[0].x, train.track[-1].x]:
			rides += 1
			return
	stuck += 1

func _follow(hands: Hands, way: Array, lift: float) -> void:
	var waves := range(4).map(func(_i): return randfn(0, 0.15))
	var at := Vector2.ZERO
	for i in way.size():
		var part := float(i) / way.size()
		at = way[i] + Vector2(waves[0], waves[1]) * sin(part * TAU) + Vector2(waves[2], waves[3]) * sin(part * 2 * TAU)
		if i == 0:
			hands.down(1, at)
		else:
			hands.move(1, at)
		if (way.size() - 1 - i) * 0.1 <= lift:
			break
	hands.up(1, at)

func _drop(hands: Hands, kind: String, at: Vector2) -> void:
	hands.layout.put(kind, Vector2i(40, 40), randi_range(0, 3))
	hands.down(1, Vector2(40.5, 40.5))
	hands.hold(1, Vector2(40.5, 40.5))
	hands.move(1, at)
	hands.up(1, at)

func _drop_near() -> void:
	for kind in ["straight", "curve"]:
		for i in 1000:
			var hands := Hands.new()
			_line(hands.layout, FIRST)
			_drop(hands, kind, Kinds.place_of(FIRST) + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 1.5))
			_note("A held %s within 1.5 cells of an end" % kind, hands.layout.next(FIRST) != Vector2i.ZERO)

## The gaps that the held piece can be a part of.
func _drop_between() -> void:
	for gap in [["straight", Vector3i(2, 1, 2)], ["straight", Vector3i(4, 1, 2)], ["curve", Vector3i(3, 4, 3)], ["curve", Vector3i(3, -2, 1)]]:
		var middle := (Kinds.place_of(FIRST) + Kinds.place_of(gap[1])) / 2
		for i in 200:
			var at := middle + Vector2.from_angle(randf_range(0, TAU)) * randf_range(0, 1.5)
			if [FIRST, gap[1]].any(func(end): return at.distance_to(Kinds.place_of(end)) > 1.5):
				continue
			var hands := _table(gap[1], true)
			_drop(hands, gap[0], at)
			_note("A held %s within 1.5 cells of both ends of a gap" % gap[0], _leads(hands.layout, gap[1], _far_end(FIRST)))

## A line that runs along another one, either way, and stops at every half cell that is not near one of its ends.
func _beside_a_track() -> void:
	line = 12
	var joined := []
	var stops := 0
	for beside in [-3, -2, -1, 1, 2, 3]:
		for heading in [1, -1]:
			for stop in range(-8, 22):
				var hands := Hands.new()
				for x in line:
					hands.layout.put("straight", Vector2i(x, 0), 0)
				var from := Vector2(-9.5 if heading > 0 else 21.5, beside + 0.5)
				var to := Vector2(stop + 0.5, beside + 0.5)
				var ends := [Vector2(0, 0.5), Vector2(line, 0.5)]
				# In front of the end that it comes to, it may join from four cells on.
				var is_coming: bool = to.x < 0 and to.x > -Feel.REACH_CLOSE - 1 if heading > 0 else to.x > line and to.x < line + Feel.REACH_CLOSE + 1
				if is_coming or ends.any(func(end): return end.distance_to(to) <= Feel.REACH_JOIN) or (to.x - from.x) * heading < 3:
					continue
				stops += 1
				hands.down(1, from)
				hands.move(1, to)
				var offered: Array = hands.joins()
				hands.up(1, to)
				if offered or hands.layout.loose_ends().size() != 4:
					joined.append([beside, heading, stop])
	check.same([stops > 150, joined], [true, []], "a line beside another one joins nothing unless it stops near an end")

func _track_in_use() -> void:
	line = 6
	var second := Vector3i(8, 5, 2)
	for case in ["free", "a train", "a loose train", "another person"]:
		var hands := _table(second, true)
		var before: Array = hands.layout.pieces.keys().slice(0, line)
		if case in ["a train", "a loose train"]:
			hands.carry(2, Vector2(-1.5, 0.5))
			hands.up(2, Vector2(-1.5, 0.5))
		if case == "a loose train":
			hands.trains.free_piece(hands.trains.all[0].track[0].x)
		if case == "another person":
			hands.down(2, Vector2(-line, 0.5))
			hands.move(2, Vector2(-line - 3, 0.5))
		hands.down(1, Vector2(0.3, 0.5))
		hands.move(1, Vector2(2.4, 1.6))
		var plan: Dictionary = hands.strokes[1].plan()
		hands.up(1, Vector2(2.4, 1.6))
		var is_whole := before.all(func(id): return hands.layout.pieces.has(id))
		if case == "free":
			check.same([plan.is_empty(), is_whole], [false, false], "a line may take back some of its own pieces to join")
		else:
			check.yes(is_whole, "but not those that %s has" % case)

## The shortest smooth curve between two poses that touches no track, as points 0.1 cell apart, or nothing.
func _way(layout: Layout, from: Vector2, heading: float, to: Vector2, last_heading: float) -> Array:
	var best := []
	for radius in TURNS:
		for first in [-1, 1]:
			for last in [-1, 1]:
				var points := _curve(from, heading, to, last_heading, radius, first, last)
				if points and (best.is_empty() or points.size() < best.size()) and _is_clear(layout, points):
					best = points
	return best

## Neither through track nor past an end that is not meant, the start of the way included.
func _is_clear(layout: Layout, points: Array) -> bool:
	var passed := layout.loose_ends().map(Kinds.place_of).filter(func(end): return end.distance_to(points[0]) > 0.1 and end.distance_to(points[-1]) > 0.1)
	for i in range(3, points.size() - 3):
		var at: Vector2 = points[i]
		if not layout.is_free(Vector2i(at.floor())) or passed.any(func(end): return end.distance_to(at) < 1.5) or i > 30 and at.distance_to(points[0]) < 1.5:
			return false
	return true

## An arc, a straight and an arc.
func _curve(from: Vector2, heading: float, to: Vector2, last_heading: float, radius: float, first: int, last: int) -> Array:
	var side := func(angle: float, turn: int): return Vector2.from_angle(angle + turn * PI / 2) * radius
	var a: Vector2 = from + side.call(heading, first)
	var b: Vector2 = to + side.call(last_heading, last)
	var between := b - a
	var tilt := 0.0
	if first != last:
		if between.length() < 2 * radius:
			return []
		tilt = first * asin(2 * radius / between.length())
	var along := between.angle() + tilt
	var points := []
	_arc(points, a, heading, along, radius, first)
	var start: Vector2 = a - side.call(along, first)
	var end: Vector2 = b - side.call(along, last)
	for i in ceili(start.distance_to(end) / 0.1):
		points.append(start.move_toward(end, i * 0.1))
	_arc(points, b, along, last_heading, radius, last)
	points.append(to)
	return points

func _arc(points: Array, middle: Vector2, from: float, to: float, radius: float, turn: int) -> void:
	var angle := fposmod((to - from) * turn, TAU)
	if angle > TAU - 0.001:
		return
	for i in ceili(angle * radius / 0.1):
		points.append(middle + Vector2.from_angle(from + turn * (i * 0.1 / radius) - turn * PI / 2) * radius)

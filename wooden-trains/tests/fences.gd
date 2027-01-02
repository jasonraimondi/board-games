extends SceneTree

## Fences: their arms, joints and erasing, what goes through them, and their picture.

const Hands := preload("res://hands.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Kinds := preload("res://kinds.gd")
const Sizes := preload("res://sizes.gd")
const View := preload("res://view.gd")
const E := 1
const S := 2
const W := 4
const N := 8

var check := preload("res://tests/check.gd").new()
var view: View

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_erase()
	_old_fences_stay_apart()
	_layers()
	_ring()
	_joints()
	_two_fingers()
	_back()
	_obstacles()
	_roads_and_track()
	_lost()
	_buildings()
	_station()
	_drop_gate()
	_tap_gate()
	_lift_gate()
	_back_round_a_corner_on_track()
	_gate_on_a_road()
	_gate_at_the_end_of_a_road()
	_gate_on_track()
	_traffic()
	view = View.new()
	root.add_child(view)
	_picture()
	_rails_to_a_wall()
	_leaves()
	view.free()
	check.finish(self, "Fences")

## Each cell with its arms.
static func lay(hands: Hands, cells: Array) -> void:
	for it in cells:
		hands.layout.add_fence(Vector2i(it[0], it[1]), it[2])

## Round the cells (2, 2) to (7, 6).
static func ring(hands: Hands) -> void:
	lay(hands, [[2, 2, E | S], [3, 2, E | W], [4, 2, E | W], [5, 2, E | W], [6, 2, E | W], [7, 2, S | W], [7, 3, N | S], [7, 4, N | S], [7, 5, N | S],
		[7, 6, N | W], [6, 6, E | W], [5, 6, E | W], [4, 6, E | W], [3, 6, E | W], [2, 6, N | E], [2, 5, N | S], [2, 4, N | S], [2, 3, N | S]])

static func arms(hands: Hands, cells: Array) -> Array:
	return cells.map(func(cell): return hands.layout.fence_arms(Vector2i(cell[0], cell[1])))

## All fences and gates as they are in a file, but for their ids.
static func lying(hands: Hands) -> Array:
	var found := []
	for piece in JSON.parse_string(Saved.to_text(hands)).pieces:
		piece.erase("id")
		found.append(JSON.stringify(piece))
	found.sort()
	return found

## From the nearest arm of a fence or a shut gate to this place, or INF if none is in the cells around.
static func away(layout: RefCounted, at: Vector2) -> float:
	var nearest := INF
	for x in range(-1, 2):
		for y in range(-1, 2):
			var cell := Vector2i(at.floor()) + Vector2i(x, y)
			var toward: int = 0 if layout.is_gate_open(cell) else layout.fence_arms(cell)
			var left := cell.x + (0.0 if toward & W else 0.5)
			var right := cell.x + (1.0 if toward & E else 0.5)
			var top := cell.y + (0.0 if toward & N else 0.5)
			var bottom := cell.y + (1.0 if toward & S else 0.5)
			if toward:
				nearest = minf(nearest, minf(at.distance_to(Vector2(clampf(at.x, left, right), cell.y + 0.5)), at.distance_to(Vector2(cell.x + 0.5, clampf(at.y, top, bottom)))))
	return nearest

func _erase() -> void:
	var hands := Hands.new()
	ring(hands)
	lay(hands, [[7, 4, E], [8, 4, E | W], [9, 4, W]])
	check.same([hands.layout.pieces.size(), arms(hands, [[7, 4], [9, 4]])], [20, [N | S | E, W]], "a ring with a branch")
	var before := lying(hands)
	hands.erase(hands.layout.fence_at(Vector2i(8, 4)))
	check.same(arms(hands, [[7, 4], [8, 4], [9, 4]]), [N | S, 0, W], "a joint without its branch is a straight fence again, and the last arm stays")
	hands.take_back()
	check.same(lying(hands), before, "the arrow joins all as it was")
	hands.erase(hands.layout.fence_at(Vector2i(4, 2)))
	check.same(arms(hands, [[3, 2], [5, 2]]), [E | W, E | W], "neighbors in a row keep their length")
	hands.take_back()
	check.same(lying(hands), before, "and the row is whole again")
	hands.erase(hands.layout.fence_at(Vector2i(3, 2)))
	hands.erase(hands.layout.fence_at(Vector2i(2, 2)))
	check.same(arms(hands, [[2, 2], [2, 3]]), [0, N | S], "a corner goes")
	hands.take_back()
	check.same(arms(hands, [[2, 2]]), [S], "and comes back as it was without its neighbor")
	hands.take_back()
	check.same(lying(hands), before, "two taps on the arrow bring both back")

func _old_fences_stay_apart() -> void:
	var hands := Hands.new()
	hands.layout.put("fence", Vector2i(5, 5), 0)
	hands.layout.put("fence", Vector2i(6, 5), 3)
	check.same(arms(hands, [[5, 5], [6, 5]]), [E | W, N | S], "two old fences at a right angle")
	var before := lying(hands)
	hands.erase(hands.layout.fence_at(Vector2i(5, 5)))
	hands.take_back()
	check.same(lying(hands), before, "are not joined by the arrow")

func _layers() -> void:
	var hands := Hands.new()
	lay(hands, [[2, 2, E | W], [4, 2, E], [6, 2, E | S]])
	var layout := hands.layout
	check.same([2, 4, 6].map(func(x): return [layout.fits("straight", Vector2i(x, 2), 0), layout.fits("straight", Vector2i(x, 2), 1), layout.fits("street", Vector2i(x, 2), 1)]),
		[[false, true, true], [false, false, false], [false, false, false]], "track and a road go across a straight fence, and not through an end or a corner")
	check.same([layout.takes_fence(Vector2i(2, 2), N), layout.fits("fence", Vector2i(2, 2), 1)], [true, false], "a fence can branch, but no second one lies in its cell")
	layout.put("straight", Vector2i(2, 2), 1)
	check.same([layout.takes_fence(Vector2i(2, 2), N), layout.pieces[layout.owner_of(Vector2i(2, 2))].kind, layout.pieces[layout.through_fence(Vector2i(2, 2))].kind], [false, "fence", "straight"], "nor does it where track goes through, and there the fence is the upper one")
	layout.put("water", Vector2i(8, 2), 0)
	check.same(layout.takes_fence(Vector2i(8, 2), E | W), false, "there is no fence on water")

## Draws a fence over these places.
static func draw(hands: Hands, points: Array, finger := 0) -> void:
	start(hands, points, finger)
	hands.up(finger, points.back())

static func start(hands: Hands, points: Array, finger := 0) -> void:
	hands.down(finger, points[0], Vector2(-99, -99), true, "fence")
	for point in points.slice(1):
		hands.move(finger, point)

const RING := [Vector2(2.5, 2.5), Vector2(7.5, 2.5), Vector2(7.5, 6.5), Vector2(2.5, 6.5), Vector2(2.5, 4.6)]

func _ring() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	check.same([hands.layout.pieces.size(), arms(hands, [[2, 2], [7, 2], [7, 6], [2, 6], [2, 3]])], [18, [3, 6, 12, 9, 10]], "a ring closes if the finger lifts two cells before its start")
	hands = Hands.new()
	draw(hands, RING.slice(0, 3) + [Vector2(4.5, 6.5)])
	check.same(arms(hands, [[2, 4], [4, 6], [2, 2]]), [0, E, E], "and stays open if it lifts far from there")
	for it in [[[Vector2(2.5, 2.5), Vector2(5.5, 2.5)], 4, "a short line"], [[Vector2(2.5, 2.5), Vector2(4.5, 2.5), Vector2(4.5, 3.5)], 4, "a hook"],
			[[Vector2(2.5, 2.5), Vector2(4.5, 2.5), Vector2(4.5, 4.5), Vector2(2.5, 4.5)], 8, "three sides of a square become a ring"]]:
		hands = Hands.new()
		draw(hands, it[0])
		check.same(hands.layout.pieces.size(), it[1], "%s has %d fences" % [it[2], it[1]])
	hands = Hands.new()
	hands.layout.put("tree", Vector2i(2, 3), 0)
	draw(hands, RING)
	check.same(arms(hands, [[2, 4], [2, 2]]), [S, E], "a ring does not close over a tree")
	hands = Hands.new()
	draw(hands, [Vector2(2.5, 2.5), Vector2(2.9, 2.5)])
	check.same(hands.layout.pieces, {}, "a finger that stays in its cell draws nothing")

func _joints() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	draw(hands, [Vector2(7.5, 4.5), Vector2(10.5, 4.5)], 1)
	check.same(arms(hands, [[7, 4], [8, 4], [10, 4]]), [11, 5, 4], "a branch makes a T joint")
	draw(hands, [Vector2(5.5, 1.5), Vector2(5.5, 4.5)], 1)
	check.same(arms(hands, [[5, 1], [5, 2], [5, 4]]), [2, 15, 8], "a line across makes a crossing")
	draw(hands, [Vector2(13.5, 4.5), Vector2(11.5, 4.5)], 1)
	check.same(arms(hands, [[10, 4], [11, 4]]), [5, 5], "a line that lifts right before an end joins it")
	draw(hands, [Vector2(14.5, 4.5), Vector2(16.5, 4.5)], 1)
	check.same(arms(hands, [[13, 4], [14, 4]]), [5, 5], "and so does one that starts right behind an end")
	draw(hands, [Vector2(16.5, 5.5), Vector2(13.5, 5.5)], 1)
	check.same(arms(hands, [[16, 5], [13, 5], [13, 4]]), [4, 1, 5], "but not one that only runs beside another")
	hands = Hands.new()
	for x in [7, 8]:
		draw(hands, [Vector2(x + 0.5, 1.5), Vector2(x + 0.5, 5.5)])
	draw(hands, [Vector2(4.5, 3.5), Vector2(7.5, 3.5)])
	check.same(arms(hands, [[7, 3], [8, 3]]), [14, 10], "a line that ends on a fence goes no further")
	hands = Hands.new()
	hands.layout.put("fence", Vector2i(5, 5), 0)
	hands.layout.put("fence", Vector2i(6, 5), 1)
	draw(hands, [Vector2(4.5, 5.5), Vector2(6.5, 5.5), Vector2(6.5, 6.5)])
	check.same(arms(hands, [[5, 5], [6, 5], [6, 6]]), [5, 14, 8], "a finger that draws over two old fences joins them")

func _two_fingers() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	start(hands, [Vector2(7.5, 4.5)], 1)
	start(hands, [Vector2(5.5, 1.5)], 2)
	for i in 12:
		hands.move(1, Vector2(7.5 + (i + 1) * 0.25, 4.5))
		hands.move(2, Vector2(5.5, 1.5 + (i + 1) * 0.25))
	hands.up(1, Vector2(10.5, 4.5))
	hands.up(2, Vector2(5.5, 4.5))
	check.same([hands.layout.pieces.size(), arms(hands, [[7, 4], [10, 4], [5, 1], [5, 2], [5, 4]])], [24, [11, 4, 2, 15, 8]], "two people draw at once")

func _back() -> void:
	var hands := Hands.new()
	draw(hands, [Vector2(2.5, 2.5), Vector2(7.5, 2.5), Vector2(4.5, 2.5)])
	check.same([hands.layout.pieces.size(), arms(hands, [[2, 2], [3, 2], [4, 2]])], [3, [1, 5, 4]], "a finger that goes back takes up what it drew")
	hands = Hands.new()
	draw(hands, RING)
	var before := lying(hands)
	draw(hands, [Vector2(5.5, 4.5), Vector2(5.5, 0.5), Vector2(5.5, 4.5)])
	check.same(lying(hands), before, "and leaves the fence that it crossed as it was")
	hands = Hands.new()
	hands.layout.put("house", Vector2i(4, 2), 0)
	draw(hands, [Vector2(2.5, 2.5), Vector2(8.5, 2.5), Vector2(2.5, 2.5)])
	check.same(hands.layout.pieces.size(), 1, "also over a house")

func _obstacles() -> void:
	for it in [["tree", 1], ["house", 2], ["pond", 2], ["windmill", 1], ["tight_curve", 1], ["end_stop", 1], ["crane", 3], ["wash", 3], ["chimes", 3]]:
		var hands := Hands.new()
		var thing := hands.layout.put(it[0], Vector2i(4, 2), 0)
		var right := 0
		for cell in hands.layout.cells_of(thing):
			right = maxi(right, cell.x)
		draw(hands, [Vector2(2.5, 2.5), Vector2(8.5, 2.5)])
		check.same([arms(hands, [[3, 2], [4, 2], [right, 2], [right + 1, 2], [8, 2]]), right], [[5, 0, 0, 5, 4], 3 + it[1]], "a fence stops before a %s and goes on behind it, and both ends point at it" % it[0])
	var hands := Hands.new()
	for y in 5:
		hands.layout.put("water", Vector2i(4, y), 0)
	draw(hands, [Vector2(4.5, 2.5), Vector2(6.5, 2.5)])
	check.same(arms(hands, [[4, 2], [5, 2], [6, 2]]), [0, 5, 4], "one that starts on water begins beside it")
	hands = Hands.new()
	hands.layout.put("gate", Vector2i(4, 2), 1)
	draw(hands, [Vector2(4.5, 4.5), Vector2(4.5, 0.5)])
	check.same([arms(hands, [[4, 3], [4, 2], [4, 1]]), hands.layout.pieces.size()], [[10, 10, 10], 5], "it goes through a gate that lies along it")
	draw(hands, [Vector2(2.5, 2.5), Vector2(6.5, 2.5)])
	check.same([arms(hands, [[3, 2], [4, 2], [5, 2]]), hands.layout.pieces.size()], [[5, 10, 5], 9], "and stops before one that lies across")

func _roads_and_track() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	_pave(hands, [Vector2(5.5, 0.5), Vector2(5.5, 8.5)])
	_rail(hands, 5)
	var wanted := [["street", "straight"], 5, 5, 10, 10]
	check.same(_through(hands), wanted, "a road and track go through a fence")
	hands = Hands.new()
	_pave(hands, [Vector2(5.5, 0.5), Vector2(5.5, 8.5)])
	_rail(hands, 5)
	draw(hands, RING)
	check.same(_through(hands), wanted, "and a fence goes through a road and track")
	draw_track(hands, [Vector2(4.5, 0.5), Vector2(4.5, 4.4)])
	check.same(hands.layout.pieces[hands.layout.through_fence(Vector2i(4, 2))].kind, "straight", "a finger draws track through it")
	hands.erase(hands.layout.owner_of(Vector2i(5, 2)))
	check.same([hands.layout.fence_at(Vector2i(5, 2)), hands.layout.street_at(Vector2i(5, 2)) > 0], [0, true], "an eraser takes the fence before the road")
	hands.take_back()
	hands.erase(hands.layout.street_at(Vector2i(5, 2)))
	check.same([hands.layout.through_fence(Vector2i(5, 2)), hands.layout.fence_arms(Vector2i(5, 2))], [0, 5], "without the road, the fence is whole again")
	hands = Hands.new()
	draw(hands, RING)
	_pave(hands, [Vector2(2.5, 0.5), Vector2(2.5, 4.5)])
	check.same([hands.layout.street_at(Vector2i(2, 1)) > 0, hands.layout.street_at(Vector2i(2, 2))], [true, 0], "a road stops before a corner")
	for count in [8, 9]:
		hands = Hands.new()
		for x in count:
			for y in range(1, 4):
				hands.layout.put("straight", Vector2i(4 + x, y), 1)
		draw(hands, [Vector2(2.5, 2.5), Vector2(15.5, 2.5)])
		check.same([hands.layout.fence_arms(Vector2i(11, 2)), hands.layout.fence_arms(Vector2i(12, 2))], [5, 5 if count == 8 else 0], "a fence goes over eight tracks side by side and not over nine, here %d" % count)
	hands = Hands.new()
	hands.layout.put("long_bridge", Vector2i(3, 2), 1)
	var deck: Array = hands.layout.cells_of(hands.layout.pieces.keys()[0]).filter(func(cell): return hands.layout.fits("fence", cell, 0))
	check.yes(not deck.is_empty(), "there is room below a bridge")
	draw(hands, [Vector2(deck[0]) + Vector2(-1.5, 0.5), Vector2(deck[0]) + Vector2(2.5, 0.5)])
	check.same([hands.layout.fence_arms(deck[0]), hands.layout.through_fence(deck[0])], [5, 0], "a fence goes below a bridge, without a gate")

static func draw_track(hands: Hands, points: Array) -> void:
	hands.down(6, points[0])
	for point in points.slice(1):
		hands.move(6, point)
	hands.up(6, points.back())

static func _pave(hands: Hands, points: Array) -> void:
	hands.down(5, points[0], Vector2(-99, -99), true, "road")
	for point in points.slice(1):
		hands.move(5, point)
	hands.up(5, points.back())

static func _rail(hands: Hands, y: int) -> void:
	for x in 11:
		hands.layout.put("straight", Vector2i(x, y), 0)

func _through(hands: Hands) -> Array:
	var layout := hands.layout
	var found := []
	for cell in [[5, 2], [5, 6], [2, 5], [7, 5]]:
		var id := layout.through_fence(Vector2i(cell[0], cell[1]))
		var kind: String = layout.pieces[id].kind if id else ""
		if kind not in found:
			found.append(kind)
	return [found] + arms(hands, [[5, 2], [5, 6], [2, 5], [7, 5]])

func _lost() -> void:
	var hands := Hands.new()
	start(hands, [Vector2(2.5, 2.5), Vector2(7.5, 2.5)])
	hands.erase(hands.layout.fence_at(Vector2i(4, 2)))
	hands.move(0, Vector2(2.5, 2.5))
	hands.up(0, Vector2(2.5, 2.5))
	check.same(arms(hands, [[2, 2], [3, 2], [4, 2]]), [1, 5, 5], "after someone erased a part of it, a finger that goes back draws over the gap")

## Lays a fence from the side of a building outward, one from each free cell beside it, and says how wide the gaps to its walls are.
func _gaps(kind: String, turn: int) -> Dictionary:
	var hands := Hands.new()
	var id := hands.layout.put(kind, Vector2i(5, 5), turn)
	var inside := hands.layout.cells_of(id)
	var found := {}
	for cell in inside:
		for heading in 4:
			var beside: Vector2i = cell + Kinds.STEPS[heading]
			if beside in inside:
				continue
			hands = Hands.new()
			hands.layout.put(kind, Vector2i(5, 5), turn)
			var at := Vector2(beside) + Vector2(0.5, 0.5)
			draw(hands, [at, at + Vector2(Kinds.STEPS[heading])])
			var back := (heading + 2) % 4
			if hands.layout.fence_arms(beside) == 1 << heading | 1 << back:
				var side := "long" if (heading + turn) % 2 else "end"
				found.get_or_add(side, []).append(snappedf(hands.layout.gap_to_wall(beside, back), 0.001))
	return found

func _buildings() -> void:
	for turn in 4:
		check.same(_gaps("house", turn), {"long": [0.17, 0.17, 0.17, 0.17], "end": [0.22, 0.22]}, "a fence joins a house at each side, turned %d" % turn)
		check.same(_gaps("barn", turn), {"long": [0.38, 0.38, 0.38, 0.38], "end": [0.24, 0.24, 0.24, 0.24]}, "and a barn, turned %d" % turn)
		check.same(_gaps("windmill", turn), {"long": [0.2, 0.2], "end": [0.2, 0.2]}, "and a windmill, turned %d" % turn)
		check.same(_gaps("station", turn), {"long": [0.07, 0.07, 0.07], "end": [0.04, 0.04]}, "and the platform of a station, but not its track, turned %d" % turn)
	for kind in ["tree", "crane", "shed", "wash", "chimes", "pond"]:
		check.same(_gaps(kind, 0), {}, "a %s has no wall for it" % kind)
	var hands := Hands.new()
	hands.layout.put("house", Vector2i(2, 1), 0)
	draw(hands, [Vector2(4.5, 1.5), Vector2(7.5, 1.5)])
	draw(hands, [Vector2(3.5, 1.5), Vector2(3.5, 4.5)])
	draw(hands, [Vector2(2.5, 4.5), Vector2(2.5, 2.5)])
	check.same(arms(hands, [[4, 1], [7, 1], [3, 2], [2, 2]]), [5, 4, 10, 10], "a line joins the house where it starts beside it or on it, and where it lifts before it")
	draw(hands, [Vector2(0.5, 0.5), Vector2(8.5, 0.5)])
	check.same(range(2, 4).map(func(x): return hands.layout.fence_arms(Vector2i(x, 0))), [5, 5], "and not where it only passes")

func _station() -> void:
	var hands := Hands.new()
	hands.layout.put("station", Vector2i(3, 3), 0)
	draw(hands, [Vector2(4.5, 5.5), Vector2(4.5, 0.5)])
	check.same(arms(hands, [[4, 4], [4, 3], [4, 2], [4, 1]]), [10, 0, 0, 10], "a fence goes on behind a station")

static func bring(hands: Hands, at: Vector2) -> Array:
	hands.bring(3, "gate", at)
	hands.up(3, at)
	return gates(hands)

static func gates(hands: Hands) -> Array:
	return hands.layout.pieces.values().filter(func(piece): return piece.kind == "gate").map(func(piece): return [piece.cell, piece.turn, piece.way])

func _drop_gate() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	draw(hands, [Vector2(7.5, 4.5), Vector2(10.5, 4.5)])
	var count := hands.layout.pieces.size()
	check.same([bring(hands, Vector2(2.9, 4.5)), hands.layout.pieces.size()], [[[Vector2i(2, 4), 1, 0]], count], "a gate that is dropped beside a fence goes into it and turns as it runs")
	check.same([arms(hands, [[2, 3], [2, 4], [2, 5]]), hands.layout.fence_at(Vector2i(2, 4)) > 0], [[10, 10, 10], true], "and the fence goes on at both sides")
	check.same(bring(hands, Vector2(8.5, 4.9))[1], [Vector2i(8, 4), 0, 0], "also right beside a T joint")
	check.same(arms(hands, [[7, 4], [9, 4]]), [11, 5], "which stays one")
	check.same(bring(hands, Vector2(10.6, 4.6))[2], [Vector2i(10, 4), 0, 0], "and into an end")
	count = hands.layout.pieces.size()
	var beside: Vector2i = bring(hands, Vector2(7.5, 2.5))[3][0]
	check.same([arms(hands, [[7, 2]]), beside != Vector2i(7, 2), hands.layout.pieces.size()], [[6], true, count + 1], "but not into a corner, where it lies beside")
	hands = Hands.new()
	draw(hands, RING)
	check.same(bring(hands, Vector2(2.9, 3.1)), [[Vector2i(2, 3), 1, 0]], "near a corner it takes the nearer of the two fences, also if it has to turn for it")
	_pave(hands, [Vector2(5.5, 0.5), Vector2(5.5, 8.5)])
	bring(hands, Vector2(5.5, 2.5))
	check.same(hands.layout.pieces[hands.layout.fence_at(Vector2i(5, 2))].kind, "fence", "where a road goes through there is a gate already")
	hands = Hands.new()
	check.same(bring(hands, Vector2(4.5, 4.5)), [[Vector2i(4, 4), 0, 0]], "on bare floor it stands alone")
	hands.layout.put("street", Vector2i(8, 4), 1)
	check.same(bring(hands, Vector2(8.5, 4.5))[1], [Vector2i(8, 4), 0, 0], "and it can stand on a road")

static func tap(hands: Hands, at: Vector2) -> void:
	hands.down(4, at, Vector2(-99, -99), false)
	hands.up(4, at)

func _tap_gate() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	bring(hands, Vector2(4.5, 2.5))
	tap(hands, Vector2(4.5, 2.5))
	check.same(gates(hands), [[Vector2i(4, 2), 0, 1]], "a tap opens a gate in a fence")
	tap(hands, Vector2(4.5, 2.5))
	check.same(gates(hands), [[Vector2i(4, 2), 0, 0]], "and another one shuts it")
	tap(hands, Vector2(5.5, 2.5))
	tap(hands, Vector2(2.5, 2.5))
	check.same(arms(hands, [[5, 2], [2, 2]]), [5, 3], "a tap on a fence does nothing")
	bring(hands, Vector2(12.5, 4.5))
	tap(hands, Vector2(12.5, 4.5))
	check.same(gates(hands)[1], [Vector2i(12, 4), 1, 0], "one that stands alone turns")
	tap(hands, Vector2(12.5, 4.5))
	check.same(gates(hands)[1], [Vector2i(12, 4), 0, 0], "and back")
	hands.layout.put("gate", Vector2i(8, 4), 1)
	tap(hands, Vector2(8.5, 4.5))
	check.same([gates(hands)[2], arms(hands, [[7, 4]])], [[Vector2i(8, 4), 0, 0], [11]], "one that turns toward a fence joins it")
	hands = Hands.new()
	hands.layout.put("house", Vector2i(2, 2), 0)
	hands.layout.put("gate", Vector2i(4, 2), 0)
	tap(hands, Vector2(4.5, 2.5))
	check.same(gates(hands), [[Vector2i(4, 2), 0, 1]], "one at the wall of a house opens")
	hands.layout.put("street", Vector2i(8, 4), 1)
	hands.layout.put("gate", Vector2i(8, 4), 0)
	tap(hands, Vector2(8.5, 4.5))
	check.same(gates(hands)[1], [Vector2i(8, 4), 0, 1], "and so does one that has only a road through it")

func _lift_gate() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	draw(hands, [Vector2(7.5, 4.5), Vector2(10.5, 4.5)])
	bring(hands, Vector2(8.5, 4.5))
	tap(hands, Vector2(8.5, 4.5))
	var before := lying(hands)
	hands.down(1, Vector2(8.5, 4.5), Vector2(-99, -99), false)
	hands.move(1, Vector2(8.5, 5.5))
	check.same(hands.held.size(), 0, "a finger that slides over a gate in a fence does not take it")
	hands.cancel(1)
	hands.down(1, Vector2(8.5, 4.5), Vector2(-99, -99), false)
	hands.hold(1, Vector2(8.5, 4.5))
	check.same([hands.held.size(), arms(hands, [[7, 4], [8, 4], [9, 4]])], [1, [10, 0, 5]], "one that rests lifts it, and leaves a gap")
	hands.move(1, Vector2(8.5, 9.5))
	hands.move(1, Vector2(8.8, 4.9))
	hands.up(1, Vector2(8.8, 4.9))
	check.same(lying(hands), before, "dropped near the gap, it goes back into it and is joined")
	hands.erase(hands.layout.fence_at(Vector2i(8, 4)))
	check.same(arms(hands, [[7, 4], [9, 4]]), [10, 5], "an eraser takes it")
	hands.take_back()
	check.same(lying(hands), before, "and the arrow brings it back, still open")
	draw(hands, [Vector2(5.5, 2.5), Vector2(5.5, 4.5)])
	hands.down(1, Vector2(8.5, 4.5), Vector2(-99, -99), false)
	hands.hold(1, Vector2(8.5, 4.5))
	hands.move(1, Vector2(5.5, 3.5))
	hands.up(1, Vector2(5.5, 3.5))
	check.same([gates(hands), arms(hands, [[5, 2]])], [[[Vector2i(5, 3), 1, 1]], [7]], "in another fence it is joined as that one was")

func _advance(hands: Hands, seconds: float) -> void:
	for i in roundi(seconds * 60):
		hands.trains.advance(1 / 60.0)
		hands.cars.advance(1 / 60.0)
		hands.motion.advance(1 / 60.0)

func _back_round_a_corner_on_track() -> void:
	var hands := Hands.new()
	hands.layout.put("straight", Vector2i(4, 0), 0)
	var there := [Vector2(4.5, 5.5), Vector2(4.5, 0.5), Vector2(9.5, 0.5), Vector2(9.5, 4.5)]
	start(hands, there)
	check.same(hands.layout.pieces.size(), 16, "a fence turns before track on which the finger turns")
	for point in [Vector2(9.5, 0.5), Vector2(4.5, 0.5), Vector2(4.5, 2.5)]:
		hands.move(0, point)
	check.same(hands.layout.pieces.size(), 5, "and a finger that comes back there takes it up")
	hands.move(0, Vector2(4.5, 5.5))
	check.same(hands.layout.pieces.size(), 1, "until nothing is left")
	hands = Hands.new()
	start(hands, [Vector2(2.5, 2.5), Vector2(3.5, 2.5), Vector2(3.5, 3.5), Vector2(2.5, 3.5), Vector2(2.5, 2.5)])
	check.same(hands.layout.pieces.size(), 4, "on bare floor a finger can draw a ring of four cells")

func _gate_at_the_end_of_a_road() -> void:
	for end in [6.5, 20.5]:
		var hands := Hands.new()
		_pave(hands, [Vector2(27 - end, 5.5), Vector2(end, 5.5)])
		draw(hands, [Vector2(end, 2.5), Vector2(end, 8.5)])
		var car: Layout.Car = hands.layout.cars[hands.layout.put("car", Vector2i(13, 5), 0 if end > 13 else 2)]
		var gate := hands.layout.fence_at(Vector2i(floori(end), 5))
		var opened := INF
		for i in 1200:
			_advance(hands, 1 / 60.0)
			if hands.motion.gates.open[gate] == 1:
				opened = minf(opened, absf(end - car.place().origin.x))
				break
		check.yes(opened > 0.77 and opened < 1.5, "at the end of a road a gate is open before the front of a car is there, found %.2f" % opened)

func _gate_on_a_road() -> void:
	var hands := Hands.new()
	_pave(hands, [Vector2(6.5, 5.5), Vector2(30.5, 5.5)])
	draw(hands, [Vector2(18.5, 2.5), Vector2(18.5, 8.5)])
	var car: Layout.Car = hands.layout.cars[hands.layout.put("car", Vector2i(8, 5), 0)]
	var gate := hands.layout.fence_at(Vector2i(18, 5))
	hands.motion.advance(0.0)
	check.same(hands.motion.gates.open, {gate: 0.0}, "a gate on a road is shut")
	var opened := INF
	var passed := 0.0
	while car.place().origin.x < 24 and passed < 30:
		_advance(hands, 1 / 60.0)
		passed += 1 / 60.0
		if hands.motion.gates.open[gate] == 1:
			opened = minf(opened, car.place().origin.x)
	check.yes(opened > 17 and opened < 18 - 0.27, "it is open before the front of a car is there, found %.2f" % opened)
	check.same(hands.motion.gates.open, {gate: 0.0}, "and shut behind it")
	check.yes(car.place().origin.x >= 24, "the car has gone through")

func _gate_on_track() -> void:
	var hands := Hands.new()
	for x in range(-20, 40):
		hands.layout.put("straight", Vector2i(x, 5), 0)
	draw(hands, [Vector2(18.5, 2.5), Vector2(18.5, 8.5)])
	var train := hands.trains.landing(Vector2(4.5, 5.5))
	hands.trains.add(train)
	train.goes = true
	var gate := hands.layout.fence_at(Vector2i(18, 5))
	var faults := 0
	var seen := [false, false]
	for i in 60 * 30:
		_advance(hands, 1 / 60.0)
		var places := hands.trains.cars(train).map(func(car): return car.origin.x)
		var open: float = hands.motion.gates.open[gate]
		faults += int(open < 1 and places.max() + 0.41 > 18 and places.min() - 0.41 < 19)
		seen[0] = seen[0] or open == 1
		seen[1] = seen[1] or seen[0] and open == 0
		if seen[1]:
			break
	check.same([faults, seen, hands.motion.closed], [0, [true, true], {}], "a gate on track is open while a train is there and shuts behind it, and no lamp blinks")

## Where all cars and trains are after five minutes on roads and a ring of track.
func _places_of_traffic(is_fenced: bool) -> Array:
	seed(5)
	var hands := Hands.new()
	for piece in [["curve", 0, 1, 3], ["curve", 13, 0, 0], ["curve", 14, 10, 1], ["curve", 1, 11, 2]]:
		hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3])
	for x in range(2, 13):
		for y in [0, 11]:
			hands.layout.put("straight", Vector2i(x, y), 0)
	for y in range(2, 10):
		for x in [0, 14]:
			hands.layout.put("straight", Vector2i(x, y), 1)
	_pave(hands, [Vector2(4.5, 3.5), Vector2(10.5, 3.5), Vector2(10.5, 8.5), Vector2(4.5, 8.5), Vector2(4.5, 3.5)])
	_pave(hands, [Vector2(7.5, 3.5), Vector2(7.5, 14.5)])
	if is_fenced:
		draw(hands, [Vector2(-2.5, 5.5), Vector2(16.5, 5.5)])
		draw(hands, [Vector2(6.5, -2.5), Vector2(6.5, 14.5)])
		draw(hands, [Vector2(5.5, 10.5), Vector2(12.5, 10.5)])
		check.same([[0, 5], [4, 5], [10, 5], [14, 5], [6, 0], [6, 3], [6, 8], [6, 11], [7, 10]].filter(func(cell): return hands.layout.through_fence(Vector2i(cell[0], cell[1])) == 0), [], "nine gates on roads and track")
	for it in [["car", 5, 3], ["truck", 9, 8], ["school_bus", 10, 6], ["car", 7, 6]]:
		hands.layout.put(it[0], Vector2i(it[1], it[2]), 0 if it[2] in [3, 8] else 1)
	for place in [Vector2(7, 0.5), Vector2(8, 11.5)]:
		var train := hands.trains.landing(place)
		train.color = hands.next_color()
		hands.trains.add(train)
		train.goes = true
	_advance(hands, 300)
	return [hands.layout.cars.values().map(func(car): return car.place()), hands.trains.all.map(func(train): return hands.trains.cars(train)[0])]

func _traffic() -> void:
	var without := _places_of_traffic(false)
	check.same([without[0].size(), without[1].size()], [4, 2], "four cars and two trains drive")
	check.same(_places_of_traffic(true), without, "after five minutes they are at the same places with fences across their ways as without")

func _leaves() -> void:
	var hands := Hands.new()
	draw(hands, RING)
	bring(hands, Vector2(4.5, 2.5))
	hands.motion.advance(0.0)
	view.present(hands)
	var long := func() -> Array: return view._leaves_shown.map(func(pose): return pose.basis.x.abs().snappedf(0.01))
	check.same(long.call(), [Vector3(1, 0, 0), Vector3(1, 0, 0)], "the two leaves of a shut gate lie along the fence")
	tap(hands, Vector2(4.5, 2.5))
	for i in 15:
		hands.motion.advance(1 / 60.0)
	check.yes(absf(hands.motion.gates.open.values()[0] - 0.5) < 0.02, "after a quarter of a second it is half open")
	for i in 16:
		hands.motion.advance(1 / 60.0)
	view.present(hands)
	check.same(long.call(), [Vector3(0.07, 0, 1), Vector3(0.07, 0, 1)], "and after half a second its leaves stand along the way through")
	hands.erase(hands.layout.fence_at(Vector2i(4, 2)))
	hands.motion.advance(1 / 60.0)
	view.present(hands)
	check.same([view._leaves_shown, view._leaves.visible], [[], false], "without the gate there are no leaves")

func _rails() -> Array:
	return view._lying_shown.get("fence_link", []).map(func(pose): return [snappedf(pose.origin.x, 0.01), snappedf(pose.origin.z, 0.01), snappedf(pose.basis.x.length(), 0.01)])

func _rails_to_a_wall() -> void:
	var hands := Hands.new()
	var house := hands.layout.put("house", Vector2i(2, 1), 0)
	draw(hands, [Vector2(4.5, 1.5), Vector2(7.5, 1.5)])
	draw(hands, [Vector2(3.5, 2.5), Vector2(3.5, 4.5)])
	view.present(hands)
	check.same(_rails(), [[4.0, 1.5, 0.24], [3.5, 2.0, 0.19]], "rails go from the fence into the walls")
	for it in [["smaller", [[4.0, 1.5, 0.4], [3.5, 2.0, 0.26]]], ["big", [[4.0, 1.5, 0.24], [3.5, 2.0, 0.19]]], ["in scale", [[4.0, 1.5, 0.24], [3.5, 2.0, 0.19]]]]:
		Sizes.show(it[0])
		view.present(hands)
		check.same(_rails(), it[1], "%s: also there" % it[0])
	hands.layout.take(house)
	view.present(hands)
	check.same([_rails(), arms(hands, [[4, 1], [3, 2]])], [[], [5, 10]], "without the house the fence stays and has no rails there")
	hands.layout.put("house", Vector2i(2, 1), 0)
	view.present(hands)
	check.same(_rails().size(), 2, "and with another one it has them again")

func _shapes() -> Array:
	var found := []
	for shape in view._lying_shown:
		for pose in view._lying_shown[shape]:
			found.append([shape, Vector2i(floori(pose.origin.x), floori(pose.origin.z)), posmod(roundi(-pose.basis.get_euler().y / (PI / 2)), 4)])
	found.sort()
	return found

func _picture() -> void:
	var hands := Hands.new()
	lay(hands, [[1, 1, E | W], [2, 1, S | W], [2, 2, N | S | E], [3, 2, N | E | S | W], [4, 2, W]])
	view.present(hands)
	check.same(_shapes(), [["fence", Vector2i(1, 1), 0], ["fence_corner", Vector2i(2, 1), 1], ["fence_end", Vector2i(4, 2), 2], ["fence_four", Vector2i(3, 2), 0], ["fence_tee", Vector2i(2, 2), 3]],
		"each cell of a fence is drawn as it goes on")
	hands.fading[hands.layout.fence_at(Vector2i(2, 1))] = true
	view.present(hands)
	check.same([_shapes().size(), view._preview.fence_corner.multimesh.visible_instance_count, view._outline.fence.multimesh.visible_instance_count], [4, 1, 1], "one below the eraser is pale, in a frame")
	hands.fading.clear()
	hands.layout.put("street", Vector2i(1, 1), 1)
	view.present(hands)
	check.same(_shapes().filter(func(it): return it[1] == Vector2i(1, 1)).map(func(it): return it[0]), ["gate_posts", "street_alone"], "where a road goes through, there is a gate")

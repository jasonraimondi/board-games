extends SceneTree

## Fences: their arms, joints and erasing, what goes through them, and their picture.

const Hands := preload("res://hands.gd")
const Saved := preload("res://saved.gd")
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
	view = View.new()
	root.add_child(view)
	_picture()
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

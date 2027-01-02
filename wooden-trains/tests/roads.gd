extends SceneTree

## Roads: drawing, junctions, erasing, level crossings, and a file.

const Drawers := preload("res://drawers.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")
const E := 1
const S := 2
const W := 4
const N := 8

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	_draw()
	_junctions()
	_wobble()
	_back()
	_ends_meet()
	_obstacles()
	_erase()
	_crossings()
	_joined_crossing()
	_below_a_bridge()
	_file()
	_shapes()
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://roads-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_picks()
	_by_hand()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Roads")

## Draws a road through the middles of these cells.
static func draw(hands: Hands, cells: Array, finger := 0, is_road := true) -> void:
	var middle := func(cell: Vector2i) -> Vector2: return Vector2(cell) + Vector2(0.5, 0.5)
	hands.down(finger, middle.call(cells[0]), Vector2(-99, -99), true, "road" if is_road else "track")
	for cell in cells.slice(1):
		hands.move(finger, middle.call(cell))
	hands.up(finger, middle.call(cells.back()))

static func _arms(hands: Hands, y: int, from: int, to: int) -> Array:
	return range(from, to + 1).map(func(x): return hands.layout.arms(Vector2i(x, y)))

func _draw() -> void:
	var hands := Hands.new()
	draw(hands, [Vector2i(2, 3), Vector2i(5, 3), Vector2i(5, 5)])
	check.same(_arms(hands, 3, 1, 6), [0, E, E | W, E | W, W | S, 0], "a finger draws a road with a corner")
	check.same([hands.layout.arms(Vector2i(5, 4)), hands.layout.arms(Vector2i(5, 5))], [N | S, N], "down to its end")
	check.same(hands.layout.pieces.size(), 6, "with one piece for each cell")
	hands.down(0, Vector2(9.5, 9.5), Vector2(-99, -99), true, "road")
	hands.up(0, Vector2(9.6, 9.5))
	check.same(hands.layout.pieces.size(), 6, "a tap lays nothing")
	hands.down(0, Vector2(9.5, 3.5), Vector2(-99, -99), true, "road")
	hands.down(1, Vector2(9.5, 8.5), Vector2(-99, -99))
	hands.move(0, Vector2(12.5, 3.5))
	hands.move(1, Vector2(12.5, 8.5))
	hands.up(0, Vector2(12.5, 3.5))
	hands.up(1, Vector2(12.5, 8.5))
	check.same([hands.layout.arms(Vector2i(10, 3)), hands.layout.pieces[hands.layout.owner_of(Vector2i(10, 8))].kind], [E | W, "straight"], "one finger draws a road while another draws track")

func _junctions() -> void:
	var hands := Hands.new()
	draw(hands, [Vector2i(0, 3), Vector2i(6, 3)])
	draw(hands, [Vector2i(3, 6), Vector2i(3, 3)])
	check.same(hands.layout.arms(Vector2i(3, 3)), E | W | S, "a road that ends on another one makes a T")
	draw(hands, [Vector2i(3, 3), Vector2i(3, 0)])
	check.same(hands.layout.arms(Vector2i(3, 3)), 15, "and one that goes on from there a junction with four ways")
	draw(hands, [Vector2i(5, 0), Vector2i(5, 6)])
	check.same(hands.layout.arms(Vector2i(5, 3)), 15, "one that is drawn across another one makes it at once")
	draw(hands, [Vector2i(0, 4), Vector2i(2, 4)])
	check.same([_arms(hands, 3, 1, 2), hands.layout.arms(Vector2i(1, 4)), hands.layout.arms(Vector2i(2, 4))], [[E | W, E | W], E | W, E | W], "a road beside another one stays apart from it")
	check.same(hands.layout.arms(Vector2i(3, 4)), N | S | W, "and its end joins the road that it points at")

func _wobble() -> void:
	var hands := Hands.new()
	hands.down(0, Vector2(1.5, 3.5), Vector2(-99, -99), true, "road")
	for i in 60:
		hands.move(0, Vector2(1.5 + i * 0.1, 3.5 + 0.6 * sin(i * 0.7)))
	hands.up(0, Vector2(7.5, 3.5))
	check.same(_arms(hands, 3, 1, 7), [E, E | W, E | W, E | W, E | W, E | W, W], "a finger that wobbles by 0.6 cells draws a straight road")

func _back() -> void:
	var hands := Hands.new()
	hands.down(0, Vector2(1.5, 3.5), Vector2(-99, -99), true, "road")
	hands.move(0, Vector2(6.5, 3.5))
	hands.move(0, Vector2(3.5, 3.5))
	hands.move(0, Vector2(3.5, 6.5))
	hands.up(0, Vector2(3.5, 6.5))
	check.same([_arms(hands, 3, 1, 6), hands.layout.arms(Vector2i(3, 6))], [[E, E | W, W | S, 0, 0, 0], N], "a finger that goes back takes the road up again")
	draw(hands, [Vector2i(3, 5), Vector2i(3, 3), Vector2i(3, 5)])
	check.same([hands.layout.arms(Vector2i(3, 4)), hands.layout.pieces.size()], [N | S, 6], "but not one that was there before")
	draw(hands, [Vector2i(5, 4), Vector2i(3, 4), Vector2i(5, 4)])
	check.same([hands.layout.arms(Vector2i(3, 4)), hands.layout.arms(Vector2i(4, 4))], [N | S, E], "and it takes back the junction that it made")

func _ends_meet() -> void:
	var hands := Hands.new()
	draw(hands, [Vector2i(1, 1), Vector2i(4, 1), Vector2i(4, 4), Vector2i(1, 4), Vector2i(1, 2)])
	check.same([hands.layout.arms(Vector2i(1, 1)), hands.layout.arms(Vector2i(1, 2))], [E | S, N | S], "a loop closes when the finger lifts beside its start")
	draw(hands, [Vector2i(10, 1), Vector2i(12, 1)])
	draw(hands, [Vector2i(13, 1), Vector2i(13, 4)])
	check.same([hands.layout.arms(Vector2i(12, 1)), hands.layout.arms(Vector2i(13, 1))], [E | W, W | S], "a road that begins beside an end which points there goes on from it")

func _obstacles() -> void:
	var hands := Hands.new()
	hands.layout.put("house", Vector2i(4, 3), 0)
	hands.layout.put("curve", Vector2i(4, 6), 0)
	draw(hands, [Vector2i(1, 3), Vector2i(8, 3)])
	check.same([_arms(hands, 3, 1, 5), hands.layout.arms(Vector2i(6, 3))], [[E, E | W, W, 0, 0], 0], "a road stops before a house")
	draw(hands, [Vector2i(5, 9), Vector2i(5, 4)])
	check.same([hands.layout.arms(Vector2i(5, 8)), hands.layout.arms(Vector2i(5, 7))], [S, 0], "and before a curve")
	check.same(hands.layout.put("tree", Vector2i(2, 3), 0), 0, "a tree cannot stand on a road")
	hands.down(0, Vector2(1.5, 3.5))
	hands.hold(0, Vector2(1.5, 3.5))
	hands.up(0, Vector2(1.5, 3.5))
	hands.down(0, Vector2(1.5, 3.5), Vector2(-99, -99), false)
	hands.move(0, Vector2(1.5, 1.5))
	check.same([hands.has_toy(0), hands.layout.arms(Vector2i(1, 3))], [false, E], "a road is never carried")
	hands.up(0, Vector2(1.5, 1.5))

func _erase() -> void:
	var hands := Hands.new()
	draw(hands, [Vector2i(0, 3), Vector2i(6, 3)])
	draw(hands, [Vector2i(3, 0), Vector2i(3, 6)])
	var layout := hands.layout
	hands.erase(layout.street_at(Vector2i(3, 4)))
	check.same(layout.arms(Vector2i(3, 3)), E | W | N, "a junction goes from four ways to three when a road is erased")
	hands.erase(layout.street_at(Vector2i(3, 2)))
	check.same([layout.arms(Vector2i(3, 3)), layout.pieces[layout.street_at(Vector2i(3, 3))].turn], [E | W, 0], "and to a straight road, which track can cross")
	hands.take_back()
	hands.take_back()
	check.same([layout.arms(Vector2i(3, 3)), layout.arms(Vector2i(3, 4)), layout.arms(Vector2i(3, 2))], [15, N | S, N | S], "what is brought back is joined as before")
	hands.erase(layout.street_at(Vector2i(3, 3)))
	check.same([layout.arms(Vector2i(2, 3)), layout.arms(Vector2i(3, 2)), layout.street_at(Vector2i(3, 3))], [W, N, 0], "around a junction that is erased, the roads end")
	hands.take_back()
	check.same(layout.arms(Vector2i(3, 3)), 15, "and it joins them again")
	for id in layout.pieces.keys():
		layout.take(id)
	check.same(layout.cells(), [], "roads that are all gone leave no cell taken")

func _crossings() -> void:
	for is_road_first in [true, false]:
		var hands := Hands.new()
		var lines := [[[Vector2i(0, 3), Vector2i(8, 3)], true], [[Vector2i(4, 0), Vector2i(4, 7)], false]]
		if not is_road_first:
			lines.reverse()
		for line in lines:
			draw(hands, line[0], 0, line[1])
		var layout := hands.layout
		var track := layout.track_across(Vector2i(4, 3))
		check.same([layout.arms(Vector2i(4, 3)), track > 0 and layout.pieces[track].kind == "straight"], [E | W, true], "%s makes a level crossing" % ("track over a road" if is_road_first else "a road over track"))
		check.same([layout.next(Vector3i(9, 6, 1)).x, layout.next(Vector3i(9, 8, 3)).x], [track, track], "through which the line goes on")
		draw(hands, [Vector2i(4, 9), Vector2i(4, 4)])
		draw(hands, [Vector2i(6, 3), Vector2i(6, 6), Vector2i(4, 6)])
		check.same([layout.arms(Vector2i(4, 3)), layout.track_across(Vector2i(4, 6))], [E | W, 0], "no junction lies on track")
		check.same(layout.owner_of(Vector2i(4, 3)), track, "an eraser takes the track first")
		hands.erase(track)
		check.same([layout.arms(Vector2i(4, 3)), layout.owner_of(Vector2i(4, 3)) == layout.street_at(Vector2i(4, 3))], [E | W, true], "and then the road")
	var double := Hands.new()
	for x in [4, 5]:
		for y in 7:
			double.layout.put("straight", Vector2i(x, y), 1)
	double.down(0, Vector2(2.5, 3.5), Vector2(-99, -99), true, "road")
	double.move(0, Vector2(5.5, 3.5))
	check.same(_arms(double, 3, 2, 6), [E, W, 0, 0, 0], "a road waits before two tracks")
	double.move(0, Vector2(6.5, 3.5))
	double.up(0, Vector2(6.5, 3.5))
	check.same(_arms(double, 3, 2, 6), [E, E | W, E | W, E | W, W], "until the finger is behind both")

## The road crossing from the box.
func _joined_crossing() -> void:
	var hands := Hands.new()
	var layout := hands.layout
	draw(hands, [Vector2i(4, 0), Vector2i(4, 2)], 0, false)
	var toy := layout.put("road", Vector2i(4, 3), 1)
	draw(hands, [Vector2i(1, 3), Vector2i(7, 3)])
	check.same([layout.arms(Vector2i(4, 3)), layout.track_across(Vector2i(4, 3))], [E | W, toy], "a road goes through the road crossing")
	check.same(layout.put("straight", Vector2i(4, 3), 0), 0, "but no track")
	var other := Hands.new()
	other.layout.put("road", Vector2i(4, 3), 1)
	check.same([other.layout.fits("straight", Vector2i(4, 3), 0), other.layout.fits("tight_curve", Vector2i(4, 3), 0), other.layout.is_free(Vector2i(4, 3))], [false, false, false], "also without a road")
	draw(hands, [Vector2i(1, 6), Vector2i(7, 6)])
	hands.bring(0, "road", Vector2(4.5, 6.5))
	hands.up(0, Vector2(4.5, 6.5))
	check.same(layout.pieces[layout.track_across(Vector2i(4, 6))].kind if layout.track_across(Vector2i(4, 6)) else "", "road", "dropped onto a road, it turns to cross it")
	draw(hands, [Vector2i(6, 8), Vector2i(6, 1)], 0, false)
	hands.bring(0, "road", Vector2(6.5, 6.5))
	hands.up(0, Vector2(6.5, 6.5))
	check.same([layout.pieces[layout.track_across(Vector2i(6, 6))].kind, layout.arms(Vector2i(6, 6))], ["road", E | W], "and it takes the place of the track in a level crossing")

func _below_a_bridge() -> void:
	var hands := Hands.new()
	hands.layout.put("bridge", Vector2i(2, 3), 0)
	draw(hands, [Vector2i(4, 1), Vector2i(4, 6)])
	check.same([hands.layout.arms(Vector2i(4, 3)), hands.layout.track_across(Vector2i(4, 3))], [N | S, 0], "a road passes below the deck of a bridge")
	draw(hands, [Vector2i(3, 0), Vector2i(3, 6)])
	check.same(hands.layout.street_at(Vector2i(3, 3)), 0, "but not through its ramp")

func _file() -> void:
	var hands := Hands.new()
	draw(hands, [Vector2i(0, 3), Vector2i(6, 3)])
	draw(hands, [Vector2i(3, 0), Vector2i(3, 6)])
	draw(hands, [Vector2i(5, 0), Vector2i(5, 6)], 0, false)
	hands.erase(hands.layout.street_at(Vector2i(6, 3)))
	hands.erase(hands.layout.street_at(Vector2i(4, 3)))
	var text := Saved.to_text(hands)
	var loaded := Saved.from_text(text)
	check.yes(loaded != null and Saved.to_text(loaded) == text, "a file keeps roads, also the end of one on a crossing")
	if loaded:
		check.same(_arms(loaded, 3, 0, 6), _arms(hands, 3, 0, 6), "with their junctions")
	for wrong in ['"turn":3', '"way":16', '"way":3']:
		var piece: String = '{"cell":[0,3],"id":1,"kind":"street","turn":0,"way":1}'
		check.yes(Saved.from_text('{"format":1,"pieces":[%s],"trains":[]}' % piece) != null, "one street can be read")
		var key: String = wrong.get_slice(":", 0)
		var broken := piece.replace(key + (":0" if key == '"turn"' else ":1"), wrong)
		check.same(Saved.from_text('{"format":1,"pieces":[%s],"trains":[]}' % broken), null, "but not one with %s" % wrong)

func _shapes() -> void:
	for arms in 16:
		var shape := Shapes.street_of(arms)
		var bits := 0
		for step in 4:
			bits += arms >> step & 1
		check.same(shape[0], [["street_alone"], ["street_end"], ["street_corner", "street"], ["street_tee"], ["street_four"]][bits][1 if arms in [5, 10] else 0], "a road with the sides %d has its shape" % arms)
		var ends := range(4).filter(func(heading):
			var side := (Vector2(Kinds.STEPS[heading]) * 0.49).rotated(-shape[1] * PI / 2)
			var arrays := Shapes.piece(shape[0]).surface_get_arrays(0)
			return Array(arrays[Mesh.ARRAY_VERTEX]).any(func(place): return Vector2(place.x, place.z).dot(side.normalized()) > 0.49))
		check.same(ends, range(4).filter(func(heading): return arms & 1 << heading), "and reaches just these sides of its cell")

func _tap(at: Vector2) -> void:
	for is_down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = at
		touch.pressed = is_down
		main._input(touch)
	clock += 1000

func _picks() -> void:
	var picks := func() -> Array: return [main.drawers.picked, main.view._cabinet._picks.track.visible, main.view._cabinet._picks.road.visible]
	for wanted in [[Drawers.tool(0, "road"), ["road", false, true]], [Drawers.tool(1, "track"), ["track", true, false]], [Drawers.tool(1, "road"), ["road", false, true]], [Drawers.tool(0, "road"), ["", false, false]]]:
		_tap(wanted[0].get_center())
		main._process(0.016)
		check.same(picks.call(), wanted[1], "a tap picks road or track, never both")
	for side in 2:
		var place := Drawers.tool(side, "road")
		var others: Array = [Drawers.tool(0, "track"), Drawers.tool(1, "track"), Drawers.chest(0), Drawers.chest(1), main.KEPT, main.EXIT, main.Follow.MENU_SHELF] + main.Eraser.PLACES
		check.yes(Rect2(0, 0, 1920, 1080).encloses(place) and not others.any(func(other): return other.intersects(place)), "the piece of road has a place of its own")

func _by_hand() -> void:
	_tap(Drawers.tool(0, "road").get_center())
	var places := [Vector2(700, 500), Vector2(1200, 500)]
	var touch := InputEventScreenTouch.new()
	touch.position = places[0]
	touch.pressed = true
	main._input(touch)
	clock += 200
	for i in 20:
		var drag := InputEventScreenDrag.new()
		drag.position = places[0].lerp(places[1], (i + 1) / 20.0)
		main._input(drag)
		clock += 16
		main._process(0.016)
	touch = InputEventScreenTouch.new()
	touch.position = places[1]
	main._input(touch)
	main._process(0.016)
	var kinds: Array = main.hands.layout.pieces.values().map(func(piece): return piece.kind)
	check.yes(kinds.size() >= 5 and kinds.all(func(kind): return kind == "street"), "a finger draws a road on the screen")
	check.same(main.view._track["street"].multimesh.visible_instance_count, kinds.size() - 2, "and it is seen")
	check.same(main.view._track["street_end"].multimesh.visible_instance_count, 2, "with its two ends")

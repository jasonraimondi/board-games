extends SceneTree

## The racks, the chests of drawers and the shelf, with Board's touches: where all lies, and what many fingers do with it.

const Bins := preload("res://bins.gd")
const Drawers := preload("res://drawers.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Follow := preload("res://follow.gd")
const Saved := preload("res://saved.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
const SCREEN := Rect2(0, 0, 1920, 1080)
const TRACK := 0
const BIG := 1
const GARDEN := 2
const ALIVE := 3
const RIDES := 4
const VEHICLES := 5
## On bare floor between all drawers.
const MIDDLE := Vector2(960, 500)

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://drawers-test.json"
	for test in [_places, _twice_as_many, _every_toy, _open_and_close, _closes_by_itself, _third_drawer, _all_in_use, _many_hands, _closed_gives_nothing, _closing_gives_nothing,
			_gaps, _tools, _opening_puts_the_tool_away, _taking_puts_the_tool_away, _the_eraser_puts_the_tool_away, _a_line_goes_on, _no_line_from_a_control, _table_below, _let_go, _nothing_left, _edge_of_table, _while_hidden, _after_restart, _another_app, _gliding]:
		_open()
		test.call()
		main.free()
	DirAccess.remove_absolute(Saved.path)
	check.finish(self, "Drawers")

func _open(is_new := true) -> void:
	if is_new:
		DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_frame()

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

func _front(side: int, number: int) -> Vector2:
	return Drawers.front(side, number).get_center()

## Opens or closes a drawer with a finger, and waits until it has moved.
func _press(side: int, number: int) -> void:
	_tap(_front(side, number))
	_wait(400)

## Where a toy lies in a drawer that is open now.
func _toy(side: int, number: int, toy: String) -> Vector2:
	var it: Dictionary = main.drawers.open.filter(func(each): return each.side == side and each.number == number)[0]
	return Drawers.place(it).position + Drawers.slots(number)[toy].get_center()

func _shown() -> Array:
	var found: Array = main.drawers.open.map(func(it): return [it.side, it.number, it.rail])
	found.sort()
	return found

func _held() -> Array:
	return main.hands.held.values().map(func(held): return held.piece.kind)

func _lying() -> Array:
	return main.hands.layout.pieces.values().map(func(piece): return piece.kind)

func _seen(place: Vector2) -> Vector2:
	return main.view.camera.ground_to_screen(place)

## Trains that stand on four long rows of track.
func _bring_trains(count: int) -> void:
	for y in [1, 3, 7, 9]:
		for x in range(3, 15):
			main.hands.layout.put("straight", Vector2i(x, y), 0)
	for color in count:
		var train: Trains.Train = main.hands.trains.landing(Vector2([5, 11][color % 2], [1.5, 3.5, 7.5, 9.5][color / 2]), Trains.Train.new())
		train.color = color
		main.hands.trains.add(train)

func _add_trains(count: int) -> void:
	for color in count:
		var train := Trains.Train.new()
		train.color = color
		main.hands.trains.all.append(train)

## All that lies over the table now, apart from the drawers that are on their way.
func _lies() -> Dictionary:
	var found := {"settings": main.KEPT, "exit": main.EXIT, "shelf": main.follow.shelf(main.hands.trains.all)}
	for side in 2:
		found["rack %d" % side] = Drawers.rack(side)
		found["chest %d" % side] = Drawers.chest(side)
		found["bin %d" % side] = Bins.PLACES[side]
		found["eye %d" % side] = Follow.EYES[side]
	for it in main.drawers.open:
		found["drawer %d %d" % [it.side, it.number]] = Drawers.place(it)
	return found

func _overlaps(places: Dictionary) -> Array:
	var names := places.keys()
	var found := names.filter(func(name): return not SCREEN.encloses(places[name]))
	for i in names.size():
		for other in names.slice(i + 1):
			# Less than a hundredth of a pixel is rounding.
			if places[names[i]].grow(-0.01).intersects(places[other]):
				found.append([names[i], other])
	return found

func _check_places(what: String) -> void:
	for trains in [0, 3, main.view.Shapes.TRAIN_COLORS.size()]:
		main.hands.trains.all.clear()
		_add_trains(trains)
		for selected in [null] + main.hands.trains.all.slice(0, 1):
			main.follow.selected = selected
			for first in Drawers.DRAWERS.size():
				for second in Drawers.DRAWERS.size():
					if first == second:
						continue
					main.drawers.open.clear()
					for side in 2:
						for number in [first, second]:
							main.drawers.press(side, number, clock)
					var wrong := _overlaps(_lies())
					if wrong or main.drawers.open.size() != 4:
						check.same(wrong, [], "%s, %d trains, drawers %d and %d: nothing lies over anything else" % [what, trains, first, second])
						return
			var keys: Dictionary = main.follow.buttons(main.hands.trains.all)
			var shelf: Rect2 = main.follow.shelf(main.hands.trains.all)
			check.same([_overlaps(keys), keys.values().filter(func(key): return not shelf.encloses(key) or key.size.y < 84 or key.size.x < 80)], [[], []], "%s, %d trains, %s: the buttons on the shelf lie side by side and are large" % [what, trains, "a menu" if selected else "no menu"])
	main.follow.selected = null
	main.hands.trains.all.clear()
	main.drawers.open.clear()
	for side in 2:
		var column := {"eraser": Drawers.eraser(side)}
		for tool in Drawers.TOOLS:
			column[tool] = Drawers.tool(side, tool)
		for number in Drawers.DRAWERS.size():
			column[number] = Drawers.front(side, number)
		check.same(_overlaps(column), [], "%s: the tools and the fronts lie side by side" % what)
	for number in Drawers.DRAWERS.size():
		var inside := Rect2(Vector2.ZERO, Drawers.drawer_size(number)).grow(-10)
		var slots := Drawers.slots(number)
		check.same([_overlaps(slots).filter(func(wrong): return wrong is Array), slots.values().all(inside.encloses), slots.size()], [[], true, Drawers.DRAWERS[number].toys.size()], "%s: drawer %d shows all of its toys at once, side by side" % [what, number])

func _places() -> void:
	_check_places("as it is")
	check.same([Drawers.tool(0, "track").size.y >= 76, Drawers.front(0, 0).size.y >= 76], [true, true], "tools and fronts are 21 mm high")
	var small := []
	for number in Drawers.DRAWERS.size():
		var slots := Drawers.slots(number)
		for toy in slots:
			if slots[toy].size.x < (200 if toy in Stock.NAMES else 100) or slots[toy].size.y < 100:
				small.append([toy, slots[toy].size])
	check.same([Stock.NAMES.slice(0, Stock.ENGINES).filter(func(name): return not Drawers.slots(RIDES).has(name)), small], [[], []], "every engine is in its drawer, each toy has at least 100 pixels, and an engine two places")
	check.same([Drawers.DRAWERS.size(), Drawers.DRAWERS[VEHICLES].paint, Drawers.DRAWERS[VEHICLES].front, Drawers.front(0, VEHICLES).end.y], [6, Color("8a6bb0"), "fire_engine", 960.0], "the sixth drawer is purple, the lowest, and has the fire engine on its front")
	var columns := [["car", "truck", "school_bus", "tractor"], ["police_car", "ambulance", "fire_engine", "garbage_truck"], ["boat", "sailboat", "tugboat", "ferry"], ["fishing_boat"]]
	var wanted := {}
	for x in columns.size():
		for y in columns[x].size():
			wanted[columns[x][y]] = Rect2(12 + x * 100, 12 + y * 100, 100, 100)
	check.same(Drawers.slots(VEHICLES), wanted, "and its 13 toys lie in four columns")
	for toy in wanted:
		check.same(range(6).filter(func(number): return Drawers.slots(number).has(toy)), [VEHICLES], "the %s is in one drawer" % toy)
	check.same(range(6).map(func(number): return Drawers.drawer_size(number)), [424, 424, 324, 424, 424, 424].map(func(wide): return Vector2(wide, 424)), "no drawer is wider than 424")
	check.yes(Rect2(1824, 16, 80, 80).grow(7).intersects(Drawers.rack(1)) == false, "the button for Board's settings stays free")

## Lists that are twice as long, apart from those of the five fullest drawers, and ten trains, need no other code.
func _twice_as_many() -> void:
	var tools := Drawers.TOOLS
	var chests := Drawers.DRAWERS
	var wide := Drawers.WIDE
	var colors: Array = main.view.Shapes.TRAIN_COLORS
	Drawers.DRAWERS = chests.map(func(drawer): return drawer.merged({"toys": drawer.toys + drawer.toys.map(func(toy): return toy + "'")}, true) if drawer not in [chests[TRACK], chests[BIG], chests[ALIVE], chests[RIDES], chests[VEHICLES]] else drawer)
	Drawers.WIDE = wide + wide.map(func(toy): return toy + "'")
	_check_places("twice as many toys")
	var size := Drawers.drawer_size(GARDEN)
	check.yes(size.x > 324 and 124 + size.x < Follow.EYES[0].position.x, "a drawer with twice as many toys is wider, and leaves the middle of the table free, found %s" % size)
	Drawers.DRAWERS = chests + [chests[0]]
	_check_places("one more drawer")
	Drawers.DRAWERS = chests
	Drawers.TOOLS = tools.merged({"sand": tools.water})
	_check_places("one more tool")
	Drawers.TOOLS = tools
	Drawers.WIDE = wide
	_add_trains(10)
	check.same(_overlaps(_lies()), [], "the buttons of ten trains fit between the bins")
	check.same([Drawers.DRAWERS, main.view.Shapes.TRAIN_COLORS], [chests, colors], "and the lists are as before")

## From both sides, every toy can be taken and comes as what it shows.
func _every_toy() -> void:
	for side in 2:
		for number in Drawers.DRAWERS.size():
			for toy in Drawers.DRAWERS[number].toys:
				if not main.drawers.open.any(func(it): return it.side == side and it.number == number):
					_press(side, number)
				var from := _toy(side, number, toy)
				var finger := _down(from)
				_touch(MOVED, finger, from + Vector2(0, 12))
				var early: int = main.hands.held.size() + main.hands.carried.size()
				_touch(MOVED, finger, MIDDLE)
				var found: Array = _held() + main.hands.carried.values().map(func(train): return Drawers.ENGINES[train.new.engine])
				check.same([early, found], [0, [toy]], "a finger that leaves its place in drawer %d at side %d brings a %s" % [number, side, toy])
				_touch(CANCELED, finger, MIDDLE)

func _open_and_close() -> void:
	check.same(_shown(), [], "at the start all drawers are closed")
	for side in 2:
		_tap(_front(side, GARDEN))
		check.same(_shown(), [[side, GARDEN, 1]], "a tap on a front opens its drawer, the lower one first")
		_wait(Feel.DRAWER_TIME * 1000)
		check.same(main.drawers.open[0].out, 1.0, "in a fifth of a second")
		_tap(_front(side, TRACK))
		check.same(_shown(), [[side, TRACK, 0], [side, GARDEN, 1]], "a second one opens above it")
		_press(side, GARDEN)
		check.same(_shown(), [[side, TRACK, 0]], "a tap on its front closes it, and the other stays where it is")
		_press(side, RIDES)
		check.same(_shown(), [[side, TRACK, 0], [side, RIDES, 1]], "the next one takes the free place")
		_press(side, TRACK)
		_press(side, RIDES)
		check.same(_shown(), [], "and both close")
	_tap(_front(0, ALIVE))
	_wait(64)
	_tap(_front(0, ALIVE))
	_tap(_front(0, ALIVE))
	_wait(400)
	check.same(main.drawers.open.map(func(it): return [it.number, it.out, it.closes]), [[ALIVE, 1.0, false]], "a drawer that is opened while it closes comes out again")

func _closes_by_itself() -> void:
	_press(0, TRACK)
	_press(1, GARDEN)
	_wait(14000)
	_tap(_toy(1, GARDEN, "tree"))
	_wait(4500)
	check.same(_shown(), [[0, TRACK, 1], [1, GARDEN, 1]], "after 19.5 seconds a drawer is open")
	_wait(1000)
	check.same(_shown(), [[1, GARDEN, 1]], "after 20 seconds without a touch it closes, and one that was touched later stays")
	var finger := _down(_toy(1, GARDEN, "tree"))
	_wait(25000)
	check.same(_shown(), [[1, GARDEN, 1]], "a drawer in which a finger rests stays open")
	_touch(MOVED, finger, MIDDLE)
	_wait(25000)
	check.same([_shown(), _held()], [[[1, GARDEN, 1]], ["tree"]], "and one whose toy is in a hand")
	_touch(ENDED, finger, MIDDLE)
	_wait(19000)
	check.same(_shown(), [[1, GARDEN, 1]], "the time begins when the hand lets go")
	_wait(1500)
	check.same(_shown(), [], "and then the drawer closes")

func _third_drawer() -> void:
	_press(0, TRACK)
	_press(0, BIG)
	_tap(_toy(0, TRACK, "cross"))
	_press(0, ALIVE)
	check.same(_shown(), [[0, TRACK, 1], [0, ALIVE, 0]], "a third drawer takes the place of the one that nobody has touched for longer")
	_press(1, BIG)
	_press(1, RIDES)
	check.same(_shown().size(), 4, "two can be open at each side")

func _all_in_use() -> void:
	_press(0, TRACK)
	_press(0, BIG)
	var one := _down(_toy(0, TRACK, "cross"))
	_press(0, ALIVE)
	check.same(_shown(), [[0, TRACK, 1], [0, ALIVE, 0]], "a drawer with a finger in it is not the one that goes")
	var other := _down(_toy(0, ALIVE, "cow"))
	_press(0, GARDEN)
	check.same(_shown(), [[0, TRACK, 1], [0, ALIVE, 0]], "if both are in use, a third one stays closed")
	_press(0, TRACK)
	check.same(_shown(), [[0, TRACK, 1], [0, ALIVE, 0]], "and a tap on a front does not close a drawer under a finger")
	_touch(MOVED, one, MIDDLE)
	_press(0, TRACK)
	check.same(_shown(), [[0, TRACK, 1], [0, ALIVE, 0]], "nor while its toy is in a hand")
	_touch(ENDED, one, MIDDLE)
	_touch(ENDED, other, _toy(0, ALIVE, "cow"))
	_press(0, TRACK)
	check.same([_shown(), _lying()], [[[0, ALIVE, 0]], ["cross"]], "afterwards it does")

## Four drawers, and five people who take toys out at the same time.
func _many_hands() -> void:
	_press(0, TRACK)
	_press(0, ALIVE)
	_press(1, RIDES)
	_press(1, VEHICLES)
	var starts := [_toy(0, TRACK, "cross"), _toy(0, ALIVE, "cow"), _toy(1, VEHICLES, "car"), _toy(1, VEHICLES, "ferry"), _toy(1, RIDES, "diesel")]
	var goals := [Vector2(600, 200), Vector2(700, 800), Vector2(1100, 250), Vector2(1300, 850), Vector2(1000, 600)]
	var fingers := range(5).map(func(i): return next_id + 1 + i)
	next_id += 5
	for step in 11:
		_frame(range(5).map(func(i):
			var at: Vector2 = starts[i].lerp(goals[i], step / 10.0)
			return [fingers[i], BEGAN if step == 0 else MOVED, at.x, at.y]))
	var held := _held()
	held.sort()
	check.same([held, main.hands.carried.values().map(func(train): return train.new.engine)], [["car", "cow", "cross", "ferry"], [1]], "five fingers hold five toys")
	_frame(range(5).map(func(i): return [fingers[i], ENDED, goals[i].x, goals[i].y]))
	var lying := _lying()
	lying.sort()
	check.same([lying, _shown().size()], [["car", "cow", "cross", "ferry"], 4], "four pieces lie on the table, a train without track does not, and the drawers are open")

func _closed_gives_nothing() -> void:
	_press(0, BIG)
	var place := _toy(0, BIG, "station")
	_press(0, BIG)
	var finger := _down(place)
	_touch(MOVED, finger, MIDDLE)
	check.same([_held(), main.drawers._touches], [[], {}], "a finger where a drawer was takes nothing from it")
	_touch(ENDED, finger, MIDDLE)
	finger = _down(_front(1, BIG))
	_touch(MOVED, finger, MIDDLE)
	_touch(ENDED, finger, MIDDLE)
	check.same([_held(), _lying(), _shown()], [[], [], []], "nor does one that pulls at the front of a closed drawer")

func _closing_gives_nothing() -> void:
	_press(0, BIG)
	main.drawers.picked = "track"
	var place := _toy(0, BIG, "station")
	_tap(_front(0, BIG))
	var finger := _down(place)
	check.yes(main.drawers.open.size() == 1, "the drawer is on its way")
	_wait(300)
	for x in 6:
		_touch(MOVED, finger, place + Vector2(x * 120, 0))
	_touch(ENDED, finger, place + Vector2(600, 0))
	check.same([_held(), _lying()], [[], []], "a finger that comes down on a drawer that closes neither takes a toy nor draws")

## No finger reaches the floor between the racks, the chests and the drawers.
func _gaps() -> void:
	for side in 2:
		_press(side, BIG)
		_press(side, GARDEN)
	main.drawers.picked = "track"
	var wrong := []
	for side in 2:
		for x in range(2, 450, 7):
			for y in [107, 300, 438, 442, 448, 453, 458, 526, 532, 538, 700, 956]:
				var at := Vector2(x if side == 0 else 1920 - x, y)
				if not main._is_in_drawers(at) and not main._button_at(at):
					wrong.append(at)
	check.same(wrong, [], "no gap between them lets a finger through")

func _tools() -> void:
	for side in 2:
		_press(side, GARDEN)
		for tool in Drawers.TOOLS:
			_tap(Drawers.tool(side, tool).get_center())
			check.same([main.drawers.picked, main.view._cabinet._picks.keys().filter(func(name): return main.view._cabinet._picks[name].visible)], [tool, [tool]], "a tap picks %s, and only that is seen" % tool)
			check.same(_shown(), [[side, GARDEN, 1]], "and the drawer stays open")
		_tap(Drawers.tool(1 - side, "fence").get_center())
		check.same(main.drawers.picked, "", "a tap at the other side puts it away")
		_press(side, GARDEN)

## What both racks and the edge of the table show as picked.
func _picked() -> Array:
	var cabinet: Node3D = main.view._cabinet
	return [main.drawers.picked, cabinet._picks.keys().filter(func(name): return cabinet._picks[name].visible), cabinet._edge.visible]

func _opening_puts_the_tool_away() -> void:
	for side in 2:
		for tool in Drawers.TOOLS:
			for at in 2:
				_tap(Drawers.tool(at, tool).get_center())
				check.same(_picked(), [tool, [tool], true], "%s is picked at side %d" % [tool, at])
				_press(side, GARDEN)
				check.same([_picked(), _shown()], [["", [], false], [[side, GARDEN, 1]]], "a drawer that opens at side %d puts it away" % side)
				_tap(Drawers.tool(at, tool).get_center())
				_press(side, GARDEN)
				check.same([_picked(), _shown()], [[tool, [tool], true], []], "a drawer that a tap closes does not")
				_press(side, GARDEN)
				_tap(Drawers.tool(at, tool).get_center())
				_wait(20500)
				check.same([_picked(), _shown()], [[tool, [tool], true], []], "nor does one that closes by itself")
				_tap(Drawers.tool(at, tool).get_center())
		_press(side, TRACK)
		_press(side, BIG)
		var fingers := [_down(_toy(side, TRACK, "cross")), _down(_toy(side, BIG, "station"))]
		_tap(Drawers.tool(side, "road").get_center())
		_press(side, GARDEN)
		check.same([main.drawers.picked, _shown().size()], ["road", 2], "nor a tap on a front that has no room to open")
		for finger in fingers:
			_touch(ENDED, finger, MIDDLE)
		_tap(Drawers.tool(side, "road").get_center())
		for number in [TRACK, BIG]:
			_press(side, number)

func _taking_puts_the_tool_away() -> void:
	for side in 2:
		for it in [[TRACK, "cross"], [RIDES, "steam"], [VEHICLES, "ferry"]]:
			_press(side, it[0])
			for tool in Drawers.TOOLS:
				_tap(Drawers.tool(side, tool).get_center())
				var at := _toy(side, it[0], it[1])
				_tap(at)
				check.same(_picked(), [tool, [tool], true], "a tap on a %s leaves %s picked" % [it[1], tool])
				var finger := _down(at)
				_touch(MOVED, finger, MIDDLE)
				check.same([_picked(), main.hands.held.size() + main.hands.carried.size()], [["", [], false], 1], "a finger that takes it out puts %s away" % tool)
				_tap(Drawers.tool(1 - side, tool).get_center())
				_touch(MOVED, finger, MIDDLE + Vector2(40, 0))
				check.same(main.drawers.picked, tool, "someone can pick it again meanwhile")
				_touch(ENDED, finger, _front(side, it[0]))
				_tap(Drawers.tool(1 - side, tool).get_center())
			_press(side, it[0])

func _the_eraser_puts_the_tool_away() -> void:
	for side in 2:
		for tool in Drawers.TOOLS:
			_tap(Drawers.tool(side, tool).get_center())
			var at := Drawers.eraser(side).get_center()
			_tap(at)
			check.same(_picked(), [tool, [tool], true], "a tap on the eraser leaves %s picked" % tool)
			var finger := _down(at)
			_touch(MOVED, finger, MIDDLE)
			check.same(_picked(), ["", [], false], "the eraser at side %d puts %s away when it leaves its rack" % [side, tool])
			_tap(Drawers.tool(1 - side, tool).get_center())
			_touch(MOVED, finger, MIDDLE + Vector2(40, 0))
			check.same(main.drawers.picked, tool, "someone can pick it again meanwhile")
			_touch(ENDED, finger, MIDDLE)
			_tap(Drawers.tool(side, tool).get_center())

func _a_line_goes_on() -> void:
	for side in 2:
		for it in [["track", "straight"], ["road", "street"], ["water", "water"], ["fence", "fence"]]:
			for by in ["drawer", "toy", "eraser"]:
				if by == "toy":
					_press(side, TRACK)
				_tap(Drawers.tool(side, it[0]).get_center())
				var line := _down(_seen(Vector2(6.5, 4.5)))
				_wait(200)
				_touch(MOVED, line, _seen(Vector2(7.5, 4.5)))
				var other := -1
				if by == "drawer":
					_press(side, TRACK)
				else:
					other = _down(_toy(side, TRACK, "cross") if by == "toy" else Drawers.eraser(side).get_center())
					_touch(MOVED, other, MIDDLE + Vector2(0, 300))
				check.same(main.drawers.picked, "", "%s is put away by the %s during a line" % [it[0], by])
				for x in [8.5, 9.5, 10.5, 11.5]:
					_touch(MOVED, line, _seen(Vector2(x, 4.5)))
				_touch(ENDED, line, _seen(Vector2(11.5, 4.5)))
				check.same(range(6, 11).map(func(x): return main.hands.layout.pieces.values().any(func(piece): return piece.kind == it[1] and piece.cell == Vector2i(x, 4))), [true, true, true, true, true], "the line of %s goes on to its end" % it[0])
				if other >= 0:
					_touch(CANCELED, other, MIDDLE)
				var count: int = main.hands.layout.pieces.size()
				var next := _down(_seen(Vector2(7.5, 7.5)))
				_wait(200)
				_touch(MOVED, next, _seen(Vector2(9.5, 7.5)))
				_touch(ENDED, next, _seen(Vector2(9.5, 7.5)))
				check.same(main.hands.layout.pieces.size(), count, "and the next finger draws none")
				main._press("clear")
				main.view.camera.look_at_floor(Drawers.TableCamera.START, Drawers.TableCamera.CELL)
				if by != "eraser":
					_press(side, TRACK)

func _no_line_from_a_control() -> void:
	for side in 2:
		_press(side, BIG)
		_press(side, GARDEN)
	_bring_trains(3)
	var controls: Array = main._covers().map(func(cover): return cover.get_center()) + [main.follow.shelf(main.hands.trains.all).position + Vector2(3, 3)]
	for tool in Drawers.TOOLS:
		for from in controls:
			if main.KEPT.has_point(from):
				continue
			main.drawers.picked = tool
			var finger := _down(from)
			_wait(100)
			for step in 8:
				_touch(MOVED, finger, from.lerp(MIDDLE, (step + 1) / 8.0))
			check.same(main.hands.strokes, {}, "no line of %s begins at %s" % [tool, from])
			_touch(CANCELED, finger, MIDDLE)
	check.same(main.hands.layout.pieces.size(), 48, "and nothing is drawn or lifted")

func _table_below() -> void:
	_press(0, GARDEN)
	var place := _toy(0, GARDEN, "bush")
	_press(0, GARDEN)
	var cell := Vector2i(main.view.camera.screen_to_ground(place).floor())
	main.hands.layout.put("switch_left", cell, 0)
	main.hands.layout.put("tree", cell + Vector2i(0, 1), 0)
	var before := Saved.to_text(main.hands)
	_press(0, GARDEN)
	_tap(_seen(Vector2(cell) + Vector2(0.5, 0.5)))
	var finger := _down(_seen(Vector2(cell) + Vector2(0.5, 0.5)))
	_wait(Feel.HOLD_TIME + 100)
	check.same([_held(), Saved.to_text(main.hands)], [[], before], "a finger on an open drawer leaves what lies below it, and neither turns nor lifts it")
	_touch(ENDED, finger, _seen(Vector2(cell) + Vector2(0.5, 0.5)))
	_press(0, GARDEN)
	check.same(Saved.to_text(main.hands), before, "and it is there when the drawer has closed")
	_tap(_seen(Vector2(cell) + Vector2(0.5, 0.5)))
	check.yes(Saved.to_text(main.hands) != before, "then a finger reaches it again")

## Letting go over any of the controls at the sides puts a toy away.
func _let_go() -> void:
	_press(0, GARDEN)
	_press(1, TRACK)
	var places := {"its own drawer": _toy(0, GARDEN, "barn"), "a drawer of another kind": _toy(1, TRACK, "cross"), "a rack": Drawers.tool(1, "road").get_center(), "a closed drawer": _front(0, BIG), "the front of an open one": _front(0, GARDEN)}
	for name in places:
		var finger := _down(_toy(0, GARDEN, "tree"))
		_touch(MOVED, finger, MIDDLE)
		_touch(MOVED, finger, places[name])
		_touch(ENDED, finger, places[name])
		check.same([_held(), _lying(), _shown(), main.drawers.picked], [[], [], [[0, GARDEN, 1], [1, TRACK, 1]], ""], "a toy that is let go over %s is put away, and opens, closes and picks nothing" % name)
		main.hands.layout.put("tree", Vector2i(8, 5), 0)
		finger = _down(_seen(Vector2(8.5, 5.5)))
		_wait(Feel.HOLD_TIME + 50)
		_touch(MOVED, finger, places[name])
		_touch(ENDED, finger, places[name])
		check.same([_held(), _lying()], [[], []], "and so is one from the table")
	for x in range(5, 12):
		main.hands.layout.put("straight", Vector2i(x, 7), 0)
	var rides := Fixture.slot(main.drawers, "express", 1)
	for goal in [rides, _front(0, RIDES)]:
		var finger := _down(rides)
		_touch(MOVED, finger, _seen(Vector2(8, 7.5)))
		_touch(ENDED, finger, _seen(Vector2(8, 7.5)))
		check.same(main.hands.trains.all.map(func(train): return train.engine), [3], "an express comes out of its drawer")
		finger = _down(_seen(main.hands.trains.cars(main.hands.trains.all[0])[0].origin))
		_wait(100)
		_touch(MOVED, finger, goal)
		_touch(ENDED, finger, goal)
		check.same([main.hands.trains.all.size(), main.hands.carried], [0, {}], "and goes back into one")

## The one shepherd, and the engines once all colors are in use, are pale.
func _nothing_left() -> void:
	var cabinet: Node3D = main.view._cabinet
	var shepherd := Fixture.slot(main.drawers, "shepherd")
	_frame()
	check.yes(cabinet.toys.shepherd.material_override == cabinet._wood, "the shepherd lies in his drawer")
	var finger := _down(shepherd)
	_touch(MOVED, finger, MIDDLE)
	_touch(ENDED, finger, MIDDLE)
	_frame()
	check.same([_lying(), cabinet.toys.shepherd.material_override == cabinet._pale, cabinet.toys.cow.material_override == cabinet._wood], [["shepherd"], true, true], "once he is out, his place is pale")
	finger = _down(shepherd)
	_touch(MOVED, finger, MIDDLE)
	check.same([_held(), main.seek.is_on], [[], true], "a second one is not to be had, and the first shows itself")
	_touch(ENDED, finger, MIDDLE)
	var steam := Fixture.slot(main.drawers, "steam")
	check.yes(cabinet._engines.all(func(cars): return cars[0].material_override == cabinet._wood), "the engines are there")
	_bring_trains(Trains.MOST)
	_frame()
	finger = _down(steam)
	_touch(MOVED, finger, MIDDLE)
	check.same([main.hands.carried, cabinet._engines.all(func(cars): return cars[0].material_override == cabinet._pale)], [{}, true], "with a train of each color they are pale, and no more come out")

func _edge_of_table() -> void:
	var edge: MeshInstance3D = main.view._cabinet._edge
	check.yes(not edge.visible, "without a tool the table has no colored edge")
	for tool in Drawers.TOOLS:
		_tap(Drawers.tool(0, tool).get_center())
		var colors: PackedColorArray = edge.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] if edge.visible else PackedColorArray()
		check.yes(colors.size() > 0 and colors[0].is_equal_approx(Drawers.TOOLS[tool].edge), "with %s its edge has that color" % tool)
	_tap(Drawers.tool(0, "fence").get_center())
	check.yes(not edge.visible, "and none again afterwards")

func _while_hidden() -> void:
	_press(0, TRACK)
	main.follow.hides = true
	check.same([main._is_in_drawers(Drawers.rack(0).get_center()), main._button_at(_front(0, BIG))], [false, ""], "where the controls are hidden, a finger is on the table")

func _after_restart() -> void:
	_press(0, TRACK)
	_tap(Drawers.tool(0, "road").get_center())
	main.hands.layout.put("tree", Vector2i(8, 5), 0)
	_wait(1000)
	main.free()
	_open(false)
	check.same([_lying(), _shown(), main.drawers.picked], [["tree"], [], ""], "after a restart the table is there, all drawers are closed and no tool is picked")

## Board can lose the pictures of an app that is not in front.
func _another_app() -> void:
	var sheet: SubViewport = main.view._cabinet._sheet
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	main.notification(main.NOTIFICATION_APPLICATION_PAUSED)
	main.notification(main.NOTIFICATION_APPLICATION_RESUMED)
	check.same(sheet.render_target_update_mode, SubViewport.UPDATE_ONCE, "when the game comes back, the drawers are drawn again")

## A line goes on below an open drawer only as far as it can be seen.
func _gliding() -> void:
	var left := main._room(Vector2(560, 700), Vector2.LEFT) as float
	_press(0, TRACK)
	check.same([left, main._room(Vector2(560, 700), Vector2.LEFT), main._room(Vector2(560, 300), Vector2.LEFT)], [496.0, 68.0, 496.0], "beside an open drawer, the floor begins to move at its edge, and elsewhere at the chest")

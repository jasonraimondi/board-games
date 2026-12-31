extends SceneTree

const Bot := preload("res://tests/bot.gd")
const Fixture := preload("res://tests/board_fixture.gd")
const Island := preload("res://island.gd")
const Rules := preload("res://rules.gd")
const Saved := preload("res://saved.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const MIDDLE := Vector2(960, 540)
const RED := Vector2(200, 270)
const BLUE := Vector2(1720, 270)
const WHITE := Vector2(1720, 810)
const PURPLE := Vector2(200, 810)
const START := Vector2(790, 736)
const EXIT := Vector2(1130, 736)
const MENU := Vector2(553, 928)
## The big button of the lower right place, and the same one of the upper right place, seen from there.
const WHITE_BUTTON := Vector2(1770, 1022)
const BLUE_BUTTON := Vector2(1670, 58)
const PIECE := 7

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var next_id := 100

func _init() -> void:
	# The SDK looks for its plugin once, when the Board autoload starts.
	Engine.register_singleton("BoardSDK", board)
	Saved.path = "user://table-test.save"
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	check.same(root.get_final_transform(), Transform2D.IDENTITY, "the window is as large as Board's screen")
	# Each reported touch then arrives at once, and not with the next frame.
	Input.use_accumulated_input = false
	seed(4)
	Saved.clear()
	_open()
	_settings_menu()
	_choosing_places()
	_two_taps()
	_two_fingers()
	_pieces_on_the_table()
	_a_turn()
	_putting_back()
	_robbing()
	_game_menu()
	await _whole_game([0, 1, 2, 3])
	await _whole_game([0, 1, 3])
	_broken_start()
	_free_corner()
	_nothing_covered()
	Saved.clear()
	check.finish(self, "Table")

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _reopen() -> void:
	main.free()
	_open()

func _down(id: int, at: Vector2, glyph := 0) -> void:
	board.report([[id, BEGAN, at.x, at.y, glyph]])

func _up(id: int, at: Vector2, glyph := 0) -> void:
	board.report([[id, ENDED, at.x, at.y, glyph]])

func _tap(at: Vector2) -> void:
	next_id += 1
	_down(next_id, at)
	_up(next_id, at + Vector2(3, 0))

func _tap_twice(at: Vector2) -> void:
	_tap(at)
	_tap(at)

static func _corner(corner: int) -> Vector2:
	return MIDDLE + Island.corner_at(corner)

static func _on_seat(place: int, at: Vector2) -> Vector2:
	return [Vector2(396, 528) - at, Vector2(1916, 528) - at, Vector2(1524, 552) + at, Vector2(4, 552) + at][place]

static func _card(place: int, resource: int) -> Vector2:
	return _on_seat(place, Vector2(46 + resource * 75, 208))

func _begin(seated: Array) -> void:
	Saved.clear()
	_reopen()
	for place in seated:
		_tap([RED, BLUE, WHITE, PURPLE][place])
	_tap(START)

func _settings_menu() -> void:
	main._process(0.016)
	check.same(board.contexts, [], "no menu before the services are bound")
	board.bound = true
	main._process(0.016)
	main._process(0.016)
	check.same(board.contexts, [{"gameName": "Hex Isle", "offerSaveOption": false}], "Board's settings button has a menu, once")
	_down(60, RED)
	board.pause_result_received.emit("RESUME", "", [])
	_up(60, RED)
	check.same([main.seated, board.quits], [[], 0], "a finger that was down when the menu opened does nothing, and Resume does not quit")
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 1, "Quit")

func _choosing_places() -> void:
	board.quits = 0
	_tap(EXIT)
	check.same(board.quits, 1, "Exit on the first screen")
	_tap(WHITE)
	_tap(RED)
	check.same([main.seated, main.message()], [[0, 2], "Tap your place"], "two are too few")
	_tap(PURPLE)
	check.same([main.seated, main.message()], [[0, 2, 3], "Tap Start"], "three are enough")
	_tap(PURPLE)
	check.same(main.seated, [0, 2], "a second tap gives the place back")
	_tap(PURPLE)
	_tap(Vector2(1920, 1080) - START)
	check.same([main.is_playing, main.game.players, main.game.phase], [true, 3, "outpost"], "the Start button of the far side")
	_begin([0, 1, 2, 3])
	check.same(main.game.players, 4, "four players")

func _two_taps() -> void:
	var name: String = main._name(main.game.turn)
	check.same(main.message(), name + ": place an outpost", "the first step")
	_tap(_corner(2) + Vector2(15, 12))
	check.same([main.game.outposts, main.chosen, main.message()], [{}, ["outpost", 2], name + ": tap it again"], "one tap only chooses")
	_tap(_corner(19))
	check.same([main.game.outposts, main.chosen], [{}, ["outpost", 19]], "a tap elsewhere chooses that instead")
	_tap(Vector2(700, 940))
	check.same([main.game.outposts, main.chosen], [{}, ["outpost", 19]], "a tap on the sea does nothing")
	next_id += 1
	_down(next_id, _corner(19))
	board.report([[next_id, MOVED, 700, 940]])
	_up(next_id, Vector2(700, 940))
	check.same(main.game.outposts, {}, "a finger that slides away builds nothing")
	_tap(_corner(19))
	check.same([main.game.outposts, main.message()], [{19: main.game.turn}, name + ": place a path"], "the second tap builds")
	var edge: int = Rules.corner_edges[19][0]
	_tap_twice(MIDDLE + Island.edge_at(edge))
	check.same(main.game.paths.keys(), [edge], "and a path")

func _two_fingers() -> void:
	_begin([0, 1, 2, 3])
	_down(1, _corner(2))
	_down(2, _corner(2) + Vector2(20, 0))
	_up(1, _corner(2))
	_up(2, _corner(2) + Vector2(20, 0))
	check.same([main.game.outposts, main.chosen], [{}, ["outpost", 2]], "two fingers at once on one place only choose it")
	_down(1, _corner(2))
	_down(2, _corner(2) + Vector2(20, 0))
	_up(1, _corner(2))
	_up(2, _corner(2) + Vector2(20, 0))
	check.same([main.game.outposts.keys(), main.game.phase], [[2], "path"], "and together confirm it once")
	_begin([0, 1, 2, 3])
	_down(1, _corner(2))
	_down(2, _corner(40))
	_up(2, _corner(40))
	_up(1, _corner(2))
	check.same([main.game.outposts, main.chosen], [{}, ["outpost", 2]], "two fingers on two places: the last one is chosen")

func _pieces_on_the_table() -> void:
	_begin([0, 1, 2, 3])
	for time in 2:
		_down(30, _corner(2), PIECE)
		_up(30, _corner(2), PIECE)
	check.same([main.game.outposts, main.chosen], [{}, []], "a Piece neither chooses nor builds")
	_down(30, MENU, PIECE)
	_tap_twice(_corner(2))
	check.same(main.game.outposts.keys(), [2], "a finger plays on beside a Piece")
	_up(30, MENU, PIECE)
	check.same(main.is_menu_open, false, "a Piece opens no menu")

## White, the third of four players, in the middle of a game.
func _deal(phase: String, hand := [0, 0, 0, 0, 0]) -> void:
	_begin([0, 1, 2, 3])
	main.game.turn = 2
	main.game.phase = phase
	main.game.hands[2] = hand
	main.game.ports = {}
	main.refresh()

func _a_turn() -> void:
	_deal("roll")
	check.same(main.message(), "White: roll the dice", "the turn")
	_tap(BLUE_BUTTON)
	check.same(main.game.phase, "roll", "nobody else can roll")
	_tap(WHITE_BUTTON)
	check.same(main.game.dice.size(), 2, "the dice are rolled")
	_deal("build", [6, 1, 1, 1, 0])
	main.game.outposts[2] = 2
	main.game.paths[Rules.corner_edges[2][0]] = 2
	main.refresh()
	check.same(main.message(), "White: build, trade or end", "what is left to do")
	_tap(_card(2, 1))
	check.same(main.seats[2].give, -1, "1 brick is not enough for a trade")
	_tap(_card(2, 0))
	_tap(_card(2, 4))
	check.same([main.seats[2].give, main.seats[2].take, main.game.hands[2]], [0, 4, [6, 1, 1, 1, 0]], "4 wood for 1 ore, not yet done")
	_tap(_on_seat(2, Vector2(178, 470)))
	check.same([main.seats[2].give, main.game.hands[2]], [-1, [6, 1, 1, 1, 0]], "Cancel")
	_tap(_card(2, 0))
	_tap(_card(2, 4))
	_tap(_on_seat(2, Vector2(318, 470)))
	check.same([main.seats[2].give, main.game.hands[2]], [-1, [2, 1, 1, 1, 1]], "Trade")
	var edge: int = main.game.places("path")[0]
	_tap_twice(MIDDLE + Island.edge_at(edge))
	check.same([main.game.paths[edge], main.game.hands[2]], [2, [1, 0, 1, 1, 1]], "a path for 1 wood and 1 brick")
	check.same(main.message(), "White: end your turn", "nothing else can be done")
	_tap(WHITE_BUTTON)
	check.same(main.game.turn, 2, "one tap does not end the turn")
	_tap(WHITE_BUTTON)
	check.same([main.game.turn, main.message()], [3, "Purple: roll the dice"], "the second one does")
	_reopen()
	check.same([main.is_playing, main.seated, main.game.turn, main.game.hands[2], main.game.paths[edge]],
		[true, [0, 1, 2, 3], 3, [1, 0, 1, 1, 1], 2], "the game is still there after a restart")

func _putting_back() -> void:
	_deal("discard", [8, 0, 0, 0, 0])
	main.game.hands[1] = [0, 5, 4, 0, 0]
	main.game.owed = [0, 4, 4, 0]
	main.refresh()
	check.same(main.message(), "Blue and White: put cards back", "the table waits for two")
	for time in 3:
		_down(1, _card(1, 1))
		_down(2, _card(2, 0))
		_up(1, _card(1, 1))
		_up(2, _card(2, 0))
	check.same([main.seats[1].back, main.seats[2].back], [[0, 3, 0, 0, 0], [3, 0, 0, 0, 0]], "two players choose cards at once")
	_tap(_on_seat(1, Vector2(318, 470)))
	check.same(main.game.owed, [0, 4, 4, 0], "3 of 4 cards are not enough")
	_tap(_card(1, 2))
	_tap(_card(1, 2))
	check.same(main.seats[1].back, [0, 3, 1, 0, 0], "no more than 4")
	_tap(_on_seat(1, Vector2(318, 470)))
	check.same([main.game.hands[1], main.message(), main.seats[2].back], [[0, 2, 3, 0, 0], "White: put cards back", [3, 0, 0, 0, 0]],
		"Blue is done, and White's choice stays")
	_tap(_on_seat(2, Vector2(178, 470)))
	check.same(main.seats[2].back, [0, 0, 0, 0, 0], "Clear")
	for time in 4:
		_tap(_card(2, 0))
	_tap(_on_seat(2, Vector2(318, 470)))
	check.same([main.game.hands[2], main.message()], [[4, 0, 0, 0, 0], "White: move the bandit"], "then the bandit")

func _robbing() -> void:
	_deal("bandit")
	main.game.bandit = 9
	main.game.outposts = {2: 0, 0: 3}
	main.game.hands[0] = [1, 0, 0, 0, 0]
	main.game.hands[3] = [0, 0, 0, 1, 0]
	main.refresh()
	_tap(MIDDLE + Island.tile_at(0))
	check.same(main.game.bandit, 9, "one tap leaves the bandit")
	_tap(MIDDLE + Island.tile_at(0))
	check.same([main.game.bandit, main.message()], [0, "White: choose whom to rob"], "two victims")
	var purple := _on_seat(2, Vector2(314, 470))
	_tap(purple)
	check.same(main.game.phase, "steal", "one tap robs nobody")
	_tap(purple)
	check.same([main.game.hands[2], main.game.hands[3], main.game.phase], [[0, 0, 0, 1, 0], [0, 0, 0, 0, 0], "build"], "Purple loses the card")

func _game_menu() -> void:
	_deal("build")
	board.quits = 0
	_tap(MENU)
	check.same([main.is_menu_open, main.overlay.visible], [true, true], "the menu")
	_tap(WHITE_BUTTON)
	_tap(WHITE_BUTTON)
	check.same(main.game.turn, 2, "the game waits under the menu")
	_tap(Vector2(735, 736))
	check.same([main.is_menu_open, main.overlay.visible], [false, false], "Keep playing")
	_tap(MENU)
	_tap(Vector2(1185, 736))
	check.same(board.quits, 1, "Exit")
	_tap(MIDDLE + Vector2(0, 196))
	check.same(main.is_playing, true, "one tap on New game keeps the old one")
	_tap(MIDDLE + Vector2(0, 196))
	check.same([main.is_playing, main.seated, main.game.paths], [false, [0, 1, 2, 3], {}], "the second tap leads to the places")

## A whole game by touch alone, drawn at every step.
func _whole_game(seated: Array) -> void:
	_begin(seated)
	var steps := 0
	while main.game.phase != "over" and steps < 3000:
		steps += 1
		var game: Rules = main.game
		var before := game.state().hash()
		var place: int = seated[game.turn]
		var next := Bot.step(game)
		match next[0]:
			"roll": _tap(_on_seat(place, Vector2(246, 470)))
			"end": _tap_twice(_on_seat(place, Vector2(246, 470)))
			"tile": _tap_twice(MIDDLE + Island.tile_at(next[1]))
			"steal":
				var victims := game.victims()
				_tap_twice(_on_seat(place, main.seats[place]._button(victims.find(next[1]), victims.size()).get_center()))
			"trade":
				_tap(_card(place, next[1][0]))
				_tap(_card(place, next[1][1]))
				_tap(_on_seat(place, Vector2(318, 470)))
			"discard":
				var cards := Bot.cards_to_put_back(game, next[1])
				for resource in 5:
					for time in cards[resource]:
						_tap(_card(seated[next[1]], resource))
				_tap(_on_seat(seated[next[1]], Vector2(318, 470)))
			_: _tap_twice(MIDDLE + Island.spot_of(next))
		if game.state().hash() == before:
			check.yes(false, "the taps for %s in %s do nothing" % [next, game.phase])
			break
		await process_frame
	check.same(main.game.phase, "over", "a game of %d ends by touch" % seated.size())
	var name: String = main._name(main.game.turn)
	check.yes(main.message().begins_with(name + " wins with 1"), "the winner")
	check.same(main.overlay.visible, false, "the final island stays in view")
	_reopen()
	check.yes(main.message().begins_with(name + " wins with 1"), "the winner is still there after a restart")
	var loser: int = seated[(main.game.turn + 1) % seated.size()]
	_tap(_on_seat(loser, Vector2(246, 470)))
	check.same(main.is_playing, true, "one tap on New game keeps the end in view")
	_tap(_on_seat(loser, Vector2(246, 470)))
	check.same([main.is_playing, main.seated], [false, seated], "any player can start a new game with a second tap")

func _broken_start() -> void:
	board.quits = 0
	board.model_works = false
	Saved.clear()
	_reopen()
	check.same(main.message(), "Board cannot read touches. The game closes in 15 seconds.", "no touches")
	board.model_works = true
	FileAccess.open(Saved.path, FileAccess.WRITE).store_string("{\"version\": 1, \"gam")
	_reopen()
	check.same(main.is_playing, false, "half a saved game starts anew")
	FileAccess.open(Saved.path, FileAccess.WRITE).store_string("{\"version\": 0}")
	_reopen()
	check.same(main.is_playing, false, "a saved game of another version")

func _free_corner() -> void:
	var settings := Rect2(1824, 16, 80, 80)
	for phase in ["roll", "discard", "steal", "build", "over"]:
		_deal(phase)
		main.game.turn = 1
		main.game.owed = [0, 4, 0, 0]
		main.game.outposts = {2: 0, 0: 3, 4: 2}
		main.game.bandit = 0
		for player in [0, 2, 3]:
			main.game.hands[player] = [1, 0, 0, 0, 0]
		main.game.hands[1] = [8, 0, 0, 0, 0]
		main.refresh()
		for x in range(1824, 1905, 8):
			for y in range(16, 97, 8):
				if main._target_at(Vector2(x, y)):
					check.yes(false, "%s lies under Board's settings button at %d, %d" % [main._target_at(Vector2(x, y)), x, y])
		for button in main.seats[1].buttons().values():
			var on_screen: Rect2 = main.seats[1].transform * button[0]
			check.yes(not on_screen.intersects(settings), "%s keeps clear of the settings button" % phase)

## The largest pieces on every corner and edge leave the numbers, symbols and port signs free, and the signs leave the strips free.
func _nothing_covered() -> void:
	var signs := []
	for tile in Rules.tile_spots.size():
		var middle := Island.tile_at(tile)
		signs.append(["the number of tile %d" % tile, middle, Island.TOKEN])
		for side in [-1, 1]:
			signs.append(["a symbol of tile %d" % tile, middle + Vector2(side * Island.SYMBOL_AT, 0), Island.SYMBOL])
	for step in Rules.PORT_STEPS:
		var spot := Island.port_at(Rules.coast[step])
		signs.append(["the port at coast edge %d" % step, spot, Island.PORT])
		check.yes(Rect2(476, 82, 968, 916).encloses(Rect2(MIDDLE + spot, Vector2.ZERO).grow(Island.PORT)), "port %d is clear of the strips" % step)
		check.yes(not main.MENU.intersects(Rect2(MIDDLE + spot, Vector2.ZERO).grow(Island.PORT)), "port %d is clear of the menu" % step)
	for sign in signs:
		for corner in Rules.corner_spots.size():
			if Island.corner_at(corner).distance_to(sign[1]) < Island.TOWN + sign[2]:
				check.yes(false, "a town on corner %d covers %s" % [corner, sign[0]])
		for ends in Rules.edges:
			var near := Geometry2D.get_closest_point_to_segment(sign[1], Island.corner_at(ends[0]), Island.corner_at(ends[1]))
			if near.distance_to(sign[1]) < Island.PATH + sign[2] - 0.01:
				check.yes(false, "a path on edge %s covers %s" % [ends, sign[0]])

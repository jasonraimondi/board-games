extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
const Island := preload("res://island.gd")
const MacTable := preload("res://tests/mac_table.gd")
const Seat := preload("res://seat.gd")
const View := preload("res://view.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const MIDDLE := Vector2(960, 540)
const ISLAND := Vector2(918, 540)
const RED := Vector2(200, 270)
const BLUE := Vector2(1720, 270)
const WHITE := Vector2(1720, 810)
const PURPLE := Vector2(200, 810)
const START := Vector2(790, 906)
const EXIT := Vector2(1130, 906)
const MENU := Vector2(553, 928)
## The big button of the lower right place, its right half, and the big button of the upper right place.
const WHITE_BUTTON := Vector2(1770, 1022)
const WHITE_END := Vector2(1842, 1022)
const BLUE_BUTTON := Vector2(1670, 58)
const PIECE := 7

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var table := MacTable.new()
var main: Node2D
var next_id := 100

func _init() -> void:
	# The SDK looks for its plugin once, when the Board autoload starts.
	Engine.register_singleton("BoardSDK", board)
	Engine.register_singleton("HexIsle", table)
	table.folder = ProjectSettings.globalize_path("user://table-test")
	table.port = 8778
	DirAccess.make_dir_recursive_absolute(table.folder)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	check.same(root.get_final_transform(), Transform2D.IDENTITY, "the window is as large as Board's screen")
	# Each reported touch then arrives at once, and not with the next frame.
	Input.use_accumulated_input = false
	_clear()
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
	_offers()
	_action_cards()
	_secret_hands()
	_secret_action_cards()
	_a_phone_comes_and_goes()
	await _whole_game([0, 1, 2, 3])
	await _whole_game([0, 1, 3])
	_broken_start()
	_free_corner()
	_nothing_covered()
	_clear()
	_no_rules()
	main.free()
	table.close()
	check.finish(self, "Table")

func _file() -> String:
	return table.folder + "/table.json"

func _clear() -> void:
	DirAccess.remove_absolute(_file())

## Changes the game behind the table, as {key: value} of its file.
func _change(changes: Dictionary) -> void:
	table.ask("load " + JSON.stringify(changes))
	main.look()

func _phone(number: int, command := "") -> String:
	var found := table.ask("phone %d %s" % [number, command] if command else "phone %d" % number)
	main.look()
	return found

func _hands() -> Array:
	return View.whole(JSON.parse_string(table.ask("state"))).hands

func _hand(player: int) -> Array:
	return main.game.open[player].hand

## Taps a button where it is drawn now, and again if it needs that.
func _press(place: int, id: String) -> void:
	var all: Dictionary = main.seats[place].buttons()
	if not all.has(id):
		check.yes(false, "%s has no button %s" % [place, id])
		return
	var at: Vector2 = main.seats[place].transform * all[id][0].get_center()
	_tap(at)
	if Seat.needs_second_tap(id):
		_tap(at)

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
	return ISLAND + Island.corner_at(corner)

static func _on_seat(place: int, at: Vector2) -> Vector2:
	return [Vector2(396, 528) - at, Vector2(1916, 528) - at, Vector2(1524, 552) + at, Vector2(4, 552) + at][place]

static func _card(place: int, resource: int) -> Vector2:
	return _on_seat(place, Vector2(46 + resource * 75, 208))

func _begin(seated: Array) -> void:
	_clear()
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
	check.same([main.game.seated, board.quits], [[], 0], "a finger that was down when the menu opened does nothing, and Resume does not quit")
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 1, "Quit")

func _choosing_places() -> void:
	board.quits = 0
	_tap(EXIT)
	check.same(board.quits, 1, "Exit on the first screen")
	_tap(WHITE)
	_tap(RED)
	check.same([main.game.seated, main.message()], [[0, 2], "Tap your place, or scan"], "two are too few")
	_tap(PURPLE)
	check.same([main.game.seated, main.message()], [[0, 2, 3], "Tap Start"], "three are enough")
	_tap(PURPLE)
	check.same(main.game.seated, [0, 2], "a second tap gives the place back")
	_tap(PURPLE)
	_tap(Vector2(1920, 1080) - START)
	check.same([main.game.is_playing, main.game.people.size(), main.game.phase], [true, 3, "outpost"], "the Start button of the far side")
	_begin([0, 1, 2, 3])
	check.same(main.game.people.size(), 4, "four players")

func _two_taps() -> void:
	var name: String = main._name(main.game.turn)
	check.same(main.message(), name + ": place an outpost", "the first step")
	_tap(_corner(2) + Vector2(15, 12))
	check.same([main.game.outposts, main.chosen, main.message()], [{}, ["outpost", 2], name + ": tap it again"], "one tap only chooses")
	_tap(_corner(19))
	check.same([main.game.outposts, main.chosen], [{}, ["outpost", 19]], "a tap elsewhere chooses that instead")
	_tap(Vector2(658, 940))
	check.same([main.game.outposts, main.chosen], [{}, ["outpost", 19]], "a tap on the sea does nothing")
	next_id += 1
	_down(next_id, _corner(19))
	board.report([[next_id, MOVED, 700, 940]])
	_up(next_id, Vector2(700, 940))
	check.same(main.game.outposts, {}, "a finger that slides away builds nothing")
	_tap(_corner(19))
	check.same([main.game.outposts, main.message()], [{19: main.game.turn}, name + ": place a path"], "the second tap builds")
	var edge: int = _edges_at(19)[0]
	_tap_twice(ISLAND + Island.edge_at(edge))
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

static func _edges_at(corner: int) -> Array:
	return range(View.edges.size()).filter(func(edge): return corner in View.edges[edge])

## White, the third of four players, in the middle of a game.
func _deal(phase: String, hand := [0, 0, 0, 0, 0], changes := {}) -> void:
	_begin([0, 1, 2, 3])
	var game := {"turn": 2, "phase": phase.to_upper(), "dice": [] if phase == "roll" else [4, 5], "hands": [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0], hand, [0, 0, 0, 0, 0]], "ports": []}
	game.merge(changes, true)
	_change(game)

func _a_turn() -> void:
	_deal("roll")
	check.same(main.message(), "White: roll the dice", "the turn")
	_tap(BLUE_BUTTON)
	check.same(main.game.phase, "roll", "nobody else can roll")
	_tap(WHITE_BUTTON)
	check.same(main.game.dice.size(), 2, "the dice are rolled")
	_deal("build", [6, 1, 1, 1, 0], {"outposts": [[2, 2]], "paths": [[_edges_at(2)[0], 2]]})
	check.same(main.message(), "White: build, trade or end", "what is left to do")
	_tap(_card(2, 1))
	check.same(main.seats[2].give, -1, "1 brick is not enough for a trade")
	_tap(_card(2, 0))
	_tap(_card(2, 4))
	check.same([main.seats[2].give, main.seats[2].take, _hand(2)], [0, 4, [6, 1, 1, 1, 0]], "4 wood for 1 ore, not yet done")
	_tap(_on_seat(2, Vector2(178, 470)))
	check.same([main.seats[2].give, _hand(2)], [-1, [6, 1, 1, 1, 0]], "Cancel")
	_tap(_card(2, 0))
	_tap(_card(2, 4))
	_tap(_on_seat(2, Vector2(318, 470)))
	check.same([main.seats[2].give, _hand(2)], [-1, [2, 1, 1, 1, 1]], "Trade")
	var edge: int = main.game.places("path")[0]
	_tap_twice(ISLAND + Island.edge_at(edge))
	check.same([main.game.paths[edge], _hand(2)], [2, [1, 0, 1, 1, 1]], "a path for 1 wood and 1 brick")
	check.same(main.message(), "White: build, trade or end", "1 wool, 1 grain and 1 ore still buy a card")
	_tap(WHITE_END)
	check.same(main.game.turn, 2, "one tap does not end the turn")
	_tap(WHITE_END)
	check.same([main.game.turn, main.message()], [3, "Purple: roll the dice"], "the second one does")
	_reopen()
	check.same([main.game.is_playing, main.game.seated, main.game.turn, _hand(2), main.game.paths[edge]],
		[true, [0, 1, 2, 3], 3, [1, 0, 1, 1, 1], 2], "the game is still there after a restart")

func _putting_back() -> void:
	_deal("discard", [8, 0, 0, 0, 0], {"hands": [[0, 0, 0, 0, 0], [0, 5, 4, 0, 0], [8, 0, 0, 0, 0], [0, 0, 0, 0, 0]], "owed": [0, 4, 4, 0]})
	check.same(main.message(), "Blue and White: put cards back", "the table waits for two")
	for time in 3:
		_down(1, _card(1, 1))
		_down(2, _card(2, 0))
		_up(1, _card(1, 1))
		_up(2, _card(2, 0))
	check.same([main.seats[1].picked, main.seats[2].picked], [[0, 3, 0, 0, 0], [3, 0, 0, 0, 0]], "two players choose cards at once")
	_tap(_on_seat(1, Vector2(318, 470)))
	check.same(main.game.people[1].owed, 4, "3 of 4 cards are not enough")
	_tap(_card(1, 2))
	_tap(_card(1, 2))
	check.same(main.seats[1].picked, [0, 3, 1, 0, 0], "no more than 4")
	_tap(_on_seat(1, Vector2(318, 470)))
	check.same([_hand(1), main.message(), main.seats[2].picked], [[0, 2, 3, 0, 0], "White: put cards back", [3, 0, 0, 0, 0]],
		"Blue is done, and White's choice stays")
	_tap(_on_seat(2, Vector2(178, 470)))
	check.same(main.seats[2].picked, [0, 0, 0, 0, 0], "Clear")
	for time in 4:
		_tap(_card(2, 0))
	_tap(_on_seat(2, Vector2(318, 470)))
	check.same([_hand(2), main.message()], [[4, 0, 0, 0, 0], "White: move the bandit"], "then the bandit")

func _robbing() -> void:
	_deal("bandit", [0, 0, 0, 0, 0], {"bandit": 9, "outposts": [[2, 0], [0, 3]], "hands": [[1, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 1, 0]]})
	_tap(ISLAND + Island.tile_at(0))
	check.same(main.game.bandit, 9, "one tap leaves the bandit")
	_tap(ISLAND + Island.tile_at(0))
	check.same([main.game.bandit, main.message()], [0, "White: choose whom to rob"], "two victims")
	var purple := _on_seat(2, Vector2(314, 470))
	_tap(purple)
	check.same(main.game.phase, "steal", "one tap robs nobody")
	_tap(purple)
	check.same([_hand(2), _hand(3), main.game.phase], [[0, 0, 0, 1, 0], [0, 0, 0, 0, 0], "build"], "Purple loses the card")

func _game_menu() -> void:
	_deal("build")
	board.quits = 0
	_tap(MENU)
	check.same([main.is_menu_open, main.overlay.visible], [true, true], "the menu")
	_tap(WHITE_END)
	_tap(WHITE_END)
	check.same(main.game.turn, 2, "the game waits under the menu")
	_tap(Vector2(735, 906))
	check.same([main.is_menu_open, main.overlay.visible], [false, false], "Keep playing")
	_tap(MENU)
	_tap(Vector2(1185, 906))
	check.same(board.quits, 1, "Exit")
	_tap(Vector2(960, 906))
	check.same(main.game.is_playing, true, "one tap on New game keeps the old one")
	_tap(Vector2(960, 906))
	check.same([main.game.is_playing, main.game.seated, main.game.paths], [false, [0, 1, 2, 3], {}], "the second tap leads to the places")

## White offers to three players with open cards.
func _offers() -> void:
	_deal("build", [2, 0, 0, 0, 0], {"hands": [[0, 0, 0, 0, 1], [0, 0, 2, 0, 0], [2, 0, 0, 0, 0], [0, 0, 0, 0, 0]]})
	_press(2, "offer")
	_tap(_card(2, 1))
	_tap(_card(2, 0))
	check.same(main.seats[2].deal.give, [1, 0, 0, 0, 0], "only cards that are there")
	_press(2, "next")
	_tap(_card(2, 0))
	_tap(_card(2, 4))
	check.same(main.seats[2].deal.get, [0, 0, 0, 0, 1], "not wood for wood")
	_press(2, "ask")
	check.same(main.message(), "Red, Blue and Purple: answer White", "the table waits for the others")
	check.same([main.seats[0].buttons().has("yes"), main.seats[1].buttons().has("yes")], [true, false], "only Red has ore")
	_press(3, "no")
	_press(0, "yes")
	_press(1, "other")
	_tap(_card(1, 2))
	_tap(_card(1, 2))
	_press(1, "next")
	_tap(_card(1, 0))
	_press(1, "ask")
	check.same(main.message(), "White: choose a trade", "all have answered")
	check.same(_hands(), [[0, 0, 0, 0, 1], [0, 0, 2, 0, 0], [2, 0, 0, 0, 0], [0, 0, 0, 0, 0]], "no card has moved")
	var at: Vector2 = main.seats[2].transform * main.seats[2]._row(1).get_center()
	_tap(at)
	check.same(main.game.offer.is_empty(), false, "one tap does not trade")
	_tap(at)
	check.same([_hands(), main.message()], [[[0, 0, 0, 0, 1], [1, 0, 0, 0, 0], [1, 0, 2, 0, 0], [0, 0, 0, 0, 0]], "White: end your turn"], "2 wool for 1 wood with Blue")
	_press(2, "offer")
	_tap(_card(2, 0))
	_press(2, "next")
	_tap(_card(2, 3))
	_press(2, "ask")
	_press(2, "withdraw")
	check.same([main.game.offer, _hand(2)], [{}, [1, 0, 2, 0, 0]], "White takes the offer back")

## The action cards of White, by kind, as the game keeps them.
func _with_actions(held: Array, changes := {}) -> Dictionary:
	var found := {"stack": [0, 0, 1], "held": [[], [], held, []], "fresh": 0, "played": null, "isActing": false, "freePaths": 0, "seized": -1,
		"guards": [0, 0, 0, 0], "guardHolder": -1}
	found.merge(changes, true)
	return {"actions": found}

const GUARD := 0
const FREE_PATHS := 1
const BOUNTY := 2
const SEIZURE := 3
const HIDDEN_POINT := 4

func _action_cards() -> void:
	_deal("build", [0, 0, 1, 1, 1], _with_actions([]))
	_press(2, "actions")
	_press(2, "buy")
	check.same([_hand(2), main.game.open[2].actions, main.game.stack], [[0, 0, 0, 0, 0], [1, 0, 0, 0, 0], 2], "White buys a card and sees it")
	check.same(main.seats[2].buttons().keys(), ["hide actions"], "it cannot be played yet")
	_press(2, "hide actions")
	check.same(main.message(), "White: end your turn", "nothing else can be done")
	_deal("roll", [0, 0, 0, 0, 0], _with_actions([GUARD, FREE_PATHS, HIDDEN_POINT], {"guards": [2, 0, 2, 0]}))
	check.same(main.seats[2].buttons().keys(), ["actions", "roll"], "a card can come before the roll")
	_press(2, "actions")
	check.same(main.seats[2].buttons().keys(), ["hide actions", "play 0"], "there is no place for a path, and a Hidden Point is never played")
	var guard: Vector2 = main.seats[2].transform * main.seats[2]._action_row(0, 3).get_center()
	_tap(guard)
	check.same(main.game.phase, "roll", "one tap plays nothing")
	_tap(guard)
	check.same([main.message(), main.game.people[2].guards, main.game.guard_holder, main.game.people[2].points],
		["White played Guard: move the bandit", 3, 2, 2], "the third Guard is the Largest Guard")
	_tap_twice(ISLAND + Island.tile_at(3))
	check.same([main.message(), main.seats[2].buttons().keys()], ["White: roll the dice", ["actions", "roll"]], "back to the roll")
	_press(2, "roll")
	check.same(main.game.dice.size(), 2, "and the dice roll")
	_deal("build", [0, 0, 0, 0, 0], _with_actions([FREE_PATHS]).merged({"outposts": [[2, 2]]}))
	_press(2, "actions")
	_press(2, "play 1")
	check.same([main.message(), main.seats[2].buttons()], ["White played Free Paths: place 2 paths", {}], "two free paths")
	var edges := _edges_at(2)
	_tap_twice(ISLAND + Island.edge_at(edges[0]))
	check.same(main.message(), "White played Free Paths: 1 more path", "one more")
	_reopen()
	check.same(main.message(), "White played Free Paths: 1 more path", "also after a restart")
	_tap_twice(ISLAND + Island.edge_at(edges[1]))
	check.same([main.message(), main.game.paths], ["White: end your turn", {edges[0]: 2, edges[1]: 2}], "then the turn goes on")
	_deal("build", [0, 0, 0, 0, 0], _with_actions([BOUNTY, BOUNTY]).merged({"hands": [[18, 19, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]]}))
	_press(2, "actions")
	_press(2, "play 2")
	check.same(main.message(), "White played Bounty: take 2 cards", "a Bounty")
	for resource in [1, 0, 0]:
		_tap(_card(2, resource))
	check.same(main.seats[2].picked, [2, 0, 0, 0, 0], "no brick is left")
	_press(2, "take")
	check.same([main.message(), main.game.phase], ["The supply has only one of these", "bounty"], "and only one wood")
	main.note_until = 0
	main.look()
	_press(2, "clear")
	_tap(_card(2, 0))
	_tap(_card(2, 4))
	_press(2, "take")
	check.same([_hand(2), main.game.phase], [[1, 0, 0, 0, 1], "build"], "one wood and one ore")
	_press(2, "actions")
	check.same(main.seats[2].buttons().keys(), ["hide actions"], "one card in a turn")
	_deal("build", [0, 0, 0, 0, 0], _with_actions([SEIZURE]).merged({"hands": [[0, 0, 3, 0, 0], [1, 0, 1, 0, 0], [0, 0, 1, 0, 0], [0, 0, 0, 2, 0]]}))
	_press(2, "actions")
	_press(2, "play 3")
	check.same(main.message(), "White played Seizure: name a resource", "a Seizure")
	_tap(_card(2, 2))
	check.same(main.game.phase, "seizure", "one tap takes nothing")
	_tap(_card(2, 2))
	check.same(_hands(), [[0, 0, 0, 0, 0], [1, 0, 0, 0, 0], [0, 0, 5, 0, 0], [0, 0, 0, 2, 0]], "all wool")
	_deal("build", [0, 0, 0, 0, 0], _with_actions([]).merged({"turn": 1}))
	check.same(main.seats[2].buttons(), {}, "nothing to do and nothing to see")
	_change(_with_actions([HIDDEN_POINT]))
	_press(2, "actions")
	check.same(main.seats[2].buttons().keys(), ["hide actions"], "an open hand can be read in another turn too")
	_press(2, "hide actions")
	check.same(main.seats[2].buttons().keys(), ["actions"], "Back")
	_press(2, "actions")
	check.same(_phone(6, "sit:2"), "200", "a phone asks for White")
	_press(2, "let in")
	check.same([main.seats[2].is_showing_actions, main.seats[2].buttons()], [false, {}], "with a phone the cards leave the table")
	table.ask("phones")
	_deal("build", [0, 0, 1, 1, 1], _with_actions([], {"stack": [HIDDEN_POINT], "held": [[HIDDEN_POINT], [], [HIDDEN_POINT], []]}).merged({"towns": [[0, 2], [20, 2], [30, 2], [40, 2]]}))
	_press(2, "actions")
	check.same(main.game.people[2].points, 8, "Hidden Points do not count in the open")
	_press(2, "buy")
	check.same([main.message(), main.game.people[0].hiddenPoints], ["White wins with 10 points!", 1], "the second one wins, and Red shows one")
	check.same(main.seats[2].buttons().keys(), ["again"], "White's place shows the winner")

func _secret_action_cards() -> void:
	var cards := _with_actions([GUARD, SEIZURE])
	_with_phones("build", cards.merged({"hands": [[0, 0, 0, 0, 0], [0, 3, 0, 0, 0], [0, 0, 1, 1, 0], [0, 0, 0, 0, 0]]}))
	check.same([main.game.open[2], main.game.people[2].actions, main.seats[2].buttons().keys()], [null, 2, ["buy", "end"]], "the table knows how many action cards")
	_press(2, "buy")
	check.same(main.message(), "White: not possible now", "it does not say that ore is missing")
	main.note_until = 0
	main.look()
	_change({"hands": [[0, 0, 0, 0, 0], [0, 3, 0, 0, 0], [0, 0, 1, 1, 1], [0, 0, 0, 0, 0]]})
	_press(2, "buy")
	check.same([main.game.people[2].actions, main.game.people[2].cards, main.game.open[2]], [3, 0, null], "White buys on the table, and the card stays a secret")
	check.same(_phone(2, "action:%d:3" % main.game.step), "200", "White plays on the phone")
	check.same([main.message(), main.seats[2].buttons().size()], ["White played Seizure: name a resource", 5], "the resource can be named on the table")
	_press(2, "seize 1")
	check.same([main.game.people[2].cards, main.game.people[1].cards, main.game.phase], [3, 0, "build"], "three brick from Blue")
	_with_phones("build", _with_actions([BOUNTY]))
	_phone(2, "action:%d:2" % main.game.step)
	check.same([main.message(), main.seats[2].buttons()], ["White played Bounty: take 2 cards", {}], "the cards of a Bounty are chosen on the phone alone")

## White and Blue have phones, Red and Purple play on the table.
func _with_phones(phase: String, changes := {}) -> void:
	_clear()
	_reopen()
	table.ask("phones")
	check.same([_phone(1, "sit:1"), _phone(2, "sit:2")], ["200", "200"], "two phones take places")
	_tap(RED)
	_tap(PURPLE)
	_tap(BLUE)
	check.same([main.game.seated, main.game.phones], [[0, 1, 2, 3], [1, 2]], "a tap does not take the place of a phone")
	_tap(START)
	var game := {"turn": 2, "phase": phase.to_upper(), "dice": [] if phase == "roll" else [4, 5], "ports": []}
	game.merge(changes, true)
	_change(game)

func _secret_hands() -> void:
	var hands := [[0, 0, 0, 0, 1], [0, 3, 0, 0, 0], [0, 0, 5, 0, 0], [0, 0, 0, 0, 0]]
	var edge: int = _edges_at(2)[0]
	_with_phones("build", {"hands": hands, "outposts": [[2, 2]]})
	check.same([main.game.open[1], main.game.open[2], main.game.people[2].cards], [null, null, 5], "the table knows how many cards, not which")
	check.same([main.message(), main.seats[2].buttons().keys()], ["White: build, trade or end", ["buy", "end"]], "nothing on the table tells what White can do")
	check.same(edge in main.game.places("path"), true, "a path fits here, paid for or not")
	_tap_twice(ISLAND + Island.edge_at(edge))
	check.same([main.game.paths, main.message()], [{}, "White: not possible now"], "White has no wood, and the table does not say so")
	main.note_until = 0
	main.look()
	_change({"hands": [[0, 0, 0, 0, 1], [0, 3, 0, 0, 0], [1, 1, 5, 0, 0], [0, 0, 0, 0, 0]]})
	_tap_twice(ISLAND + Island.edge_at(edge))
	check.same([main.game.paths, main.game.people[2].cards], [{edge: 2}, 5], "White builds on the table too")
	check.same(_phone(2, "offer:%d:0,0,1,0,0:0,0,0,0,1" % main.game.step), "200", "White offers from the phone")
	check.same([main.game.offer.get, main.seats[0].buttons().keys(), main.seats[1].buttons().keys()], [[0, 0, 0, 0, 1], ["no", "other", "yes"], ["no"]],
		"Red needs to see the offer and can answer it, and Blue can only say no here")
	_press(0, "yes")
	_press(1, "no")
	_press(3, "no")
	_press(2, "answer %d" % main.game.answer_of(0).id)
	check.same(_hands(), [[0, 0, 1, 0, 0], [0, 3, 0, 0, 0], [0, 0, 4, 0, 1], [0, 0, 0, 0, 0]], "White chooses Red on the table")
	check.same([main.game.people[2].got, main.game.open[0].gained], [1, [0, 0, 0, 0, 0]], "the table does not point at the card of a secret hand")
	_with_phones("discard", {"hands": hands, "owed": [0, 0, 2, 0], "seven": 500})
	check.same(main.seats[2].buttons(), {}, "White puts cards back on the phone alone")
	check.same(_phone(2, "back:500:0,0,2,0,0"), "200", "there it works")

func _a_phone_comes_and_goes() -> void:
	_with_phones("roll")
	check.same(main.game.away, [], "both phones are there")
	check.same(_phone(5, "sit:2"), "200", "another phone asks for White")
	check.same(main.seats[2].buttons().keys(), ["keep out", "let in"], "White's place asks")
	_press(2, "keep out")
	check.same([main.game.claims, main.seats[2].buttons().keys()], [[], ["roll"]], "White says no")
	_phone(5, "sit:2")
	_press(2, "let in")
	check.same([_phone(5).contains("\"isSeated\":true"), _phone(2).contains("\"isSeated\":true")], [true, false], "the new phone has the place, the old one lost it")
	_reopen()
	check.same([main.game.phones, main.game.away, main.game.open[2]], [[1, 2], [1, 2], null], "after a restart the hands are still secret, and the phones are away")
	check.same(_phone(5).contains("\"isSeated\":true"), true, "a phone finds its place again")
	check.same(main.game.away, [1], "and only Blue's is missing")
	check.same(main.seats[1].buttons(), {}, "in the game nobody can open Blue's hand by accident")
	_tap(MENU)
	check.same([main.seats[1].buttons().keys(), main.seats[2].buttons()], [["without phone"], {}], "but in the menu, for a phone that is away")
	_tap(BLUE_BUTTON)
	check.same(main.game.open[1], null, "one tap opens nothing")
	_tap(BLUE_BUTTON)
	check.same([main.game.phones, main.game.open[1] == null], [[2], false], "the second one lays Blue's cards on the table")
	table.address = ""
	_clear()
	_reopen()
	check.same([main.game.link, main.game.trouble], ["", "Phones need Wi-Fi."], "no network")
	for place in [RED, BLUE, WHITE]:
		_tap(place)
	_tap(MIDDLE + main.overlay._button(0).get_center())
	check.same(main.game.is_playing, true, "the game plays without phones")
	table.address = "127.0.0.1"

## A whole game by touch alone, drawn at every step.
func _whole_game(seated: Array) -> void:
	_begin(seated)
	table.ask("seed 4")
	var steps := 0
	while main.game.phase != "over" and steps < 5000:
		steps += 1
		var before := table.ask("state")
		var next := table.ask("bot").split(" ")
		_do(seated[next[0].to_int()], next[1].split(":"))
		if table.ask("state") == before:
			check.yes(false, "the taps for %s in %s do nothing" % [next, main.game.phase])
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
	check.same(main.game.is_playing, true, "one tap on New game keeps the end in view")
	_tap(_on_seat(loser, Vector2(246, 470)))
	check.same([main.game.is_playing, main.game.seated], [false, seated], "any player can start a new game with a second tap")

## The taps for one command of the bot.
func _do(place: int, words: PackedStringArray) -> void:
	if main.seats[place].is_showing_actions and words[0] not in ["buy", "action"]:
		_press(place, "hide actions")
	match words[0]:
		"path", "outpost", "town", "tile": _tap_twice(ISLAND + Island.spot_of([words[0], words[2].to_int()]))
		"steal": _press(place, "steal " + words[2])
		"trade":
			_tap(_card(place, words[2].to_int()))
			_tap(_card(place, words[3].to_int()))
			_press(place, "trade")
		"back":
			_tap_cards(place, words[2])
			_press(place, "put back")
		"offer", "counter":
			_press(place, "offer" if words[0] == "offer" else "other")
			_tap_cards(place, words[2])
			_press(place, "next")
			_tap_cards(place, words[3])
			_press(place, "ask")
		"choose": _press(place, "answer " + words[1])
		"buy", "action":
			if not main.seats[place].is_showing_actions:
				_press(place, "actions")
			_press(place, "buy" if words[0] == "buy" else "play " + words[2])
		"take":
			_tap_cards(place, words[2])
			_press(place, "take")
		"seize": _press(place, "seize " + words[2])
		_: _press(place, words[0])

func _tap_cards(place: int, cards: String) -> void:
	var counts := cards.split(",")
	for resource in 5:
		for time in counts[resource].to_int():
			_tap(_card(place, resource))

func _broken_start() -> void:
	board.quits = 0
	board.model_works = false
	_clear()
	_reopen()
	check.same(main.message(), "Board cannot read touches. The game closes in 15 seconds.", "no touches")
	board.model_works = true
	FileAccess.open(_file(), FileAccess.WRITE).store_string("{\"version\": 1, \"gam")
	_reopen()
	check.same([main.game.is_playing, FileAccess.file_exists(_file() + ".unreadable")], [false, true], "half a saved game is set aside")
	var old := table.folder + "/hex-isle.save"
	FileAccess.open(old, FileAccess.WRITE).store_string(var_to_str({"version": 1, "seated": [0, 1, 2], "game": {"players": 3, "phase": "roll"}}))
	_clear()
	_reopen()
	check.same([main.game.is_playing, FileAccess.file_exists(old)], [false, true], "a game of the version without phones is left alone, and the table starts anew")

func _no_rules() -> void:
	Engine.unregister_singleton("HexIsle")
	board.quits = 0
	_reopen()
	check.same(main.message(), "The game cannot start. Tap Exit.", "without the Kotlin part the table says so")
	_tap(MIDDLE + main.overlay._button(0).get_center())
	check.same(board.quits, 1, "and Exit works")

func _free_corner() -> void:
	var settings := Rect2(1824, 16, 80, 80)
	for phase in ["roll", "discard", "steal", "build", "bounty", "seizure", "over"]:
		_deal(phase, [1, 0, 0, 0, 0], {"turn": 1, "actions": _with_actions([], {"held": [[], [0, 1, 2, 3, 4], [], []]}).actions, "owed": [0, 4, 0, 0], "bandit": 0, "outposts": [[2, 0], [0, 3], [4, 2]],
			"hands": [[1, 0, 0, 0, 0], [8, 0, 0, 0, 0], [1, 0, 0, 0, 0], [1, 0, 0, 0, 0]]})
		for x in range(1824, 1905, 8):
			for y in range(16, 97, 8):
				if main._target_at(Vector2(x, y)):
					check.yes(false, "%s lies under Board's settings button at %d, %d" % [main._target_at(Vector2(x, y)), x, y])
		for button in main.seats[1].buttons().values():
			var on_screen: Rect2 = main.seats[1].transform * button[0]
			check.yes(not on_screen.intersects(settings), "%s keeps clear of the settings button" % phase)

## The largest pieces on every corner and edge leave the numbers, symbols and port signs free, and the signs leave the strips free.
func _nothing_covered() -> void:
	_begin([0, 1, 2, 3])
	check.same(main.game.ports.size(), 9, "nine ports")
	var signs := []
	for tile in View.tile_spots.size():
		var middle := Island.tile_at(tile)
		signs.append(["the number of tile %d" % tile, middle, Island.TOKEN])
		for side in [-1, 1]:
			signs.append(["a symbol of tile %d" % tile, middle + Vector2(side * Island.SYMBOL_AT, 0), Island.SYMBOL])
	for step in main.game.ports:
		var spot := Island.port_at(step, main.game.port_tiles[step])
		signs.append(["the port at edge %d" % step, spot, Island.PORT])
		check.yes(Rect2(476, 82, 968, 916).encloses(Rect2(ISLAND + spot, Vector2.ZERO).grow(Island.PORT)), "port %d is clear of the strips" % step)
		check.yes(not main.MENU.intersects(Rect2(ISLAND + spot, Vector2.ZERO).grow(Island.PORT)), "port %d is clear of the menu" % step)
	for corner in View.corner_spots.size():
		var town := Rect2(ISLAND + Island.corner_at(corner), Vector2.ZERO).grow(Island.TOWN)
		check.yes(not town.intersects(Rect2(main.SIGNS[0] + main.SIGN.position, main.SIGN.size)), "corner %d is clear of the open Guards" % corner)
		check.yes(not town.intersects(Rect2(main.SIGNS[1] - main.SIGN.end, main.SIGN.size)), "corner %d is clear of the far ones" % corner)
	for sign in signs:
		for corner in View.corner_spots.size():
			if Island.corner_at(corner).distance_to(sign[1]) < Island.TOWN + sign[2]:
				check.yes(false, "a town on corner %d covers %s" % [corner, sign[0]])
		for ends in View.edges:
			var near := Geometry2D.get_closest_point_to_segment(sign[1], Island.corner_at(ends[0]), Island.corner_at(ends[1]))
			if near.distance_to(sign[1]) < Island.PATH + sign[2] - 0.01:
				check.yes(false, "a path on edge %s covers %s" % [ends, sign[0]])

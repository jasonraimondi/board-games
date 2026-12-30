extends SceneTree

const Fixture := preload("res://tests/board_fixture.gd")
const Saved := preload("res://saved.gd")
const Tile := preload("res://tile.gd")
const Skins := preload("res://skins.gd")
const Player := preload("res://tests/player.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const L := Vector2i.LEFT
const R := Vector2i.RIGHT
const U := Vector2i.UP
const D := Vector2i.DOWN
const FRAME := 16
const MERGING := [2, 2, 4, 4, 32, 32, 8, 8, 128, 64, 64, 16, 512, 256, 256, 2]
const WINNING := [1024, 1024, 8, 2, 128, 32, 4, 0, 16, 8, 2, 0, 4, 2, 0, 0]
const NEW_GAME := Vector2(1665, 414)
const TILES := Vector2(1665, 518)
const MUTE := Vector2(1665, 622)
const EXIT := Vector2(1665, 726)
const FIRST := Vector2(770, 668)
const SECOND := Vector2(1150, 668)
const KEEP_PLAYING := Vector2(960, 898)
const EGYPT := Vector2(960, 422)
const HOMES := Vector2(1220, 422)

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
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
	seed(4)
	_clean()
	_open()
	_first_start()
	_settings_menu()
	_follows_the_finger()
	_slides_and_merges()
	_quick_swipes()
	_hands_and_pieces()
	_buttons()
	_skins()
	_a_lost_game()
	_a_won_game()
	_two_ways()
	_a_max_game()
	_broken_start()
	_clean()
	check.finish(self, "Table")

func _clean() -> void:
	DirAccess.remove_absolute(Saved.path)

func _open() -> void:
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)

func _reopen() -> void:
	main.free()
	_open()

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _swipe(direction: Vector2i, from := Vector2(960, 540)) -> void:
	next_id += 1
	_frame([[next_id, BEGAN, from.x, from.y]])
	for length in [15, 50, 90]:
		var at: Vector2 = from + Vector2(direction) * length
		_frame([[next_id, MOVED, at.x, at.y]])
	_frame([[next_id, ENDED, from.x + direction.x * 100, from.y + direction.y * 100]])

func _tap(at: Vector2) -> void:
	next_id += 1
	_frame([[next_id, BEGAN, at.x, at.y]])
	_wait(60)
	_frame([[next_id, ENDED, at.x + 3, at.y]])

func _deal(cells: Array, score := 0) -> void:
	main.game.cells = PackedInt32Array(cells)
	main.game.score = score
	main.game.status = "playing"
	main.game.past_win = false
	main.panel.open("", 0, "numbers")
	main._until_result = INF
	main.grid.deal(main.game)
	_wait(800)

func _values() -> Array:
	return Array(main.game.cells)

## The values on the screen, and only of tiles that rest in their cell at full size.
func _shown() -> Array:
	var found := []
	found.resize(16)
	found.fill(0)
	var tiles: Array = main.grid.get_children().filter(func(tile): return tile is Tile and not tile.is_queued_for_deletion())
	for tile in tiles:
		for cell in 16:
			if tile.position == Vector2(116 + cell % 4 * 216, 116 + floori(cell / 4.0) * 216) and tile.scale == Vector2.ONE and not found[cell]:
				found[cell] = tile.value
	return found if found.filter(func(value): return value).size() == tiles.size() else ["A tile is out of place"]

func _sounds() -> Array:
	return main.sound.players.keys().filter(func(sound): return main.sound.players[sound].playing)

func _first_start() -> void:
	_wait(300)
	check.same(_values().filter(func(value): return value).size(), 2, "two tiles at the start")
	check.same(_shown(), _values(), "the first tiles show")
	check.same(main.panel.kind, "", "no panel at the start")

func _settings_menu() -> void:
	check.same(board.contexts, [], "no menu before the services are bound")
	board.bound = true
	_wait(50)
	check.same(board.contexts, [{"gameName": "2048", "offerSaveOption": false}], "Board's settings button has a menu, once")
	_deal(MERGING)
	next_id += 1
	_frame([[next_id, BEGAN, 1864, 60]])
	_frame([[next_id, MOVED, 1764, 60]])
	check.same(_values(), MERGING, "a swipe from Board's settings button")
	_frame([[90, BEGAN, 900, 500]])
	_frame([[90, MOVED, 880, 500]])
	check.same(main.swipes.lean(), Vector2(-16, 0), "a finger that is down when the menu opens")
	board.pause_result_received.emit("RESUME", "", [])
	_wait(400)
	check.same(_shown(), MERGING, "the tiles are back after the menu")
	board.pause_result_received.emit("RESUME", "", [])
	_swipe(L)
	check.same(_values(), MERGING, "the touch that closed the menu")
	check.same(board.quits, 0, "Resume does not quit")
	_wait(300)
	_swipe(L)
	check.same(main.game.score, 732, "play goes on after the menu")
	board.pause_result_received.emit("EXIT_GAME_UNSAVED", "", [])
	check.same(board.quits, 1, "Quit")
	_wait(400)

func _follows_the_finger() -> void:
	_deal([0, 2, 0, 0, 4, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 0])
	var tiles: Dictionary = main.grid.tiles
	_frame([[50, BEGAN, 300, 1000]])
	_frame([[50, MOVED, 286, 1000]])
	check.same([tiles[1].position, tiles[4].position, tiles[11].position], [Vector2(322, 116), Vector2(116, 332), Vector2(754, 548)],
		"in the frame of the first movement, tiles that can go left follow by the finger's distance less 4")
	_frame([[50, MOVED, 270, 1000]])
	check.same(tiles[1].position, Vector2(306, 116), "they stay with the finger")
	_frame([[50, MOVED, 275, 975]])
	_wait(400)
	check.same(tiles[1].position, Vector2(332, 116), "and rest on the diagonal")
	_frame([[50, MOVED, 299, 1020]])
	check.same([tiles[1].position, tiles[4].position], [Vector2(332, 132), Vector2(116, 348)], "and turn with it")
	_frame([[50, ENDED, 299, 1020]])
	check.yes(tiles[4].position.y > 332 and tiles[4].position.y < 348, "they spring back when it lifts")
	_wait(400)
	check.same(_shown(), [0, 2, 0, 0, 4, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 0], "and nothing has changed")

	_frame([[51, BEGAN, 300, 1000]])
	_frame([[51, MOVED, 270, 1000]])
	_wait(1000)
	check.same(tiles[1].position, Vector2(332, 116), "a finger that rests lets go")
	_frame([[51, MOVED, 100, 1000]])
	check.same(_values(), [0, 2, 0, 0, 4, 0, 0, 0, 0, 0, 0, 8, 0, 0, 0, 0], "and moves nothing later")
	_frame([[51, ENDED, 100, 1000]])

	_deal([2, 0, 0, 0, 4, 0, 0, 0, 8, 0, 0, 0, 16, 0, 0, 0])
	_frame([[52, BEGAN, 900, 500]])
	_frame([[52, MOVED, 876, 500]])
	check.same(main.grid.tiles[0].position, Vector2(111, 116), "tiles that cannot move give way a little")
	_frame([[52, MOVED, 800, 500]])
	check.yes(_sounds().has("blocked"), "a blocked slide sounds at once")
	_frame([[52, ENDED, 700, 500]])
	_wait(400)
	check.same(_shown(), [2, 0, 0, 0, 4, 0, 0, 0, 8, 0, 0, 0, 16, 0, 0, 0], "a blocked slide")

func _slides_and_merges() -> void:
	main.sound.hush()
	_deal([0, 0, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 100)
	main.saved.best = 100
	var mover = main.grid.tiles[3]
	var stays = main.grid.tiles[2]
	_frame([[60, BEGAN, 900, 500]])
	_frame([[60, MOVED, 876, 500]])
	var leaning: float = mover.position.x
	check.same(leaning, 744.0, "the tile leans before the slide")
	clock += FRAME
	board.report([[60, MOVED, 860, 500]])
	check.same([main.game.score, mover.position.x], [104, 744.0], "the move counts at 36 pixels, and the slide starts where the tile is")
	main._process(0.016)
	check.yes(absf(mover.position.x - 507.9) < 0.1, "the slide goes on in the same frame, from the leaning place: %s" % mover.position.x)
	check.same(stays.value, 2, "no merge before the contact")
	_frame()
	_frame()
	check.same(_sounds(), ["merge 0"], "the sound starts 40 ms after the swipe")
	_frame()
	_frame()
	check.same(stays.value, 4, "the merge shows at the contact")
	check.yes(stays.scale.x > 1, "with a pop")
	check.yes(main.shown_score > 100 and main.shown_score < 104, "the score counts up")
	_frame([[60, ENDED, 500, 500]])
	_wait(600)
	check.same([_shown(), main.shown_score, main.shown_best], [_values(), 104.0, 104.0], "all is at rest")
	check.same([_values()[0], _values().filter(func(value): return value).size()], [4, 2], "one merge and one new tile")

func _quick_swipes() -> void:
	_deal([2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	for turn in [R, D, L, U, R, D, L, U]:
		var before := _values()
		next_id += 1
		_frame([[next_id, BEGAN, 900, 500]])
		_frame([[next_id, MOVED, 900 + turn.x * 60, 500 + turn.y * 60]])
		_frame([[next_id, ENDED, 900 + turn.x * 90, 500 + turn.y * 90]])
		check.yes(_values() != before, "a swipe that comes 48 ms after the last one, %s" % turn)
	_wait(600)
	check.same(_shown(), _values(), "every tile finds its cell after quick swipes")

	_deal([2, 2, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	clock += FRAME
	board.report([[72, BEGAN, 900, 500]])
	board.report([[72, ENDED, 800, 500]])
	_frame([[73, BEGAN, 900, 500]])
	_frame([[73, ENDED, 1000, 500]])
	check.same(main.game.score, 12, "a merge of a tile that is still merging")
	_wait(600)
	check.same(_shown(), _values(), "and its value")

	_deal([2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	clock += FRAME
	board.report([[70, BEGAN, 500, 500]])
	board.report([[70, ENDED, 700, 500]])
	board.report([[71, BEGAN, 500, 500]])
	board.report([[71, ENDED, 500, 700]])
	main._process(0.016)
	check.same(_values().filter(func(value): return value).size() + main.game.score / 4, 3, "two flicks in one frame")
	_wait(600)
	check.same(_shown(), _values(), "every tile finds its cell after two flicks")

func _hands_and_pieces() -> void:
	_deal(MERGING)
	_frame([[80, BEGAN, 900, 500, 3]])
	_frame([[80, MOVED, 700, 500, 3]])
	_frame([[80, ENDED, 600, 500, 3]])
	check.same(_values(), MERGING, "a Piece")
	_frame([[81, BEGAN, 300, 900], [82, BEGAN, 380, 860], [83, BEGAN, 460, 880]])
	_frame([[81, MOVED, 350, 900], [82, MOVED, 430, 860], [83, MOVED, 510, 880]])
	_wait(800)
	_frame([[81, MOVED, 500, 900]])
	check.same(_shown(), MERGING, "a resting hand")
	_swipe(L)
	check.same(main.game.score, 732, "a swipe beside a resting hand")
	_frame([[81, ENDED, 500, 900], [82, ENDED, 430, 860], [83, ENDED, 510, 880]])
	_deal(MERGING)
	_frame([[84, BEGAN, 800, 500], [85, BEGAN, 1000, 500]])
	for way in [20, 40, 80]:
		_frame([[84, MOVED, 800 - way, 500], [85, MOVED, 1000 + way, 500]])
		check.same(main.swipes.lean(), Vector2.ZERO, "no lean in a pinch")
	_frame([[84, ENDED, 700, 500], [85, ENDED, 1100, 500]])
	check.same(_shown(), MERGING, "a pinch")

func _buttons() -> void:
	_deal(MERGING, 5520)
	_swipe(L, NEW_GAME)
	check.same([_values(), main.panel.kind], [MERGING, ""], "a swipe that starts on a button")
	main.saved.best = 9000
	_tap(NEW_GAME)
	check.same(main.panel.kind, "restart", "New game asks first")
	_swipe(L)
	check.same(_values(), MERGING, "swipes wait for the answer")
	_tap(KEEP_PLAYING)
	check.same([_values(), main.panel.kind], [MERGING, ""], "Keep playing")
	_tap(NEW_GAME)
	_tap(FIRST)
	check.same([main.game.score, main.panel.kind, main.saved.best], [0, "", 9000], "a new game keeps the best score")
	_wait(300)
	check.same(_shown(), _values(), "a new game shows")
	main.sound.hush()
	_tap(MUTE)
	_deal(MERGING)
	_swipe(L)
	check.same(_sounds(), [], "no sound when it is off")
	var kept := _values()
	_reopen()
	_wait(300)
	check.same([_shown(), main.game.score, main.saved.best, main.sound.muted], [kept, 732, 9000, true], "all is there after closing the app")
	_tap(MUTE)
	check.same(main.sound.muted, false, "sound on")
	board.quits = 0
	_tap(EXIT)
	check.same(board.quits, 1, "Exit")

func _skins() -> void:
	_tap(NEW_GAME)
	_tap(FIRST)
	main.saved.best = 9000
	check.same([main.game.is_fresh(), main._buttons().has("tiles")], [true, true], "the tiles can be chosen before the first slide")
	var dealt := _values()
	_tap(TILES)
	check.same(main.panel.kind, "fresh", "the choice of tiles")
	_tap(EGYPT)
	check.same([main.panel.kind, main.panel.chosen, main.saved.skin], ["fresh", "egypt", "egypt"], "choose Ancient Egypt")
	_tap(HOMES)
	_tap(KEEP_PLAYING)
	check.same([main.panel.kind, main.saved.skin, _values() == dealt], ["", "homes", true], "Done keeps the open game, with the last choice")
	_reopen()
	check.same([main.saved.skin, main._buttons().has("tiles")], ["homes", true], "a game without a slide is still open after closing the app")
	_swipe(_any_direction())
	check.same([main.game.is_fresh(), main._buttons().has("tiles")], [false, false], "the first slide locks the tiles")
	_wait(300)
	var slid := _values()
	_tap(TILES)
	check.same([main.panel.kind, main.saved.skin, _values() == slid], ["", "homes", true], "a tap where the button was")
	_reopen()
	check.same([main.saved.skin, main._buttons().has("tiles")], ["homes", false], "locked after closing the app")
	_tap(TILES)
	check.same([main.panel.kind, main.saved.skin], ["", "homes"], "and a tap there does nothing")

	_deal(WINNING)
	_swipe(L)
	_wait(300)
	check.same([main.grid.tiles[0].value, main.grid.tiles[0].picture.texture.resource_path], [2048, "res://skins/homes/2048.webp"], "a merge shows the next picture")

	_deal(MERGING, 5520)
	_tap(NEW_GAME)
	check.same([main.panel.kind, main.panel.chosen], ["restart", "homes"], "New game asks first, with the last tiles chosen")
	_tap(EGYPT)
	check.same([main.panel.kind, main.panel.chosen, main.saved.skin], ["restart", "egypt", "homes"], "the choice waits for the new game")
	_tap(KEEP_PLAYING)
	check.same([_values(), main.game.score, main.saved.skin, main.grid.tiles[0].picture.texture.resource_path], [MERGING, 5520, "homes", "res://skins/homes/2.webp"], "Keep playing keeps the tiles")
	_tap(NEW_GAME)
	check.same(main.panel.chosen, "homes", "a choice that was not used is gone")
	_tap(EGYPT)
	_tap(SECOND)
	check.same([main.game.is_max, main.game.score, main.saved.skin, main.saved.best, main._buttons().has("tiles")], [true, 0, "egypt", 9000, true], "a new game starts with the chosen tiles, and they can be changed again")
	_reopen()
	check.same(main.saved.skin, "egypt", "Ancient Egypt is remembered")

	Skins.folder = "res://tests/skins"
	Skins.list.append({"id": "fruit", "name": "Fruit"})
	_tap(NEW_GAME)
	_tap(Vector2(700, 492))
	_tap(FIRST)
	check.same([main.panel.kind, main.saved.skin], ["", "fruit"], "a fourth set, in the second row")
	_deal(MERGING)
	check.yes(main.grid.tiles[0].picture.texture != null, "a tile with a picture")
	check.yes(main.grid.tiles[2].picture.texture == null, "a tile without one")
	_tap(NEW_GAME)
	_tap(Vector2(700, 352))
	_tap(FIRST)
	Skins.list.pop_back()
	check.same(main.saved.skin, "numbers", "back to numbers")

func _a_lost_game() -> void:
	for round_number in 3:
		_tap(NEW_GAME)
		_tap(FIRST)
		var moves := 0
		var wrong := 0
		while main.game.status == "playing" and moves < 3000:
			var before := _values()
			var score: int = main.game.score
			var sum: int = before.reduce(func(total, value): return total + value)
			_swipe([L, D, R, U].pick_random(), Vector2(randi_range(120, 1400), randi_range(120, 960)))
			if _values() == before:
				continue
			moves += 1
			var added: int = _values().reduce(func(total, value): return total + value) - sum
			if added not in [2, 4] or main.game.score < score:
				wrong += 1
			if moves % 10 == 0:
				_wait(400)
				if _shown() != _values() or main.shown_score != main.game.score:
					wrong += 1
		check.same([main.game.status, wrong], ["over", 0], "a whole game of %d moves" % moves)
		check.same(main.panel.kind, "", "the end does not cover the last slide")
		_wait(900)
		check.same([main.panel.kind, main.panel.modulate.a], ["over", 1.0], "Game over shows")
		_reopen()
		check.same(main.panel.kind, "over", "Game over is there after closing the app")
		var next: Array = [[EGYPT, "egypt"], [HOMES, "homes"], [Vector2(700, 422), "numbers"]][round_number]
		_tap(next[0])
		check.same([main.panel.kind, main.panel.chosen], ["over", next[1]], "the tiles can be chosen after Game over")
		_tap(FIRST)
		check.same([main.game.status, main.game.score, main.panel.kind, main.saved.skin], ["playing", 0, "", next[1]], "New game after Game over")

func _a_won_game() -> void:
	var moves := 0
	# The computer player does not win every game.
	for attempt in 10:
		_tap(NEW_GAME)
		_tap(FIRST)
		moves = 0
		while main.game.status == "playing" and moves < 3000:
			_swipe(Player.best(main.game))
			moves += 1
		if main.game.status == "won":
			break
		_wait(1000)
	check.same([main.game.status, 2048 in _values()], ["won", true], "a whole game to 2048 in %d moves" % moves)
	print("Won in %d moves with %d points" % [moves, main.game.score])
	_wait(1000)
	check.same(main.panel.kind, "won", "the win shows")
	var won := _values()
	_swipe(_any_direction())
	check.same(_values(), won, "swipes wait after the win")
	_tap(FIRST)
	check.same([main.panel.kind, main.game.status], ["", "playing"], "Keep going")
	_swipe(_any_direction())
	check.yes(_values() != won, "play goes on after the win")
	check.same(main.game.status, "playing", "and 2048 does not win again")
	_deal(WINNING, 18432)
	_swipe(L)
	_wait(1000)
	_tap(SECOND)
	check.same([main.panel.kind, main.game.status], ["restart", "won"], "New game after a win asks how to play")
	_tap(KEEP_PLAYING)
	check.same(main.panel.kind, "won", "and can go back")
	_tap(SECOND)
	_tap(FIRST)
	check.same([main.game.score, main.game.status, main.game.past_win], [0, "playing", false], "New game after a win")

func _two_ways() -> void:
	main.saved.best = 9000
	main.saved.best_max = 0
	_deal(MERGING, 5520)
	_tap(NEW_GAME)
	check.same(main.panel.is_max, false, "Endless is marked while it is played")
	_tap(SECOND)
	check.same([main.game.is_max, main.game.score, main.panel.kind, main.shown_best], [true, 0, "", 0.0], "2048 max starts, with its own best score")
	_deal(MERGING)
	_swipe(L)
	_wait(800)
	check.same([main.saved.best, main.saved.best_max, main.shown_best], [9000, 732, 732.0], "a score in 2048 max")
	_reopen()
	check.same([main.game.is_max, main.game.score, main.shown_best], [true, 732, 732.0], "the open game keeps its way after closing the app")
	_tap(NEW_GAME)
	check.same(main.panel.is_max, true, "2048 max is marked while it is played")
	_tap(KEEP_PLAYING)
	check.same([main.game.is_max, main.game.score], [true, 732], "Keep playing keeps the way")
	_tap(NEW_GAME)
	_tap(FIRST)
	check.same([main.game.is_max, main.shown_best, main.saved.best_max], [false, 9000.0, 732], "Endless again, with its own best score")

func _a_max_game() -> void:
	_tap(NEW_GAME)
	_tap(SECOND)
	main.sound.hush()
	_deal([2048, 2048, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 100)
	main.sound.hush()
	_swipe(L)
	_wait(32)
	check.same(_sounds(), ["vanish"], "a sound of its own")
	check.same([main.grid.bursts.get_child_count(), main.game.score], [1, 4196], "the pair vanishes with its points")
	_wait(400)
	check.same(_shown(), _values(), "the tile behind it and the new tile are in their cells")
	check.same([_values()[0], main.panel.kind], [4, ""], "play goes on")
	_wait(1000)
	check.same(main.grid.bursts.get_children().filter(func(burst): return not burst.is_queued_for_deletion()).size(), 0, "nothing stays behind")
	_deal(WINNING)
	_swipe(L)
	_wait(1000)
	check.same([_values()[0], main.game.status, main.panel.kind], [2048, "playing", ""], "2048 does not stop the game")
	_deal([2048, 2048, 0, 0, 2048, 2048, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	for direction in [L, R, D, L]:
		_swipe(direction)
	_wait(1500)
	check.same(_shown(), _values(), "every tile finds its cell after quick swipes and two vanishings")
	_deal([2048, 512, 8, 32, 2048, 256, 64, 8, 16, 128, 32, 16, 8, 32, 16, 128])
	_swipe(U)
	_wait(1500)
	check.same([_shown(), main.game.status, main.game.score], [_values(), "playing", 4096], "a vanishing saves a full table")
	var moves := 0
	while main.game.status == "playing" and moves < 3000:
		_swipe([L, D, R, U].pick_random())
		moves += 1
	_wait(1500)
	check.same([main.game.status, main.panel.kind, _shown()], ["over", "over", _values()], "the game ends when no tile can move")
	_tap(SECOND)
	check.same([main.game.is_max, main.game.score, main.panel.kind], [true, 0, ""], "2048 max again")

func _any_direction() -> Vector2i:
	return [L, D, R, U].filter(func(direction): return main.game.shift(direction).moved)[0]

func _broken_start() -> void:
	board.model_works = false
	_reopen()
	check.same(main.trouble[0], "Board cannot read touches.", "a start without touches says so")
	board.model_works = true

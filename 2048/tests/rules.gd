extends SceneTree

const Rules := preload("res://rules.gd")
const Swipes := preload("res://swipes.gd")
const Skins := preload("res://skins.gd")
const Tile := preload("res://tile.gd")
const Saved := preload("res://saved.gd")
const L := Vector2i.LEFT
const R := Vector2i.RIGHT
const U := Vector2i.UP
const D := Vector2i.DOWN
const Player := preload("res://tests/player.gd")

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_slides()
	_new_tiles()
	_endings()
	_fresh()
	_max_slides()
	_max_endings()
	_max_whole_game()
	_swipes()
	_hands()
	_leaning()
	_skins()
	_saves()
	check.finish(self, "Rules")

func _game(values: Array) -> Rules:
	var game := Rules.new()
	game.cells = PackedInt32Array(values)
	game.cells.resize(16)
	return game

func _slides() -> void:
	var mixed := [2, 0, 0, 2, 0, 4, 0, 0, 0, 4, 8, 0, 2, 0, 0, 0]
	var slid := func(values, direction): return Array(_game(values).shift(direction).cells)
	check.same(slid.call(mixed, L), [4, 0, 0, 0, 4, 0, 0, 0, 4, 8, 0, 0, 2, 0, 0, 0], "left")
	check.same(slid.call(mixed, R), [0, 0, 0, 4, 0, 0, 0, 4, 0, 0, 4, 8, 0, 0, 0, 2], "right")
	check.same(slid.call(mixed, U), [4, 8, 8, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "up")
	check.same(slid.call(mixed, D), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 8, 8, 2], "down")
	var pairs := [2, 2, 2, 2, 4, 2, 2, 0, 2, 2, 2, 0, 8, 4, 2, 2]
	check.same(slid.call(pairs, L), [4, 4, 0, 0, 4, 4, 0, 0, 4, 2, 0, 0, 8, 4, 4, 0], "one merge for each tile, from the left")
	check.same(slid.call(pairs, R), [0, 0, 4, 4, 0, 0, 4, 4, 0, 0, 2, 4, 0, 8, 4, 4], "one merge for each tile, from the right")
	var game := _game(pairs)
	var result := game.slide(L, func(): return 0.0)
	check.same(game.score, 20, "score of a slide")
	check.same(result.moves, {0: 0, 1: 0, 2: 1, 3: 1, 4: 4, 5: 5, 6: 5, 8: 8, 9: 8, 10: 9, 12: 12, 13: 13, 14: 14, 15: 14}, "where each tile goes")
	check.same(result.merged, [0, 1, 5, 8, 14], "merged cells")

func _new_tiles() -> void:
	var stuck := _game([2, 4, 0, 0, 8])
	check.same(stuck.slide(L, func(): return 0.0), {}, "a slide that changes nothing")
	check.same(Array(stuck.cells), [2, 4, 0, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "no new tile without a slide")
	for case in [[0.999, 0.89, 2], [0.999, 0.9, 4], [1.0, 0.0, 2]]:
		var rolls: Array = [case[0], case[1]]
		var game := _game([0, 2])
		check.same(game.slide(L, func(): return rolls.pop_front()).born, 15, "cell of the new tile")
		check.same(game.cells[15], case[2], "value of the new tile for %s" % case[1])
	var fresh := _game([])
	fresh.score = 900
	fresh.start(func(): return 0.0)
	check.same([Array(fresh.cells), fresh.score, fresh.status], [[2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 0, "playing"], "a new game")

func _endings() -> void:
	var low := func(): return 0.0
	var game := _game([1024, 1024])
	game.slide(L, low)
	check.same(game.status, "won", "2048 wins")
	check.same(game.slide(R, low), {}, "no slide after the win")
	game.go_on()
	check.same(game.status, "playing", "keep going")
	game.cells = PackedInt32Array([1024, 1024, 0, 0, 2048, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	game.slide(L, low)
	check.same(game.status, "playing", "the second 2048 does not stop the game")
	var full := _game([0, 64, 8, 32, 128, 16, 64, 8, 16, 256, 32, 16, 8, 32, 16, 128])
	full.slide(L, low)
	check.same(full.status, "over", "no slide left")
	var pair := _game([0, 64, 8, 32, 128, 16, 64, 8, 16, 256, 32, 16, 8, 32, 16, 16])
	pair.slide(L, low)
	check.same(pair.status, "playing", "a full grid with a pair")

func _fresh() -> void:
	var low := func(): return 0.0
	var game := Rules.new()
	game.start()
	check.same(game.is_fresh(), true, "a new game is fresh")
	var blocked := _game([2, 0, 0, 0, 4])
	check.same([blocked.slide(L, low), blocked.is_fresh()], [{}, true], "a slide that moves nothing")
	var moved := _game([0, 2, 0, 0, 4])
	moved.slide(L, low)
	check.same([moved.score, moved.is_fresh()], [0, false], "a slide without a merge")
	var merged := _game([2, 2])
	merged.slide(L, low)
	check.same([Array(merged.cells), merged.is_fresh()], [[4, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], false], "two tiles after a merge")
	merged.start()
	check.same(merged.is_fresh(), true, "fresh again in the next game")

func _max_game(values: Array) -> Rules:
	var game := _game(values)
	game.is_max = true
	return game

func _max_slides() -> void:
	for case in [
		[[2048, 2048, 0, 0], [0, 0, 0, 0], 4096, "a pair vanishes, and a move that does only that counts"],
		[[2048, 0, 0, 2048], [0, 0, 0, 0], 4096, "a pair with a gap"],
		[[2048, 2048, 4, 8], [4, 8, 0, 0], 4096, "the tiles behind slide on to the edge"],
		[[8, 2048, 2048, 4], [8, 4, 0, 0], 4096, "the tile in front stays"],
		[[2048, 2048, 4, 4], [8, 0, 0, 0], 4104, "tiles behind may merge"],
		[[4, 2048, 2048, 4], [8, 0, 0, 0], 4104, "tiles on both sides of the pair may meet"],
		[[2048, 2048, 2048, 2048], [0, 0, 0, 0], 8192, "two pairs in one row"],
		[[2048, 2048, 2048, 0], [2048, 0, 0, 0], 4096, "the third stays"],
		[[1024, 1024, 2048, 0], [2048, 2048, 0, 0], 2048, "a new 2048 does not vanish in the same move"],
		[[2048, 1024, 1024, 0], [2048, 2048, 0, 0], 2048, "nor behind another"],
		[[2, 2, 2048, 2048], [4, 0, 0, 0], 4100, "a merge in front of a pair"],
		[[1024, 1024, 4, 4], [2048, 8, 0, 0], 2056, "other merges are as in Endless"],
	]:
		var game := _max_game(case[0])
		var result := game.slide(L, func(): return 1.0)
		check.yes(not result.is_empty(), "%s: legal" % case[3])
		# With these rolls the new tile is a 4 in the last cell.
		check.same([Array(game.cells).slice(0, 4), game.cells[15], game.score], [case[1], 4, case[2]], case[3])
	var columns := _max_game([2048, 0, 2, 2048, 2048, 0, 0, 2048])
	var result := columns.slide(U, func(): return 1.0)
	check.same([Array(columns.cells), columns.score], [[0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4], 8192], "two pairs in two columns")
	check.same(result.vanished, {0: [0, 4], 3: [3, 7]}, "which tiles vanish, and where")
	check.same(_max_game([4, 2048, 2048, 4]).shift(L).moves, {0: 0, 1: 1, 2: 1, 3: 0}, "where each tile goes")
	check.same(_max_game([2048, 2048, 2048, 2048]).shift(R).vanished, {3: [3, 2, 1, 0]}, "two pairs that vanish in one place")
	var endless := _game([2048, 2048, 4, 0])
	endless.past_win = true
	endless.slide(L, func(): return 1.0)
	check.same([Array(endless.cells).slice(0, 4), endless.score], [[4096, 4, 0, 0], 4096], "Endless still makes 4096")

func _max_endings() -> void:
	var low := func(): return 0.0
	var made := _max_game([1024, 1024])
	made.slide(L, low)
	check.same(made.status, "playing", "2048 does not stop the game")
	var saved := _max_game([2048, 2048, 8, 32, 128, 16, 64, 8, 16, 256, 32, 16, 8, 32, 16, 128])
	saved.slide(L, low)
	check.same([Array(saved.cells), saved.status], [[8, 32, 2, 0, 128, 16, 64, 8, 16, 256, 32, 16, 8, 32, 16, 128], "playing"],
		"a pair that vanishes saves a full table")
	var full := _max_game([0, 2048, 8, 32, 128, 16, 64, 8, 16, 256, 32, 16, 8, 32, 16, 128])
	full.slide(L, low)
	check.same(full.status, "over", "a full table without a pair")
	var pair := _max_game([0, 4, 8, 32, 128, 16, 64, 8, 2048, 256, 32, 16, 2048, 32, 16, 128])
	pair.slide(L, low)
	check.same(pair.status, "playing", "a full table with only a pair of 2048 goes on")

func _max_whole_game() -> void:
	seed(11)
	# Every new tile is a 4 in a random cell, because this player seldom gets so far with a 2.
	var is_cell := [false]
	var rolls := func():
		is_cell[0] = not is_cell[0]
		return randf() if is_cell[0] else 1.0
	var game := Rules.new()
	game.is_max = true
	game.start(rolls)
	var moves := 0
	var pairs := 0
	var wrong := 0
	while game.status == "playing" and moves < 20000:
		# Plays well until a pair has vanished, then at random until the end.
		var direction: Vector2i = Player.best(game) if pairs == 0 else [L, R, U, D].pick_random()
		var sum: int = Array(game.cells).reduce(func(total, value): return total + value)
		var twos := game.cells.count(2048)
		var score := game.score
		if game.slide(direction, rolls).is_empty():
			continue
		moves += 1
		var lost: int = sum - Array(game.cells).reduce(func(total, value): return total + value)
		if lost > 0:
			pairs += 1
			if lost != 4092 or game.cells.count(2048) != twos - 2 or game.score < score + 4096:
				wrong += 1
		elif lost != -4:
			wrong += 1
		if Array(game.cells).max() > 2048:
			wrong += 1
	check.same([game.status, wrong], ["over", 0], "a whole game of 2048 max")
	check.yes(pairs > 0, "with a pair that vanishes")
	print("2048 max: %d moves, %d vanishings, %d points" % [moves, pairs, game.score])

## Each step is [milliseconds, finger, "down", "move" or "up", x, y].
func _play(steps: Array) -> Array:
	var swipes := Swipes.new()
	var done := []
	for step in steps:
		var direction := Vector2i.ZERO
		var at := Vector2(step[3], step[4])
		match step[2]:
			"down": swipes.down(step[1], at, step[0])
			"move": direction = swipes.move(step[1], at, step[0])
			"up": direction = swipes.up(step[1], at, step[0]).direction
			"cancel": swipes.cancel(step[1])
		if direction:
			done.append([step[0], direction])
	return done

func _swipes() -> void:
	check.same(_play([[0, 1, "down", 500, 500], [16, 1, "move", 520, 500], [33, 1, "move", 535, 500], [50, 1, "move", 536, 502],
		[66, 1, "move", 900, 510], [83, 1, "move", 300, 510], [100, 1, "up", 300, 900]]), [[50, R]], "once, while the finger is down")
	for case in [[60, 39, [[50, R]]], [-60, -39, [[50, L]]], [39, -60, [[50, U]]], [-39, 60, [[50, D]]], [60, 42, []], [300, 300, []],
			[35, 0, []]]:
		check.same(_play([[0, 1, "down", 500, 500], [50, 1, "move", 500 + case[0], 500 + case[1]]]), case[2], "swipe by %s, %s" % [case[0], case[1]])
	check.same(_play([[0, 1, "down", 500, 500], [16, 1, "up", 500, 700]]), [[16, D]], "a flick that is first seen at its end")
	check.same(_play([[0, 1, "down", 0, 0], [16, 1, "move", 40, 40], [33, 1, "move", 60, 45], [50, 1, "move", 75, 48]]), [[50, R]],
		"a diagonal that straightens out")
	check.same(_play([[0, 1, "down", 500, 500], [20, 1, "move", 600, 500], [30, 1, "up", 640, 500], [40, 2, "down", 500, 500],
		[60, 2, "move", 500, 600], [70, 2, "up", 500, 640], [80, 1, "down", 500, 500], [100, 1, "up", 400, 500]]),
		[[20, R], [60, D], [100, L]], "a quick series")
	check.same(_play([[0, 1, "down", 500, 500], [400, 1, "move", 510, 500], [900, 1, "move", 520, 500], [1400, 1, "move", 530, 500],
		[1900, 1, "move", 540, 500]]), [[1900, R]], "a slow drag that keeps moving")
	check.same(_play([[0, 1, "down", 500, 500], [16, 1, "cancel", 0, 0], [33, 1, "move", 700, 500]]), [], "a canceled touch")

func _hands() -> void:
	check.same(_play([[0, 1, "down", 500, 500], [60, 1, "move", 600, 500], [200, 2, "down", 900, 500], [250, 2, "move", 900, 600],
		[300, 1, "up", 640, 500]]), [[60, R], [250, D]], "two hands, the second while the first is still down")
	check.same(_play([[0, 1, "down", 500, 900], [150, 2, "down", 900, 500], [200, 2, "move", 900, 400]]), [[200, U]],
		"a swipe just after the other hand comes to rest")
	check.same(_play([[0, 1, "down", 100, 900], [10, 2, "down", 180, 900], [20, 3, "down", 260, 900], [300, 1, "move", 300, 900],
		[700, 2, "move", 400, 900], [800, 4, "down", 900, 500], [850, 4, "move", 900, 400], [900, 1, "move", 700, 900],
		[950, 3, "up", 700, 900]]), [[850, U]], "a resting hand that shifts, and a finger beside it")
	check.same(_play([[0, 1, "down", 100, 900], [150, 2, "down", 180, 900], [300, 3, "down", 260, 900], [350, 1, "move", 160, 900],
		[360, 2, "move", 240, 900], [370, 3, "move", 320, 900]]), [], "a hand that comes down slowly")
	check.same(_play([[0, 1, "down", 100, 900], [700, 1, "move", 300, 900], [716, 1, "up", 500, 900]]), [], "a finger that rested first")
	check.same(_play([[0, 1, "down", 100, 900], [500, 1, "move", 105, 900], [1000, 1, "move", 110, 900], [1500, 1, "move", 140, 900]]), [],
		"a hand that drifts")
	check.same(_play([[0, 1, "down", 500, 500], [10, 2, "down", 700, 500], [40, 1, "move", 400, 500], [40, 2, "move", 800, 500],
		[90, 1, "up", 300, 500], [90, 2, "up", 900, 500]]), [], "a pinch")
	check.same(_play([[0, 1, "down", 500, 500], [150, 2, "down", 700, 500], [170, 1, "move", 480, 500], [170, 2, "move", 720, 500],
		[190, 1, "move", 455, 500], [190, 2, "move", 745, 500], [210, 1, "move", 400, 500], [210, 2, "move", 800, 500]]), [], "a slow pinch")
	var swipes := Swipes.new()
	swipes.down(1, Vector2(10, 10), 0, "restart")
	check.same(swipes.held_button(), "restart", "a held button")
	check.same(swipes.up(1, Vector2(12, 10), 1000).button, "restart", "a press")
	swipes.down(1, Vector2(10, 10), 0, "restart")
	check.same(swipes.up(1, Vector2(12, 10), 1001).button, "", "a hand that rested on a button")
	swipes.down(1, Vector2(10, 10), 0, "exit")
	check.same(swipes.move(1, Vector2(46, 10), 50), Vector2i.ZERO, "no swipe from a button")
	check.same(swipes.up(1, Vector2(12, 10), 100).button, "", "a finger that moved over a button does not press it")

func _leaning() -> void:
	for case in [[4, 0, Vector2.ZERO], [14, 0, Vector2(10, 0)], [-24, 6, Vector2(-20, 0)], [3, -20, Vector2(0, -16)],
			[30, 30, Vector2.ZERO], [30, 24, Vector2(13, 0)], [24, -30, Vector2(0, -13)], [300, 250, Vector2(14.4, 0)]]:
		var found := Swipes.lean_of(Vector2(case[0], case[1]))
		check.yes(found.is_equal_approx(case[2]), "lean for %s, %s is %s, not %s" % [case[0], case[1], case[2], found])
	var swipes := Swipes.new()
	swipes.down(1, Vector2(500, 500), 0)
	swipes.move(1, Vector2(524, 500), 30)
	check.same(swipes.lean(), Vector2(20, 0), "the tiles follow")
	swipes.rest(630)
	check.same(swipes.lean(), Vector2(20, 0), "a finger that waits")
	swipes.rest(631)
	check.same(swipes.lean(), Vector2.ZERO, "a finger that came to rest")

func _skins() -> void:
	check.same(Skins.list[0].id, "numbers", "numbers is the first tile set")
	check.same(Saved.new().skin, "numbers", "and the one at the start")
	check.same(Skins.list.map(func(entry): return entry.name), ["Numbers", "Ancient Egypt", "Through Time"], "the tile sets")
	for entry in Skins.list.slice(1):
		check.same(Skins.largest(entry.id), 8192, "every value to 8192 has its own picture in %s" % entry.name)
		for value in [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072]:
			var picture := Skins.picture(entry.id, value)
			check.same(picture.get_size() if picture else Vector2.ZERO, Vector2(400, 400), "the picture for %d in %s" % [value, entry.name])
	Skins.folder = "res://tests/skins"
	Skins.list.append({"id": "fruit", "name": "Fruit"})
	check.yes(Skins.has("fruit") and Skins.name_of("fruit") == "Fruit", "one entry in the list")
	check.yes(Skins.picture("fruit", 2) != null, "2.png")
	check.yes(Skins.picture("fruit", 4096) != null, "4096.webp")
	check.same(Skins.picture("fruit", 4), null, "a value without a picture")
	check.yes(Skins.picture("fruit", 131072) == Skins.picture("fruit", 4096), "past the largest picture, the largest shows")
	check.same([Skins.largest("fruit"), Skins.largest("numbers")], [4096, 0], "the largest picture")
	check.same(Skins.picture("numbers", 131072), null, "a set without pictures shows numbers")
	check.yes(Skins.picture("fruit", 2).get_image().has_mipmaps(), "pictures stay smooth when they shrink")
	var tile := Tile.new(2, "fruit")
	check.same(tile.picture.scale * tile.picture.texture.get_size(), Vector2(200, 200), "the picture fills the tile")
	tile.paint(4, "fruit")
	check.yes(tile.picture.texture == null, "the number shows without a picture")
	tile.free()

func _saves() -> void:
	Saved.path = "user://rules-test.save"
	DirAccess.remove_absolute(Saved.path)
	check.same(Saved.read().game, null, "the first start")
	var saved := Saved.new()
	saved.game = _game([2, 0, 131072])
	saved.game.score = 1234
	saved.game.past_win = true
	saved.best = 5678
	saved.muted = true
	saved.skin = "fruit"
	saved.write()
	var found := Saved.read()
	check.same([Array(found.game.cells), found.game.score, found.game.status, found.game.past_win, found.best, found.muted, found.skin],
		[[2, 0, 131072, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], 1234, "playing", true, 5678, true, "fruit"], "a saved game")
	Skins.list.pop_back()
	check.same(Saved.read().skin, "numbers", "a skin that is gone")
	FileAccess.open(Saved.path, FileAccess.WRITE).store_string("""{
"best": 18432,
"cells": PackedInt32Array(2, 0, 0, 4096, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4),
"muted": true,
"past_win": true,
"score": 9364,
"skin": "egypt",
"status": "playing"
}""")
	var old := Saved.read()
	check.same([old.best, old.best_max, old.game.is_max, old.game.score, old.game.cells[3], old.game.past_win, old.skin, old.muted],
		[18432, 0, false, 9364, 4096, true, "egypt", true], "a game from before 2048 max is Endless")
	old.game.is_max = true
	old.game.score = 12000
	old.keep_best()
	old.write()
	var both := Saved.read()
	check.same([both.best, both.best_max, both.shown_best(), both.game.is_max], [18432, 12000, 12000, true], "each way has its own best score")
	both.game.is_max = false
	both.keep_best()
	check.same([both.best, both.best_max, both.shown_best()], [18432, 12000, 18432], "and a lower score changes neither")
	FileAccess.open(Saved.path, FileAccess.WRITE).store_string("")
	check.same(Saved.read().best, 0, "an empty file")
	DirAccess.remove_absolute(Saved.path)

extends SceneTree

const Bot := preload("res://tests/bot.gd")
const Rules := preload("res://rules.gd")
const GAMES := 400
const N := Rules.WASTELAND
## Tile 0 is the first of the upper row, tile 18 the last of the lower row.
const TERRAIN := [0, 1, 2, 3, 4, 0, 1, 2, 3, N, 4, 0, 1, 2, 3, 4, 0, 2, 3]
const NUMBERS := [5, 6, 9, 10, 8, 3, 4, 11, 12, 0, 2, 3, 4, 5, 8, 9, 10, 6, 11]
const RICH := [5, 5, 5, 5, 5]

var check := preload("res://tests/check.gd").new()
var game: Rules

func _init() -> void:
	seed(5)
	_the_island()
	_start_round()
	_harvest()
	_short_supply()
	_costs()
	_spacing()
	_connected_paths()
	_stock()
	_seven()
	_robbing()
	_trading()
	_longest_route()
	_victory()
	_state()
	_whole_games()
	check.finish(self, "Rules")

## Three players in the middle of a game, the first of them to build, with empty hands.
func _deal(phase := "build") -> void:
	game = Rules.new()
	game.start(3)
	game.terrain = TERRAIN.duplicate()
	game.numbers = NUMBERS.duplicate()
	game.bandit = 9
	game.ports = {}
	game.turn = 0
	game.phase = phase

func _edge(one: int, two: int) -> int:
	return Rules.edges.find([mini(one, two), maxi(one, two)])

func _lay(player: int, corners: Array) -> void:
	for index in corners.size() - 1:
		game.paths[_edge(corners[index], corners[index + 1])] = player

static func _sorted(list: Array) -> Array:
	var found := list.duplicate()
	found.sort()
	return found

func _the_island() -> void:
	check.same([Rules.tile_spots.size(), Rules.corner_spots.size(), Rules.edges.size(), Rules.coast.size()], [19, 54, 72, 30],
		"tiles, corners, edges and coast edges")
	check.same(_sorted(Rules.neighbors(2)), [1, 3, 9], "the corners next to corner 2")
	check.same(_sorted(Rules.corner_tiles[2]), [0, 1, 4], "the tiles at corner 2")
	check.same(range(30).all(func(index):
		return Rules.edges[Rules.coast[index]].any(func(corner): return corner in Rules.edges[Rules.coast[(index + 1) % 30]])), true,
		"each coast edge touches the next")
	var seen := {}
	for island in 200:
		game = Rules.new()
		game.start(4)
		seen[str(game.terrain)] = true
		if _sorted(game.terrain) != [-1, 0, 0, 0, 0, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4]:
			check.yes(false, "the terrain of a new island")
		if _sorted(game.numbers) != [0, 2, 3, 3, 4, 4, 5, 5, 6, 6, 8, 8, 9, 9, 10, 10, 11, 11, 12]:
			check.yes(false, "the numbers of a new island")
		if game.terrain[game.bandit] != N or game.numbers[game.bandit] != 0:
			check.yes(false, "the bandit starts on the wasteland, which has no number")
		var strong := range(19).filter(func(tile): return game.numbers[tile] in [6, 8])
		for one in strong:
			for two in strong:
				if (Rules.tile_spots[one] - Rules.tile_spots[two]) in [Vector2i(2, 0), Vector2i(1, 3), Vector2i(-1, 3)]:
					check.yes(false, "a 6 or 8 next to another")
		if _sorted(game.ports.values()) != [-1, -1, -1, -1, 0, 1, 2, 3, 4]:
			check.yes(false, "the ports")
		var corners := {}
		for edge in game.ports:
			for corner in Rules.edges[edge]:
				corners[corner] = true
		if corners.size() != 18:
			check.yes(false, "two ports share a corner")
	check.yes(seen.size() > 190, "islands differ")

func _start_round() -> void:
	game = Rules.new()
	game.start(4)
	game.terrain = TERRAIN.duplicate()
	game.first = 2
	game.turn = 2
	var order := []
	# Far apart, so that each is legal; the last four are second outposts.
	var spots := [0, 7, 12, 16, 20, 27, 40, 2]
	for corner in spots:
		order.append(game.turn)
		check.yes(not game.roll(3, 4), "no roll in the start round")
		check.yes(game.build("outpost", corner), "a start outpost at %d" % corner)
		check.same(game.places("path"), Rules.corner_edges[corner], "the start path touches the new outpost at %d" % corner)
		check.yes(game.build("path", game.places("path")[0]), "a start path at %d" % corner)
	check.same(order, [2, 3, 0, 1, 1, 0, 3, 2], "the order of the start round")
	check.same([game.phase, game.turn], ["roll", 2], "then the first player rolls")
	check.same(game.hands[2], [1, 1, 0, 0, 1], "cards for the second outpost only, from tiles 0, 1 and 4")

func _harvest() -> void:
	_deal("roll")
	game.outposts[2] = 0
	game.towns[19] = 1
	check.yes(game.roll(3, 5), "a roll")
	check.same(game.hands, [[0, 0, 0, 0, 1], [0, 0, 0, 0, 2], [0, 0, 0, 0, 0]], "an 8 gives an outpost 1 ore and a town 2, also off turn")
	check.same(game.phase, "build", "then the player builds")
	check.yes(not game.roll(3, 5), "one roll in a turn")
	_deal("roll")
	game.outposts[2] = 0
	game.roll(2, 3)
	check.same(game.hands[0], [1, 0, 0, 0, 0], "a 5 gives wood from tile 0")
	_deal("roll")
	game.outposts[2] = 0
	game.bandit = 4
	game.roll(4, 4)
	check.same(game.hands[0], [0, 0, 0, 0, 0], "a tile with the bandit gives nothing")

func _short_supply() -> void:
	_deal("roll")
	game.outposts[2] = 0
	game.towns[19] = 1
	game.hands[2] = [0, 0, 0, 0, 17]
	game.roll(4, 4)
	check.same([game.hands[0][4], game.hands[1][4]], [0, 0], "two players are owed 3 ore and 2 are left: nobody gets any")
	_deal("roll")
	game.towns[19] = 1
	game.hands[2] = [0, 0, 0, 0, 18]
	game.roll(4, 4)
	check.same(game.hands[1][4], 1, "one player alone takes what remains")

func _costs() -> void:
	_deal()
	game.outposts[2] = 0
	_lay(0, [2, 9, 8])
	game.hands[0] = RICH.duplicate()
	check.yes(game.build("path", _edge(2, 1)), "a path")
	check.same(game.hands[0], [4, 4, 5, 5, 5], "a path costs 1 wood and 1 brick")
	check.yes(game.build("outpost", 8), "an outpost")
	check.same(game.hands[0], [3, 3, 4, 4, 5], "an outpost costs 1 wood, 1 brick, 1 wool and 1 grain")
	check.yes(game.build("town", 2), "a town")
	check.same(game.hands[0], [3, 3, 4, 2, 2], "a town costs 2 grain and 3 ore")
	check.same([game.outposts, game.towns], [{8: 0}, {2: 0}], "a town takes the place of the outpost")
	check.yes(not game.build("town", 8), "no town with only 2 ore")
	game.hands[0] = [1, 0, 5, 5, 5]
	check.same(game.places("path"), [], "no path without brick")
	game.hands[0] = [1, 1, 1, 0, 0]
	check.same(game.places("outpost"), [], "no outpost without grain")

func _spacing() -> void:
	_deal("outpost")
	game.outposts[2] = 1
	for corner in [2, 1, 3, 9]:
		check.yes(not game.build("outpost", corner), "corner %d is taken or next to an outpost" % corner)
	check.yes(game.build("outpost", 14), "two edges away is far enough")
	_deal()
	game.hands[0] = RICH.duplicate()
	_lay(0, [2, 9, 8])
	game.towns[2] = 1
	check.same(game.places("outpost"), [8], "an outpost needs an own path and room from a town")

func _connected_paths() -> void:
	_deal()
	game.hands[0] = RICH.duplicate()
	check.same(game.places("path"), [], "a path needs something to start from")
	game.outposts[2] = 0
	check.same(_sorted(game.places("path")), _sorted([_edge(2, 1), _edge(2, 3), _edge(2, 9)]), "from an own outpost")
	_lay(0, [2, 9])
	check.same(_sorted(game.places("path")), _sorted([_edge(2, 1), _edge(2, 3), _edge(9, 8), _edge(9, 18)]), "and from an own path")
	game.outposts[9] = 1
	check.same(_sorted(game.places("path")), _sorted([_edge(2, 1), _edge(2, 3)]), "but not through another player's outpost")
	check.yes(not game.build("path", _edge(2, 9)), "one path on each edge")

func _stock() -> void:
	_deal()
	game.hands[0] = RICH.duplicate()
	_lay(0, [2, 9, 8])
	for corner in [20, 24, 30, 40, 50]:
		game.outposts[corner] = 0
	check.same(game.left(0, "outpost"), 0, "all five outposts are out")
	check.same(game.places("outpost"), [], "so there is no sixth")
	game.build("town", 20)
	check.same(game.places("outpost"), [2, 8, 9], "a town gives one back")

func _seven() -> void:
	_deal("roll")
	game.outposts[2] = 0
	game.hands = [[7, 0, 0, 0, 0], [3, 3, 3, 0, 0], [0, 0, 0, 0, 8]]
	game.roll(6, 1)
	check.same([game.phase, game.owed, game.waiting()], ["discard", [0, 4, 4], [1, 2]], "7 cards are safe, and 9 and 8 cards put back 4")
	check.yes(not game.move_bandit(0), "the bandit waits")
	check.yes(not game.discard(1, [3, 0, 0, 0, 0]), "3 are too few")
	check.yes(not game.discard(1, [4, 0, 0, 0, 0]), "a player cannot put back cards that are not there")
	check.yes(not game.discard(0, [0, 0, 0, 0, 0]), "a player who owes nothing")
	check.yes(game.discard(2, [0, 0, 0, 0, 4]), "the later player may be first")
	check.same([game.phase, game.waiting()], ["discard", [1]], "the table waits for the other one")
	check.yes(game.discard(1, [1, 2, 1, 0, 0]), "a mix")
	check.same([game.phase, game.hands], ["bandit", [[7, 0, 0, 0, 0], [2, 1, 2, 0, 0], [0, 0, 0, 0, 4]]], "then the bandit moves")
	check.yes(not game.move_bandit(9), "the bandit must leave its tile")
	_deal("roll")
	game.roll(3, 4)
	check.same(game.phase, "bandit", "nobody has too many cards")

func _robbing() -> void:
	_deal("bandit")
	game.outposts[2] = 0
	game.move_bandit(0)
	check.same([game.phase, game.bandit], ["build", 0], "nobody to rob but oneself")
	_deal("bandit")
	game.outposts[2] = 1
	game.move_bandit(0)
	check.same(game.phase, "build", "a player without cards cannot be robbed")
	_deal("bandit")
	game.outposts[2] = 1
	game.hands[1] = [0, 0, 2, 0, 0]
	game.move_bandit(0)
	check.same([game.phase, game.hands], ["build", [[0, 0, 1, 0, 0], [0, 0, 1, 0, 0], [0, 0, 0, 0, 0]]], "a single victim loses one card at once")
	_deal("bandit")
	game.outposts[2] = 1
	game.towns[0] = 2
	game.hands = [[0, 0, 0, 0, 0], [0, 0, 1, 0, 0], [0, 0, 0, 3, 0]]
	game.move_bandit(0)
	check.same([game.phase, game.victims()], ["steal", [1, 2]], "a choice of two")
	check.yes(not game.steal(0), "not oneself")
	check.yes(game.steal(2), "the second one")
	check.same([game.phase, game.hands], ["build", [[0, 0, 0, 1, 0], [0, 0, 1, 0, 0], [0, 0, 0, 2, 0]]], "one grain changes hands")

func _trading() -> void:
	_deal()
	game.hands[0] = [4, 0, 3, 2, 0]
	check.yes(not game.can_trade(2, 4), "3 wool are not enough without a port")
	check.yes(not game.can_trade(0, 0), "wood for wood")
	check.yes(game.trade(0, 4), "4 wood for 1 ore")
	check.same(game.hands[0], [0, 0, 3, 2, 1], "the cards of the trade")
	game.outposts[0] = 0
	game.ports[_edge(0, 1)] = Rules.ANY
	check.yes(game.trade(2, 1), "3 wool for 1 brick at a general port")
	check.same(game.hands[0], [0, 1, 0, 2, 1], "the cards at 3:1")
	game.ports[_edge(0, 5)] = 3
	check.same([game.rate(0, 3), game.rate(0, 0), game.rate(1, 3)], [2, 3, 4], "2 grain, 3 of the rest, and 4 for others")
	check.yes(game.trade(3, 0), "2 grain for 1 wood")
	check.same(game.hands[0], [1, 1, 0, 0, 1], "the cards at 2:1")
	game.hands[0][0] = 4
	game.hands[1] = [0, 0, 0, 0, 18]
	check.yes(not game.can_trade(0, 4), "no ore is left in the supply")

func _longest_route() -> void:
	_deal()
	game.hands[0] = RICH.duplicate()
	game.outposts[0] = 0
	_lay(0, [0, 1, 2, 3, 4])
	check.same([game.route(0), game.route_holder], [4, -1], "4 paths are too short")
	game.build("path", _edge(4, 5))
	check.same([game.route(0), game.route_holder, game.points(0)], [5, 0, 3], "5 paths give 2 points")
	_lay(0, [2, 9])
	check.same(game.route(0), 5, "a side branch does not count")
	game.build("path", _edge(5, 0))
	check.same(game.route(0), 7, "a ring with a branch is one line of 7")
	_deal()
	_lay(0, [0, 1, 2, 3, 4, 5])
	_lay(1, [7, 10, 11, 12, 13])
	game.route_holder = 0
	game.turn = 1
	game.hands[1] = RICH.duplicate()
	game.build("path", _edge(7, 8))
	check.same([game.route(1), game.route_holder], [5, 0], "a tie leaves it where it is")
	check.yes(not game.build("path", _edge(12, 11)), "a taken edge")
	_lay(1, [13, 8])
	game._award_route()
	check.same([game.route(1), game.route_holder], [6, 1], "a longer route takes it")
	_deal()
	_lay(0, [0, 1, 2, 3, 4, 5])
	_lay(1, [2, 9])
	game.route_holder = 0
	game.turn = 1
	game.hands[1] = RICH.duplicate()
	check.yes(game.build("outpost", 2), "an outpost on another player's route")
	check.same([game.route(0), game.route_holder], [3, -1], "breaks it")

func _victory() -> void:
	_deal()
	game.towns = {0: 0, 20: 0, 30: 0, 40: 0}
	game.outposts = {50: 0}
	_lay(0, [2, 9, 8])
	game.hands[0] = RICH.duplicate()
	check.same([game.points(0), game.phase], [9, "build"], "9 points are not enough")
	game.build("outpost", 8)
	check.same([game.points(0), game.phase, game.turn, game.waiting()], [10, "over", 0, []], "10 points win at once")
	check.yes(not game.end_turn(), "nothing follows")
	_deal()
	game.towns = {0: 1, 20: 1, 30: 1, 40: 1}
	game.outposts = {50: 1, 44: 1}
	game.hands[0] = [1, 1, 0, 0, 0]
	game.outposts[2] = 0
	game.build("path", _edge(2, 9))
	check.same(game.phase, "build", "10 points do not win in another player's turn")
	game.end_turn()
	check.same([game.phase, game.turn], ["over", 1], "but when the own turn comes")

func _state() -> void:
	game = Rules.new()
	game.start(4)
	for step in 300:
		Bot.play(game, Bot.step(game))
	var copy := Rules.new()
	copy.restore(str_to_var(var_to_str(game.state())))
	check.same(copy.state(), game.state(), "a game comes back from its text")

func _whole_games() -> void:
	var turns := []
	for index in GAMES:
		game = Rules.new()
		game.start(3 + index % 2)
		var is_wild := index % 4 > 1
		var count := 0
		var steps := 0
		while game.phase != "over" and steps < 40000:
			steps += 1
			var next := Bot.step(game, is_wild)
			count += 1 if next[0] == "end" else 0
			if not Bot.play(game, next):
				check.yes(false, "game %d refuses %s in %s" % [index, next, game.phase])
				break
			if not _is_sound():
				check.yes(false, "game %d is broken after %s" % [index, next])
				break
		check.same(game.phase, "over", "game %d ends (random steps: %s, points: %s)" % [index, is_wild, range(game.players).map(game.points)])
		turns.append(count)
	turns.sort()
	print("%d games, %d to %d turns, median %d" % [GAMES, turns[0], turns.back(), turns[GAMES / 2]])

func _is_sound() -> bool:
	for resource in 5:
		if game.supply(resource) < 0 or game.hands.any(func(hand): return hand[resource] < 0):
			return false
	for player in game.players:
		for kind in Rules.STOCK:
			if game.left(player, kind) < 0:
				return false
	return game.phase == "over" or not game.waiting().is_empty()

extends RefCounted

const Rules := preload("res://rules.gd")

## The next step of a simple player, as [kind, value]. With `is_wild` it takes any legal step.
static func step(game: Rules, is_wild := false) -> Array:
	match game.phase:
		"outpost", "path":
			var spots := game.places(game.phase)
			return [game.phase, spots.pick_random() if is_wild or game.phase == "path" else _best_corner(game, spots)]
		"roll": return ["roll", 0]
		"discard": return ["discard", game.waiting().pick_random()]
		"bandit": return ["tile", range(19).filter(func(tile): return tile != game.bandit).pick_random()]
		"steal": return ["steal", game.victims().pick_random()]
	return _wild_build(game) if is_wild else _build(game)

static func _wild_build(game: Rules) -> Array:
	var found := [["end", 0]]
	for kind in Rules.COSTS:
		for place in game.places(kind):
			found.append([kind, place])
	for give in 5:
		for take in 5:
			if game.can_trade(give, take):
				found.append(["trade", [give, take]])
	return found.pick_random()

static func _build(game: Rules) -> Array:
	for kind in ["town", "outpost"]:
		var spots := game.places(kind)
		if spots:
			return [kind, _best_corner(game, spots)]
	var has_room := range(54).any(func(corner): return game._has_room(corner) and game._has_path(corner))
	var goals := ["town"]
	if game.left(game.turn, "outpost") > 0:
		goals.append("outpost" if has_room else "path")
	if "path" in goals and game.places("path"):
		return ["path", game.places("path").pick_random()]
	for kind in goals:
		for take in 5:
			if game.hands[game.turn][take] < Rules.COSTS[kind][take]:
				for give in 5:
					if game.can_trade(give, take) and game.hands[game.turn][give] - game.rate(game.turn, give) >= Rules.COSTS[kind][give]:
						return ["trade", [give, take]]
	return ["end", 0]

static func _best_corner(game: Rules, spots: Array) -> int:
	var worth := func(corner):
		return Rules.corner_tiles[corner].reduce(func(sum, tile): return sum + 6 - absi(7 - game.numbers[tile]) if game.numbers[tile] else sum, 0)
	var best: int = spots.map(worth).max()
	return spots.filter(func(corner): return worth.call(corner) == best).pick_random()

## The first cards of the hand, as many as the player has to put back.
static func cards_to_put_back(game: Rules, player: int) -> Array:
	var cards := [0, 0, 0, 0, 0]
	var rest: int = game.owed[player]
	for resource in 5:
		cards[resource] = mini(rest, game.hands[player][resource])
		rest -= cards[resource]
	return cards

static func play(game: Rules, next: Array) -> bool:
	match next[0]:
		"roll": return game.roll()
		"discard": return game.discard(next[1], cards_to_put_back(game, next[1]))
		"tile": return game.move_bandit(next[1])
		"steal": return game.steal(next[1])
		"trade": return game.trade(next[1][0], next[1][1])
		"end": return game.end_turn()
	return game.build(next[0], next[1])

extends RefCounted

## The rules of RULES.md, without anything on the screen. Players are numbered clockwise from 0.

const RESOURCES := ["wood", "brick", "wool", "grain", "ore"]
const TERRAINS := [0, 0, 0, 0, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, WASTELAND]
const NUMBERS := [2, 3, 3, 4, 4, 5, 5, 6, 6, 8, 8, 9, 9, 10, 10, 11, 11, 12]
const PORTS := [0, 1, 2, 3, 4, ANY, ANY, ANY, ANY]
## Places on the coast's 30 edges, so that no two ports share a corner.
const PORT_STEPS := [0, 3, 6, 10, 13, 16, 20, 23, 26]
const COSTS := {"path": [1, 1, 0, 0, 0], "outpost": [1, 1, 1, 1, 0], "town": [0, 0, 0, 2, 3]}
const STOCK := {"path": 15, "outpost": 5, "town": 4}
const SUPPLY := 19
const HAND_LIMIT := 7
const ROUTE_LENGTH := 5
const GOAL := 10
const WASTELAND := -1
const ANY := -1
const NOBODY := -1
const STATE := ["players", "terrain", "numbers", "ports", "bandit", "hands", "paths", "outposts", "towns", "phase", "turn", "first",
	"placed", "last_outpost", "dice", "gained", "owed", "route_holder"]

## The middle of each tile and the place of each corner, in half tile widths and quarter tile heights.
static var tile_spots: Array[Vector2i] = []
static var corner_spots: Array[Vector2i] = []
## The six corners of each tile, clockwise from the top.
static var tile_corners := []
## The two corners of each edge.
static var edges := []
static var corner_edges := []
static var corner_tiles := []
## The coast's edges, clockwise.
static var coast := []

var players := 0
## A resource or WASTELAND for each tile.
var terrain := []
var numbers := []
## Edge to resource, or to ANY.
var ports := {}
var bandit := 0
## The count of each resource for each player.
var hands := []
## Edge to player, and corner to player.
var paths := {}
var outposts := {}
var towns := {}
## "outpost" and "path" in the start round, then "roll", "discard", "bandit", "steal", "build", and "over".
var phase := ""
var turn := 0
var first := 0
## How many outposts the start round has placed.
var placed := 0
var last_outpost := 0
var dice := []
## What each player got from the last roll.
var gained := []
## How many cards each player still has to put back after a 7.
var owed := []
var route_holder := NOBODY

static func _static_init() -> void:
	var found := {}
	var edge_ids := {}
	var used := []
	for row in 5:
		var width: int = [3, 4, 5, 4, 3][row]
		for column in width:
			var middle := Vector2i(column * 2 - width + 1, (row - 2) * 3)
			tile_spots.append(middle)
			var around := []
			for step in [Vector2i(0, -2), Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var spot: Vector2i = middle + step
				if not found.has(spot):
					found[spot] = corner_spots.size()
					corner_spots.append(spot)
					corner_edges.append([])
					corner_tiles.append([])
				around.append(found[spot])
				corner_tiles[found[spot]].append(tile_spots.size() - 1)
			tile_corners.append(around)
			for side in 6:
				var ends := [around[side], around[(side + 1) % 6]]
				var key := [ends.min(), ends.max()]
				if not edge_ids.has(key):
					edge_ids[key] = edges.size()
					for corner in key:
						corner_edges[corner].append(edges.size())
					edges.append(key)
					used.append(0)
				used[edge_ids[key]] += 1
	coast = range(edges.size()).filter(func(edge): return used[edge] == 1)
	coast.sort_custom(func(a, b): return _bearing(a) < _bearing(b))

static func _bearing(edge: int) -> float:
	var middle := Vector2(corner_spots[edges[edge][0]] + corner_spots[edges[edge][1]])
	return (middle * Vector2(sqrt(3), 1)).angle()

static func neighbors(corner: int) -> Array:
	return corner_edges[corner].map(func(edge): return edges[edge][0] if edges[edge][1] == corner else edges[edge][1])

func start(count: int) -> void:
	players = count
	terrain = TERRAINS.duplicate()
	terrain.shuffle()
	bandit = terrain.find(WASTELAND)
	numbers = _spread_numbers()
	while _strong_numbers_touch():
		numbers = _spread_numbers()
	var kinds := PORTS.duplicate()
	kinds.shuffle()
	ports = {}
	for index in PORT_STEPS.size():
		ports[coast[PORT_STEPS[index]]] = kinds[index]
	hands = _nothing()
	gained = _nothing()
	owed = range(count).map(func(_player): return 0)
	paths = {}
	outposts = {}
	towns = {}
	dice = []
	placed = 0
	route_holder = NOBODY
	first = randi_range(0, count - 1)
	turn = first
	phase = "outpost"

func _nothing() -> Array:
	return range(players).map(func(_player): return [0, 0, 0, 0, 0])

func _spread_numbers() -> Array:
	var spread := NUMBERS.duplicate()
	spread.shuffle()
	spread.insert(bandit, 0)
	return spread

func _strong_numbers_touch() -> bool:
	return edges.any(func(ends):
		var strong: Array = corner_tiles[ends[0]].filter(func(tile): return tile in corner_tiles[ends[1]] and numbers[tile] in [6, 8])
		return strong.size() == 2)

func state() -> Dictionary:
	var found := {}
	for key in STATE:
		found[key] = get(key)
	return found

func restore(found: Dictionary) -> void:
	for key in STATE:
		set(key, found[key])

func owner_of(corner: int) -> int:
	return outposts.get(corner, towns.get(corner, NOBODY))

func left(player: int, kind: String) -> int:
	var laid: Dictionary = {"path": paths, "outpost": outposts, "town": towns}[kind]
	return STOCK[kind] - laid.values().count(player)

func points(player: int) -> int:
	return outposts.values().count(player) + 2 * towns.values().count(player) + (2 if route_holder == player else 0)

func supply(resource: int) -> int:
	return hands.reduce(func(rest, hand): return rest - hand[resource], SUPPLY)

func hand_size(player: int) -> int:
	return hands[player].reduce(func(sum, count): return sum + count, 0)

func can_pay(player: int, kind: String) -> bool:
	return range(5).all(func(resource): return hands[player][resource] >= COSTS[kind][resource])

## The players the table waits for.
func waiting() -> Array:
	if phase == "discard":
		return range(players).filter(func(player): return owed[player] > 0)
	return [] if phase == "over" else [turn]

## The edges or corners where the player whose turn it is may build this now.
func places(kind: String) -> Array:
	if phase in ["outpost", "path"]:
		if kind != phase:
			return []
		if kind == "path":
			return corner_edges[last_outpost].filter(func(edge): return not paths.has(edge))
		return range(corner_spots.size()).filter(_has_room)
	if phase != "build" or left(turn, kind) == 0 or not can_pay(turn, kind):
		return []
	match kind:
		"path": return range(edges.size()).filter(func(edge): return not paths.has(edge) and edges[edge].any(_leads_on))
		"outpost": return range(corner_spots.size()).filter(func(corner): return _has_room(corner) and _has_path(corner))
	return outposts.keys().filter(func(corner): return outposts[corner] == turn)

func _has_room(corner: int) -> bool:
	return owner_of(corner) == NOBODY and neighbors(corner).all(func(next): return owner_of(next) == NOBODY)

func _has_path(corner: int) -> bool:
	return corner_edges[corner].any(func(edge): return paths.get(edge, NOBODY) == turn)

func _leads_on(corner: int) -> bool:
	return owner_of(corner) == turn or owner_of(corner) == NOBODY and _has_path(corner)

func build(kind: String, place: int) -> bool:
	if place not in places(kind):
		return false
	var is_start := phase != "build"
	if not is_start:
		for resource in 5:
			hands[turn][resource] -= COSTS[kind][resource]
	match kind:
		"path": paths[place] = turn
		"outpost": outposts[place] = turn
		"town":
			outposts.erase(place)
			towns[place] = turn
	if is_start:
		_go_on_with_start(kind, place)
	else:
		_award_route()
		_look_for_winner()
	return true

func _go_on_with_start(kind: String, place: int) -> void:
	if kind == "outpost":
		last_outpost = place
		placed += 1
		phase = "path"
		if placed > players:
			for tile in corner_tiles[place]:
				if terrain[tile] != WASTELAND:
					hands[turn][terrain[tile]] += 1
	elif placed == players * 2:
		phase = "roll"
	else:
		var step := placed if placed < players else 2 * players - 1 - placed
		turn = (first + step) % players
		phase = "outpost"

func roll(one := randi_range(1, 6), two := randi_range(1, 6)) -> bool:
	if phase != "roll":
		return false
	dice = [one, two]
	gained = _nothing()
	if one + two == 7:
		for player in players:
			owed[player] = floori(hand_size(player) / 2.0) if hand_size(player) > HAND_LIMIT else 0
		phase = "discard" if owed.max() > 0 else "bandit"
	else:
		_harvest(one + two)
		phase = "build"
	return true

func _harvest(number: int) -> void:
	var due := _nothing()
	for tile in terrain.size():
		if numbers[tile] == number and tile != bandit:
			for corner in tile_corners[tile]:
				if owner_of(corner) != NOBODY:
					due[owner_of(corner)][terrain[tile]] += 2 if towns.has(corner) else 1
	for resource in 5:
		var takers := range(players).filter(func(player): return due[player][resource] > 0)
		var total: int = takers.reduce(func(sum, player): return sum + due[player][resource], 0)
		var rest := supply(resource)
		if total > rest and takers.size() > 1:
			continue
		for player in takers:
			gained[player][resource] = mini(due[player][resource], rest)
			hands[player][resource] += gained[player][resource]

func discard(player: int, cards: Array) -> bool:
	var total: int = cards.reduce(func(sum, count): return sum + count, 0)
	if phase != "discard" or owed[player] == 0 or total != owed[player]:
		return false
	if range(5).any(func(resource): return cards[resource] < 0 or cards[resource] > hands[player][resource]):
		return false
	for resource in 5:
		hands[player][resource] -= cards[resource]
	owed[player] = 0
	if owed.max() == 0:
		phase = "bandit"
	return true

func move_bandit(tile: int) -> bool:
	if phase != "bandit" or tile == bandit:
		return false
	bandit = tile
	phase = "steal"
	var found := victims()
	if found.is_empty():
		phase = "build"
	elif found.size() == 1:
		steal(found[0])
	return true

func victims() -> Array:
	if phase != "steal":
		return []
	return range(players).filter(func(player):
		return player != turn and hand_size(player) > 0 and tile_corners[bandit].any(func(corner): return owner_of(corner) == player))

func steal(victim: int) -> bool:
	if victim not in victims():
		return false
	var cards := []
	for resource in 5:
		for card in hands[victim][resource]:
			cards.append(resource)
	var taken: int = cards.pick_random()
	hands[victim][taken] -= 1
	hands[turn][taken] += 1
	gained[turn][taken] += 1
	phase = "build"
	return true

## How many equal cards the supply takes for one card.
func rate(player: int, resource: int) -> int:
	var best := 4
	for edge in ports:
		if edges[edge].any(func(corner): return owner_of(corner) == player):
			if ports[edge] == resource:
				return 2
			if ports[edge] == ANY:
				best = 3
	return best

func can_trade(give: int, take: int) -> bool:
	return phase == "build" and give != take and hands[turn][give] >= rate(turn, give) and supply(take) > 0

func trade(give: int, take: int) -> bool:
	if not can_trade(give, take):
		return false
	hands[turn][give] -= rate(turn, give)
	hands[turn][take] += 1
	return true

func end_turn() -> bool:
	if phase != "build":
		return false
	turn = (turn + 1) % players
	phase = "roll"
	dice = []
	gained = _nothing()
	_look_for_winner()
	return true

func _look_for_winner() -> void:
	if points(turn) >= GOAL:
		phase = "over"

func route(player: int) -> int:
	var own := paths.keys().filter(func(edge): return paths[edge] == player)
	var longest := 0
	for edge in own:
		for corner in edges[edge]:
			longest = maxi(longest, _walk(player, corner, {}))
	return longest

func _walk(player: int, corner: int, walked: Dictionary) -> int:
	if walked and owner_of(corner) not in [player, NOBODY]:
		return 0
	var longest := 0
	for edge in corner_edges[corner]:
		if paths.get(edge, NOBODY) == player and not walked.has(edge):
			walked[edge] = true
			var next: int = edges[edge][0] if edges[edge][1] == corner else edges[edge][1]
			longest = maxi(longest, 1 + _walk(player, next, walked))
			walked.erase(edge)
	return longest

func _award_route() -> void:
	var lengths := range(players).map(route)
	var longest: int = lengths.max()
	if route_holder != NOBODY and longest >= ROUTE_LENGTH and lengths[route_holder] == longest:
		return
	route_holder = lengths.find(longest) if longest >= ROUTE_LENGTH and lengths.count(longest) == 1 else NOBODY

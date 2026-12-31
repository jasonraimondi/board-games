extends RefCounted

## What the table may know of the game. The rules and the secret hands stay in the Kotlin of `native/`.
## Players are numbered clockwise from 0.

const RESOURCES := ["wood", "brick", "wool", "grain", "ore"]
const KINDS := ["path", "outpost", "town"]
const WASTELAND := -1
const ANY := -1
const NOBODY := -1
const MAPS := ["paths", "outposts", "towns"]

## The middle of each tile and the place of each corner, in half tile widths and quarter tile heights.
static var tile_spots: Array[Vector2i] = []
static var corner_spots: Array[Vector2i] = []
## The two corners of each edge.
static var edges := []
static var costs := {}
## The title of each action card, and what it does.
static var action_cards := []

var is_playing := false
## The places with a player, clockwise from the upper left. The index is the player's number.
var seated := []
## The places that belong to a phone, those whose phone is silent, and those that another phone asks for.
var phones := []
var away := []
var claims := []
var link := ""
var trouble := ""
var unsaved := false

## A resource or WASTELAND for each tile.
var terrain := []
var numbers := []
## Edge to resource, or to ANY, and edge to the tile beside it.
var ports := {}
var port_tiles := {}
var bandit := 0
## Edge to player, and corner to player.
var paths := {}
var outposts := {}
var towns := {}
var phase := ""
var turn := 0
var step := 0
var seven := 0
var dice := []
var waiting := []
var victims := []
var holder := NOBODY
var guard_holder := NOBODY
## How many action cards nobody has bought yet.
var stack := 0
## The action card of this turn, or -1, and whether it is still being carried out.
var played := -1
var is_acting := false
var free_paths := 0
## How many cards a Bounty takes now.
var bounty := 0
## The resource that a Seizure of this turn took, or -1.
var seized := -1
## What everybody may know of each player.
var people := []
## The hand of each player and what can be done with it, or null for a secret hand.
var open := []
## Where the board lets a player with a secret hand build, whether or not there are cards for it.
var room := {}
var offer := {}

static func learn(layout: String) -> void:
	var found: Dictionary = whole(JSON.parse_string(layout))
	tile_spots.assign(found.tiles.map(func(spot): return Vector2i(spot[0], spot[1])))
	corner_spots.assign(found.corners.map(func(spot): return Vector2i(spot[0], spot[1])))
	edges = found.edges
	costs = found.costs
	action_cards = found.actions

## JSON knows only floats, and an array does not find an int among them.
static func whole(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT: return int(value)
		TYPE_ARRAY: return value.map(whole)
		TYPE_DICTIONARY:
			for key in value:
				value[key] = whole(value[key])
	return value

func read(text: String) -> void:
	var found: Dictionary = whole(JSON.parse_string(text))
	room = {}
	offer = {}
	for key in found:
		if key in MAPS:
			set(key, _map(found[key]))
		elif key == "ports":
			ports = _map(found.ports)
			port_tiles = _map(found.ports.map(func(port): return [port[0], port[2]]))
		else:
			set(key.to_snake_case(), found[key])

static func _map(pairs: Array) -> Dictionary:
	var found := {}
	for pair in pairs:
		found[pair[0]] = pair[1]
	return found

func is_secret(player: int) -> bool:
	return open[player] == null

## The edges or corners where the player whose turn it is may build this.
func places(kind: String) -> Array:
	return (room if is_secret(turn) else open[turn].places)[kind]

func can_trade(give: int, take: int) -> bool:
	return not is_secret(turn) and give != take and give in open[turn].gives and take in open[turn].gets

## The answer of a player to the open offer, or nothing.
func answer_of(player: int) -> Dictionary:
	for answer in offer.get("answers", []):
		if answer.player == player:
			return answer
	return {}

extends RefCounted

## The controls at both short ends of the table: a rack with the tools, and below it a chest of drawers with the toys by kind. To add a
## tool, a drawer or a toy, add it to a list here, and every place follows. Places are pixels.

const Feel := preload("res://feel.gd")
const Stock := preload("res://stock.gd")
const TableCamera := preload("res://table_camera.gd")
## A toy with one of these names is a new train.
static var ENGINES := Stock.NAMES.slice(0, Stock.ENGINES)
## By name, the toy that is its picture, and the color that it gives to the edge of the table. Board cannot tell whose finger it is, so
## a picked tool is for all. The eraser lies below them in the rack.
static var TOOLS := {
	"track": {"picture": "straight", "edge": Color("ecc78f")},
	"road": {"picture": "street", "edge": Color("626266")},
	"water": {"picture": "water", "edge": Color("3f9ded")},
	"fence": {"picture": "fence", "edge": Color("7fae3c")},
}
## `front` is the toy on the front of a drawer. The toys fill its columns from above.
static var DRAWERS := [
	{"paint": Color("d29c33"), "front": "switch_left", "toys": ["tight_curve", "wide_curve", "short_left", "short_right", "switch_left", "switch_right", "switch_y", "switch_three", "cross", "wash", "castle", "chimes"]},
	{"paint": Color("bd4437"), "front": "tunnel", "toys": ["bridge", "long_bridge", "drawbridge", "station", "crane", "shed", "turntable", "tunnel", "road", "end_stop"]},
	{"paint": Color("558d48"), "front": "tree", "toys": ["tree", "round_tree", "bush", "house", "barn", "windmill", "pond", "gate", "ball", "birdhouse", "carousel"]},
	{"paint": Color("d08598"), "front": "cow", "toys": ["cow", "horse", "sheep", "pig", "dog", "shepherd", "duck", "farmer", "conductor", "girl", "boy", "red_haired_girl", "grandmother", "grandfather", "traveler"]},
	{"paint": Color("4a6f8c"), "front": "steam", "toys": ENGINES},
	{"paint": Color("8a6bb0"), "front": "fire_engine", "toys": ["car", "truck", "school_bus", "tractor", "police_car", "ambulance", "fire_engine", "garbage_truck", "boat", "sailboat", "tugboat", "ferry", "fishing_boat"]},
]
## These take two places side by side.
static var WIDE := ["bridge", "long_bridge", "drawbridge", "station", "crane", "shed", "wash", "gate", "chimes"] + ENGINES
const SIDES := 2
## Board's settings button is above the rack at the right, and Exit below the chest there.
const TOP := 104.0
const BOTTOM := 960.0
const WIDTH := 112.0
const BESIDE := 8.0
## Between a rack and its chest, and between a chest and its drawers.
const APART := 12.0
const DRAWER_APART := 4.0
## Each side has room for so many drawers that are open, one above the other. The lowest is used first.
const RAILS := 2
const RAILS_APART := 8.0
const ROWS := 4
const SLOT := 100.0
## The painted side of a drawer.
const RIM := 12.0

var picked := ""
## The drawers that are out or on their way, the oldest first: {side, number, rail, used, out, closes}. `used` is when someone last
## touched it, and `out` how far it is out, from 0 to 1.
var open := []
## By finger that came down in a drawer, until it lifts: {drawer, toy, from, is_taken}.
var _touches := {}

static func _left(side: int) -> float:
	return BESIDE if side == 0 else TableCamera.SCREEN.x - BESIDE - WIDTH

static func _pitch() -> float:
	return (BOTTOM - TOP - APART) / (TOOLS.size() + 1 + DRAWERS.size())

static func rack(side: int) -> Rect2:
	return Rect2(_left(side), TOP, WIDTH, _pitch() * (TOOLS.size() + 1))

static func chest(side: int) -> Rect2:
	return Rect2(_left(side), BOTTOM - _pitch() * DRAWERS.size(), WIDTH, _pitch() * DRAWERS.size())

static func tool(side: int, name: String) -> Rect2:
	return _in_rack(side, TOOLS.keys().find(name))

static func eraser(side: int) -> Rect2:
	return _in_rack(side, TOOLS.size())

static func _in_rack(side: int, number: int) -> Rect2:
	return Rect2(_left(side), TOP + _pitch() * number, WIDTH, _pitch())

static func front(side: int, number: int) -> Rect2:
	return Rect2(_left(side), chest(side).position.y + _pitch() * number, WIDTH, _pitch())

## By toy, its place from the corner of its drawer.
static func slots(number: int) -> Dictionary:
	var found := {}
	var taken := {}
	for toy in DRAWERS[number].toys:
		var size := Vector2i(2 if toy in WIDE else 1, 1)
		var place := Vector2i.ZERO
		while range(size.x).any(func(x): return taken.has(place + Vector2i(x, 0))):
			place = Vector2i(place.x, place.y + 1) if place.y + 1 < ROWS else Vector2i(place.x + 1, 0)
		for x in size.x:
			taken[place + Vector2i(x, 0)] = true
		found[toy] = Rect2(Vector2.ONE * RIM + place * SLOT, size * SLOT)
	return found

static func drawer_size(number: int) -> Vector2:
	var columns: float = slots(number).values().map(func(slot): return slot.end.x).max()
	return Vector2(columns + RIM, ROWS * SLOT + 2 * RIM)

## Where a drawer lies that is quite out.
static func place(it: Dictionary) -> Rect2:
	var size := drawer_size(it.number)
	var x := _left(0) + WIDTH + DRAWER_APART if it.side == 0 else _left(1) - DRAWER_APART - size.x
	return Rect2(Vector2(x, BOTTOM - size.y - (RAILS - 1 - it.rail) * (size.y + RAILS_APART)), size)

## Where it is now, on its way from behind the chest.
static func place_now(it: Dictionary) -> Rect2:
	var where := place(it)
	var left := pow(1 - it.out, 2) * (where.size.x + DRAWER_APART)
	where.position.x += left if it.side else -left
	return where

static func fixed() -> Array[Rect2]:
	return [rack(0), rack(1), chest(0), chest(1)]

## All that hides the table now.
func covers() -> Array[Rect2]:
	return fixed() + Array(open.map(place), TYPE_RECT2, "", null)

## Whether a finger here is for these controls, also if it comes down in a narrow gap between two of them.
func has_point(at: Vector2) -> bool:
	return range(SIDES).any(func(side): return rack(side).merge(chest(side)).grow_individual(BESIDE, 0, BESIDE, 0).has_point(at)) \
		or open.any(func(it): return place(it).grow(DRAWER_APART).has_point(at))

static func buttons() -> Dictionary:
	var found := {}
	for side in SIDES:
		for name in TOOLS:
			found["%s %d" % [name, side]] = tool(side, name)
		for number in DRAWERS.size():
			found["drawer %d %d" % [side, number]] = front(side, number)
	return found

## Picks the tool of a button, or puts it away if it is picked. Returns false for any other button.
func pick(button: String) -> bool:
	var name := button.get_slice(" ", 0)
	if not TOOLS.has(name):
		return false
	picked = "" if picked == name else name
	return true

## A tap on the front of a drawer opens or closes it. One that someone uses stays open. One that opens puts the tool away, since whoever wants a
## toy does not want to draw.
func press(side: int, number: int, time: int) -> void:
	var out := 0.0
	for it in open:
		if it.side == side and it.number == number:
			if not it.closes:
				it.closes = not _is_in_use(it)
				return
			out = it.out
			open.erase(it)
			break
	var others := open.filter(func(it): return it.side == side and not it.closes)
	var free := range(RAILS).filter(func(rail): return not others.any(func(it): return it.rail == rail))
	if not free:
		var unused := others.filter(func(it): return not _is_in_use(it))
		if not unused:
			return
		unused.sort_custom(func(one, other): return one.used < other.used)
		unused[0].closes = true
		free = [unused[0].rail]
	picked = ""
	open.append({"side": side, "number": number, "rail": free.back(), "used": time, "out": out, "closes": false})

func _is_in_use(it: Dictionary) -> bool:
	return _touches.values().any(func(touch): return is_same(touch.drawer, it))

## Must be called once in every frame.
func advance(delta: float, time: int) -> void:
	for it in open.duplicate():
		if _is_in_use(it):
			it.used = time
		elif time - it.used >= Feel.DRAWER_STAYS:
			it.closes = true
		it.out = move_toward(it.out, 0.0 if it.closes else 1.0, delta / Feel.DRAWER_TIME)
		if it.closes and it.out == 0:
			open.erase(it)

func down(finger: int, at: Vector2) -> void:
	# The last one is on top.
	for i in range(open.size() - 1, -1, -1):
		var it: Dictionary = open[i]
		if not it.closes and place(it).has_point(at):
			_touches[finger] = {"drawer": it, "toy": _toy_at(it, at), "from": at, "is_taken": false}
			return

static func _toy_at(it: Dictionary, at: Vector2) -> String:
	var places := slots(it.number)
	for toy in places:
		if places[toy].has_point(at - place_now(it).position):
			return toy
	return ""

## Whether the finger is still in a drawer and has taken nothing.
func has(finger: int) -> bool:
	return _touches.has(finger) and not _touches[finger].is_taken

## Returns the toy that the finger takes out now, or "". That puts the tool away.
func move(finger: int, at: Vector2) -> String:
	var it: Dictionary = _touches[finger]
	if not it.toy or at.distance_to(it.from) <= Feel.REST_WIDTH:
		return ""
	it.is_taken = true
	picked = ""
	return it.toy

## The toy that a finger rests on, or "".
func below(finger: int) -> String:
	return _touches[finger].toy if has(finger) else ""

func let_go(finger: int) -> void:
	_touches.erase(finger)

func drop() -> void:
	_touches.clear()

## Only the pixels at the side of the screen up to which these controls hide the floor at this height.
func covered(side: int, y: float) -> float:
	var widths := [WIDTH + BESIDE]
	for it in open:
		var where := place(it)
		if it.side == side and y >= where.position.y and y < where.end.y:
			widths.append(WIDTH + BESIDE + DRAWER_APART + where.size.x)
	return widths.max()

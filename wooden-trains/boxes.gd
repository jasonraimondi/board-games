extends RefCounted

## The toy boxes at both sides of the screen. Each has a tab for every group of toys and a list of one group. The list is longer than
## the box: a finger slides it up and down, and takes a toy out sideways. Places are pixels.

const Feel := preload("res://feel.gd")
const PLACES: Array[Rect2] = [Rect2(128, 228, 112, 552), Rect2(1680, 228, 112, 552)]
## Above them, the track piece that people pick to draw track. Board cannot tell whose finger it is, so the pick is for all.
const TRACKS: Array[Rect2] = [Rect2(128, 116, 112, 104), Rect2(1680, 116, 112, 104)]
## The same for the piece of road, right above that. Only one of them is picked at a time.
const ROADS: Array[Rect2] = [Rect2(128, 4, 112, 104), Rect2(1680, 4, 112, 104)]
## And for water, beside the track piece.
const WATERS: Array[Rect2] = [Rect2(8, 100, 112, 104), Rect2(1800, 100, 112, 104)]
## The first toy of a group is also the picture on its tab.
const GROUPS := [
	["tight_curve", "short_left", "short_right", "wide_curve", "switch_left", "switch_right", "switch_y", "switch_three", "cross"],
	["bridge", "long_bridge", "drawbridge", "turntable", "tunnel", "station", "road", "end_stop"],
	["tree", "house", "barn", "windmill", "pond", "fence", "round_tree", "bush", "car", "boat"],
	["cow", "horse", "sheep", "pig", "dog", "shepherd", "duck", "farmer", "conductor", "girl"],
]
const TAB_HEIGHT := 72.0
const TABS_IN_ROW := 2
## The height of the place of one toy. The list ends within a place, so that a toy that is cut off shows that there are more.
const TOY_HEIGHT := 112.0

## By box, the number of its group, and how far its list has been slid up.
var shown := [0, 0]
var slid := [0.0, 0.0]
var is_track_picked := false
var is_road_picked := false
var is_water_picked := false
## By finger in a list: {box, kind, from, at, slides}.
var _touches := {}

static func list(box: int) -> Rect2:
	return PLACES[box].grow_individual(0, -TAB_HEIGHT * ceili(float(GROUPS.size()) / TABS_IN_ROW), 0, 0)

static func tab(box: int, group: int) -> Rect2:
	var size := Vector2(PLACES[box].size.x / TABS_IN_ROW, TAB_HEIGHT)
	return Rect2(PLACES[box].position + size * Vector2(group % TABS_IN_ROW, group / TABS_IN_ROW), size)

static func buttons() -> Dictionary:
	var found := {}
	for box in PLACES.size():
		for group in GROUPS.size():
			found["tab %d %d" % [box, group]] = tab(box, group)
		found["track %d" % box] = TRACKS[box]
		found["road %d" % box] = ROADS[box]
		found["water %d" % box] = WATERS[box]
	return found

func pick(button: String) -> void:
	is_track_picked = button.begins_with("track ") and not is_track_picked
	is_road_picked = button.begins_with("road ") and not is_road_picked
	is_water_picked = button.begins_with("water ") and not is_water_picked

func is_any_picked() -> bool:
	return is_track_picked or is_road_picked or is_water_picked

## Tabs are small. One that is shown already gives the next, so that a finger that misses still changes the list.
func press(button: String) -> void:
	var box := int(button.get_slice(" ", 1))
	var group := int(button.get_slice(" ", 2))
	shown[box] = group if group != shown[box] else (group + 1) % GROUPS.size()
	slid[box] = 0.0

func down(finger: int, at: Vector2) -> void:
	for box in PLACES.size():
		if list(box).has_point(at):
			var toys: Array = GROUPS[shown[box]]
			var number := int((at.y - list(box).position.y + slid[box]) / TOY_HEIGHT)
			_touches[finger] = {"box": box, "kind": toys[number] if number < toys.size() else "", "from": at, "at": at, "slides": false}

func has(finger: int) -> bool:
	return _touches.has(finger)

## Returns the toy that the finger takes out now, or "". A finger that has slid the list still takes one once it leaves the box at the
## side, so that nobody has to pull out straight.
func move(finger: int, at: Vector2) -> String:
	var it: Dictionary = _touches[finger]
	var place := PLACES[it.box]
	var way: Vector2 = at - it.from
	var is_out := at.x < place.position.x or at.x > place.end.x
	if not is_out and not it.slides:
		if way.length() <= Feel.REST_WIDTH:
			return ""
		it.slides = absf(way.y) > absf(way.x)
	if is_out or not it.slides:
		if it.kind:
			_touches.erase(finger)
		return it.kind
	var most := maxf(0, GROUPS[shown[it.box]].size() * TOY_HEIGHT - list(it.box).size.y)
	slid[it.box] = clampf(slid[it.box] + it.at.y - at.y, 0, most)
	it.at = at
	return ""

## The toy that a finger rests on which has not slid the list, or "".
func below(finger: int) -> String:
	return _touches[finger].kind if has(finger) and not _touches[finger].slides else ""

func let_go(finger: int) -> void:
	_touches.erase(finger)

func drop() -> void:
	_touches.clear()

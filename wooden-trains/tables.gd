extends Node2D

## The page of the saved tables, over the whole screen. It shows nine places and says what a finger wants. What happens then is up to main.gd.

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Paint := preload("res://paint.gd")
const Saved := preload("res://saved.gd")
const TableCamera := preload("res://table_camera.gd")
const PLACE := Vector2(480, 270)
const FIRST := Vector2(216, 111)
const APART := 24.0
## Below the picture of a table, for the day.
const DAY_HEIGHT := 34.0
## One of each at both ends of the table.
const CROSSES: Array[Rect2] = [Rect2(104, 430, 100, 100), Rect2(1716, 430, 100, 100)]
const ARROWS: Array[Rect2] = [Rect2(104, 550, 100, 100), Rect2(1716, 550, 100, 100)]
## They are there only while somebody pulls a picture.
const BINS: Array[Rect2] = [Rect2(94, 820, 120, 149), Rect2(1706, 820, 120, 149)]
const BIN_REACH := 8.0
## A finger that lifts this near to where it went down (17 mm) only slipped. From everywhere in a picture, the middle of a bin is further away.
const SLIP_WIDTH := 60.0
const FLOOR := Color("4a2e1f")
const EMPTY := Color("3b291f")
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const PULL_WORDS := ["Drop it on the bin", "to throw it away."]
const TROUBLES := {
	Saved.NO_ROOM: ["Board has no room.", "Nothing has changed."],
	Saved.NO_PLACE: ["All places are taken.", "Throw a table away first."],
	Saved.UNREADABLE: ["This table cannot be opened.", "It stays here."],
}

## The place of the table on the floor, or 0, and the one where a tap would save it, or 0.
var own := 0
var plus := 0
## The picture of the table on the floor, or null.
var picture: Image
## Every saved table by its place, each as {picture, day}. The picture can be null.
var tables := {}
var can_bring_back := false
var trouble := Saved.NO_TROUBLE
var _hands: Hands
var _floor_picture: Texture2D
## The only finger that counts, or -1, where it went down and where it is, and what it went down on.
var _finger := -1
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _pressed := ""
var _is_pulled := false

func _init(hands: Hands, floor_picture: Image) -> void:
	_hands = hands
	picture = floor_picture
	look_again()

static func place(number: int) -> Rect2:
	return Rect2(FIRST + Vector2((number - 1) % 3, (number - 1) / 3) * (PLACE + Vector2.ONE * APART), PLACE)

## By name, all that a finger can tap.
func buttons() -> Dictionary:
	var found := {}
	for side in 2:
		found["close %d" % side] = CROSSES[side]
		if can_bring_back:
			found["bring back %d" % side] = ARROWS[side]
	for number in range(1, Saved.PLACES + 1):
		if number == plus:
			found["keep"] = place(number)
		elif number == own or tables.has(number):
			found["place %d" % number] = place(number)
	return found

## Must follow whenever something was saved, thrown away or brought back, and when Board may have lost the pictures.
func look_again() -> void:
	own = _hands.place
	var is_changed := not Saved.is_empty(_hands) and not Saved.is_as_saved(_hands)
	plus = Saved.free_place(_hands) if is_changed else 0
	can_bring_back = Saved.place_to_bring_back(_hands) > 0
	_floor_picture = ImageTexture.create_from_image(picture) if picture else null
	tables.clear()
	for number in range(1, Saved.PLACES + 1):
		if Saved.is_taken(number):
			var found := Saved.picture_in(number)
			tables[number] = {"picture": ImageTexture.create_from_image(found) if found else null, "day": in_words(Saved.day_of(number))}
	# The picture there is of now, and so is the table in its file.
	if own:
		var day: String = in_words(Saved.today()) if is_changed else tables[own].day
		tables[own] = {"picture": _floor_picture if _floor_picture else tables.get(own, {}).get("picture"), "day": day}
	queue_redraw()

## "2027-01-31" as "January 31, 2027", or "" if it is no day.
static func in_words(day: String) -> String:
	var parts := Array(day.split("-"))
	if parts.size() != 3 or not parts.all(func(part): return part.is_valid_int()):
		return ""
	var month := int(parts[1])
	return "%s %d, %s" % [MONTHS[month - 1], int(parts[2]), parts[0]] if month in range(1, 13) and int(parts[2]) in range(1, 32) else ""

func say(what: int) -> void:
	trouble = what
	queue_redraw()

func down(finger: int, at: Vector2) -> void:
	if _finger >= 0:
		return
	trouble = Saved.NO_TROUBLE
	_finger = finger
	_from = at
	_at = at
	_pressed = _button_at(at)
	queue_redraw()

func move(finger: int, at: Vector2) -> void:
	if finger != _finger:
		return
	_at = at
	if _pressed.begins_with("place ") and _pressed != "place %d" % own and at.distance_to(_from) > Feel.REST_WIDTH:
		_is_pulled = true
	queue_redraw()

## Returns what the finger wants: "close", "bring back", "keep", "go on 3", "throw away 3", or "".
func up(finger: int, at: Vector2) -> String:
	if finger != _finger:
		return ""
	move(finger, at)
	var button := _pressed
	var is_thrown := _is_pulled and _bin() >= 0
	let_go(finger)
	if is_thrown:
		return "throw away " + button.trim_prefix("place ")
	if not button or button != _button_at(at):
		return ""
	if button == "place %d" % own:
		return "close"
	return button.replace("place", "go on") if button.begins_with("place ") else button.rstrip(" 01")

func let_go(finger: int) -> void:
	if finger == _finger:
		drop()

func drop() -> void:
	_finger = -1
	_pressed = ""
	_is_pulled = false
	queue_redraw()

func _button_at(at: Vector2) -> String:
	var all := buttons()
	for button in all:
		if all[button].has_point(at):
			return button
	return ""

## The bin in which the picture would land if the finger lifted now, or -1.
func _bin() -> int:
	if _at.distance_to(_from) <= SLIP_WIDTH:
		return -1
	for side in BINS.size():
		if BINS[side].grow(BIN_REACH).has_point(_at):
			return side
	return -1

func words() -> Array:
	if _is_pulled:
		return PULL_WORDS
	if trouble:
		return TROUBLES[trouble]
	if not own and not plus and not Saved.is_empty(_hands):
		return TROUBLES[Saved.NO_PLACE]
	if plus:
		return ["Tap a table to play with it.", "Tap the plus to save this one."] if tables else ["Tap the plus to save this table."]
	return ["Tap a table to play with it."] if tables else ["Build something first.", "Then you can save it here."]

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, TableCamera.SCREEN), FLOOR)
	for number in range(1, Saved.PLACES + 1):
		var rect := place(number)
		if number == plus:
			_draw_table(rect, _floor_picture, "")
			draw_rect(rect, Color(EMPTY, 0.5))
			Paint.plus_button(self, rect.get_center(), _pressed == "keep")
		elif not tables.has(number) or _is_pulled and _pressed == "place %d" % number:
			Paint.box(self, rect, EMPTY)
		else:
			Paint.box(self, rect.grow(12 if number == own else 5), Paint.PICKED if number == own else Paint.CHALK_DARK, 16 if number == own else 8)
			_draw_table(rect, tables[number].picture, tables[number].day)
	for side in 2:
		Paint.cross_button(self, CROSSES[side], _pressed == "close %d" % side)
		Paint.take_back_button(self, ARROWS[side], _pressed == "bring back %d" % side, can_bring_back)
	_draw_words()
	if _is_pulled:
		# The finger would hide it if it were in the middle.
		var held := Rect2(_at - Vector2(PLACE.x / 4, PLACE.y / 2 + 20), PLACE / 2)
		for side in BINS.size():
			Paint.bin_button(self, BINS[side], side == _bin())
		Paint.box(self, held.grow(6), Paint.CHALK_DARK, 8)
		_draw_table(held, tables[int(_pressed.trim_prefix("place "))].picture, "")

func _draw_table(rect: Rect2, shown: Texture2D, day: String) -> void:
	var day_height := DAY_HEIGHT * rect.size.y / PLACE.y
	var above := Rect2(rect.position, rect.size - Vector2(0, day_height))
	draw_rect(rect, Paint.DARK)
	if shown:
		draw_texture_rect(shown, above, false)
	else:
		draw_rect(above, Paint.CHALK_DIM)
	if day:
		Paint.text(self, Vector2(rect.get_center().x, rect.end.y - day_height / 2), day, 28, 600, Paint.CHALK)

## For people at all four sides, each turned to them.
func _draw_words() -> void:
	var lines := words()
	var screen := TableCamera.SCREEN
	for side in [[Vector2(screen.x / 2, screen.y), 0.0], [Vector2(screen.x / 2, 0), PI], [Vector2(0, screen.y / 2), PI / 2], [Vector2(screen.x, screen.y / 2), -PI / 2]]:
		draw_set_transform(side[0], side[1])
		for i in lines.size():
			Paint.text(self, Vector2(0, -52 + (i - (lines.size() - 1) / 2.0) * 48), lines[i], 42, 700, Paint.CHALK)
	draw_set_transform(Vector2.ZERO)

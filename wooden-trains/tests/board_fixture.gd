extends RefCounted

## Stands in for the Board SDK's Android plugin.
signal on_contacts(contacts: Array)
signal pause_result_received(action: String, button: String, tracks: Array)

## After the end of every test.
const LATER := 1 << 40

var bound := false
var model_works := true
var contexts := []
var quits := 0

func _init() -> void:
	# The SDK connects to these too, and the game uses none of them.
	for unused in ["player_selector_completed", "player_selector_failed", "players_changed", "save_created", "save_loaded", "save_listed",
			"save_updated", "save_players_removed", "save_active_profile_removed", "save_cover_image_loaded", "save_failed",
			"avatar_loaded", "avatar_failed"]:
		add_user_signal(unused)

func initialize(_app_id: String) -> void:
	pass

## A Boolean of the plugin arrives as an int.
func are_services_ready() -> int:
	return int(bound)

func set_pause_context(context: String) -> void:
	if bound:
		contexts.append(JSON.parse_string(context))

func activate_touch(_model: String, _position: float, _rotation: float, _persistence: int, _fast: bool) -> bool:
	return model_works

func subscribe_touch() -> void:
	pass

func terminate_application() -> void:
	quits += 1

## Opens the page of the settings, taps this card, and closes the page.
static func tap_setting(main: Node, card: String) -> void:
	main._press("settings")
	var at: Vector2 = main.page.card(card).get_center()
	main._down(99, at)
	main._up(99, at)
	main._press("close")

## Opens the drawer with this toy, so that it stays open, and returns the middle of the toy's place.
static func slot(drawers: RefCounted, toy: String, side := 0) -> Vector2:
	var number: int = range(drawers.DRAWERS.size()).filter(func(i): return toy in drawers.DRAWERS[i].toys)[0]
	var is_it := func(it): return it.side == side and it.number == number and not it.closes
	if not drawers.open.any(is_it):
		drawers.press(side, number, LATER)
		drawers.advance(1, 0)
	return drawers.place(drawers.open.filter(is_it)[0]).position + drawers.slots(number)[toy].get_center()

## Takes all drawers away at once, also one whose toy is in a hand, so that they hide none of the table.
static func shut(drawers: RefCounted) -> void:
	drawers.open.clear()

## All that can cover the table while every drawer is closed.
static func controls(main: Node) -> Array:
	return main.Drawers.fixed() + main.Follow.EYES + [main.KEPT, main.EXIT, main.Follow.MENU_SHELF]

## The middle of a button on the shelf, in the racks or in the chests, as it is now.
static func button(main: Node, name: String) -> Vector2:
	return main.follow.buttons(main.hands.trains.all).merged(main.Drawers.buttons())[name].get_center()

## Each contact is [id, phase, x, y], and the glyph of a Piece. Board also reports a finger as type 1.
func report(contacts: Array) -> void:
	on_contacts.emit(contacts.map(func(contact): return {"contact_id": contact[0], "phase_id": contact[1], "x": float(contact[2]),
		"y": float(contact[3]), "glyph_id": contact[4] if contact.size() > 4 else 0, "type_id": 1, "orientation": 0.0,
		"is_touched": true, "frame_number": 0}))

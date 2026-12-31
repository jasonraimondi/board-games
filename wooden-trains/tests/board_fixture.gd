extends RefCounted

## Stands in for the Board SDK's Android plugin.
signal on_contacts(contacts: Array)
signal pause_result_received(action: String, button: String, tracks: Array)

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

## Slides and turns a toy box until this toy is in the middle of its list, or as near as it goes, and returns its place there.
static func slot(boxes: RefCounted, kind: String, box := 0) -> Vector2:
	var list: Rect2 = boxes.list(box)
	for group in boxes.GROUPS.size():
		var number: int = boxes.GROUPS[group].find(kind)
		if number >= 0:
			var place: float = (number + 0.5) * boxes.TOY_HEIGHT
			boxes.shown[box] = group
			boxes.slid[box] = clampf(place - list.size.y / 2, 0, maxf(0, boxes.GROUPS[group].size() * boxes.TOY_HEIGHT - list.size.y))
			return Vector2(list.get_center().x, list.position.y + place - boxes.slid[box])
	return Vector2.INF

## Each contact is [id, phase, x, y], and the glyph of a Piece. Board also reports a finger as type 1.
func report(contacts: Array) -> void:
	on_contacts.emit(contacts.map(func(contact): return {"contact_id": contact[0], "phase_id": contact[1], "x": float(contact[2]),
		"y": float(contact[3]), "glyph_id": contact[4] if contact.size() > 4 else 0, "type_id": 1, "orientation": 0.0,
		"is_touched": true, "frame_number": 0}))

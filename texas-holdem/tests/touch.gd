extends SceneTree

func _initialize() -> void:
	var table = load("res://main.tscn").instantiate()
	table._contacts([])
	table._contacts([{"type_id": 1, "glyph_id": 7}, {"type_id": 0, "glyph_id": 3}])
	table._contacts([{"type_id": 0}])
	var false_positive: bool = table.finger_seen
	table.free()

	table = load("res://main.tscn").instantiate()
	table._contacts([{"type_id": 1, "glyph_id": 7}, {"type_id": 1, "glyph_id": 0}])
	var detected: bool = table.finger_seen
	table.free()
	if false_positive or not detected:
		push_error("Finger detected: %s; Piece or missing glyph triggered: %s" % [detected, false_positive])
		quit(1)
		return
	print("Touch classification passed")
	quit()

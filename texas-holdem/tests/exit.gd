extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var mode := OS.get_cmdline_user_args()[0]
	var table = load("res://main.tscn").instantiate()
	root.add_child(table)
	if not table.has_method("_arm_exit"):
		quit(1)
		return
	table._arm_exit(0.15 if mode == "timer" else 60.0)
	table.key_check = PackedStringArray(["Setup FAIL: Generate key: ProviderException / Android n/a"])
	var center := root.get_screen_transform() * Vector2(960, 830)
	table._contacts([{"glyph_id": 8, "x": center.x, "y": center.y}])
	table._contacts([{"glyph_id": 0, "x": 0, "y": 0}])
	await process_frame
	print("Exit check: ", mode)
	if mode == "tap":
		table._contacts([{"type_id": 1, "glyph_id": 0, "phase_id": 1, "x": center.x, "y": center.y}])
	create_timer(0.6).timeout.connect(_failed)

func _failed() -> void:
	push_error("Expected clean quit")
	quit(1)

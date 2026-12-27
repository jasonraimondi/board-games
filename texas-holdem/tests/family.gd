extends SceneTree

var board
var bridge
var viewport: SubViewport
var output := OS.get_environment("BOARD_CAPTURES")

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func _frame() -> void:
	await process_frame
	await process_frame
	if not bridge.failure.is_empty():
		_fail(bridge.failure)
	var seen := []
	for key in board.targets:
		var area: Rect2 = board.targets[key]
		if area.size.x < 80 or area.size.y < 80:
			_fail("Small target: " + key)
		if not Rect2(0, 0, 1920, 1080).encloses(area):
			_fail("Offscreen: " + key)
		for other in seen:
			if board.targets[other].intersects(area):
				_fail("Overlap: " + key + " / " + other)
		seen.append(key)

func _capture(name: String) -> void:
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image.save_png(output.path_join(name + ".png")) != OK:
			_fail("Capture failed")

func _press(key: String) -> void:
	if not board.targets.has(key):
		_fail("Missing control: " + key + " at step " + str(bridge.index))
		return
	var center: Vector2 = board.targets[key].get_center()
	var pixel := viewport.get_screen_transform() * center
	var contact := {"contact_id": 31, "glyph_id": 0, "type_id": 1, "phase_id": 1, "x": pixel.x, "y": pixel.y}
	board.block_until = 0
	board._contacts([contact])
	board._contacts([contact])
	board._contacts([])
	await _frame()

func _run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(viewport)
	bridge = load("res://tests/board_fixture.gd").new()
	board = load("res://family.tscn").instantiate()
	viewport.add_child(board)
	board.plugin = bridge
	board._read_code()
	board._refresh()
	await _frame()
	await _capture("qr")
	await _press("done")
	await _capture("setup")
	await _press("field:2")
	await _press("digit:5")
	if board.targets.has("start"):
		_fail("Accepted equal blinds")
	await _press("field:0")
	await _press("clear")
	if board.targets.has("start"):
		_fail("Accepted empty stack")
	for key in ["digit:1","digit:0","digit:0","digit:0","field:1","digit:5","field:2","digit:1","digit:0","start","deal"]:
		await _press(key)
	await _capture("betting")
	if board._who(4) != "Maximilianna (Seat 4)" or board._who(5) != "Seat 5":
		_fail("Wrong player names")
	if board.targets.has("flop"):
		_fail("Skipped betting")
	var first := viewport.get_screen_transform() * Vector2(board.targets.fold.get_center())
	var second := viewport.get_screen_transform() * Vector2(board.targets.call.get_center())
	board.block_until = 0
	board._contacts([{"contact_id": 41, "glyph_id": 0, "phase_id": 1, "x": first.x, "y": first.y},
		{"contact_id": 42, "glyph_id": 0, "phase_id": 1, "x": second.x, "y": second.y}])
	board._contacts([])
	if not bridge.failure.is_empty():
		_fail("Ambiguous two-finger wager")
		return
	await _press("join")
	board.block_until = 0
	board._tap(Vector2(1800, 965))
	await _frame()
	if board.joining or bridge.index != 2:
		_fail("Popup tap-through")
	await _press("raise")
	await _press("digit:1")
	if board.targets.has("commit"):
		_fail("Accepted undersized raise")
	await _press("max")
	if board.targets.has("plus:1"):
		_fail("Allowed chips over stack")
	await _press("min")
	await _press("plus:25")
	await _capture("raise")
	await _press("commit")
	var fold_pixel := viewport.get_screen_transform() * Vector2(board.targets.fold.get_center())
	board._contacts([{"contact_id": 41, "glyph_id": 0, "phase_id": 1, "x": fold_pixel.x, "y": fold_pixel.y}])
	board._contacts([])
	if bridge.index != 3:
		_fail("Double bet")
	for key in ["fold","call","call","fold","call","flop","bet","digit:2","digit:5","commit",
			"call","fold","call","turn","check","check","check","river","allin","cancel","allin","commit","call","call"]:
		await _press(key)
	await _capture("result")
	if board.targets.has("show5"):
		_fail("Folded seat can show")
	await _press("payouts")
	await _press("cancel")
	await _press("show1")
	if board.targets.has("show1") or board.view.seats[0].shown.size() != 2:
		_fail("Shown seat not updated")
	await _press("end")
	await _capture("refill")
	for key in ["cash:4","sitout","cash:3","refill","deal",
			"fold","fold","fold","fold","end","close","cancel","close","confirm"]:
		await _press(key)
	if bridge.index != bridge.steps.size() - 1 or not board.joining:
		_fail("Incomplete sequence or missing reset code")
		return
	print("Family Board controls passed")
	board._tap(Vector2(1780, 65))
	create_timer(0.5).timeout.connect(func(): quit(1))

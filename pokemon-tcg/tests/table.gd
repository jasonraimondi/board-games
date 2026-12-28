extends SceneTree

const SYSTEM_BUTTON := Rect2(1824, 16, 80, 80)
const MOMENTS := ["lobby", "setup", "turn", "aiming", "lure", "knockout", "lass", "coin", "result"]

var board
var bridge
var viewport: SubViewport
var failed := false
var output := OS.get_environment("BOARD_CAPTURES")

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	failed = true
	push_error(reason)
	quit(1)

func _frame() -> void:
	await process_frame
	await process_frame
	var seen := []
	for key in board.targets:
		var area: Rect2 = board.targets[key]
		if area.size.x < 70 or area.size.y < 70:
			_fail("Small target: " + key)
		if not Rect2(0, 0, 1920, 1080).encloses(area):
			_fail("Offscreen: " + key)
		if area.intersects(SYSTEM_BUTTON.grow(8)):
			_fail("Under the Board OS button: " + key)
		for other in seen:
			if board.targets[other].intersects(area):
				_fail("Overlap: " + key + " / " + other)
		seen.append(key)

func _capture(name: String) -> void:
	board._settle()
	await _frame()
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		if viewport.get_texture().get_image().save_png(output.path_join(name + ".png")) != OK:
			_fail("Capture failed")

func _press(key: String) -> void:
	if not board.targets.has(key):
		_fail("Missing control: " + key)
		return
	var pixel: Vector2 = viewport.get_screen_transform() * board.targets[key].get_center()
	var contact := {"contact_id": 31, "glyph_id": 0, "type_id": 1, "phase_id": 1, "x": pixel.x, "y": pixel.y}
	board.block_until = 0
	board._contacts([contact])
	board._contacts([contact])
	board._contacts([])
	await _frame()

func _show(moment: String) -> void:
	bridge.moment = moment
	board.joining = moment == "lobby"
	board._refresh()
	await _frame()

func _run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(viewport)
	bridge = load("res://tests/board_fixture.gd").new()
	DirAccess.remove_absolute("user://sound.cfg")
	board = load("res://table.tscn").instantiate()
	viewport.add_child(board)
	board.plugin = bridge
	board._read_code()
	for moment in MOMENTS:
		await _show(moment)
		await _capture(moment)
	await _show("lobby")
	if board.targets.has("start"):
		_fail("Started with one phone")
	for key in ["swap-sides", "swap-decks", "close", "cancel", "close", "confirm"]:
		await _press(key)
	if bridge.sent != ["swap-sides", "swap-decks", "close"]:
		_fail("Wrong commands: %s" % [bridge.sent])
		return
	if not board.joining:
		_fail("Missing new table code")
		return
	if failed:
		return
	print("Board table passed")
	create_timer(0.5).timeout.connect(func(): quit(1))
	board._tap(Vector2(1780, 65))

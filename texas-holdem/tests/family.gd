extends SceneTree

const SYSTEM_BUTTON := Rect2(1824, 16, 80, 80)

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
		if area.intersects(SYSTEM_BUTTON.grow(8)):
			_fail("Under the Board OS button: " + key)
		for other in seen:
			if board.targets[other].intersects(area):
				_fail("Overlap: " + key + " / " + other)
		seen.append(key)

func _kept_empty(name: String) -> void:
	var before := [bridge.index, board.modal, board.joining]
	for x in range(1824, 1905, 16):
		for y in range(16, 97, 16):
			board.block_until = 0
			board._tap(Vector2(x, y))
	if [bridge.index, board.modal, board.joining] != before:
		_fail("Tappable under the Board OS button: " + name)

func _capture(name: String) -> void:
	board._settle()
	await _frame()
	_kept_empty(name)
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image.save_png(output.path_join(name + ".png")) != OK:
			_fail("Capture failed")
		var kept := image.get_region(Rect2i(SYSTEM_BUTTON.grow(-4)))
		var empty := Image.create(72, 72, false, kept.get_format())
		empty.fill(kept.get_pixel(0, 0))
		if kept.get_data() != empty.get_data():
			_fail("Something is drawn under the Board OS button: " + name)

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

func _results() -> bool:
	var expected := {
		"showdown": ["Christopher1 wins 2005"],
		"fold": ["Maximilianna wins 65"],
		"preflop-fold": ["Christopher1 wins 25"],
		"split": ["Maximilianna wins 1003", "Christopher1 wins 1002"],
		"six-way": ["Grandpa Jöhn +1000", "Dad +1000", "Maximilianna +1000", "Seat 5 +1000", "Жасмин +1000", "Christopher1 +1000"],
		"side-pots": ["Christopher1 wins 210", "Maximilianna wins side pot 50"],
		"several-pots": ["Maximilianna wins 260"],
	}
	var askable := {"showdown": ["show3"], "side-pots": ["show2"], "several-pots": ["show1", "show2"]}
	bridge.steps = FileAccess.get_file_as_string("res://build/board-wins.txt").split("\n")
	for i in bridge.steps.size():
		bridge.index = i
		board.joining = false
		board._refresh()
		board._settle()
		await _frame()
		var scenario: String = bridge.steps[i].get_slice("\t", 0)
		if board.view.winners.map(board._win_text) != expected[scenario]:
			_fail("Wrong winners for " + scenario)
		await _capture("win-" + scenario)
		var shows: Array = board.targets.keys().filter(func(key): return key.begins_with("show"))
		if shows != askable.get(scenario, []):
			_fail("Wrong Show control for " + scenario)
		await _press("payouts")
		await _capture("win-" + scenario + "-payouts")
		await _press("cancel")
		if not board.targets.has("end"):
			_fail("End hand blocked for " + scenario)
	return true

func _removal() -> bool:
	bridge.steps = FileAccess.get_file_as_string("res://build/board-remove.txt").split("\n")
	bridge.index = 0
	board._refresh()
	await _frame()
	await _press("join")
	await _capture("remove-players")
	if not board.targets.has("remove:4") or board.targets.has("remove:5"):
		_fail("Remove must be offered for occupied seats only")
	await _press("remove:4")
	await _capture("remove-confirm-hand")
	if bridge.index != 0:
		_fail("Removed without confirmation")
	await _press("cancel")
	if bridge.index != 0 or board.targets.has("eject"):
		_fail("Cancel did not close the prompt")
	await _press("join")
	await _press("remove:4")
	bridge.index = 1
	board._refresh()
	await _frame()
	if board.targets.has("eject"):
		_fail("Prompt survived a changed table")
	for key in ["join", "remove:1", "eject", "fold", "join", "remove:3", "eject"]:
		await _press(key)
	await _capture("remove-winner-gone")
	await _press("payouts")
	await _press("cancel")
	for key in ["end", "join", "remove:2"]:
		await _press(key)
	await _capture("remove-confirm-between")
	await _press("eject")
	await _capture("remove-empty-table")
	if bridge.index != bridge.steps.size() - 1:
		_fail("Removal sequence incomplete")
	return true

func _show(index: int) -> void:
	bridge.index = index
	board.modal = ""
	board.joining = false
	board._refresh()
	board._settle()
	await _frame()

func _evening() -> bool:
	bridge = load("res://tests/board_fixture.gd").new()
	bridge.steps = FileAccess.get_file_as_string("res://build/board-night.txt").split("\n")
	board.plugin = bridge
	await _show(0)
	board.settings = [1000, 5, 10]
	await _press("casual")
	await _capture("night-setup-casual")
	await _press("night")
	await _capture("night-setup")
	for key in ["field:3", "clear"]:
		await _press(key)
	if board.targets.has("start"):
		_fail("Accepted no minutes")
	for key in ["digit:1", "digit:5", "start"]:
		await _press(key)
	await _capture("night-before-first-deal")
	if board.targets.has("halt"):
		_fail("Offered to stop a night that has not started")
	await _press("deal")
	await _capture("night-hand")
	await _press("join")
	await _capture("night-players")
	await _press("done")
	if board.targets.has("halt"):
		_fail("Offered to stop during a hand")
	await _show(3)
	await _capture("night-level-due")
	await _show(10)
	await _capture("night-level-ready")
	await _press("deal")
	board.motion.advance(0.7)
	if not output.is_empty():
		board.overlay.queue_redraw()
		await _frame()
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(output.path_join("night-level.png"))
	if not board.motion.pending("level"):
		_fail("New blinds were not announced")
	board.block_until = 0
	board._tap(board.targets.fold.get_center())
	if board.motion.pending("level") or bridge.index != 12:
		_fail("The announcement blocked a tap")
	await _show(27)
	await _capture("night-two-knocked-out")
	await _press("end")
	await _capture("night-refill")
	if board.targets.has("deal") or not board.targets.has("cash:3") or not board.targets.has("cash:6"):
		_fail("Deal must wait for every refill choice")
	await _press("choose:3")
	await _capture("night-refill-choice")
	for key in ["refill", "cash:6", "out"]:
		await _press(key)
	await _capture("night-player-out")
	if board.targets.has("cash:6"):
		_fail("Offered chips to a player who is out")
	await _press("halt")
	await _capture("night-stop-prompt")
	if bridge.index != 30:
		_fail("Stopped without confirmation")
	await _press("cancel")
	await _press("deal")
	await _show(39)
	await _capture("night-out-in-hand")
	await _show(46)
	await _capture("night-left")
	await _press("join")
	await _capture("night-players-left")
	await _press("remove:4")
	await _capture("night-remove")
	await _press("cancel")
	await _show(53)
	await _press("choose:1")
	await _press("out")
	await _capture("night-final")
	if board.targets.has("deal"):
		_fail("Deal offered after the night")
	await _press("close")
	await _capture("night-final-close")
	await _press("cancel")
	await _press("again")
	await _capture("night-again")
	bridge = load("res://tests/board_fixture.gd").new()
	bridge.steps = FileAccess.get_file_as_string("res://build/board-stop.txt").split("\n")
	board.plugin = bridge
	await _show(0)
	await _press("halt")
	await _press("stop")
	await _capture("night-final-tie")
	return bridge.failure.is_empty()

func _audible() -> bool:
	return board.sound.players.values().any(func(player): return player.playing)

func _step(index: int) -> void:
	bridge.index = index
	board.next_refresh = 0
	await _frame()

func _liveliness() -> bool:
	bridge = load("res://tests/board_fixture.gd").new()
	board.plugin = bridge
	board.modal = ""
	board.joining = false
	if not board.sound.on:
		_fail("Sound must start on")
	await _step(1)
	board._settle()
	board.sound.hush()
	await _step(2)
	if not board.motion.running() or not _audible():
		_fail("Deal is not animated and heard")
	board.block_until = 0
	board._tap(board.targets.raise.get_center())
	if board.modal != "raise" or board.motion.running():
		_fail("A tap during the deal must act at once and settle the table")
	board.modal = ""
	await _frame()
	board.sound.hush()

	var draws := [0]
	var count := func(): draws[0] += 1
	board.draw.connect(count)
	board.overlay.draw.connect(count)
	for i in 30:
		board.next_refresh = 0
		await process_frame
	if draws[0] or _audible():
		_fail("Drew %d times or made a sound with nothing new" % draws[0])
	board.draw.disconnect(count)
	board.overlay.draw.disconnect(count)

	await _step(3)
	board.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if board.motion.running() or _audible():
		_fail("Motion or sound outlived a pause")
	board.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await _step(5)
	if board.motion.running() or _audible():
		_fail("Changes during a pause were replayed")
	await _step(6)
	if not board.motion.running() or not _audible():
		_fail("Still quiet after the first poll since resume")
	board.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	board.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await _step(6)
	await _step(7)
	if not board.motion.running():
		_fail("An unchanged poll after resume must end the quiet")

	await _press("sound")
	await _step(8)
	if not board.motion.running() or _audible():
		_fail("Mute must stop sound and keep motion")
	var relaunched = load("res://sound.gd").new()
	root.add_child(relaunched)
	if relaunched.on:
		_fail("Mute was forgotten")
	relaunched.queue_free()
	await _press("sound")
	if not _audible():
		_fail("Turning sound on must be heard")

	await _step(20)
	await _step(21)
	if board.targets.has("payouts") or not board.targets.has("end"):
		_fail("The result showed before the last chips were in")
	await create_timer(board.motion.length + 0.2).timeout
	await _frame()
	if board.motion.running() or not board.targets.has("payouts"):
		_fail("The result did not follow")
	await _step(20)
	await _step(21)
	await _step(31)
	if board.motion.running():
		_fail("Motion outlived the table")
	return true

func _phone_action() -> bool:
	bridge = load("res://tests/board_fixture.gd").new()
	board.plugin = bridge
	board.joining = false
	await _step(2)
	await _press("raise")
	board._settle()
	board.sound.hush()
	if not board.targets.has("commit"):
		_fail("No raise panel to close")
	await _step(3)
	if board.targets.has("commit") or not board.targets.has("fold"):
		_fail("The raise panel outlived the turn")
	if not board.motion.pending("bet", 4) or not _audible():
		_fail("A bet from a phone is not animated and heard")
	board._tap(board.targets.fold.get_center())
	if bridge.index != 3:
		_fail("A late tap acted for the next player")
	await _press("fold")
	if bridge.index != 4:
		_fail("Board could not act after a phone")
	return true

func _contact(id: int, phase: int, point: Vector2) -> Dictionary:
	var pixel := viewport.get_screen_transform() * point
	return {"contact_id": id, "glyph_id": 0, "type_id": 1, "phase_id": phase, "x": pixel.x, "y": pixel.y}

func _board_menu() -> bool:
	var fixture := load("res://tests/board_fixture.gd")
	var system = fixture.System.new()
	Engine.register_singleton("BoardSDK", system)
	bridge = fixture.new()
	board.free()
	board = load("res://family.tscn").instantiate()
	viewport.add_child(board)
	await _frame()
	system.bound = true
	await _frame()
	if system.contexts != [{"gameName": "Texas Hold’em", "offerSaveOption": false}]:
		_fail("Board's settings button has nothing to open: %s" % [system.contexts])

	bridge.index = 1
	board.plugin = bridge
	board._read_code()
	board.joining = false
	board._refresh()
	await _step(2)
	if not board.motion.running() or not _audible():
		_fail("Deal is not animated and heard")
	var fold: Vector2 = board.targets.fold.get_center()
	board._contacts([_contact(51, 1, Vector2(960, 540))])
	bridge.menu = true
	await _frame()
	if board.motion.running() or _audible():
		_fail("Motion or sound goes on under Board's menu")
	if not board.active.is_empty():
		_fail("A touch is still held under Board's menu")
	board.block_until = 0
	board._contacts([_contact(52, 1, fold)])
	board._contacts([])
	await _step(3)
	if board.motion.running() or _audible() or bridge.index != 3:
		_fail("The game goes on under Board's menu")
	bridge.menu = false
	await _frame()
	board._contacts([_contact(53, 1, board.EXIT.get_center())])
	board._contacts([])
	if system.quits:
		_fail("The touch that closed Board's menu reached the game")
	if board.motion.running() or _audible():
		_fail("Changes under Board's menu were replayed")
	board.touch_from = 0
	await _press("fold")
	if bridge.index != 4:
		_fail("The game does not go on after Board's menu")
	_choose("RESUME")
	if system.quits:
		_fail("Resume left the game")
	_choose("EXIT_GAME_UNSAVED")
	if system.quits != 1 or bridge.index != 4:
		_fail("Quit does not leave the game cleanly")
	Engine.unregister_singleton("BoardSDK")
	return bridge.failure.is_empty()

func _choose(action: String) -> void:
	var result := BoardPauseResult.new()
	result.action = action
	root.get_node("Board").pause.pause_result_received.emit(result)

func _run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(viewport)
	bridge = load("res://tests/board_fixture.gd").new()
	DirAccess.remove_absolute("user://sound.cfg")
	board = load("res://family.tscn").instantiate()
	viewport.add_child(board)
	var system := Node2D.new()
	system.draw.connect(func(): system.draw_rect(SYSTEM_BUTTON, Color.MAGENTA, false, 3))
	viewport.add_child(system)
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
	if board.targets.has("show1"):
		_fail("Winner asked to show")
	await _press("show3")
	if board.targets.has("show3") or board.view.seats[2].shown.size() != 2:
		_fail("Shown seat not updated")
	await _press("end")
	await _capture("refill")
	for key in ["cash:4","sitout","cash:3","refill","deal",
			"fold","fold","fold","fold","end","close","cancel","close","confirm"]:
		await _press(key)
	if bridge.index != bridge.steps.size() - 1 or not board.joining:
		_fail("Incomplete sequence or missing reset code")
		return
	if not await _results() or not await _removal() or not await _evening() or not await _liveliness() or not await _phone_action() or not await _board_menu():
		_fail("Results or removal did not finish")
		return
	print("Family Board controls passed")
	board._tap(Vector2(1780, 65))
	create_timer(0.5).timeout.connect(func(): quit(1))

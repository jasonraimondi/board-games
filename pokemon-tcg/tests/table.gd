extends SceneTree

const SCREEN := Rect2(0, 0, 1920, 1080)
const SYSTEM_BUTTON := Rect2(1824, 16, 80, 80)
const MOMENTS := ["setup", "turn", "aiming", "lure", "knockout", "lass", "coin", "result"]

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

func _frame() -> void:
	await process_frame
	await process_frame
	for problem in board.problems:
		_fail("%s: %s" % [bridge.moment, problem])
	board.problems.clear()
	var seen := []
	for key in board.targets:
		var area: Rect2 = board.targets[key]
		if area.size.x < 70 or area.size.y < 70:
			_fail("Small target: " + key)
		if not SCREEN.encloses(area):
			_fail("Offscreen: " + key)
		if area.intersects(SYSTEM_BUTTON.grow(8)):
			_fail("Under the Board OS button: " + key)
		for other in seen:
			if board.targets[other].grow(3).intersects(area.grow(3)):
				_fail("Too close: " + key + " / " + other)
		seen.append(key)

func _capture(name: String) -> void:
	board._settle()
	await _frame()
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	if picture.save_png(output.path_join("table-%s.png" % name)) != OK:
		_fail("Capture failed")
	var kept := picture.get_region(Rect2i(SYSTEM_BUTTON))
	var empty := Image.create(80, 80, false, kept.get_format())
	empty.fill(kept.get_pixel(0, 0))
	if kept.get_data() != empty.get_data():
		_fail("Something is drawn under the Board OS button: " + name)

func _contact(point: Vector2) -> void:
	var pixel: Vector2 = viewport.get_screen_transform() * point
	var contact := {"contact_id": 31, "glyph_id": 0, "type_id": 1, "phase_id": 1, "x": pixel.x, "y": pixel.y}
	board._contacts([contact])
	board._contacts([contact])
	board._contacts([])

func _touch(point: Vector2) -> void:
	board.block_until = 0
	_contact(point)
	await _frame()

func _tap_half(player: int, x: float, y: float) -> void:
	await _touch(Vector2(1920 - x, 540 - y) if player else Vector2(x, 540 + y))

func _expect(player: int, x: float, y: float, command: String) -> void:
	bridge.sent.clear()
	await _tap_half(player, x, y)
	if bridge.sent != ([] if command.is_empty() else [command]):
		_fail("%s, player %d at %d, %d sent %s, not '%s'" % [bridge.moment, player, x, y, bridge.sent, command])

func _show(moment: String, change := func(_board: Dictionary) -> void: pass) -> void:
	bridge.moment = moment
	bridge.change = change
	board.previous = ""
	board.modal = ""
	board._stay()
	board._refresh()
	await _frame()

func _kept_empty(name: String) -> void:
	bridge.sent.clear()
	var modal: String = board.modal
	for x in range(1824, 1905, 16):
		for y in range(16, 97, 16):
			await _touch(Vector2(x, y))
	if not bridge.sent.is_empty() or board.modal != modal:
		_fail("Tappable under the Board OS button: " + name)

func _crowd(state: Dictionary) -> void:
	state.players[0].name = "Bartholomew Longname"
	state.players[1].present = false
	for side in state.table.sides:
		for i in range(side.bench.size(), 5):
			side.bench.append({"id": 20 + i, "card": "55", "hp": 40, "left": 10, "damage": 30, "energy": {"Grass": 2, "Water": 1, "Fire": 1},
				"plusPower": 0, "condition": null, "poisoned": false, "shielded": false})
		side.active.merge({"card": "23", "hp": 100, "left": 100, "damage": 0, "energy": {"Fire": 12, "Colorless": 2, "Grass": 3}, "plusPower": 2,
			"condition": "Paralyzed", "poisoned": true, "shielded": true}, true)
		side.discard = ["93"]
	state.table.sides[1].active.merge({"card": "55", "left": 10, "damage": 110}, true)
	state.events = [{"n": 98, "kind": "Attack", "player": 0, "pokemon": 1, "card": null, "amount": null, "coins": [], "text": "Twineedle"},
		{"n": 99, "kind": "Coins", "player": 0, "pokemon": null, "card": null, "amount": null, "coins": [true, false], "text": "Twineedle"}]

func _energy_ask(state: Dictionary) -> void:
	state.asks = [{"id": 61, "player": 0, "kind": "Energy", "min": 1, "max": 1, "shown": [], "options": [
		{"key": "energy:1:Grass", "from": null, "card": null, "pokemon": 1, "energy": ["Grass"], "number": null, "effect": true},
		{"key": "energy:1:Water", "from": null, "card": null, "pokemon": 1, "energy": ["Water"], "number": null, "effect": true}]}]

func _both_sides(first: int) -> void:
	var second := 1 - first
	await _show("setup")
	if board.cards.any(func(card): return card != null) or "HP left" in board.words:
		_fail("Setup shows a face-down card")

	await _show("turn")
	await _expect(first, 1290, 78, "answer 20 attack:0")
	await _expect(first, 1290, 182, "")
	await _expect(first, 1400, 302, "answer 20 end")
	await _expect(second, 1290, 78, "")
	await _expect(second, 1400, 302, "")
	await _expect(first, 500, 440, "")
	await _expect(first, 1180, 302, "")
	await _capture("retreat-energy" + ("-far" if first else ""))
	await _expect(first, 500, 440, "")
	await _expect(first, 1194, 139, "")
	await _capture("retreat-pokemon" + ("-far" if first else ""))
	await _expect(first, 500, 440, "answer 20 retreat:3:Grass")
	await _expect(first, 1180, 302, "")
	await _expect(first, 1388, 139, "")
	await _expect(first, 724, 440, "answer 20 retreat:4:Water")
	await _expect(first, 1180, 302, "")
	await _expect(first, 1194, 301, "")
	await _expect(first, 1290, 78, "answer 20 attack:0")

	await _show("aiming")
	await _expect(first, 960, 190, "target 4 1")
	await _expect(first, 500, 440, "target 4 3")
	await _expect(first, 724, 440, "target 4 4")
	await _expect(first, 1290, 78, "")
	await _expect(first, 1400, 302, "")
	await _expect(second, 960, 190, "")
	await _show("aiming", func(state): state.aim.targets = [5, 6])
	await _expect(second, 500, 440, "target 4 5")
	await _expect(second, 724, 440, "target 4 6")
	await _expect(first, 500, 440, "")

	await _show("lure")
	await _expect(first, 500, 440, "answer 26 pokemon:3")
	await _expect(first, 724, 440, "answer 26 pokemon:4")
	await _expect(second, 500, 440, "")

	await _show("knockout")
	await _expect(second, 168, 352, "")
	await _expect(second, 260, 352, "answer 35 prize:1")
	await _expect(second, 352, 352, "answer 35 prize:2")
	await _expect(second, 168, 472, "answer 35 prize:3")
	await _expect(second, 260, 472, "answer 35 prize:4")
	await _expect(second, 352, 472, "answer 35 prize:5")
	await _expect(first, 500, 440, "answer 36 pokemon:3")
	await _expect(first, 724, 440, "answer 36 pokemon:1")
	await _expect(first, 168, 352, "")

	await _show("coin")
	await _expect(first, 1290, 78, "answer 52 attack:0")
	await _expect(first, 1180, 302, "")
	await _expect(first, 500, 440, "answer 52 retreat:1:Water")

	await _show("turn", _energy_ask)
	await _capture("energy" + ("-far" if first else ""))
	await _expect(first, 1290, 143, "answer 61 energy:1:Grass")
	await _expect(first, 1290, 219, "answer 61 energy:1:Water")

	await _show("result")
	await _expect(first, 1320, 280, "rematch")
	await _expect(second, 1320, 280, "rematch")

func _guards() -> void:
	await _show("turn")
	await _tap_half(0, 1180, 302)
	bridge.change = func(state): state.step += 1
	board._refresh()
	bridge.sent.clear()
	await _frame()
	_contact(Vector2(1400, 842))
	if board.retreating or not bridge.sent.is_empty():
		_fail("A late tap or an old retreat survived a change")
	await _expect(0, 1400, 302, "answer 20 end")
	await _show("lass", func(state):
		for ask in state.asks:
			ask.shown = ["6"]
			ask.options = [{"key": "seen", "from": 5, "card": "6", "pokemon": null, "energy": [], "number": null, "effect": true}])
	if "6" in board.cards or board.words.any(func(word): return "Gyarados" in word):
		_fail("Board shows a hidden card")

func _rematch() -> void:
	bridge.moment = "result"
	var before: Dictionary = JSON.parse_string(bridge.tableBoard())
	var after := before.duplicate(true)
	after.step = 3
	after.events = [{"n": 1, "kind": "First", "player": 1}, {"n": 2, "kind": "Turn", "player": 1}, {"n": 3, "kind": "Draw", "player": 1}]
	var sounds: Array = board.Motion.between(before, after).map(func(event): return event.sound)
	if sounds != ["next", "card"]:
		_fail("A rematch starts with the sounds %s" % [sounds])

func _every_pokemon() -> void:
	var types := {}
	for face in board.faces.values():
		if face.kind == "Energy":
			types[face.type] = true
		for attack in face.attacks:
			for type in attack.cost:
				types[type] = true
	var needed := types.keys()
	needed.sort()
	if needed != ["Colorless", "Fire", "Grass", "Water"]:
		_fail("The decks need symbols for %s" % [needed])
	for type in needed:
		if not board.ENERGY.has(type) or board._shape(type).is_empty():
			_fail("No symbol for " + type)
	var later := []
	for number in board.faces:
		var face: Dictionary = board.faces[number]
		if face.kind != "Pokemon":
			continue
		await _show("turn", func(state):
			state.table.sides[0].active.merge({"card": number, "energy": {"Grass": 1, "Fire": 1, "Water": 1}}, true)
			state.asks[0].options = state.asks[0].options.filter(func(option): return option.key == "end"))
		if not "End turn" in board.words:
			_fail("Drawing stopped at " + face.name)
		for attack in face.attacks:
			if not attack.name in board.words:
				_fail("%s does not show %s" % [face.name, attack.name])
		if "Coming in the next build" in board.words:
			later.append(face.name)
	later.sort()
	if later != ["Beedrill", "Kakuna", "Magikarp", "Ninetales", "Starmie"]:
		_fail("Attacks of the next build are on %s" % [later])

func _menu() -> void:
	await _show("turn")
	await _touch(Vector2(1860, 1018))
	await _capture("menu")
	await _kept_empty("menu")
	await _touch(Vector2(960, 467))
	if board.sound.on:
		_fail("Sound stayed on")
	await _touch(Vector2(960, 467))
	await _expect(0, 960, 263, "")
	if board.modal != "":
		_fail("Back did not close the menu")
	await _touch(Vector2(1860, 1018))
	await _touch(Vector2(960, 361))
	if board.modal != "players":
		_fail("Players did not open")
	await _capture("players")
	await _kept_empty("players")
	await _touch(Vector2(1505, 622))
	await _capture("new-phone")
	await _expect(0, 1170, 100, "release 1")
	for control in [Vector2(1860, 1018), Vector2(960, 361), Vector2(1505, 392), Vector2(750, 640)]:
		await _touch(control)
	if board.modal != "" or bridge.sent != ["release 1"]:
		_fail("Cancel did not go back")
	for control in [Vector2(1860, 1018), Vector2(960, 573), Vector2(1170, 640)]:
		await _touch(control)
	if bridge.sent != ["release 1", "close"]:
		_fail("Close from the match failed")

func _lobby() -> void:
	await _show("lobby")
	await _expect(0, 1260, 380, "")
	await _expect(0, 1035, 240, "swap-sides")
	await _expect(0, 1485, 240, "swap-decks")
	await _show("lobby", func(state): state.players[1].merge({"name": "Misty", "joined": true, "present": true}, true))
	await _capture("lobby-ready")
	await _expect(0, 1260, 380, "start")
	await _touch(Vector2(1478, 99))
	await _touch(Vector2(1170, 640))
	if bridge.sent != ["start", "close"]:
		_fail("Close from the lobby failed: %s" % [bridge.sent])

func _run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(viewport)
	var fixture := load("res://tests/board_fixture.gd")
	bridge = fixture.new()
	DirAccess.remove_absolute("user://sound.cfg")
	board = load("res://table.tscn").instantiate()
	board.set_script(fixture.Recorder)
	viewport.add_child(board)
	await _capture("no-server")
	board.plugin = bridge
	board._host()
	await _capture("lobby")
	await _kept_empty("lobby")
	for swapped in [false, true]:
		bridge.swapped = swapped
		for moment in MOMENTS:
			await _show(moment)
			await _capture(moment + ("-far" if swapped else ""))
			await _kept_empty(moment)
		await _show("turn", _crowd)
		await _capture("crowded" + ("-far" if swapped else ""))
		await _both_sides(int(swapped))
	bridge.swapped = false
	await _guards()
	_rematch()
	await _every_pokemon()
	await _menu()
	await _lobby()
	if failed:
		quit(1)
		return
	print("Board table passed")
	create_timer(0.5).timeout.connect(func(): quit(1))
	await _touch(Vector2(1718, 99))

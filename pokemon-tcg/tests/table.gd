extends SceneTree

const SCREEN := Rect2(0, 0, 1920, 1080)
const SYSTEM_BUTTON := Rect2(1824, 16, 80, 80)
# One of each event, on the "turn" sample: player 0 has 1 (Active), 3 and 4, player 1 has 2 (Active), 5 and 6.
const EVENTS := {
	"first": ["First", 1], "turn": ["Turn", 1, {"amount": 6}], "draw": ["Draw", 0, {"amount": 2}], "draw-far": ["Draw", 1, {"amount": 2}],
	"bench": ["Bench", 0, {"pokemon": 9, "card": "66"}], "evolve": ["Evolve", 0, {"pokemon": 3, "card": "64"}],
	"attach": ["Attach", 0, {"pokemon": 1, "card": "102"}], "pluspower": ["Attach", 0, {"pokemon": 1, "card": "84"}],
	"trainer": ["Trainer", 1, {"card": "92", "pokemon": 1}], "active": ["Active", 0, {"pokemon": 4, "card": "35"}],
	"active-far": ["Active", 1, {"pokemon": 6, "card": "68"}], "attack": ["Attack", 0, {"pokemon": 1, "text": "Vine Whip"}],
	"attack-far": ["Attack", 1, {"pokemon": 2, "text": "Flare"}], "coins": ["Coins", 0, {"coins": [true, false], "text": "Twineedle"}],
	"damage": ["Damage", 1, {"pokemon": 2, "amount": 20, "text": "attack"}], "heal": ["Heal", 0, {"pokemon": 1, "amount": 20}],
	"heal-bench": ["Heal", 0, {"pokemon": 3, "amount": 0}], "inflict": ["Inflict", 1, {"pokemon": 2, "text": "Paralyzed"}],
	"shield": ["Shield", 0, {"pokemon": 1}], "discard": ["Discard", 1, {"pokemon": 2, "card": "98"}],
	"discard-far-bench": ["Discard", 1, {"pokemon": 5, "card": "98"}], "knockout": ["KnockOut", 1, {"pokemon": 2, "card": "28"}],
	"asleep": ["Inflict", 1, {"pokemon": 2, "text": "Asleep"}], "bench-damage": ["Damage", 1, {"pokemon": 6, "amount": 10, "text": "attack"}],
	"barrier": ["Lasting", 0, {"pokemon": 1, "text": "Barrier"}], "harden": ["Lasting", 0, {"pokemon": 1, "text": "Harden"}],
	"sand-attack": ["Lasting", 1, {"pokemon": 2, "text": "Sand-attack"}], "destiny-bond": ["Lasting", 0, {"pokemon": 1, "text": "Destiny Bond"}],
	"bond": ["Bond", 1, {"pokemon": 2}], "defender": ["Attach", 0, {"pokemon": 3, "card": "80"}], "search": ["Search", 0], "search-far": ["Search", 1],
	"toss": ["Toss", 0, {"cards": ["99", "94"]}], "toss-far": ["Toss", 1, {"cards": ["98", "75"]}], "knockout-bench": ["KnockOut", 1, {"pokemon": 6, "card": "68"}],
	"prize": ["Prize", 0, {"amount": 3}], "prize-far": ["Prize", 1, {"amount": 3}], "retrieve": ["Retrieve", 1, {"card": "98"}], "find": ["Retrieve", 0, {"card": "88"}],
	"scoop-up": ["ScoopUp", 0, {"pokemon": 3, "card": "65"}], "scoop-up-far": ["ScoopUp", 1, {"pokemon": 2, "card": "28"}], "double": ["Attach", 0, {"pokemon": 3, "card": "96"}],
	"rain-dance": ["Attach", 0, {"pokemon": 3, "card": "102", "text": "Rain Dance"}], "trade": ["Trade", 0, {"cards": ["35", "2"]}],
	"trade-far": ["Trade", 1, {"cards": ["63", "6"]}], "strikes-back": ["Damage", 1, {"pokemon": 2, "amount": 10, "text": "Strikes Back"}],
	"weakness": ["Weakness", 1, {"pokemon": 2, "text": "Fighting"}], "resistance": ["Resistance", 0, {"pokemon": 1, "text": "Lightning"}],
	"swap": ["Swap", 0, {"pokemon": 1, "onto": 4, "amount": 80}], "swap-far": ["Swap", 1, {"pokemon": 6, "onto": 2, "amount": 10}],
	"buzzap": ["Buzzap", 0, {"pokemon": 3, "onto": 1, "card": "21", "text": "Water2"}], "buzzap-far": ["Buzzap", 1, {"pokemon": 2, "onto": 5, "card": "21", "text": "Lightning2"}],
	"return": ["Return", 0, {"amount": 2}], "return-far": ["Return", 1, {"amount": 2}],
	"sudden-death": ["SuddenDeath", 0], "win": ["Win", 1]}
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
	_save(name)

func _save(name: String) -> void:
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
	board.resumed = true
	board.set_process(true)
	board._stay()
	board._refresh()
	await _frame()

func _kept_empty(name: String) -> void:
	bridge.sent.clear()
	var modal: String = board.modal
	for x in range(1824, 1905, 16):
		for y in range(16, 97, 16):
			board.block_until = 0
			_contact(Vector2(x, y))
	await _frame()
	if not bridge.sent.is_empty() or board.modal != modal:
		_fail("Tappable under the Board OS button: " + name)

func _crowd(state: Dictionary) -> void:
	state.players[0].name = "Bartholomew Longname"
	state.players[1].present = false
	for side in state.table.sides:
		for i in range(side.bench.size(), 5):
			side.bench.append({"id": 20 + i, "card": "55", "hp": 40, "left": 10, "damage": 30, "energy": {"Grass": 2, "Water": 1, "Fire": 1},
				"plusPower": 0, "condition": null, "poisoned": false, "shielded": false, "defenders": 2, "effects": [], "usedUp": false,
				"power": null, "powerWorks": false, "weakness": null, "resistance": null, "under": []})
		side.active.merge({"card": "23", "hp": 100, "left": 100, "damage": 0, "energy": {"Fire": 12, "Colorless": 2, "Grass": 3}, "plusPower": 2,
			"condition": "Paralyzed", "poisoned": true, "shielded": true, "defenders": 1, "effects": ["Harden", "Sand-attack"]}, true)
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

	await _show("turn", func(state): state.asks = [_asking("Target")])
	await _expect(first, 500, 440, "")
	await _expect(second, 500, 440, "answer 70 pokemon:5")
	await _expect(second, 724, 440, "answer 70 pokemon:6")
	await _show("turn", func(state): state.asks = [_asking("Strip")])
	await _expect(first, 1194, 139, "answer 70 energies:2:")
	await _expect(first, 1388, 295, "answer 70 energies:2:Grass,Grass")
	await _doubles(first)
	await _rain(first)
	await _powers(first)
	await _swaps(first)
	await _types(first)
	await _buzzes(first)
	for kind in ["Discard", "Search"]:
		await _show("turn", func(state): state.asks = [_asking(kind)])
		if board.targets.keys().any(func(key): return key.begins_with("answer")):
			_fail("%s can be answered on Board" % kind)

	await _show("result")
	await _expect(first, 1320, 280, "rematch")
	await _expect(second, 1320, 280, "rematch")
	await _expect(first, 1706, 280, "change-decks")
	await _expect(second, 1706, 280, "change-decks")

const ON := "Rain Dance: any number of Water"

func _rain(first: int) -> void:
	var suffix := "-far" if first else ""
	var blastoise := {"card": "2", "hp": 100, "left": 60, "energy": {"Water": 5}, "under": ["63"], "power": "Rain Dance", "powerWorks": true}
	await _show("turn", func(state): state.table.sides[0].bench[0].merge(blastoise, true))
	if ON not in board.upright[first] or ON in board.upright[1 - first] or "Rain" not in board.upright[first]:
		_fail("Rain Dance from the Bench is not shown to its owner alone: %s" % [board.upright])
	await _capture("rain-dance" + suffix)
	await _show("turn", func(state): state.table.sides[0].active.merge(blastoise, true))
	if ON not in board.upright[first] or "Rain Dance" not in board.upright[first] or "Rain" not in board.upright[1 - first]:
		_fail("Rain Dance of the Active is not shown: %s" % [board.upright])
	await _capture("rain-dance-active" + suffix)
	await _show("turn", func(state): state.table.sides[0].active.merge(blastoise.merged({"condition": "Asleep", "powerWorks": false}, true), true))
	if "Rain Dance is off: Asleep" not in board.upright[first] or ON in board.upright[first] or "Rain Dance off" not in board.upright[first] or "Rain off" not in board.upright[1 - first]:
		_fail("Rain Dance does not say why it is off: %s" % [board.upright])
	await _capture("rain-dance-off" + suffix)

# Every text of a Pokémon Power fits its line, without touching the lines around it.
func _powers(first: int) -> void:
	for power in board.USES:
		for off in ["", "Asleep", "Confused", "Paralyzed"]:
			await _show("turn", func(state):
				state.table.sides[0].active.merge({"damage": 10, "power": power, "powerWorks": not off, "condition": off if off else null}, true)
				state.table.sides[0].hand = 13)
			var shown: Array = board.name_lines.filter(func(line): return line[3] == (first == 0))
			if shown.size() != 5 or not shown[3][0].begins_with(power):
				_fail("%s has no line of its own: %s" % [power, shown])
			for i in range(1, shown.size()):
				if shown[i][1] - shown[i - 1][2] < 6:
					_fail("'%s' and '%s' touch" % [shown[i - 1][0], shown[i][0]])
	await _capture("power-off" + ("-far" if first else ""))

func _swap(from: int, to: int, amount: int) -> Dictionary:
	return {"key": "swap:%d:%d:%d" % [from, to, amount], "giver": from, "pokemon": to, "number": amount, "power": "Damage Swap"}

func _swaps(first: int) -> void:
	var suffix := "-far" if first else ""
	await _show("turn", func(state):
		state.table.sides[0].bench[0].merge({"card": "1", "power": "Damage Swap", "powerWorks": true}, true)
		state.table.sides[0].active.merge({"damage": 30, "left": 10}, true)
		state.asks[0].options.append_array([_swap(1, 3, 10), _swap(1, 3, 30), _swap(1, 4, 10)]))
	await _capture("swap-menu" + suffix)
	await _expect(first, 500, 440, "")
	await _expect(first, 1290, 302, "")
	if "Tap the Pokémon that gives its damage away." not in board.upright[first]:
		_fail("Damage Swap does not ask for the giver: %s" % [board.upright[first]])
	await _expect(first, 500, 440, "")
	if "Tap the Pokémon that gives its damage away." not in board.upright[first]:
		_fail("A Pokémon without damage can give")
	await _expect(first, 960, 190, "")
	await _capture("swap-taker" + suffix)
	await _expect(first, 724, 440, "")
	if "Move 10" not in board.upright[first] or "Move 30" in board.upright[first]:
		_fail("Damage Swap offers wrong amounts: %s" % [board.upright[first]])
	await _expect(first, 500, 440, "")
	await _capture("swap-amount" + suffix)
	await _expect(first, 1388, 176, "answer 20 swap:1:3:30")
	await _expect(first, 1194, 301, "")
	if "Tap the Pokémon that gives its damage away." not in board.upright[first]:
		_fail("Back does not go back")
	await _expect(first, 1388, 301, "")
	await _expect(first, 1290, 78, "answer 20 attack:0")

func _types(first: int) -> void:
	await _show("turn", func(state): state.asks = [_asking("Weakness")])
	await _expect(first, 1194, 139, "answer 70 type:Grass")
	await _expect(first, 1388, 295, "answer 70 type:Fighting")
	await _show("turn", func(state):
		state.table.sides[0].active.resistance = "Lightning"
		state.table.sides[1].bench[0].weakness = "Psychic")
	await _capture("changed-types" + ("-far" if first else ""))
	if "Resists Lightning" not in board.upright[first] or "Resists" not in board.upright[1 - first]:
		_fail("A new Resistance is not shown: %s" % [board.upright])

func _buzzes(first: int) -> void:
	var suffix := "-far" if first else ""
	for loses in [false, true]:
		await _show("turn", func(state):
			state.table.sides[0].bench[0].merge({"card": "21", "power": "Buzzap", "powerWorks": true}, true)
			for to in [1, 4]:
				state.asks[0].options.append({"key": "buzzap:3:%d" % to, "giver": 3, "pokemon": to, "power": "Buzzap", "loses": loses}))
		await _expect(first, 1290, 302, "")
		await _capture("buzzap" + suffix)
		await _expect(first, 500, 440, "")
		if loses:
			await _expect(first, 960, 190, "")
			await _capture("buzzap-loses" + suffix)
			if not board.modal.begins_with("ask-lose"):
				_fail("Buzzap loses the match with one tap")
		else:
			await _expect(first, 960, 190, "answer 20 buzzap:3:1")
	board._open("")
	await _show("turn", func(state):
		state.table.sides[0].active.energy = {"Grass": 1, "Water2": 1, "Colorless2": 1}
		state.table.sides[0].bench[0].energy = {"Fire2": 2})
	await _capture("buzzap-energy" + suffix)
	if board.cards.count("21") != 2:
		_fail("Electrode is not shown as Energy: %s" % [board.cards])

func _falling() -> void:
	var faces: Dictionary = board.faces
	var state: Dictionary = JSON.parse_string(bridge.tableBoard())
	var side: Dictionary = state.table.sides[0]
	side.energyUsed = false
	side.hand = 5
	side.discard = []
	side.bench[0].merge({"id": 3, "card": "63", "under": [], "energy": {}, "power": null, "powerWorks": false, "plusPower": 0, "defenders": 0}, true)
	var step := func(kind: String, more: Dictionary): board.Motion.apply(state.table, {"kind": kind, "player": 0, "pokemon": 3, "text": ""}.merged(more, true), faces)
	step.call("Evolve", {"card": "2"})
	step.call("Attach", {"card": "102", "text": "Rain Dance"})
	if side.energyUsed or side.bench[0].energy != {"Water": 1} or side.bench[0].power != "Rain Dance" or not side.bench[0].powerWorks:
		_fail("Motion shows Rain Dance as %s" % side.bench[0])
	step.call("Attach", {"card": "102"})
	if not side.energyUsed:
		_fail("Motion forgets the Energy of the turn")
	step.call("Inflict", {"text": "Asleep"})
	if side.bench[0].powerWorks:
		_fail("Motion keeps Rain Dance on for an Asleep Blastoise")
	step.call("KnockOut", {"card": "2"})
	side.discard.sort()
	if side.discard != ["102", "102", "2", "63"]:
		_fail("Motion discards %s with a bred Blastoise" % [side.discard])

const PAYMENTS := [["Lightning", "Lightning"], ["Lightning", "Fighting"], ["Lightning", "Colorless2"], ["Fighting", "Fighting"], ["Fighting", "Colorless2"], ["Colorless2"]]

func _doubles(first: int) -> void:
	var suffix := "-far" if first else ""
	var attached := func(state):
		for side in state.table.sides:
			side.active.merge({"card": "7", "energy": {"Lightning": 2, "Fighting": 2, "Colorless2": 1}}, true)
			side.bench[0].merge({"card": "20", "energy": {"Lightning": 1, "Fighting": 1, "Colorless2": 2}}, true)
	await _show("turn", func(state):
		attached.call(state)
		state.asks[0].options = PAYMENTS.map(func(types): return {"key": "retreat:3:" + ",".join(types), "from": null, "card": null, "pokemon": 3,
			"energy": types, "number": null, "effect": true}))
	for player in 2:
		if board.upright[player].count("×2") != 1 or board.upright[player].count("2×2") != 1:
			_fail("Player %d reads Double Colorless as %s" % [player, board.upright[player]])
	await _capture("doubles" + suffix)
	await _expect(first, 1180, 302, "")
	await _capture("doubles-retreat" + suffix)
	await _expect(first, 1388, 217, "")
	await _expect(first, 500, 440, "answer 20 retreat:3:Colorless2")
	await _show("turn", func(state):
		attached.call(state)
		state.asks = [_asking("Strip")]
		var both := [[], ["Lightning"], ["Fighting"], ["Colorless2"]] + PAYMENTS.slice(0, 5) + [["Colorless2", "Colorless2"]]
		state.asks[0].options = both.map(func(types): return {"key": "energies:2:" + ",".join(types), "from": null, "card": null, "pokemon": 2,
			"energy": types, "number": null, "effect": true}))
	await _capture("doubles-strip" + suffix)
	await _expect(first, 1388, 295, "answer 70 energies:2:Colorless2,Colorless2")
	await _show("turn", func(state):
		state.asks = [_asking("Energy")]
		state.asks[0].options[1].merge({"key": "energy:1:Colorless2", "energy": ["Colorless2"]}, true))
	if not "Double Colorless" in board.upright[first]:
		_fail("Double Colorless has no name as a choice")
	await _capture("doubles-energy" + suffix)

	await _show("turn", func(state): state.asks = [_asking("Find")])
	await _capture("find" + suffix)
	await _expect(first, 1174, 217, "answer 70 find:91")
	await _expect(first, 1482, 217, "answer 70 find:78")
	await _show("turn", func(state):
		state.asks = [_asking("Find")]
		state.asks[0].options = ["71", "74", "78", "79", "81", "84", "88", "91", "92", "93"].map(func(card): return {"key": "find:" + card, "from": null,
			"card": card, "pokemon": null, "energy": [], "number": null, "effect": true}))
	await _capture("find-many" + suffix)
	await _expect(first, 1388, 295, "answer 70 find:93")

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

func _events(before: Dictionary, after: Dictionary) -> Array:
	return board.Motion.fresh(before, after).map(func(event): return event.kind)

func _news() -> void:
	bridge.moment = "result"
	bridge.change = func(_state): pass
	var old: Dictionary = JSON.parse_string(bridge.tableBoard())
	var next := old.duplicate(true)
	bridge.happen(next, [["Turn", 0, {"amount": 32}], ["Draw", 0, {"amount": 1}]])
	if _events(old, next) != ["Turn", "Draw"]:
		_fail("The next step plays %s" % [_events(old, next)])
	if _events({}, next) != []:
		_fail("A restart replays %s" % [_events({}, next)])
	if _events(old, old) != []:
		_fail("The same step plays twice")
	var missed := next.duplicate(true)
	missed.events = missed.events.slice(-1)
	if _events(old, missed) != []:
		_fail("Half of a missed step plays: %s" % [_events(old, missed)])
	var rematch := old.duplicate(true)
	rematch.step = 0
	rematch.events = []
	bridge.happen(rematch, [["Mulligan", 1], ["First", 1], ["Turn", 1, {"amount": 1}]])
	if _events(old, rematch) != []:
		_fail("A rematch replays %s" % [_events(old, rematch)])
	if _events({}, rematch) != []:
		_fail("A restart early in a match replays %s" % [_events({}, rematch)])
	var short := old.duplicate(true)
	short.events = old.events.slice(0, 1)
	short.events[0].n = 1
	if _events(short, rematch) != []:
		_fail("A rematch after a short match replays %s" % [_events(short, rematch)])
	var later := rematch.duplicate(true)
	bridge.happen(later, [["Bench", 1, {"pokemon": 3, "card": "46"}]])
	if _events(rematch, later) != ["Bench"]:
		_fail("After a rematch, event 4 plays %s" % [_events(rematch, later)])

func _restart() -> void:
	await _show("turn")
	board._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_continue([["Attack", 0, {"pokemon": 1, "text": "Vine Whip"}], ["Turn", 1, {"amount": 6}]])
	if board.motion.running():
		_fail("Waking up replays what happened meanwhile")
	var last: Dictionary = JSON.parse_string(bridge.tableBoard()).events.back()
	bridge.change = func(state):
		state.events = range(1, 31).map(func(n): return last.merged({"n": n}, true))
	var running: Node = board
	board = running.duplicate()
	board.set_script(running.get_script())
	viewport.add_child(board)
	board.set_process(false)
	board.plugin = bridge
	board._host()
	if board.motion.running() or not board.motion.timeline.is_empty() or board.view.events.size() != 30:
		_fail("An app restart in a match replays old events")
	_continue([["Attach", 0, {"pokemon": 1, "card": "102"}]])
	if board.motion.timeline.map(func(entry): return entry.event.kind) != ["Attach"]:
		_fail("After an app restart the next step does not play alone")
	board.free()
	board = running

const WAITING := {
	"menu": [["Menu", 0]], "both-active": [["Active", 0], ["Active", 1]], "one-active": [["Active", 1]], "bench": [["Bench", 0]],
	"mulligan": [["Mulligan", 1]], "bonus": [["Bonus", 0]], "prize": [["Prize", 0]], "replace": [["Replace", 1]],
	"prize-and-replace": [["Prize", 0], ["Replace", 1]], "lure": [["Lure", 0]], "lass": [["Lass", 0], ["Lass", 1]], "lass-one": [["Lass", 1]],
	"trade": [["Trade", 0]], "retrieve": [["Retrieve", 0]], "energy": [["Energy", 0]], "discard": [["Discard", 0]], "search": [["Search", 0]], "target": [["Target", 0]], "strip": [["Strip", 0]],
	"find": [["Find", 0]], "offer": [["Offer", 0]], "fetch": [["Fetch", 0]],
	"weakness": [["Weakness", 0]], "resistance": [["Resistance", 0]], "return": [["Return", 0]], "buzzap": [["Buzzap", 0]]}

func _waiting(suffix: String) -> void:
	var headlines := {"Menu": "Your turn", "Active": "Choose your Active", "Bench": "Choose your Bench", "Mulligan": "Look at your phone",
		"Bonus": "Choose extra cards", "Prize": "Take a Prize", "Replace": "Choose a new Active", "Lure": "Choose for Lure",
		"Lass": "Look at your phone", "Trade": "Choose a card to trade", "Retrieve": "Take back Energy", "Energy": "Choose an Energy",
		"Discard": "Discard two cards", "Search": "Search your deck", "Target": "Choose a Pokémon", "Strip": "Remove up to 2 Energy",
		"Find": "Take back a Trainer", "Offer": "Choose a Pokémon to trade", "Fetch": "Search your deck",
		"Weakness": "Choose a Weakness", "Resistance": "Choose a Resistance", "Return": "Put back two cards", "Buzzap": "Choose the Energy type"}
	for name in WAITING:
		var setup: bool = name in ["both-active", "one-active", "bench", "mulligan", "bonus"]
		await _show("setup" if setup else "turn", func(state):
			var menu: Dictionary = state.asks[0]
			state.asks = WAITING[name].map(func(ask): return menu if ask[0] == "Menu" else {"id": 70 + ask[1], "player": ask[1], "kind": ask[0],
				"min": 1, "max": 1, "shown": [], "options": _options(ask[0], ask[1])}))
		await _save_state(name + suffix)
		var kinds := {}
		for ask in WAITING[name]:
			kinds[1 - int(ask[1]) if bridge.swapped else int(ask[1])] = ask[0]
		var turn := 1 if bridge.swapped else 0
		for player in 2:
			var words: Array = board.upright[player]
			var other: String = board._who(1 - player)
			var expected: String = headlines[kinds[player]] if kinds.has(player) else "%s's turn" % other if name == "menu" else "Wait for %s" % other
			if expected not in words:
				_fail("%s: player %d does not read '%s'" % [name, player, expected])
			if ("Wait" in words) != (not kinds.has(player) and name != "menu"):
				_fail("%s: player %d does not see who Board waits for" % [name, player])
			if (("Your turn" if player == turn else "%s's turn" % other) in words) == setup:
				_fail("%s: player %d cannot tell whose turn it is" % [name, player])
			if board._acts(player) != kinds.has(player):
				_fail("%s: the wrong half is lit" % name)

func _asking(kind: String) -> Dictionary:
	return {"id": 70, "player": 0, "kind": kind, "min": 1, "max": 1, "shown": [], "options": _options(kind, 0)}

func _options(kind: String, player: int) -> Array:
	var blank := {"from": null, "card": null, "pokemon": null, "energy": [], "number": null, "effect": true}
	match kind:
		"Prize": return range(6).map(func(n): return blank.merged({"key": "prize:%d" % n, "number": n}, true))
		"Replace": return [[3, 4], [5, 6]][player].map(func(id): return blank.merged({"key": "pokemon:%d" % id, "pokemon": id}, true))
		"Lure", "Target": return [5, 6].map(func(id): return blank.merged({"key": "pokemon:%d" % id, "pokemon": id}, true))
		"Energy": return ["Grass", "Water"].map(func(type): return blank.merged({"key": "energy:1:" + type, "pokemon": 1, "energy": [type]}, true))
		"Strip": return [[], ["Fire"], ["Grass"], ["Fire", "Fire"], ["Fire", "Grass"], ["Grass", "Grass"]].map(func(types):
			return blank.merged({"key": "energies:2:" + ",".join(types), "pokemon": 2, "energy": types}, true))
		"Weakness", "Resistance": return ["Grass", "Fire", "Water", "Lightning", "Psychic", "Fighting"].map(func(type): return blank.merged({"key": "type:" + type,
			"pokemon": 1 if kind == "Resistance" else 2, "energy": [type]}, true))
		"Buzzap": return ["Grass", "Fire", "Water", "Lightning", "Psychic", "Fighting"].map(func(type): return blank.merged({"key": "type:" + type,
			"pokemon": 1, "energy": [type + "2"]}, true))
		"Find": return ["91", "88", "78"].map(func(card): return blank.merged({"key": "find:" + card, "from": null, "card": card}, true))
	return []

func _save_state(name: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	_save("state-" + name)

func _light() -> void:
	for i in 1000:
		var point: Vector2 = board._along(i / 1000.0)
		for half in [board.NEAR, board.FAR]:
			var spot := Rect2(half * point - Vector2(6, 6), Vector2(12, 12))
			if not SCREEN.encloses(spot) or spot.intersects(SYSTEM_BUTTON):
				_fail("The moving light leaves the frame at %s" % point)

func _notices() -> void:
	var notices := {"OtherVersion": "The game was updated, so the saved match cannot go on.", "Damaged": "The saved match could not be opened.",
		"Unsaved": "Saving failed. The table keeps trying."}
	for notice in notices:
		await _show("lobby", func(state): state.notice = notice)
		await _capture("lobby-" + notice.to_lower())
		for words in board.upright:
			if notices[notice] not in words:
				_fail("One side of the lobby does not show " + notice)
	await _show("turn", func(state):
		state.notice = "Unsaved"
		state.players[1].present = false)
	await _capture("unsaved")
	for words in board.upright:
		if not "Not saved, retrying" in words:
			_fail("One player does not see that saving failed")
	await _show("turn")
	if "Not saved, retrying" in board.words:
		_fail("The table says that saving failed without a notice")

func _times() -> void:
	var state := {"step": 1, "events": []}
	bridge.happen(state, [["Attack", 0, {"pokemon": 1, "text": "Twineedle"}], ["Coins", 0, {"coins": [true, false], "text": "Twineedle"}],
		["Damage", 1, {"pokemon": 2, "amount": 30, "text": "attack"}], ["Turn", 1, {"amount": 2}], ["Draw", 1, {"amount": 1}]])
	var times: Array = board.Motion.schedule(state.events).map(func(entry): return [entry.event.kind, snappedf(entry.at, .01), snappedf(entry.land, .01)])
	if times != [["Attack", 0.0, 0.0], ["Coins", 0.9, 2.95], ["Damage", 2.95, 3.09], ["Turn", 3.65, 3.65], ["Draw", 4.4, 4.8]]:
		_fail("An attack with two coins runs at %s" % [times])

func _begin(happenings: Array, moment := "turn") -> void:
	await _show(moment)
	_continue(happenings)

func _continue(happenings: Array) -> void:
	board.set_process(false)
	var earlier: Callable = bridge.change
	bridge.change = func(state):
		earlier.call(state)
		bridge.happen(state, happenings)
	board._refresh()

func _pass(seconds: float) -> void:
	board._advance(seconds)
	await _frame()

func _coin_words() -> Array:
	return board.words.filter(func(word): return word in ["Heads", "Tails"])

func _attack_in_order() -> void:
	await _begin([["Attack", 0, {"pokemon": 1, "text": "Vine Whip"}], ["Coins", 0, {"coins": [true, false], "text": "Vine Whip"}],
		["Damage", 1, {"pokemon": 2, "amount": 20, "text": "attack"}], ["Turn", 1, {"amount": 6}]])
	board.motion.rate = 1.0
	await _pass(0.4)
	for words in board.upright:
		if not "attacks with" in words or not "Vine Whip" in words:
			_fail("An attack from the phone is not announced to both sides")
	await _pass(0.6)
	if _coin_words() or not "30 HP" in board.words:
		_fail("The attack gives its result away: %s" % [board.words])
	await _pass(0.85)
	if _coin_words() != ["Heads", "Heads"]:
		_fail("After the first coin both sides read %s" % [_coin_words()])
	await _pass(0.9)
	if _coin_words() != ["Heads", "Tails", "Heads", "Tails"] or "10 HP" in board.words:
		_fail("After the second coin both sides read %s" % [_coin_words()])
	await _pass(0.45)
	if not "10 HP" in board.words or not "Your turn" in board.words or int(board.view.table.player) != 0:
		_fail("The damage did not land before the turn changed")
	await _pass(0.6)
	if int(board.view.table.player) != 1:
		_fail("The turn did not change")

func _buttons_in_motion() -> void:
	for skipped in [true, false]:
		await _begin([["Attach", 0, {"pokemon": 1, "card": "102"}]])
		await _pass(0.1)
		if board.targets.keys().any(func(key): return key.trim_suffix("@far") not in ["menu", "sound"]):
			_fail("Buttons work during motion: %s" % [board.targets.keys()])
		bridge.sent.clear()
		_contact(Vector2(1290, 618))
		if not board.motion.running():
			_fail("A double tap on an attack skips its motion")
		if skipped:
			await _tap_half(0, 1290, 78)
		else:
			board.block_until = 0
			await _pass(5)
		if board.motion.running():
			_fail("A tap or the end did not stop the motion")
		_contact(Vector2(1290, 618))
		if not bridge.sent.is_empty():
			_fail("A tap acted on a button that had just appeared")
		await _expect(0, 1290, 78, "answer 20 attack:0")
	await _begin([["Attach", 0, {"pokemon": 1, "card": "102"}]])
	await _touch(Vector2(1864, 56))
	if not board.motion.running():
		_fail("The Board OS button skips motion")
	await _tap_half(0, 1860, 481)
	if board.modal != "menu" or not board.targets.has("back"):
		_fail("The menu does not open during motion")
	await _begin([["Win", 0]], "result")
	await _frame()
	bridge.sent.clear()
	await _tap_half(0, 1320, 280)
	if not bridge.sent.is_empty():
		_fail("Rematch works before the win has been shown")
	await _begin([["Trainer", 0, {"card": "91"}], ["Trainer", 0, {"card": "94"}], ["Trainer", 0, {"card": "91"}]])
	await _pass(4.05)
	if board.motion.running():
		_fail("Motion takes longer than 4 seconds")
	await _begin([["Trainer", 0, {"card": "91"}]])
	await _pass(0.2)
	_continue([["Draw", 0, {"amount": 2}]])
	await _pass(0.5)
	if not "91" in board.cards or int(board.view.table.sides[0].deck) != 40:
		_fail("A new step cut the motion before it short")
	await _pass(0.6)
	if board.motion.running():
		_fail("Two quick steps do not hurry")

func _every_motion(suffix: String) -> void:
	for name in EVENTS:
		await _begin([EVENTS[name]], "result" if name == "win" else "turn")
		var shown := ["30", "28", "65", "35", "46", "68", null, EVENTS[name][2].get("card") if EVENTS[name].size() > 2 else null]
		if EVENTS[name].size() > 2:
			shown.append_array(EVENTS[name][2].get("cards", []))
		var length: float = board.motion.length
		if length < 0.3:
			_fail("No motion for " + name)
		for i in 9:
			await _pass(length / 10)
			if name != "win" and board.cards.any(func(card): return card not in shown):
				_fail("%s shows a card that is not on the table: %s" % [name, board.cards])
			if name.begins_with("draw") or name.begins_with("prize"):
				if board.cards.count(null) == 2 and board.motion.now().size():
					_fail("No card flies for " + name)
			if not output.is_empty() and i in [1, 4, 7]:
				await RenderingServer.frame_post_draw
				_save("motion-%s%s-%d" % [name, suffix, i])
		bridge.sent.clear()
		for point in [Vector2(1824, 16), Vector2(1864, 56), Vector2(1904, 96)]:
			await _touch(point)
		if not board.motion.running() or not bridge.sent.is_empty():
			_fail("Tappable under the Board OS button during " + name)
		await _pass(length)
		if board.motion.running():
			_fail("%s does not end" % name)

func _facing() -> void:
	await _show("turn", _crowd)
	for player in 2:
		var words: Array = board.upright[player]
		for hp in [["10 HP", "50 HP"], ["100 HP", "40 HP", "30 HP"]][player]:
			if hp not in words:
				_fail("Player %d cannot read %s on the other side" % [player, hp])
		for mark in ["Paralyzed", "Poisoned", "Protected", "Defender", "Harden", "Sand"]:
			if words.count(mark) != 2:
				_fail("Player %d reads %s %d times, not on both sides" % [player, mark, words.count(mark)])
	await _show("lobby", func(state): state.players[1].merge({"name": "Misty", "joined": true, "present": true}, true))
	for player in 2:
		for word in ["Scan to join", "Start", "Close table", ["Ash", "Misty"][player], "Phone here  ·  against %s" % ["Misty", "Ash"][player]]:
			if word not in board.upright[player]:
				_fail("Player %d cannot read %s in the lobby" % [player, word])
	await _show("turn")
	await _tap_half(1, 1860, 481)
	await _capture("menu-far")
	await _kept_empty("menu-far")
	if not "Menu" in board.upright[1] or board.upright[0].count("Menu") != 1:
		_fail("The menu does not face the far player")
	await _touch(Vector2(960, 719))
	await _capture("players-far")
	await _kept_empty("players-far")
	await _touch(Vector2(400, 364))
	await _capture("new-phone-far")
	await _expect(0, 750, -100, "release 0")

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
	if needed != ["Colorless", "Fighting", "Fire", "Grass", "Lightning", "Psychic", "Water"]:
		_fail("The decks need symbols for %s" % [needed])
	for type in needed:
		if not board.ENERGY.has(type) or board._shape(type).is_empty():
			_fail("No symbol for " + type)
	for number in board.faces:
		var face: Dictionary = board.faces[number]
		if face.kind != "Pokemon":
			continue
		await _show("turn", func(state):
			state.table.sides[0].active.merge({"card": number, "energy": {"Lightning": 1, "Psychic": 1, "Fighting": 1}}, true)
			state.asks[0].options = state.asks[0].options.filter(func(option): return option.key == "end"))
		if not "End turn" in board.words:
			_fail("Drawing stopped at " + face.name)
		for attack in face.attacks:
			if not attack.name in board.words:
				_fail("%s does not show %s" % [face.name, attack.name])

func _menu() -> void:
	await _show("turn")
	for player in 2:
		await _tap_half(player, 1860, 390)
		if board.sound.on:
			_fail("Player %d cannot mute" % player)
		await _capture("muted")
		await _tap_half(player, 1860, 390)
	await _touch(Vector2(1860, 1018))
	await _capture("menu")
	await _kept_empty("menu")
	await _expect(0, 960, 263, "")
	if board.modal != "":
		_fail("Back did not close the menu")
	await _touch(Vector2(1860, 1018))
	await _touch(Vector2(960, 361))
	if board.modal != "players":
		_fail("Players did not open")
	await _capture("players")
	await _kept_empty("players")
	await _touch(Vector2(1520, 716))
	await _capture("new-phone")
	await _expect(0, 1170, 100, "release 1")
	for control in [Vector2(1860, 1018), Vector2(960, 361), Vector2(1520, 436), Vector2(750, 640)]:
		await _touch(control)
	if board.modal != "" or bridge.sent != ["release 1"]:
		_fail("Cancel did not go back")
	for control in [Vector2(1860, 1018), Vector2(960, 573), Vector2(1170, 640)]:
		await _touch(control)
	if bridge.sent != ["release 1", "close"]:
		_fail("Close from the match failed")

func _change_decks() -> void:
	for player in 2:
		await _show("turn")
		bridge.sent.clear()
		await _tap_half(player, 1860, 481)
		await _touch(Vector2(960, 613) if player else Vector2(960, 467))
		if not bridge.sent.is_empty() or not "Change decks?" in board.upright[player]:
			_fail("Player %d ends the match without a question: %s" % [player, bridge.sent])
		await _capture("change-decks" + ("-far" if player else ""))
		await _kept_empty("change-decks")
		await _touch(Vector2(1170, 440) if player else Vector2(750, 640))
		if not bridge.sent.is_empty() or not board.modal.is_empty():
			_fail("Cancel ends the match: %s" % [bridge.sent])
		await _tap_half(player, 1860, 481)
		await _touch(Vector2(960, 613) if player else Vector2(960, 467))
		await _touch(Vector2(750, 440) if player else Vector2(1170, 640))
		if bridge.sent != ["end-match"]:
			_fail("Player %d cannot change decks from the menu: %s" % [player, bridge.sent])
	await _show("result")
	await _touch(Vector2(1860, 1018))
	board.block_until = 0
	bridge.sent.clear()
	bridge.moment = "lobby"
	board._refresh()
	await _frame()
	if not board.modal.is_empty() or not "computer 1" in board.targets:
		_fail("The menu of the last match covers the lobby")
	_contact(Vector2(1592, 824))
	if not bridge.sent.is_empty():
		_fail("A tap meant for the result changed the lobby: %s" % [bridge.sent])
	await _expect(0, 1592, 284, "computer 1")

func _two_people(first: bool, second: bool) -> Callable:
	return func(state):
		state.players[0].chosen = first
		state.players[1].merge({"name": "Misty", "joined": true, "present": true, "chosen": second}, true)

func _says(player: int, words: Array) -> void:
	for word in words:
		if word not in board.upright[player]:
			_fail("Side %d does not say %s: %s" % [player, word, board.upright[player]])

func _lobby() -> void:
	await _show("lobby", func(state): state.players[0].merge({"name": "", "joined": false, "present": false, "chosen": false}, true))
	await _capture("lobby-nobody")
	for player in 2:
		_says(player, ["Scan the code", "to take this side"])
	await _show("lobby")
	await _capture("lobby-one-phone")
	_says(0, ["Ready", "A second phone can scan the code, or play the computer."])
	_says(1, ["Scan the code"])
	for chosen in [[false, false], [true, false], [false, true]]:
		await _show("lobby", _two_people(chosen[0], chosen[1]))
		await _capture("lobby-chosen-%d-%d" % [int(chosen[0]), int(chosen[1])])
		await _kept_empty("lobby")
		for player in 2:
			_says(player, ["Ready"] if chosen[player] else ["Choose your deck", "on your phone"])
			await _expect(player, 1592, 119, "")
	for player in 2:
		await _show("lobby")
		await _expect(player, 1592, 119, "")
		await _expect(player, 1592, 284, "swap-sides" if player else "computer 1")
		await _expect(player, 950, 270, "")
		await _show("lobby", _two_people(true, true))
		await _capture("lobby-ready")
		_says(player, ["Ready", "Start"])
		await _expect(player, 1592, 284, "swap-sides")
		await _expect(player, 1592, 119, "start")
		await _tap_half(player, 1701, 392)
		await _touch(Vector2(750, 440) if player else Vector2(1170, 640))
		if bridge.sent != ["start", "close"]:
			_fail("Close from the lobby failed: %s" % [bridge.sent])

func _seat_computer(state: Dictionary) -> void:
	state.players[1].merge({"name": "Computer", "joined": true, "present": true, "chosen": true}, true)
	for ask in state.asks:
		if int(ask.player) == 1:
			ask.options = []

func _computers_turn(state: Dictionary) -> void:
	state.asks[0].player = 1
	state.table.player = 1
	_seat_computer(state)

func _computer() -> void:
	await _show("lobby", _seat_computer)
	await _capture("computer-lobby")
	await _kept_empty("computer-lobby")
	_says(0, ["Computer", "Ash", "Ready", "Start", "Choose its deck on your phone, or let it surprise you."])
	bridge.swapped = true
	await _show("lobby", _seat_computer)
	await _capture("computer-lobby-far")
	await _kept_empty("computer-lobby-far")
	_says(1, ["Computer", "Choose its deck on your phone, or let it surprise you."])
	bridge.sent.clear()
	await _touch(board.targets["computer"].get_center())
	if bridge.sent != ["computer"]:
		_fail("The computer cannot be sent away: %s" % [bridge.sent])

	await _show("turn", _computers_turn)
	await _capture("computer-turn")
	for word in ["Computer's turn", "Computer plays"]:
		if word not in board.upright[1]:
			_fail("The person cannot read %s: %s" % [word, board.upright[1]])
	for key in board.targets:
		if key.begins_with("answer") or key.begins_with("retreat"):
			_fail("A person can answer for the computer: " + key)
	bridge.swapped = false
	await _paced()
	for kind in board.HEADLINES:
		await _show("turn", func(state):
			state.asks = [{"id": 70, "player": 1, "kind": kind, "min": 1, "max": 1, "options": [], "shown": []}]
			_seat_computer(state))
		if not "Wait for Computer" in board.upright[0]:
			_fail("The person is not told to wait for the computer's %s" % kind)
	await _show("knockout", func(state):
		state.asks = [{"id": 71, "player": 0, "kind": "Replace", "min": 1, "max": 1, "shown": [], "options": [{"key": "pokemon:3", "from": null,
			"card": null, "pokemon": 3, "energy": [], "number": null, "effect": true}]}]
		state.table.player = 1
		_seat_computer(state))
	if board.upright[0].count("Computer's turn") != 1:
		_fail("The person who chooses does not see whose turn it is")
	await _show("turn", _seat_computer)
	board._open("players")
	await _capture("computer-players")
	if "ask-release 1" in board.targets:
		_fail("The computer has a phone to replace")
	board._open("")

func _paced() -> void:
	board.set_process(false)
	bridge.sent.clear()
	await _show("turn")
	board.set_process(false)
	board.calm_since = Time.get_ticks_msec() - 10000
	board._let_computer_move()
	if not bridge.sent.is_empty():
		_fail("The computer moves for a person")
	await _show("turn", _computers_turn)
	board.set_process(false)
	bridge.sent.clear()
	board.calm_since = Time.get_ticks_msec() - 10000
	board.motion.length = 1.0
	board._let_computer_move()
	board.motion.finish()
	board._let_computer_move()
	if not bridge.sent.is_empty():
		_fail("The computer moves during the motion, or right after it")
	board.calm_since -= board.COMPUTER_PAUSE
	board._let_computer_move()
	if bridge.sent != ["think"]:
		_fail("The computer does not move: %s" % [bridge.sent])
	board.set_process(true)

func _down(id: int, point: Vector2) -> void:
	var pixel: Vector2 = viewport.get_screen_transform() * point
	board._contacts([{"contact_id": id, "glyph_id": 0, "type_id": 1, "phase_id": 1, "x": pixel.x, "y": pixel.y}])

func _audible() -> bool:
	return board.sound.players.values().any(func(player): return player.playing)

func _choose(action: String) -> void:
	var result := BoardPauseResult.new()
	result.action = action
	root.get_node("Board").pause.pause_result_received.emit(result)

func _board_menu() -> void:
	var fixture := load("res://tests/board_fixture.gd")
	var system = fixture.System.new()
	Engine.register_singleton("BoardSDK", system)
	var running: Node = board
	running.set_process(false)
	board = load("res://table.tscn").instantiate()
	board.set_script(fixture.Recorder)
	viewport.add_child(board)
	await _frame()
	system.bound = true
	await _frame()
	if system.contexts != [{"gameName": "Pokémon TCG", "offerSaveOption": false}]:
		_fail("Board's settings button has nothing to open: %s" % [system.contexts])

	bridge.moment = "turn"
	bridge.change = _computers_turn
	board.plugin = bridge
	board._host()
	board._settle()
	_continue([["Attach", 1, {"pokemon": 2, "card": "98"}]])
	board.sound.play("win")
	if not board.motion.running() or not _audible():
		_fail("Nothing to pause")
	board.set_process(true)
	_down(51, Vector2(960, 540))
	bridge.menu = true
	await _frame()
	if board.motion.running() or _audible():
		_fail("Motion or sound goes on under Board's menu")
	if not board.active.is_empty():
		_fail("A touch is still held under Board's menu")
	bridge.sent.clear()
	var menu: Vector2 = board.targets.menu.get_center()
	board.block_until = 0
	_down(52, menu)
	var earlier: Callable = bridge.change
	bridge.change = func(state):
		earlier.call(state)
		bridge.happen(state, [["Attach", 1, {"pokemon": 5, "card": "98"}]])
	board.calm_since = Time.get_ticks_msec() - 10000
	board.next_refresh = 0
	await _frame()
	if not bridge.sent.is_empty() or not board.modal.is_empty():
		_fail("The game goes on under Board's menu: %s" % [bridge.sent])
	if board.motion.running() or _audible():
		_fail("Motion or sound starts under Board's menu")
	bridge.menu = false
	board.next_refresh = 0
	await _frame()
	_down(53, menu)
	board._contacts([])
	if not board.modal.is_empty():
		_fail("The touch that closed Board's menu reached the game")
	if board.motion.running() or _audible():
		_fail("Changes under Board's menu were replayed")
	if not bridge.sent.is_empty():
		_fail("The computer moves as soon as Board's menu closes")
	_choose("RESUME")
	board.calm_since = Time.get_ticks_msec() - 10000
	board.next_refresh = 0
	await _frame()
	if bridge.sent != ["think"] or system.quits:
		_fail("The game does not go on after Board's menu: %s" % [bridge.sent])
	await _touch(menu)
	if board.modal != "menu":
		_fail("Touch does not work after Board's menu")
	bridge.sent.clear()
	_choose("EXIT_GAME_UNSAVED")
	if system.quits != 1 or not bridge.sent.is_empty():
		_fail("Quit does not leave the match as it is: %s" % [bridge.sent])
	Engine.unregister_singleton("BoardSDK")
	board.free()
	board = running
	board.set_process(true)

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
	_news()
	await _restart()
	await _notices()
	_light()
	await _waiting("")
	bridge.swapped = true
	await _waiting("-swapped")
	bridge.swapped = false
	_times()
	await _attack_in_order()
	await _buttons_in_motion()
	_falling()
	await _every_motion("")
	bridge.swapped = true
	await _every_motion("-swapped")
	bridge.swapped = false
	await _facing()
	await _every_pokemon()
	await _menu()
	await _change_decks()
	await _lobby()
	await _computer()
	await _board_menu()
	if failed:
		quit(1)
		return
	print("Board table passed, %d frames" % Engine.get_process_frames())
	await _show("lobby")
	create_timer(0.5).timeout.connect(func(): quit(1))
	await _touch(Vector2(1592, 1018))

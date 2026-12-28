extends SceneTree

const Motion := preload("res://motion.gd")

var failures := 0
var checks := 0

func _expect(label: String, actual, wanted) -> void:
	checks += 1
	if actual != wanted:
		failures += 1
		push_error("%s\n  wanted %s\n  got    %s" % [label, wanted, actual])

func _views(path: String) -> Array:
	return Array(FileAccess.get_file_as_string(path).split("\n", false)).map(
		func(line): return JSON.parse_string(line.get_slice("\t", 1)))

func _seat(number: int, stack: int, total := 0, more := {}) -> Dictionary:
	var seat := {"number": number, "name": "", "stack": stack, "total": total, "street": total, "refund": 0,
		"folded": false, "playing": true, "present": true, "shown": []}
	seat.merge(more, true)
	return seat

func _view(action: String, actor: int, seats: Array, more := {}) -> Dictionary:
	var view := {"revision": 1, "hand": 1, "action": action, "actor": actor, "button": 1, "seats": seats,
		"community": [], "winners": [], "payouts": []}
	view.merge(more, true)
	return view

func _brief(before: Dictionary, after: Dictionary) -> Array:
	var lines := []
	for event in Motion.between(before, after):
		var line := "%s %d" % [event.kind, event.spot]
		if event.has("amount"):
			line += " %d" % event.amount
		if event.has("sound"):
			line += " (%s)" % event.sound
		lines.append(line)
	return lines

func _played(motion: Motion, seconds: float) -> Array:
	var heard := []
	for frame in int(seconds * 60):
		motion.advance(1.0 / 60)
		heard.append_array(motion.due)
	return heard

func _recorded_hand() -> void:
	var views := _views("res://build/board-flow.txt")
	var deal: Array = _brief(views[1], views[2])
	_expect("two cards each, starting left of the dealer", deal.slice(0, 12).map(func(line): return line.get_slice(" (", 0)),
		["deal 2", "deal 3", "deal 4", "deal 5", "deal 6", "deal 1", "deal 2", "deal 3", "deal 4", "deal 5", "deal 6", "deal 1"])
	_expect("blinds follow the cards, then the first turn", deal.slice(12), ["bet 2 5 (chips)", "bet 3 10", "act 4 (next)"])
	_expect("raise to 45", _brief(views[2], views[3]), ["bet 4 45 (chips)", "act 5 (next)"])
	_expect("fold", _brief(views[3], views[4]), ["fold 5 (fold)", "act 6 (next)"])
	_expect("flop", _brief(views[8], views[9]), ["card 0 (card)", "card 1 (card)", "card 2 (card)", "act 3 (next)"])
	_expect("check", _brief(views[14], views[15]), ["check 3 (check)", "act 4 (next)"])
	_expect("all-in", _brief(views[18], views[19]), ["bet 3 930 (allin)", "act 4 (next)"])
	_expect("last call, then the result", _brief(views[20], views[21]),
		["bet 1 930 (allin)", "hold 0", "show 1 (card)", "award 1 3050 (chips)", "win 1 (win)"])
	_expect("an approved Show turns two cards", _brief(views[21], views[22]), ["show 3 (card)"])
	_expect("ending the hand moves nothing", _brief(views[22], views[23]), [])

func _unusual_changes() -> void:
	var open := _view("betting", 2, [_seat(1, 90, 10), _seat(2, 95, 5), _seat(3, 100, 0)])
	_expect("opening mid-hand is still", _brief({}, open), [])
	_expect("closing the table is still", _brief(open, _view("setup", 0, [], {"hand": 0})), [])
	_expect("a rename is still", _brief(open, _view("betting", 2,
		[_seat(1, 90, 10, {"name": "Mum"}), _seat(2, 95, 5), _seat(3, 100, 0)])), [])
	_expect("a new hand seen late is still", _brief(open, _view("betting", 3,
		[_seat(1, 90, 10), _seat(3, 90, 10)], {"hand": 3, "community": ["AS", "KS", "QS"]})), [])
	_expect("a removed player folds, and nobody checks", _brief(open, _view("betting", 3,
		[_seat(1, 90, 10), _seat(3, 100, 0)])), ["fold 2 (fold)", "act 3 (next)"])
	_expect("a newcomer in a removed seat gets no chips", _brief(open, _view("betting", 3,
		[_seat(1, 90, 10), _seat(2, 100, 0, {"playing": false}), _seat(3, 100, 0)])), ["fold 2 (fold)", "act 3 (next)"])
	_expect("unmatched chips come back", _brief(
		_view("betting", 2, [_seat(1, 0, 100), _seat(2, 50, 10)]),
		_view("flop", 0, [_seat(1, 40, 60, {"refund": 40}), _seat(2, 0, 60)])), ["bet 2 50 (allin)", "refund 1 40"])
	var ended := _view("end", 0, [_seat(1, 210, 95, {"shown": ["AS", "AH"]}), _seat(2, 0, 95), _seat(3, 90, 70, {"shown": ["KS", "KH"]})],
		{"community": ["2D", "3C", "6S", "9C", "TD"],
		"winners": [{"seat": 1, "amount": 210}, {"seat": 3, "amount": 50}],
		"payouts": [{"amount": 210, "awards": [{"seat": 1, "amount": 210}]}, {"amount": 50, "awards": [{"seat": 3, "amount": 50}]}]})
	_expect("three streets missed, then a side pot", _brief(_view("flop", 0, [_seat(1, 0, 95), _seat(2, 0, 95), _seat(3, 40, 70)]), ended),
		["card 0 (card)", "card 1 (card)", "card 2 (card)", "card 3 (card)", "card 4 (card)", "hold 0", "show 1 (card)", "show 3",
		"award 1 210 (chips)", "award 3 50 (chips)", "win 1 (win)", "win 3"])

func _awards_match_the_result() -> void:
	var before := _view("river", 0, [])
	for view in _views("res://build/board-wins.txt"):
		var paid := {}
		for event in Motion.between(before.merged({"hand": view.hand}, true), view):
			if event.kind == "award":
				paid[int(event.spot)] = paid.get(int(event.spot), 0) + int(event.amount)
		var wanted := {}
		for win in view.winners:
			wanted[int(win.seat)] = int(win.amount)
		_expect("chips moved to winners of %d" % view.revision, paid, wanted)

func _nothing_private() -> void:
	var card := RegEx.create_from_string("\"[A23456789TJQK][SHDC]\"")
	var views := _views("res://build/board-flow.txt")
	for i in range(1, views.size()):
		_expect("no card in the motion of step %d" % i, card.search(JSON.stringify(Motion.between(views[i - 1], views[i]))), null)
	var motion := Motion.new()
	motion.play(views[20], views[21])
	_expect("the held table names no winner", [motion.pending("hold"), motion.held.winners, motion.held.payouts,
		motion.held.seats.map(func(seat): return seat.shown)], [true, [], [], [[], [], [], [], [], []]])

func _game_night() -> void:
	var views := _views("res://build/board-night.txt")
	_expect("the first deal announces no level", _brief(views[1], views[2]).filter(func(line): return line.begins_with("level")), [])
	_expect("time running out in a hand moves nothing", _brief(views[2].merged({"night": views[3].night}, true), views[2]), [])
	_expect("ending the hand announces nothing", _brief(views[9], views[10]), [])
	_expect("new blinds with the deal", _brief(views[10], views[11])[0], "level 0 (level)")
	_expect("the same level on the next deal", _brief(views[17], views[18]).filter(func(line): return line.begins_with("level")), [])
	_expect("a deal seen late", _brief(views[10], views[11].merged({"community": ["AS", "KS", "QS"]}, true)), [])
	_expect("losing with a refill left is not going out", _brief(views[26], views[27]).filter(func(line): return line.begins_with("out")), [])
	_expect("a declined refill", _brief(views[29], views[30]), ["out 6 (out)"])
	var last: Array = Motion.between(views[38], views[39])
	var out: Array = last.filter(func(event): return event.kind == "out")
	_expect("out after the last refill", out.map(func(event): return event.spot), [3])
	_expect("the result comes first", last.all(func(event): return event.kind == "out" or event.at + event.time <= out[0].at), true)
	_expect("removed during a hand", _brief(views[46], views[47]), ["out 4 (out)", "fold 4 (fold)"])
	_expect("the end of the night", _brief(views[53], views[54]), ["champion 0 (win)"])
	_expect("the ranking stays still", _brief(views[54], views[54]), [])
	_expect("a new night", _brief(views[54], views[55]), [])
	_expect("nothing after a pause", _brief({}, views[54]), [])

func _playback() -> void:
	var views := _views("res://build/board-flow.txt")
	var motion := Motion.new()
	motion.play(views[15], views[16])
	_expect("each sound once, in order", _played(motion, 3), ["check", "next"])
	_expect("then at rest", [motion.running(), _played(motion, 3)], [false, []])
	motion.play(views[1], views[2])
	motion.advance(0.02)
	motion.finish()
	_expect("finishing drops the rest", [motion.running(), motion.pending("deal", 2), _played(motion, 3)], [false, false, []])
	motion.play(views[1], views[2])
	motion.advance(30)
	_expect("a long stall does not burst into sound", [motion.due, motion.running()], [[], false])
	for i in range(1, views.size()):
		motion.play(views[i - 1], views[i])
		_expect("step %d is quick" % i, motion.length <= 2.0, true)

func _initialize() -> void:
	_recorded_hand()
	_unusual_changes()
	_awards_match_the_result()
	_nothing_private()
	_game_night()
	_playback()
	print("Motion checks: %d run, %d failed" % [checks, failures])
	quit(1 if failures else 0)

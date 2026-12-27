extends Node2D

const GOLD := Color("f1cf83")
const CREAM := Color("fffbed")
const INK := Color("0a3029")
const MUTED := Color("b4d2c5")
const DIM := Color("365b51")
const BASE := Color("062820")
const RED := Color("803b3d")
const CHIPS := [1, 5, 25, 100]
const PAINT := ["eeeae0", "b72e43", "117957", "1c2230"]
const COLORS := ["ffd890", "9fd9ff", "ffb6c9", "bcf599", "e4b5ff", "96f9e8"]
const EXIT := Rect2(1681, 58, 175, 82)
const JOIN := Rect2(1021, 58, 315, 82)
const POPUP := Rect2(180, 148, 1560, 872)
const CLOSE := Rect2(1361, 58, 295, 82)
const FRAME := 52
const RESULT_FELT := Transform2D(Vector2(0.9, 0), Vector2(0, 0.9), Vector2(96, 50))
const RESULT_SIDES := [[Vector2(665, 1036), Vector2(1000, 180)], [Vector2(12, 620), Vector2(880, 126)],
	[Vector2(520, 8), Vector2(960, 144)], [Vector2(1908, 620), Vector2(880, 126)]]
const ACTIONS := {"deal": "Deal", "flop": "Reveal flop", "turn": "Reveal turn", "river": "Reveal river", "end": "End hand"}

var plugin: Object
var view: Dictionary = {}
var joining := true
var code: ImageTexture
var failure := "Board SDK unavailable"
var active := {}
var next_refresh := 0
var previous := ""
var targets := {}
var block_until := 0
var modal := ""
var settings := [1000, 5, 10]
var field := 0
var replace_digits := true
var amount := 0
var selected_seat := 0
var base := Transform2D.IDENTITY

func _ready() -> void:
	get_tree().create_timer(30.0, true, false, true).timeout.connect(_exit_if_failed)
	if not Board.is_on_device:
		return
	Board.initialize("00000000-0000-0000-0000-000000000000")
	Board.pause.pause_result_received.connect(_pause)
	Board.input.contacts_received.connect(_contacts)
	if not Board.input.activate("models/arcade_v1.4.2.tflite"):
		failure = "Input model unavailable"
		return
	Board.input.subscribe()
	if not Engine.has_singleton("SymbolTable"):
		failure = "Phone server unavailable"
		return
	plugin = Engine.get_singleton("SymbolTable")
	if not plugin.openFamily(FileAccess.get_file_as_string("res://phone/family.html")):
		failure = "Cannot host table. Check Wi-Fi and restart."
		plugin = null
		return
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_read_code()
	_refresh()

func _exit_if_failed() -> void:
	if view.is_empty():
		Board.application.quit()

func _pause(result: BoardPauseResult) -> void:
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		Board.application.quit()

func _read_code() -> void:
	var pixels: PackedByteArray = plugin.familyQr()
	code = ImageTexture.create_from_image(Image.create_from_data(512, 512, false, Image.FORMAT_L8, pixels))

func _process(_delta: float) -> void:
	if plugin and Time.get_ticks_msec() >= next_refresh:
		_refresh()

func _refresh() -> void:
	next_refresh = Time.get_ticks_msec() + 200
	var snapshot: String = plugin.familyBoard()
	if snapshot == previous:
		return
	var incoming: Dictionary = JSON.parse_string(snapshot)
	if not view.is_empty() and incoming.revision != view.revision and modal != "payouts":
		modal = ""
	previous = snapshot
	view = incoming
	targets.clear()
	queue_redraw()

func _send(command: String) -> void:
	block_until = Time.get_ticks_msec() + 450
	modal = ""
	if plugin.familyAction(command, int(view.revision)) and command == "close":
		joining = true
		_read_code()
		settings = [1000, 5, 10]
		field = 0
		replace_digits = true
	_refresh()

func _contacts(contacts: Array) -> void:
	var current := {}
	var press := Vector2(-1, -1)
	for raw in contacts:
		if raw.get("glyph_id", -1) != 0:
			continue
		var id := int(raw.get("contact_id", -1))
		current[id] = true
		if not active.has(id) and raw.get("phase_id", 1) == BoardInputModule.PHASE_BEGAN:
			press = Vector2(raw.get("x", -1), raw.get("y", -1))
	var released := active.is_empty()
	active = current
	if released and current.size() == 1 and press.x >= 0:
		_tap(get_viewport().get_screen_transform().affine_inverse() * press)

func _seat_rect(number: int) -> Rect2:
	return Rect2(74 + ((number - 1) % 3) * 596, 160 if number <= 3 else 646, 580, 208)

func _seat(number: int) -> Dictionary:
	for seat in view.seats:
		if int(seat.number) == number:
			return seat
	return {}

func _who(number: int) -> String:
	return _titled(number, _seat(number).name)

func _titled(number: int, title: String) -> String:
	return "Seat %d" % number if title.is_empty() else "%s (Seat %d)" % [title, number]

func _tap(point: Vector2) -> void:
	if EXIT.has_point(point):
		Board.application.quit()
		return
	if view.is_empty() or Time.get_ticks_msec() < block_until:
		return
	for key in targets:
		if targets[key].has_point(point):
			_activate(key)
			queue_redraw()
			return
	if joining and not POPUP.has_point(point):
		joining = false
		block_until = Time.get_ticks_msec() + 260
		queue_redraw()

func _activate(key: String) -> void:
	var value := int(key.get_slice(":", 1))
	match key.get_slice(":", 0):
		"join", "done":
			joining = not joining
			block_until = Time.get_ticks_msec() + 260
		"cancel":
			modal = ""
			block_until = Time.get_ticks_msec() + 260
		"close", "payouts":
			modal = key
		"confirm":
			_send("close")
		"remove":
			selected_seat = value
			modal = "remove"
			joining = false
			block_until = Time.get_ticks_msec() + 450
		"eject":
			_send("remove:%d" % selected_seat)
		"field":
			field = value
			replace_digits = true
		"digit", "clear", "erase":
			var n := amount if modal != "" else int(settings[field])
			if key == "clear":
				n = 0
			elif key == "erase":
				n = floori(n / 10.0)
			else:
				n = value if replace_digits else n * 10 + value
			replace_digits = false
			if modal == "":
				if n <= 9999999:
					settings[field] = n
			elif n <= maxi(9999999, int(view.maxTo)):
				amount = n
		"start":
			_send("setup:%d:%d:%d" % settings)
		"cash":
			selected_seat = value
			modal = "cash"
		"sitout", "refill":
			_send("%s:%d" % [key, selected_seat])
		"check", "call", "fold":
			_send("%s:%d" % [key, view.actor])
		"bet", "raise", "allin":
			modal = key
			amount = int(view.maxTo if key == "allin" else view.minTo)
			replace_digits = true
		"plus":
			amount += value
			replace_digits = false
		"min", "max":
			amount = int(view.minTo if key == "min" else view.maxTo)
			replace_digits = true
		"commit":
			var action := "%s:%d" % [modal, view.actor]
			if modal != "allin":
				action += ":%d" % amount
			_send(action)
		_:
			_send(key)

func _box(rect: Rect2, color: Color, radius := 22, border := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if border.a > 0:
		style.set_border_width_all(2)
		style.border_color = border
	draw_style_box(style, rect)

func _text(x: float, y: float, width: float, message: String, size: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := ThemeDB.fallback_font
	while size > 17 and font.get_string_size(message, align, -1, size).x > width:
		size -= 1
	draw_string(font, Vector2(x, y), message, align, width, size, color)

func _place(pos := Vector2.ZERO, angle := 0.0, zoom := 1.0) -> void:
	draw_set_transform_matrix(base * Transform2D(angle, Vector2.ONE * zoom, 0, pos))

func _button(key: String, rect: Rect2, caption: String, fill := INK, size := 34) -> void:
	if not key.is_empty():
		targets[key] = base * rect
	_box(rect, fill, 20, MUTED if fill == INK else Color.TRANSPARENT)
	var color := INK if fill == GOLD else CREAM
	_text(rect.position.x + 14, rect.get_center().y + size * 0.34, rect.size.x - 28, caption, size, color)

func _chip(pos: Vector2, index: int, radius: int) -> void:
	var color := Color(PAINT[index])
	var edge := INK if index == 0 else CREAM
	draw_circle(pos + Vector2(0, 4), radius, Color("02161390"))
	draw_circle(pos, radius, color)
	draw_arc(pos, radius - 1, 0, TAU, 60, CREAM, 2, true)
	for i in 8:
		var angle := i * TAU / 8
		draw_arc(pos, radius * .86, angle - .13, angle + .13, 5, edge, radius * .19, true)
	draw_arc(pos, radius * .68, 0, TAU, 48, edge, 1.4, true)
	_text(pos.x - radius * .65, pos.y + radius * .2, radius * 1.3, str(CHIPS[index]), int(radius * .66), edge)

func _mix(x: float, y: float, counts: Array, gap: float, radius: int, color := CREAM) -> void:
	for i in 4:
		_chip(Vector2(x + i * gap, y), i, radius)
		_text(x + i * gap + radius + 5, y + 9, maxf(gap - 2 * radius - 10, 70 if i == 3 else 0), "×%d" % counts[i], 26, color, HORIZONTAL_ALIGNMENT_LEFT)

func _pip(pos: Vector2, suit: String, r: float, color: Color) -> void:
	_place(pos, 0, r)
	if suit == "D":
		draw_colored_polygon(PackedVector2Array([Vector2(0,-1), Vector2(.77,0), Vector2(0,1), Vector2(-.77,0)]), color)
	elif suit == "C":
		for offset in [Vector2(0,-.48), Vector2(-.45,.15), Vector2(.45,.15)]:
			draw_circle(offset, .49, color)
	else:
		var direction := 1 if suit == "H" else -1
		for x in [-.4,.4]:
			draw_circle(Vector2(x, -.32 * direction), .52, color)
		draw_colored_polygon(PackedVector2Array([Vector2(-.84,-.05 * direction), Vector2(.84,-.05 * direction), Vector2(0,direction)]), color)
	if suit in ["S", "C"]:
		draw_colored_polygon(PackedVector2Array([Vector2(0,0), Vector2(.32,1), Vector2(-.32,1)]), color)
	_place()

func _card(rect: Rect2, card: String, ranked := false, counts := false, edge := GOLD) -> void:
	if card.is_empty():
		_box(rect, Color("093f3340"), 18, Color("93c6a350"))
		return
	if counts:
		_box(rect.grow(7), edge, 20)
	_box(Rect2(rect.position + Vector2(0,5), rect.size), Color("041f1a80"), 15)
	_box(rect, CREAM, 15)
	var suit := card.right(1)
	var rank := "10" if card.left(1) == "T" else card.left(1)
	var color := Color("b4253d") if suit in ["D", "H"] else Color("15232b")
	var w := rect.size.x
	for corner in [0,1]:
		_place(rect.position if corner == 0 else rect.end, PI * corner)
		_text(w * .07, w * .3, w * .76, rank, int(w * .29), color, HORIZONTAL_ALIGNMENT_LEFT)
	_place()
	_pip(rect.get_center(), suit, w * .31, color)
	if ranked and not counts:
		_box(rect, Color(INK, 0.45), 15)

func _keypad(x: int, y: int, w: int, h: int) -> void:
	for i in 12:
		var digit := (i + 1) % 11
		var caption := str(digit)
		var key := "digit:%d" % digit
		if i == 9:
			caption = "Clear"
			key = "clear"
		elif i == 11:
			caption = "Delete"
			key = "erase"
		var rect := Rect2(x + (w + 14) * (i % 3), y + (h + 14) * floori(i / 3.0), w, h)
		_button(key, rect, caption, Color("244e42") if i in [9,11] else INK, 32 if i in [9,11] else 44)

func _setup() -> void:
	_box(Rect2(48, 152, 1824, 875), Color("104334"), 40, DIM)
	_text(108, 243, 880, "Table setup", 62, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(108, 305, 880, "Play chips only   ·   No real money", 32, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	for i in 3:
		var rect := Rect2(108 + 473 * (i - 1), 686, 453, 155) if i > 0 else Rect2(108, 360, 926, 145)
		targets["field:%d" % i] = rect
		_box(rect, INK, 18, GOLD if field == i else DIM)
		var caption: String = ["Starting stack per player", "Small blind", "Big blind"][i]
		_text(rect.position.x + 24, rect.position.y + 48, rect.size.x - 48, caption, 30, GOLD if field == i else MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		_text(rect.position.x + 24, rect.position.y + 117, rect.size.x - 48, str(settings[i]), 54, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_mix(155, 592, Array(plugin.familyMix(int(settings[0]))), 227, 45)
	var valid := int(settings[0]) <= 1000000 and int(settings[1]) > 0 and int(settings[1]) < int(settings[2]) and int(settings[2]) <= int(settings[0])
	var note := "Settings lock until you close the table."
	if not valid:
		note = "Use 1 ≤ small blind < big blind ≤ stack ≤ 1,000,000."
	_text(108, 935, 926, note, 31, MUTED if valid else Color("ffb5a4"), HORIZONTAL_ALIGNMENT_LEFT)
	_text(1110, 246, 688, "Tap a field, then enter its total", 34)
	_keypad(1110, 292, 220, 107)
	_button("start" if valid else "", Rect2(1110, 825, 688, 135), "Start table", GOLD if valid else DIM, 46)

func _win(number: int) -> Dictionary:
	for win in view.winners:
		if win.seat == number:
			return win
	return {}

func _seat_box(n: int) -> void:
	var rect := _seat_rect(n)
	var x := rect.position.x
	var y := rect.position.y
	var seat := _seat(n)
	if seat.is_empty():
		_box(rect, Color("0c342b80"), 24, Color("518070"))
		_text(x, y + 104, rect.size.x, "Seat %d  ·  Open" % n, 32, MUTED)
		return
	var color := Color(COLORS[n - 1])
	var acting: bool = view.actor == n
	var win := _win(n) if seat.playing else {}
	var won := int(win.get("amount", 0))
	var shown: bool = not seat.shown.is_empty()
	var filled := acting or won > 0
	var ink := INK if filled else CREAM
	if filled:
		_box(rect.grow(6), color, 28)
	else:
		_box(rect, INK, 22, DIM)
	if seat.name.is_empty():
		_text(x + 22, y + 51, 142, "Seat %d" % n, 36, ink if filled else color, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		draw_circle(Vector2(x + 46, y + 38), 24, INK if filled else color, true, -1, true)
		_text(x + 22, y + 50, 48, str(n), 34, color if filled else INK)
		_text(x + 82, y + 51, 276 if shown else 251, seat.name, 36, ink if filled else color, HORIZONTAL_ALIGNMENT_LEFT)
	var role := "D" if view.button == n else ""
	if view.smallBlind == n:
		role = "D / SB" if not role.is_empty() else "SB"
	if view.bigBlind == n:
		role = "BB"
	if not role.is_empty():
		var pill := Rect2(x + (272 if shown else 484), y + (76 if won else 146), 78, 40)
		_box(pill, ink, 20)
		_text(pill.position.x + 1, pill.position.y + 29, 76, role, 23, color if filled else INK)
	var label := "Here" if seat.present else "Away"
	if acting:
		label = "YOUR TURN" if seat.present else "TURN · AWAY"
	elif seat.folded:
		label = "Folded"
	elif seat.pending:
		label = "Show requested"
	elif seat.canShow:
		label = "Tap to ask Show"
		targets["show%d" % n] = base * rect
	elif view.action == "deal" and seat.stack == 0:
		label = "Out · Tap to refill" if seat.sittingOut else "Tap for chip options"
		targets["cash:%d" % n] = rect
	elif view.action != "deal" and not seat.playing:
		label = "Next hand" if seat.stack > 0 else "Sitting out"
	elif seat.stack == 0 and view.action != "end":
		label = "All-in"
	elif seat.playing and view.action != "end" and seat.present:
		label = "In hand"
	var broke: bool = view.action == "deal" and seat.stack == 0
	if not shown:
		_text(x + (283 if broke else 343), y + (112 if broke else 50), 275 if broke else 215, label, 36 if acting else 29, INK if acting else GOLD if seat.canShow or seat.stack == 0 else MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	if won:
		_text(x + 22, y + 107, 240, "Won  %d" % won, 42, INK, HORIZONTAL_ALIGNMENT_LEFT)
		_text(x + 22, y + 143, 330, "Stack  %d" % seat.stack, 27, INK, HORIZONTAL_ALIGNMENT_LEFT)
		_text(x + 22, y + 185, 336, win.hand, 32, INK, HORIZONTAL_ALIGNMENT_LEFT)
		for i in 2:
			var card: String = seat.shown[i]
			_card(Rect2(x + 368 + i * 105, y + 38, 94, 132), card, not win.best.is_empty(), card in win.best, INK)
		return
	_text(x + 22, y + 113, 325 if shown else 280, "Stack  %d" % seat.stack, 38, ink, HORIZONTAL_ALIGNMENT_LEFT)
	if shown:
		_text(x + 22, y + 175, 240, "Shown", 29, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		for i in 2:
			_card(Rect2(x + 368 + i * 101, y + 38, 94, 132), seat.shown[i])
		return
	var bet := "Bet  %d" % seat.street
	if view.action == "deal":
		bet = ""
	elif view.action == "end":
		bet = "In pot  %d" % seat.total
	_text(x + 310, y + 112, 248, bet, 32, INK if acting else GOLD if seat.street and view.action != "end" else MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_mix(x + 48, y + 166, seat.mix, 111, 24, ink)
	if view.action == "end":
		_box(rect, Color(INK, 0.35), 22)

func _felt() -> void:
	_box(Rect2(60,146,1800,724), Color("0c4638"), 46, Color("508169"))
	for i in 12:
		_box(Rect2(68,154,1784,708).grow(-i * 7), Color("0d4c3b").lerp(Color("176349"), i / 11.0), 42)
	for n in range(1, 7):
		_seat_box(n)
	var phase: String = {0: "Pre-flop", 3: "Flop", 4: "Turn", 5: "River"}[view.community.size()]
	if view.action == "deal":
		phase = "Ready to deal"
	elif view.action == "end":
		phase = "Showdown" if view.result == "showdown" else "Won by fold"
		if view.payouts[0].awards.size() > 1:
			phase = "Split pot"
	_text(80, 483, 368, phase, 41)
	_text(80, 536, 368, "Blinds  %d / %d" % [view.small, view.big], 30, MUTED)
	_text(80, 588, 368, "%d here  ·  %d open" % [_present(), 6 - view.seats.size()], 28, MUTED)
	var total := int(view.pot)
	for payout in view.payouts:
		total += int(payout.amount)
	var headline := ("Paid  %d" if view.action == "end" else "Pot  %d") % total
	if view.winners.size() == 1 and not view.winners[0].hand.is_empty():
		headline = "%s   ·   %s" % [view.winners[0].hand, headline]
	_text(455, 408, 1010, headline, 37, GOLD)
	var ranked: bool = view.winners.any(func(win): return not win.best.is_empty())
	for i in 5:
		var card: String = view.community[i] if i < view.community.size() else ""
		var users: Array = view.winners.filter(func(win): return card in win.best)
		var rect := Rect2(466 + i * 202, 420, 180, 211)
		_card(rect, card, ranked, not users.is_empty())
		if view.winners.size() > 1:
			for j in users.size():
				var spot := Vector2(rect.position.x + 20 + j * 28, 611)
				draw_circle(spot, 16, INK, true, -1, true)
				draw_circle(spot, 14, Color(COLORS[int(users[j].seat) - 1]), true, -1, true)
				_text(spot.x - 14, spot.y + 7, 28, str(int(users[j].seat)), 20, INK)
	if view.action == "end":
		_button("payouts", Rect2(1490, 463, 345, 124), "View payouts", INK, 33)
	elif view.action == "deal":
		_text(1470, 490, 380, "Starting stack", 29, MUTED)
		_text(1470, 560, 380, str(int(view.start)), 53)
	else:
		for i in 4:
			var cx := 1530 + (i % 2) * 177
			var cy := 475 + floori(i / 2.0) * 100
			_chip(Vector2(cx, cy), i, 37)
			_text(cx + 44, cy + 10, 106, "×%d" % view.potMix[i], 30, CREAM, HORIZONTAL_ALIGNMENT_LEFT)

func _present() -> int:
	return view.seats.filter(func(seat): return seat.present).size()

func _turn(seat: Dictionary) -> String:
	return "Seat %d’s turn" % seat.number if seat.name.is_empty() else "%s’s turn" % seat.name

func _list(x: float, y: float, width: float, items: Array, size: int) -> void:
	if items.size() < 4:
		_text(x, y, width, "   ·   ".join(items), size, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		return
	_text(x, y - 21, width, "   ·   ".join(items.slice(0, 3)), 28, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(x, y + 16, width, "   ·   ".join(items.slice(3)), 28, CREAM, HORIZONTAL_ALIGNMENT_LEFT)

func _turn_frame() -> void:
	var actor := _seat(int(view.actor))
	var caption := _turn(actor)
	if not actor.name.is_empty():
		caption += "   ·   Seat %d" % actor.number
	var color := Color(COLORS[int(actor.number) - 1])
	for side in 4:
		var length := 1920 if side % 2 == 0 else 1080
		var center: Vector2 = [Vector2(960, 1080), Vector2(0, 540), Vector2(960, 0), Vector2(1920, 540)][side]
		_place(center, side * PI / 2)
		draw_rect(Rect2(-length / 2.0, -FRAME, length, FRAME), color)
		_text(-length / 2.0 + FRAME, -13, length - 2 * FRAME, caption, 40, INK)
	_place()

func _win_text(win: Dictionary) -> String:
	var who: String = "Seat %d" % win.seat if win.name.is_empty() else win.name
	if view.winners.size() < 3:
		return who + (" wins %d" if win.main else " wins side pot %d") % win.amount
	return who + (" +%d" if win.main else " side +%d") % win.amount

func _win_width(win: Dictionary, size: int) -> float:
	var badge := 0.0 if win.name.is_empty() else size * 1.5
	return badge + ThemeDB.fallback_font.get_string_size(_win_text(win), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _win_cell(rect: Rect2, win: Dictionary, size: int) -> void:
	var color := Color(COLORS[int(win.seat) - 1])
	var width := _win_width(win, size)
	var x := rect.get_center().x - width / 2
	var y := rect.get_center().y
	_box(rect, color, 18)
	if not win.name.is_empty():
		draw_circle(Vector2(x + size * 0.6, y), size * 0.6, INK, true, -1, true)
		_text(x, y + size * 0.28, size * 1.2, str(int(win.seat)), int(size * 0.8), color)
		x += size * 1.5
	_text(x, y + size * 0.36, width, _win_text(win), size, INK, HORIZONTAL_ALIGNMENT_LEFT)

func _result() -> void:
	var count: int = view.winners.size()
	var rows := mini(count, 2)
	var columns := ceili(count / 2.0)
	draw_rect(Rect2(0, 0, 1920, 1080), Color(COLORS[int(view.winners[0].seat) - 1]) if count == 1 else CREAM)
	for side in 4:
		var area: Vector2 = RESULT_SIDES[side][1]
		var cell := Vector2((area.x - 10 * (columns - 1)) / columns, (area.y - 10 * (rows - 1)) / rows)
		var size := int(minf(cell.y * 0.6, 84))
		while size > 12 and view.winners.any(func(win): return _win_width(win, size) > cell.x - 24):
			size -= 1
		_place(RESULT_SIDES[side][0], side * PI / 2)
		for i in count:
			var spot := Vector2(-area.x / 2 + (i % columns) * (cell.x + 10), -area.y + floori(i / float(columns)) * (cell.y + 10))
			_win_cell(Rect2(spot, cell), view.winners[i], size)
	_place()
	var hint := "Winning cards are shown. Other cards stay private."
	if view.seats.any(func(seat): return seat.canShow):
		hint = "Winning cards are shown. Tap another live seat to ask for theirs."
	_text(165, 1067, 1000, hint, 27, INK)
	_text(1021, 38, 835, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, INK)
	_button("end", Rect2(1195, 884, 575, 134), ACTIONS.end, INK, 47)
	base = RESULT_FELT
	_place()
	_felt()
	base = Transform2D.IDENTITY
	_place()

func _actions() -> void:
	if view.action == "betting":
		var actor := _seat(int(view.actor))
		var price: String = "To call  %d" % view.call if view.call else "Free to check"
		if not actor.name.is_empty():
			price = "Seat %d   ·   %s" % [view.actor, price]
		_text(74, 943, 430, _turn(actor), 51, Color(COLORS[int(view.actor)-1]), HORIZONTAL_ALIGNMENT_LEFT)
		_text(74, 1000, 430, price, 34, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		var choices: Array = view.choices.duplicate()
		var calling_all_in: bool = view.call == actor.stack
		if calling_all_in:
			choices.erase("allin")
		var width: float = (1320.0 - 20 * (choices.size() - 1)) / choices.size()
		for i in choices.size():
			var choice: String = choices[i]
			var caption := choice.capitalize()
			if choice == "call":
				caption = ("Call all-in  %d" if calling_all_in else "Call  %d") % view.call
			elif choice == "allin":
				caption = "All-in"
			var fill := RED if choice == "fold" else GOLD if choice in ["check","call"] else INK
			_button(choice, Rect2(526 + (width + 20) * i, 884, width, 134), caption, fill, 41)
		return
	var ready: bool = view.action != "deal" or view.dealCount >= 2
	var title := "Betting complete"
	var hint := "Advance when everyone is ready."
	if view.action == "deal":
		title = "%d ready to play" % view.dealCount
		hint = "Tap any empty stack to refill or stay out." if ready else "Need two present seats with chips."
	_text(74, 943, 1085, title, 46, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(74, 1005, 1085, hint, 30, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_button(view.action if ready else "", Rect2(1195, 884, 651, 134), ACTIONS[view.action] if ready else "Waiting for players", GOLD if ready else DIM, 47)

func _sizing() -> void:
	_box(Rect2(125, 150, 1670, 868), INK, 40, GOLD)
	var actor := _seat(int(view.actor))
	var title := "Raise to" if modal == "raise" else "Bet"
	var added := amount - int(actor.street)
	var legal: bool = amount >= view.minTo and amount <= view.maxTo
	_text(200, 240, 825, "%s   ·   %s" % [_who(int(view.actor)), title], 43, GOLD)
	_text(200, 360, 825, str(amount), 92, CREAM if legal else Color("ffb5a4"))
	_text(200, 420, 825, "Minimum %d   ·   Maximum %d" % [view.minTo, view.maxTo], 31, MUTED)
	var hint := "Already in %d   ·   Add %d now   ·   %d left" % [actor.street, added, int(actor.stack) - added] if legal else "Enter a total within the limits"
	_text(200, 480, 825, hint, 35)
	for i in 4:
		var cx := 310 + i * 200
		var increase: int = CHIPS[i]
		if amount + increase <= view.maxTo:
			targets["plus:%d" % increase] = Rect2(cx - 79, 520, 158, 176)
		_chip(Vector2(cx, 593), i, 63)
		_text(cx - 80, 696, 160, "+%d" % increase if amount + increase <= view.maxTo else "—", 32, MUTED)
	_button("min", Rect2(230, 740, 366, 93), "Minimum")
	_button("max", Rect2(625, 740, 366, 93), "Maximum")
	_keypad(1090, 235, 200, 132)
	_button("cancel", Rect2(225, 875, 463, 109), "Cancel")
	var label := "All-in to %d" % amount if amount == view.maxTo else "%s %d" % [title, amount]
	_button("commit" if legal else "", Rect2(718, 875, 1000, 109), label, GOLD if legal else DIM, 41)

func _dialog() -> void:
	_box(Rect2(365, 295, 1190, 505), INK, 36, GOLD)
	var title := "Close this table?"
	var note := "Forget all seats, stacks and cards and issue a new code."
	var submit := "confirm"
	var caption := "Close table"
	if modal == "cash":
		title = "%s is out of chips" % _who(selected_seat)
		note = "Refill to the original stack or keep this seat for later."
		submit = "refill"
		caption = "Refill %d" % view.start
		if not _seat(selected_seat).sittingOut:
			_button("sitout", Rect2(785, 603, 350, 116), "Stay out")
	elif modal == "remove":
		var seat := _seat(selected_seat)
		title = "Remove %s?" % _who(selected_seat)
		note = "Their seat opens and their %d chips leave the game." % seat.stack
		if view.action == "setup":
			note = "Their seat opens for someone else."
		elif seat.playing and not seat.folded and view.action != "end":
			note = "They fold now. %d already bet stays in the pot; their other %d leave the game." % [seat.total, seat.stack]
		_text(400, 563, 1120, "Their phone stops working here. Scanning again joins as a new player.", 28, MUTED)
		submit = "eject"
		caption = "Remove"
	elif modal == "allin":
		var actor := _seat(int(view.actor))
		title = "%s  ·  All-in?" % _who(int(view.actor))
		note = "Add all %d remaining chips for a total of %d this street." % [actor.stack, amount]
		submit = "commit"
		caption = "All-in"
	_text(400, 428, 1120, title, 54)
	_text(400, 522, 1120, note, 32, MUTED)
	_button("cancel", Rect2(415, 603, 350, 116), "Cancel")
	_button(submit, Rect2(1155, 603, 350, 116), caption, RED if modal == "remove" else GOLD)

func _payouts() -> void:
	_box(Rect2(180, 154, 1560, 879), INK, 36, GOLD)
	_text(240, 252, 1440, "Payouts", 56)
	for i in view.payouts.size():
		var pot: Dictionary = view.payouts[i]
		var label := "Main pot" if i == 0 else "Side pot %d" % i
		var winners := []
		for award in pot.awards:
			winners.append("%s +%d" % [_titled(int(award.seat), _win(int(award.seat)).name), award.amount])
		_text(250, 340 + 77 * i, 390, "%s  ·  %d" % [label, pot.amount], 33, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		_list(660, 340 + 77 * i, 1040, winners, 32)
	var refunds := PackedStringArray()
	for seat in view.seats:
		if seat.refund:
			refunds.append("%s: %d returned" % [_who(int(seat.number)), seat.refund])
	_text(235, 822, 1450, "   ·   ".join(refunds), 29, MUTED)
	_button("cancel", Rect2(710, 878, 500, 106), "Done", GOLD)

func _join() -> void:
	targets["join"] = JOIN
	_box(POPUP, INK, 36, GOLD)
	_text(210, 221, 560, "Scan to join", 48)
	if code:
		draw_texture(code, Vector2(234, 252))
	_text(210, 820, 560, "%d here  ·  %d seats left" % [_present(), 6 - view.seats.size()], 35, GOLD)
	_text(210, 868, 560, "Use the same Wi-Fi. Rescan to recover your seat.", 24, MUTED)
	_text(820, 221, 880, "Players", 48)
	for n in range(1, 7):
		var y := 252 + 104 * (n - 1)
		var seat := _seat(n)
		_box(Rect2(820, y, 880, 94), Color("0c342b"), 20, DIM)
		if seat.is_empty():
			_text(850, y + 59, 600, "Seat %d  ·  Open" % n, 32, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			continue
		_text(850, y + 60, 430, _who(n), 36, Color(COLORS[n - 1]), HORIZONTAL_ALIGNMENT_LEFT)
		_text(1300, y + 60, 200, "Here" if seat.present else "Away", 30, MUTED)
		_button("remove:%d" % n, Rect2(1520, y + 6, 168, 82), "Remove", INK, 30)
	_button("done", Rect2(722, 896, 476, 102), "Done", GOLD)

func _draw() -> void:
	targets.clear()
	draw_rect(Rect2(0,0,1920,1080), BASE)
	var ended: bool = view.get("action") == "end"
	if ended:
		_result()
	else:
		_text(76, 117, 360, "Texas Hold’em", 51, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		_text(446, 110, 560, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, GOLD)
	_button("exit", EXIT, "Exit")
	if view.is_empty():
		_text(0, 500, 1920, failure, 48)
		_text(0, 590, 1920, "Automatic exit after 30 seconds", 33, MUTED)
		return
	_button("join", JOIN, "Hide" if joining else "Join · Players")
	_button("close", CLOSE, "Close table")
	if view.action == "setup":
		_setup()
	elif not ended:
		_felt()
		_actions()
	var covered := joining or not modal.is_empty()
	if covered:
		targets.clear()
		targets["exit"] = EXIT
		draw_rect(Rect2(150, 170, 1620, 910) if ended else Rect2(0, 144, 1920, 936), Color("021711eb"))
		if not joining:
			draw_rect(Rect2(1011, 50, 660, 94) if ended else Rect2(1011, 0, 660, 144), Color("021711b0"))
	if view.action == "betting":
		_turn_frame()
	if not covered:
		return
	if joining:
		_join()
	else:
		match modal:
			"bet", "raise": _sizing()
			"payouts": _payouts()
			_: _dialog()

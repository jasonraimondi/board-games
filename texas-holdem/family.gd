extends Node2D

const Motion := preload("res://motion.gd")
const Sound := preload("res://sound.gd")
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
# Board OS draws its settings button here. The SDK cannot move, hide or locate it.
const KEPT := Rect2(1824, 16, 80, 80)
const EXIT := Rect2(1636, 58, 164, 82)
const SOUND := Rect2(1010, 58, 82, 82)
const JOIN := Rect2(1106, 58, 214, 82)
const POPUP := Rect2(180, 148, 1560, 872)
const CLOSE := Rect2(1334, 58, 288, 82)
const CLOSE_LOW := Rect2(1000, 930, 480, 112)
const FRAME := 52
const POT := Vector2(1618, 525)
const RESULT_FELT := Transform2D(Vector2(0.9, 0), Vector2(0, 0.9), Vector2(96, 50))
const RESULT_SIDES := [[Vector2(665, 1036), Vector2(1000, 180)], [Vector2(12, 620), Vector2(880, 126)],
	[Vector2(520, 8), Vector2(960, 144)], [Vector2(1908, 620), Vector2(880, 126)]]
const STANDINGS := [[Vector2(960, 912), Vector2(1220, 372)], [Vector2(16, 604), Vector2(904, 316)],
	[Vector2(960, 156), Vector2(1220, 372)], [Vector2(1904, 604), Vector2(904, 316)]]
const ACTIONS := {"deal": "Deal", "flop": "Reveal flop", "turn": "Reveal turn", "river": "Reveal river", "end": "End hand"}
const CASUAL := [1000, 5, 10]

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
var settings := CASUAL.duplicate()
var field := 0
var replace_digits := true
var amount := 0
var selected_seat := 0
var base := Transform2D.IDENTITY
var motion := Motion.new()
var sound := Sound.new()
var overlay := Node2D.new()
var pen: CanvasItem = self
var resumed := false
var menu_offered := false
var menu_open := false
var touch_from := 0

func _ready() -> void:
	add_child(sound)
	add_child(overlay)
	overlay.draw.connect(_draw_motion)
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

func _offer_menu() -> void:
	# The SDK drops a context that is set before Board's services are bound, soon after initialize().
	if menu_offered or not Board.session.are_services_ready():
		return
	menu_offered = true
	Board.pause.set_context({"game_name": "Texas Hold’em", "offer_save_option": false})

func _follow_menu() -> void:
	if not plugin or bool(plugin.menuOpen()) == menu_open:
		return
	menu_open = not menu_open
	if menu_open:
		_settle()
		sound.hush()
		active.clear()
	else:
		resumed = true
		touch_from = Time.get_ticks_msec() + 450

func _read_code() -> void:
	var pixels: PackedByteArray = plugin.familyQr()
	code = ImageTexture.create_from_image(Image.create_from_data(512, 512, false, Image.FORMAT_L8, pixels))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_settle()
		sound.hush()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		resumed = true

func _settle() -> void:
	motion.finish()
	queue_redraw()
	overlay.queue_redraw()

func _process(delta: float) -> void:
	_offer_menu()
	_follow_menu()
	if menu_open:
		return
	if motion.running():
		if motion.advance(delta):
			queue_redraw()
		overlay.queue_redraw()
		for cue in motion.due:
			sound.play(cue)
	if plugin and Time.get_ticks_msec() >= next_refresh:
		_refresh()

func _refresh() -> void:
	next_refresh = Time.get_ticks_msec() + 200
	var snapshot: String = plugin.familyBoard()
	var known := {} if resumed else view
	resumed = false
	if snapshot == previous:
		return
	var incoming: Dictionary = JSON.parse_string(snapshot)
	if not view.is_empty() and incoming.revision != view.revision and modal != "payouts":
		modal = ""
	if incoming.revision != view.get("revision"):
		if incoming.action != "setup":
			block_until = maxi(block_until, Time.get_ticks_msec() + 450)
		motion.play(known, incoming)
		overlay.queue_redraw()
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
		settings = CASUAL.duplicate()
		field = 0
		replace_digits = true
	_refresh()

func _contacts(contacts: Array) -> void:
	if menu_open:
		return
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
	if released and current.size() == 1 and press.x >= 0 and Time.get_ticks_msec() >= touch_from:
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
	if KEPT.grow(8).has_point(point):
		return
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
	if key == "sound":
		sound.toggle()
		return
	_settle()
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
			_send("setup:" + ":".join(settings.map(str)))
		"casual", "night":
			settings = settings.slice(0, 3) + ([15] if key == "night" else [])
			field = 0
			replace_digits = true
		"cash", "choose":
			selected_seat = value
			modal = "cash"
		"halt":
			modal = "stop"
		"sitout", "refill", "out":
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
	pen.draw_style_box(style, rect)

func _text(x: float, y: float, width: float, message: String, size: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var font := ThemeDB.fallback_font
	while size > 17 and font.get_string_size(message, align, -1, size).x > width:
		size -= 1
	pen.draw_string(font, Vector2(x, y), message, align, width, size, color)

func _place(pos := Vector2.ZERO, angle := 0.0, zoom := 1.0) -> void:
	pen.draw_set_transform_matrix(base * Transform2D(angle, Vector2.ONE * zoom, 0, pos))

func _button(key: String, rect: Rect2, caption: String, fill := INK, size := 34) -> void:
	if not key.is_empty():
		targets[key] = base * rect
	_box(rect, fill, 20, MUTED if fill == INK else Color.TRANSPARENT)
	var color := INK if fill == GOLD else CREAM
	_text(rect.position.x + 14, rect.get_center().y + size * 0.34, rect.size.x - 28, caption, size, color)

func _chip(pos: Vector2, index: int, radius: int) -> void:
	var color := Color(PAINT[index])
	var edge := INK if index == 0 else CREAM
	pen.draw_circle(pos + Vector2(0, 4), radius, Color("02161390"))
	pen.draw_circle(pos, radius, color)
	pen.draw_arc(pos, radius - 1, 0, TAU, 60, CREAM, 2, true)
	for i in 8:
		var angle := i * TAU / 8
		pen.draw_arc(pos, radius * .86, angle - .13, angle + .13, 5, edge, radius * .19, true)
	pen.draw_arc(pos, radius * .68, 0, TAU, 48, edge, 1.4, true)
	_text(pos.x - radius * .65, pos.y + radius * .2, radius * 1.3, str(CHIPS[index]), int(radius * .66), edge)

func _mix(x: float, y: float, counts: Array, gap: float, radius: int, color := CREAM) -> void:
	for i in 4:
		_chip(Vector2(x + i * gap, y), i, radius)
		_text(x + i * gap + radius + 5, y + 9, maxf(gap - 2 * radius - 10, 70 if i == 3 else 0), "×%d" % counts[i], 26, color, HORIZONTAL_ALIGNMENT_LEFT)

func _pip(pos: Vector2, suit: String, r: float, color: Color) -> void:
	_place(pos, 0, r)
	if suit == "D":
		pen.draw_colored_polygon(PackedVector2Array([Vector2(0,-1), Vector2(.77,0), Vector2(0,1), Vector2(-.77,0)]), color)
	elif suit == "C":
		for offset in [Vector2(0,-.48), Vector2(-.45,.15), Vector2(.45,.15)]:
			pen.draw_circle(offset, .49, color)
	else:
		var direction := 1 if suit == "H" else -1
		for x in [-.4,.4]:
			pen.draw_circle(Vector2(x, -.32 * direction), .52, color)
		pen.draw_colored_polygon(PackedVector2Array([Vector2(-.84,-.05 * direction), Vector2(.84,-.05 * direction), Vector2(0,direction)]), color)
	if suit in ["S", "C"]:
		pen.draw_colored_polygon(PackedVector2Array([Vector2(0,0), Vector2(.32,1), Vector2(-.32,1)]), color)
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

func _back(rect: Rect2) -> void:
	_box(Rect2(rect.position + Vector2(0, 5), rect.size), Color("041f1a80"), 15)
	_box(rect, CREAM, 15)
	_box(rect.grow(-rect.size.x * .07), RED, 10, GOLD)
	_pip(rect.get_center(), "D", rect.size.x * .2, GOLD)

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

func _mode(key: String, x: int, caption: String, chosen: bool) -> void:
	_button(key, Rect2(x, 274, 453, 92), caption, GOLD if chosen else INK, 38)

func _setup() -> void:
	_box(Rect2(48, 152, 1824, 875), Color("104334"), 40, DIM)
	_text(108, 235, 440, "Table setup", 56, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(500, 231, 534, "Play chips only   ·   No real money", 30, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var evening := settings.size() == 4
	_mode("night", 108, "Game night", evening)
	_mode("casual", 581, "Casual table", not evening)
	var columns := settings.size() - 1
	var width := (926.0 - 20 * (columns - 1)) / columns
	for i in settings.size():
		var rect := Rect2(108 + (width + 20) * (i - 1), 646, width, 140) if i > 0 else Rect2(108, 390, 926, 134)
		targets["field:%d" % i] = rect
		_box(rect, INK, 18, GOLD if field == i else DIM)
		var caption: String = ["Starting stack per player", "Small blind", "Big blind", "Minutes per level"][i]
		_text(rect.position.x + 24, rect.position.y + 46, rect.size.x - 48, caption, 30, GOLD if field == i else MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		_text(rect.position.x + 24, rect.position.y + 109, rect.size.x - 48, str(settings[i]), 54, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_mix(155, 585, Array(plugin.familyMix(int(settings[0]))), 227, 42)
	var valid := int(settings[0]) <= 1000000 and int(settings[1]) > 0 and int(settings[1]) < int(settings[2]) and int(settings[2]) <= int(settings[0])
	var notes := ["Blinds stay the same. Refill as often as you like.", "Settings lock until you close the table."]
	if evening:
		notes = ["Blinds go up on a timer. One refill each, then you are out.", "The last player with chips wins. Everyone gets a place."]
	if not valid:
		notes = ["Use 1 ≤ small blind < big blind ≤ stack ≤ 1,000,000."]
	elif evening and (int(settings[3]) < 1 or int(settings[3]) > 120):
		valid = false
		notes = ["Use 1 to 120 minutes per level."]
	for i in notes.size():
		_text(108, 862 + 50 * i, 926, notes[i], 31, MUTED if valid else Color("ffb5a4"), HORIZONTAL_ALIGNMENT_LEFT)
	_text(1110, 246, 688, "Tap a field, then enter its total", 34)
	_keypad(1110, 292, 220, 107)
	_button("start" if valid else "", Rect2(1110, 825, 688, 135), "Start game night" if evening else "Start table", GOLD if valid else DIM, 46)

func _night() -> Dictionary:
	return view.get("night", {})

func _placing(number: int) -> Dictionary:
	for entry in _night().get("places", []):
		if entry.seat == number:
			return entry
	return {}

func _ordinal(place: int) -> String:
	return {1: "1st", 2: "2nd", 3: "3rd"}.get(place, "%dth" % place)

func _out_text(entry: Dictionary) -> String:
	return "Out" if not entry.place else "Out  ·  %s%s" % ["tied " if entry.tied else "", _ordinal(int(entry.place))]

func _vacant(n: int) -> String:
	var entry := _placing(n)
	if not entry.is_empty():
		return "%s  ·  %s" % [_titled(n, entry.name), _out_text(entry)]
	return "Seat %d  ·  %s" % [n, "Empty" if _night().get("started") else "Open"]

func _win(number: int) -> Dictionary:
	for win in view.winners:
		if win.seat == number:
			return win
	return {}

func _hole_rect(n: int, i: int) -> Rect2:
	return Rect2(_seat_rect(n).position + Vector2(368 + i * (101 if _win(n).is_empty() else 105), 38), Vector2(94, 132))

func _hole_card(n: int, i: int) -> void:
	var card: String = _seat(n).shown[i]
	var best: Array = _win(n).get("best", [])
	_card(_hole_rect(n, i), card, not best.is_empty(), card in best, INK)

func _hole(n: int) -> void:
	if not _flying("show", n):
		_hole_card(n, 0)
		_hole_card(n, 1)

func _seat_box(n: int) -> void:
	var rect := _seat_rect(n)
	var x := rect.position.x
	var y := rect.position.y
	var seat := _seat(n)
	if seat.is_empty():
		_box(rect, Color("0c342b80"), 24, Color("518070"))
		_text(x + 20, y + 115, rect.size.x - 40, _vacant(n), 32, MUTED)
		return
	var place := _placing(n)
	var out: bool = place.get("out", false)
	var asked: bool = view.action == "deal" and _night().get("asking", []).has(float(n))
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
	elif out:
		label = ""
	elif asked:
		label = "Tap: refill or go out"
		targets["cash:%d" % n] = rect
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
		_hole(n)
		return
	var standing := _out_text(place) if out else "Stack  %d" % seat.stack
	_text(x + 22, y + 113, 325 if shown else 280, standing, 38, ink, HORIZONTAL_ALIGNMENT_LEFT)
	if shown:
		_text(x + 22, y + 175, 240, "Shown", 29, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		_hole(n)
		return
	var bet := "Bet  %d" % seat.street
	if view.action == "deal" or (out and not seat.playing):
		bet = ""
	elif view.action == "end":
		bet = "In pot  %d" % seat.total
	_text(x + 310, y + 112, 248, bet, 32, INK if acting else GOLD if seat.street and view.action != "end" else MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	if not out:
		_mix(x + 48, y + 166, seat.mix, 111, 24, ink)
	if view.action == "end" or out:
		_box(rect, Color(INK, 0.35), 22)

func _shared_rect(i: int) -> Rect2:
	return Rect2(466 + i * 202, 420, 180, 211)

func _shared_card(i: int) -> void:
	var card: String = view.community[i]
	var ranked: bool = view.winners.any(func(win): return not win.best.is_empty())
	var users: Array = view.winners.filter(func(win): return card in win.best)
	var rect := _shared_rect(i)
	_card(rect, card, ranked, not users.is_empty())
	if view.winners.size() > 1:
		for j in users.size():
			var spot := Vector2(rect.position.x + 20 + j * 28, 611)
			pen.draw_circle(spot, 16, INK, true, -1, true)
			pen.draw_circle(spot, 14, Color(COLORS[int(users[j].seat) - 1]), true, -1, true)
			_text(spot.x - 14, spot.y + 7, 28, str(int(users[j].seat)), 20, INK)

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
	var evening := _night()
	var raised: bool = evening.get("raised", false)
	_text(80, 536, 368, ("New blinds  %d / %d" if raised else "Blinds  %d / %d") % [view.small, view.big], 34 if evening else 30, GOLD if raised else CREAM if evening else MUTED)
	if evening:
		_text(80, 588, 368, _coming(evening), 28, MUTED if evening.wait or evening.next.is_empty() else GOLD)
	else:
		_text(80, 588, 368, "%d here  ·  %d open" % [_present(), 6 - view.seats.size()], 28, MUTED)
	var total := int(view.pot)
	for payout in view.payouts:
		total += int(payout.amount)
	var headline := ("Paid  %d" if view.action == "end" else "Pot  %d") % total
	if view.winners.size() == 1 and not view.winners[0].hand.is_empty():
		headline = "%s   ·   %s" % [view.winners[0].hand, headline]
	_text(455, 408, 1010, headline, 37, GOLD)
	for i in 5:
		if i >= view.community.size() or _flying("card", i):
			_card(_shared_rect(i), "")
		else:
			_shared_card(i)
	if view.action == "end":
		_button("payouts", Rect2(1490, 463, 345, 124), "View payouts", INK, 33)
	elif view.action == "deal" and evening.get("started"):
		_button("halt", Rect2(1490, 463, 345, 124), "Stop game night", INK, 33)
	elif view.action == "deal":
		_text(1470, 490, 380, "Starting stack", 29, MUTED)
		_text(1470, 560, 380, str(int(view.start)), 53)
	else:
		for i in 4:
			var cx := 1530 + (i % 2) * 177
			var cy := 475 + floori(i / 2.0) * 100
			_chip(Vector2(cx, cy), i, 37)
			_text(cx + 44, cy + 10, 106, "×%d" % view.potMix[i], 30, CREAM, HORIZONTAL_ALIGNMENT_LEFT)

func _coming(evening: Dictionary) -> String:
	if evening.next.is_empty():
		return "Highest blinds"
	var blinds := "%d / %d" % evening.next
	return "%s in %d min" % [blinds, evening.wait] if evening.wait else "Next hand  %s" % blinds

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

func _turn_frame(shown := 1.0) -> void:
	var actor := _seat(int(view.actor))
	var caption := _turn(actor)
	if not actor.name.is_empty():
		caption += "   ·   Seat %d" % actor.number
	var color := Color(COLORS[int(actor.number) - 1])
	for side in 4:
		var length := 1920 if side % 2 == 0 else 1080
		var center: Vector2 = [Vector2(960, 1080), Vector2(0, 540), Vector2(960, 0), Vector2(1920, 540)][side]
		_place(center + Vector2.DOWN.rotated(side * PI / 2) * FRAME * (1 - shown), side * PI / 2)
		pen.draw_rect(Rect2(-length / 2.0, -FRAME, length, FRAME), color)
		_text(-length / 2.0 + 120, -13, length - 240, caption, 40, INK)
	_place()
	_clear_kept()

func _clear_kept() -> void:
	pen.draw_rect(KEPT.grow(16), BASE)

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
	if _flying("hold"):
		_text(1010, 38, 790, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, GOLD)
		_result_felt(motion.held)
		return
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
	_text(1010, 38, 790, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, INK)
	_result_felt(view)

func _result_felt(shown: Dictionary) -> void:
	var truth := view
	_button("end", Rect2(1195, 884, 575, 134), "Final ranking" if _night().get("over") else ACTIONS.end, INK, 47)
	base = RESULT_FELT
	_place()
	view = shown
	_felt()
	view = truth
	base = Transform2D.IDENTITY
	_place()

func _headline() -> String:
	var first: Array = _night().places.filter(func(entry): return entry.place == 1)
	if first.size() > 1:
		return "Game night  ·  Shared first place"
	return "%s wins the night" % ("Seat %d" % first[0].seat if first[0].name.is_empty() else first[0].name)

func _standing(rect: Rect2, entry: Dictionary, stopped: bool, size: int) -> void:
	var color := Color(COLORS[int(entry.seat) - 1])
	_box(rect, color, 16)
	var y := rect.get_center().y
	var x := rect.position.x + 16
	_text(x, y + size * .36, size * 2, _ordinal(int(entry.place)), size, INK, HORIZONTAL_ALIGNMENT_LEFT)
	x += size * 2 + 8
	pen.draw_circle(Vector2(x + size * .6, y), size * .6, INK, true, -1, true)
	_text(x, y + size * .28, size * 1.2, str(int(entry.seat)), int(size * .8), color)
	x += size * 1.4
	var chips := size * 2.7 if stopped and not entry.out else 0.0
	var who: String = "Seat %d" % entry.seat if entry.name.is_empty() else entry.name
	_text(x, y + size * .36, rect.end.x - x - chips - 14, who, size, INK, HORIZONTAL_ALIGNMENT_LEFT)
	if chips:
		_text(rect.end.x - chips - 8, y + size * .36, chips - 6, str(int(entry.chips)), size, INK, HORIZONTAL_ALIGNMENT_RIGHT)

func _final() -> void:
	var places: Array = _night().places
	var stopped: bool = places.filter(func(entry): return not entry.out).size() > 1
	draw_rect(Rect2(0, 0, 1920, 1080), BASE)
	for side in 4:
		var area: Vector2 = STANDINGS[side][1]
		_place(STANDINGS[side][0], side * PI / 2)
		_box(Rect2(-area.x / 2, -area.y, area.x, area.y), Color("104334"), 28, GOLD)
		_text(-area.x / 2 + 20, -area.y + area.y * .19, area.x - 40, _headline(), int(area.y * .15), GOLD)
		var cell := Vector2((area.x - 52) / 2, (area.y * .74 - 36) / 3)
		for i in places.size():
			var spot := Vector2(-area.x / 2 + 20 + floori(i / 3.0) * (cell.x + 12), -area.y * .74 + (i % 3) * (cell.y + 10))
			_standing(Rect2(spot, cell), places[i], stopped, int(cell.y * .56))
	_place()
	_button("again", Rect2(440, 930, 520, 112), "New game night", GOLD, 40)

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
	var evening := _night()
	if evening and view.action == "deal":
		ready = view.dealCount >= 2
		if not evening.asking.is_empty():
			var n := int(evening.asking[0])
			_text(74, 943, 1085, "%s has no chips" % _who(n), 46, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
			_text(74, 1005, 1085, "One refill, or go out. Anyone at Board can choose for them.", 30, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			_button("choose:%d" % n, Rect2(1195, 884, 651, 134), "Refill or go out", GOLD, 47)
			return
		title = "%d still in" % view.dealCount if evening.started else "%d players" % view.dealCount
		hint = "The blinds clock waits between hands." if evening.started else "Everyone seated plays. Nobody can join after the first deal."
		if not ready:
			hint = "Need two seated players."
	elif view.action == "deal":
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
		if _night():
			note = "One refill for the night. Going out ends their night."
			_button("out", Rect2(785, 603, 350, 116), "Go out")
		elif not _seat(selected_seat).sittingOut:
			_button("sitout", Rect2(785, 603, 350, 116), "Stay out")
	elif modal == "remove":
		var seat := _seat(selected_seat)
		title = "Remove %s?" % _who(selected_seat)
		note = "Their seat opens and their %d chips leave the game." % seat.stack
		if view.action == "setup":
			note = "Their seat opens for someone else."
		elif seat.playing and not seat.folded and view.action != "end":
			note = "They fold now. %d already bet stays in the pot; their other %d leave the game." % [seat.total, seat.stack]
		var after := "Their phone stops working here. Scanning again joins as a new player."
		if _night().get("started"):
			after = "They leave this game night and cannot join it again."
			if _placing(selected_seat).get("place"):
				note = "They keep their place in the ranking."
		_text(400, 563, 1120, after, 28, MUTED)
		submit = "eject"
		caption = "Remove"
	elif modal == "stop":
		title = "Stop the game night now?"
		note = "Players are ranked by the chips they have. Players already out keep their places."
		submit = "stop"
		caption = "Stop now"
	elif modal == "allin":
		var actor := _seat(int(view.actor))
		title = "%s  ·  All-in?" % _who(int(view.actor))
		note = "Add all %d remaining chips for a total of %d this street." % [actor.stack, amount]
		submit = "commit"
		caption = "All-in"
	_text(400, 428, 1120, title, 54)
	_text(400, 522, 1120, note, 32, MUTED)
	_button("cancel", Rect2(415, 603, 350, 116), "Cancel")
	_button(submit, Rect2(1155, 603, 350, 116), caption, RED if modal in ["remove", "stop"] else GOLD)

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
	var seats := "Game night has started  ·  No new players" if _night().get("started") else "%d here  ·  %d seats left" % [_present(), 6 - view.seats.size()]
	_text(210, 820, 560, seats, 35, GOLD)
	_text(210, 868, 560, "Use the same Wi-Fi. Rescan to recover your seat.", 24, MUTED)
	_text(820, 221, 880, "Players", 48)
	for n in range(1, 7):
		var y := 252 + 104 * (n - 1)
		var seat := _seat(n)
		_box(Rect2(820, y, 880, 94), Color("0c342b"), 20, DIM)
		if seat.is_empty():
			_text(850, y + 59, 820, _vacant(n), 32, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			continue
		_text(850, y + 60, 430, _who(n), 36, Color(COLORS[n - 1]), HORIZONTAL_ALIGNMENT_LEFT)
		_text(1300, y + 60, 200, "Here" if seat.present else "Away", 30, MUTED)
		_button("remove:%d" % n, Rect2(1520, y + 6, 168, 82), "Remove", INK, 30)
	_button("done", Rect2(722, 896, 476, 102), "Done", GOLD)

func _speaker() -> void:
	var middle := SOUND.get_center()
	draw_colored_polygon(PackedVector2Array([middle + Vector2(-26, -8), middle + Vector2(-15, -8), middle + Vector2(-1, -21),
		middle + Vector2(-1, 21), middle + Vector2(-15, 8), middle + Vector2(-26, 8)]), CREAM)
	if sound.on:
		for reach in [12, 22]:
			draw_arc(middle + Vector2(2, 0), reach, -.8, .8, 24, CREAM, 4, true)
	else:
		draw_line(middle + Vector2(9, -9), middle + Vector2(27, 9), CREAM, 4, true)
		draw_line(middle + Vector2(9, 9), middle + Vector2(27, -9), CREAM, 4, true)

func _covered() -> bool:
	return joining or not modal.is_empty()

func _flying(kind: String, spot := 0) -> bool:
	return not _covered() and motion.pending(kind, spot)

func _draw_motion() -> void:
	if not motion.running() or _covered():
		return
	var truth := view
	pen = overlay
	for event in motion.events:
		var p: float = motion.progress(event)
		if motion.clock < event.at or p >= 1:
			continue
		base = RESULT_FELT if truth.action == "end" else Transform2D.IDENTITY
		view = motion.held if motion.pending("hold") else truth
		_place()
		_draw_event(event, p)
	base = Transform2D.IDENTITY
	view = truth
	pen = self

func _draw_event(event: Dictionary, p: float) -> void:
	var n: int = event.spot
	match event.kind:
		"deal":
			var way := ease(p, .4)
			var goal := _seat_rect(n).get_center() + Vector2(38 if event.second else -38, 0)
			base = Transform2D((1 - way) * -.6, Vector2.ONE * minf(1, (1 - p) * 5), 0, _dealer().lerp(goal, way))
			_place()
			_back(Rect2(-32, -45, 64, 90))
		"card":
			_turning(_shared_rect(n), p, _dealer(), _shared_card.bind(n))
		"show":
			for i in 2:
				var rect := _hole_rect(n, i)
				_turning(rect, p, rect.get_center(), _hole_card.bind(n, i))
		"bet":
			_stack(_seat_rect(n).get_center(), POT, p, event.amount)
		"refund":
			_stack(POT, _seat_rect(n).get_center(), p, event.amount)
		"award":
			_stack(POT, _seat_rect(n).position + Vector2(240, 104), p, event.amount)
		"act":
			_ring(n, p)
			_turn_frame(ease(p, .3))
		"win":
			_ring(n, fmod(p * 2, 1))
		"out":
			_ring(n, p)
		"champion":
			pen.draw_rect(Rect2(6, 6, 1908, 1068), Color(GOLD, 1 - p), false, 12)
		"level":
			_banner(minf(1, minf(p * 10, (1 - p) * 5)))

func _banner(shown: float) -> void:
	for side in [0, 2]:
		_place(Vector2(960, 525), side * PI / 2, shown)
		_box(Rect2(-420, 6, 840, 96), GOLD, 24)
		_text(-400, 72, 800, "New blinds   %d / %d" % [view.small, view.big], 52, INK)
	_place()

func _dealer() -> Vector2:
	var seat := _seat_rect(int(view.button))
	return Vector2(seat.get_center().x, seat.end.y if view.button <= 3 else seat.position.y)

func _turning(rect: Rect2, p: float, from: Vector2, face: Callable) -> void:
	var way := ease(minf(p / .55, 1), .4)
	var flip := maxf(0, (p - .55) / .45)
	var middle := rect.get_center()
	var zoom := 1.0 if from == middle else lerpf(.4, 1, way)
	var home := base
	base = home * Transform2D(0, Vector2(maxf(.02, absf(cos(flip * PI))) * zoom, zoom), 0, from.lerp(middle, way)) * Transform2D(0, -middle)
	_place()
	if flip > .5:
		face.call()
	else:
		_back(rect)
	base = home
	_place()

func _stack(from: Vector2, to: Vector2, p: float, amount: int) -> void:
	_place(from.lerp(to, ease(p, -1.8)), 0, minf(1, minf(p * 8, (1 - p) * 6)))
	var left := amount
	var height := 0
	for i in [3, 2, 1, 0]:
		while left >= CHIPS[i] and height < 5:
			_chip(Vector2(0, -9 * height), i, 34)
			left -= CHIPS[i]
			height += 1
	_box(Rect2(-62, 40, 124, 42), INK, 21, GOLD)
	_text(-56, 71, 112, str(amount), 29, GOLD)
	_place()

func _ring(n: int, p: float) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_corner_radius_all(32)
	style.set_border_width_all(6)
	style.border_color = Color(CREAM, 1 - p)
	pen.draw_style_box(style, _seat_rect(n).grow(6 + 12 * p))

func _draw() -> void:
	targets.clear()
	draw_rect(Rect2(0,0,1920,1080), BASE)
	var ended: bool = view.get("action") == "end"
	var over: bool = view.get("action") == "over"
	if over:
		_final()
	if ended:
		_result()
	else:
		_text(76, 117, 360, "Texas Hold’em", 51, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		_text(446, 110, 550, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, GOLD)
	_button("exit", EXIT, "Exit")
	if view.is_empty():
		_text(0, 500, 1920, failure, 48)
		_text(0, 590, 1920, "Automatic exit after 30 seconds", 33, MUTED)
		return
	_button("sound", SOUND, "")
	_speaker()
	_button("join", JOIN, "Hide" if joining else "Join · Players")
	_button("close", CLOSE_LOW if over else CLOSE, "Close table")
	if view.action == "setup":
		_setup()
	elif not ended and not over:
		_felt()
		_actions()
	var covered := _covered()
	if covered:
		targets.clear()
		targets["exit"] = EXIT
		draw_rect(Rect2(150, 170, 1620, 910) if ended else Rect2(0, 144, 1920, 936), Color("021711eb"))
		if not joining:
			draw_rect(Rect2(1002, 50, 627, 94) if ended else Rect2(1002, 0, 627, 144), Color("021711b0"))
	if view.action == "betting":
		if not _flying("act", int(view.actor)):
			_turn_frame()
		elif motion.events[-1].from:
			draw_rect(Rect2(0, 0, 1920, 1080).grow(-FRAME / 2.0), Color(COLORS[motion.events[-1].from - 1]), false, FRAME)
			_clear_kept()
	if not covered:
		return
	if joining:
		_join()
	else:
		match modal:
			"bet", "raise": _sizing()
			"payouts": _payouts()
			_: _dialog()

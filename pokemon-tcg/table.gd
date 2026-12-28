extends Node2D

const Motion := preload("res://motion.gd")
const Sound := preload("res://sound.gd")
const GOLD := Color("e8b339")
const CREAM := Color("fffbed")
const INK := Color("16324f")
const MUTED := Color("a9c1d8")
const DIM := Color("33506d")
const BASE := Color("0c1c2d")
const COLORS := ["ffd890", "9fd9ff"]
# Board OS draws its settings button over x 1824-1904, y 16-96. The SDK cannot move, hide or locate it.
const EXIT := Rect2(1636, 58, 164, 82)
const SOUND := Rect2(1010, 58, 82, 82)
const JOIN := Rect2(1106, 58, 214, 82)
const CLOSE := Rect2(1334, 58, 288, 82)
const POPUP := Rect2(180, 148, 1560, 872)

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
var base := Transform2D.IDENTITY
var motion := Motion.new()
var sound := Sound.new()
var resumed := false

func _ready() -> void:
	add_child(sound)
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
	if not Engine.has_singleton("PokemonTable"):
		failure = "Phone server unavailable"
		return
	plugin = Engine.get_singleton("PokemonTable")
	if not plugin.openTable(FileAccess.get_file_as_string("res://phone/hand.html"),
			FileAccess.get_file_as_string("res://cards.json"), FileAccess.get_file_as_string("res://decks.json")):
		failure = "Cannot host table. Check Wi-Fi and restart."
		plugin = null
		return
	_read_code()
	_refresh()

func _exit_if_failed() -> void:
	if view.is_empty():
		Board.application.quit()

func _pause(result: BoardPauseResult) -> void:
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		Board.application.quit()

func _read_code() -> void:
	var pixels: PackedByteArray = plugin.tableQr()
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

func _process(delta: float) -> void:
	if motion.running():
		if motion.advance(delta):
			queue_redraw()
		for cue in motion.due:
			sound.play(cue)
	if plugin and Time.get_ticks_msec() >= next_refresh:
		_refresh()

func _refresh() -> void:
	next_refresh = Time.get_ticks_msec() + 200
	var snapshot: String = plugin.tableBoard()
	var known := {} if resumed else view
	resumed = false
	if snapshot == previous:
		return
	var incoming: Dictionary = JSON.parse_string(snapshot)
	if incoming.step != view.get("step") or (incoming.table == null) != (view.get("table") == null):
		if incoming.table:
			block_until = maxi(block_until, Time.get_ticks_msec() + 450)
		motion.play(known, incoming)
	previous = snapshot
	view = incoming
	targets.clear()
	queue_redraw()

func _send(command: String) -> void:
	block_until = Time.get_ticks_msec() + 450
	modal = ""
	if plugin.tableAct(command) and command == "close":
		joining = true
		_read_code()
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

func _who(player: int) -> String:
	var given: String = view.players[player].name
	return "Player %d" % (player + 1) if given.is_empty() else given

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

func _activate(key: String) -> void:
	_settle()
	match key:
		"sound":
			sound.toggle()
		"join":
			joining = not joining
			block_until = Time.get_ticks_msec() + 260
		"close":
			modal = key
			block_until = Time.get_ticks_msec() + 450
		"cancel":
			modal = ""
			block_until = Time.get_ticks_msec() + 260
		"confirm":
			_send("close")
		"start":
			joining = false
			_send(key)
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
	_text(rect.position.x + 14, rect.get_center().y + size * 0.34, rect.size.x - 28, caption, size, INK if fill == GOLD else CREAM)

func _join() -> void:
	_box(POPUP, INK, 36, GOLD)
	_text(210, 221, 560, "Scan to join", 48)
	draw_texture(code, Vector2(234, 252))
	_text(210, 820, 560, "Two phones, one for each side", 35, GOLD)
	_text(210, 868, 560, "Use the same Wi-Fi. Rescan to recover your seat.", 24, MUTED)
	for player in 2:
		var y := 252 + 230 * player
		var entry: Dictionary = view.players[player]
		_box(Rect2(820, y, 880, 200), BASE, 20, DIM)
		_text(850, y + 80, 560, _who(player), 48, Color(COLORS[player]), HORIZONTAL_ALIGNMENT_LEFT)
		_text(850, y + 150, 560, "%s side  ·  %s" % ["Far" if player else "Near", entry.deck], 34, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		_text(1430, y + 112, 240, "Open" if not entry.joined else "Here" if entry.present else "Phone away", 34, MUTED)
	if view.table == null:
		var ready: bool = view.players.all(func(entry): return entry.joined)
		_button("swap-sides", Rect2(820, 730, 430, 100), "Swap sides")
		_button("swap-decks", Rect2(1270, 730, 430, 100), "Swap decks")
		_button("start" if ready else "", Rect2(820, 860, 880, 120), "Start", GOLD if ready else DIM, 48)

func _confirm() -> void:
	_box(Rect2(560, 380, 800, 340), INK, 36, GOLD)
	_text(600, 480, 720, "Close this table?", 48)
	_text(600, 540, 720, "Both phones lose their seats.", 32, MUTED)
	_button("cancel", Rect2(600, 590, 350, 100), "Cancel")
	_button("confirm", Rect2(970, 590, 350, 100), "Close table", GOLD)

func _speaker() -> void:
	var color := CREAM if sound.on else MUTED
	var c := SOUND.get_center()
	draw_colored_polygon(PackedVector2Array([c + Vector2(-24, -9), c + Vector2(-12, -9), c + Vector2(4, -23),
		c + Vector2(4, 23), c + Vector2(-12, 9), c + Vector2(-24, 9)]), color)
	if sound.on:
		draw_arc(c + Vector2(4, 0), 14, -PI / 3, PI / 3, 20, color, 4, true)
	else:
		draw_line(c + Vector2(-26, 26), c + Vector2(26, -26), color, 5, true)

func _draw() -> void:
	targets.clear()
	draw_rect(Rect2(0, 0, 1920, 1080), BASE)
	_text(76, 117, 360, "Pokémon TCG", 51, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(446, 110, 550, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, GOLD)
	_button("exit", EXIT, "Exit")
	if view.is_empty():
		_text(0, 500, 1920, failure, 48)
		_text(0, 590, 1920, "Automatic exit after 30 seconds", 33, MUTED)
		return
	if not modal.is_empty():
		_confirm()
		return
	_button("sound", SOUND, "")
	_speaker()
	_button("join", JOIN, "Hide" if joining else "Players")
	_button("close", CLOSE, "Close table")
	if joining:
		_join()
	elif view.table:
		_text(0, 580, 1920, "%s against %s" % [_who(0), _who(1)], 60)

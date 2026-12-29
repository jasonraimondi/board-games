extends RefCounted

const SCREEN := Rect2(0, 0, 1920, 1080)
const SYSTEM_BUTTON := Rect2(1824, 16, 80, 80)
const OPTION := {"from": null, "card": null, "pokemon": null, "energy": [], "number": null, "effect": true, "loses": false, "power": null, "giver": null}

var moment := "lobby"
var swapped := false
var change := func(_board: Dictionary) -> void: pass
var sent := []
var menu := false
var decks := [{"name": "Overgrowth", "energy": ["Grass", "Water"]}, {"name": "Zap!", "energy": ["Lightning", "Psychic"]},
	{"name": "Brushfire", "energy": ["Grass", "Fire"]}, {"name": "Blackout", "energy": ["Water", "Fighting"]},
	{"name": "Haymaker", "energy": ["Lightning", "Fighting"]}, {"name": "Rain Dance", "energy": ["Water"]},
	{"name": "Better Machamp", "energy": ["Fighting"]},
	{"name": "Dazed and Confused", "energy": ["Grass", "Psychic"]},
	{"name": "Damage Swap", "energy": ["Fighting"]}, {"name": "Buzzapdos", "energy": ["Lightning"]}]

func tableBoard() -> String:
	var board: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/samples/%s.json" % moment)).board
	change.call(board)
	for ask in board.asks:
		for option in ask.options:
			option.merge(OPTION)
	if swapped:
		_swap(board)
	return JSON.stringify(board)

func _swap(board: Dictionary) -> void:
	board.players.reverse()
	for entry in board.asks + board.events + [board.aim]:
		if entry:
			entry.player = 1 - entry.player
	if board.table:
		board.table.sides.reverse()
		if board.table.player != null:
			board.table.player = 1 - board.table.player
		if board.table.result:
			board.table.result.winner = 1 - board.table.result.winner

func happen(state: Dictionary, happenings: Array) -> void:
	state.step += 1
	for happening in happenings:
		var event := {"n": state.events.back().n + 1 if state.events else 1, "kind": happening[0], "player": happening[1], "pokemon": null, "card": null,
			"amount": null, "coins": [], "text": ""}
		if happening.size() > 2:
			event.merge(happening[2], true)
		state.events.append(event)

func menuOpen() -> bool:
	return menu

func tableQr() -> PackedByteArray:
	var pixels := PackedByteArray()
	pixels.resize(512 * 512)
	return pixels

func tableAct(command: String) -> bool:
	sent.append(command)
	return true

func cardImage(number: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes("res://card-images/assets/cards/%s.jpg" % number)

func deckList() -> String:
	return JSON.stringify(decks)

func cardFaces() -> String:
	return FileAccess.get_file_as_string("res://tests/samples/cards.json")

class System extends RefCounted:
	signal on_contacts(contacts: Array)
	signal pause_result_received(action: String, button: String, tracks: Array)

	var bound := false
	var contexts := []
	var quits := 0

	func initialize(_app_id: String) -> void:
		pass

	func are_services_ready() -> bool:
		return bound

	func set_pause_context(context: String) -> void:
		if bound:
			contexts.append(JSON.parse_string(context))

	func activate_touch(_model: String, _position: float, _rotation: float, _persistence: int, _fast: bool) -> bool:
		return true

	func subscribe_touch() -> void:
		pass

	func terminate_application() -> void:
		quits += 1

class Recorder extends "res://table.gd":
	var problems := []
	var words := []
	var upright := [[], []]
	var cards := []
	# The visible height of each text in the panel with the name, in the order drawn.
	var name_lines := []

	func _say(message: String) -> void:
		words.append(message)
		upright[0 if base.y.y > 0 else 1].append(message)

	func _draw() -> void:
		words.clear()
		upright = [[], []]
		cards.clear()
		name_lines.clear()
		super()

	func _area(rect: Rect2, what: String) -> void:
		var drawn := base * rect
		if drawn.intersects(SYSTEM_BUTTON):
			problems.append("Drawn under the Board OS button: " + what)
		if not SCREEN.encloses(drawn):
			problems.append("Drawn off the screen: " + what)

	func _box(rect: Rect2, color: Color, radius := 22, border := Color.TRANSPARENT) -> void:
		_area(rect, "box %s" % rect)
		super(rect, color, radius, border)

	func _glow(rect: Rect2) -> void:
		_area(rect.grow(9), "glow %s" % rect)
		super(rect)

	func _text(x: float, y: float, width: float, message: String, size: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		_say(message)
		var fitted := _fit(message, width, size)
		if fitted < 24:
			problems.append("Small text: " + message)
		var extent := ThemeDB.fallback_font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted)
		if extent.x > width + 1:
			problems.append("Clipped text: " + message)
		if width < 1900:
			_area(Rect2(x, y - fitted, width, fitted * 1.25), message)
		_note_line(x, y, message, fitted)
		super(x, y, width, message, size, color, align)

	func _note_line(x: float, y: float, message: String, size: int) -> void:
		if NAME.has_point(Vector2(x, y)) and message:
			name_lines.append([message, y - .74 * size, y + .22 * size, base.y.y > 0])

	func _paragraph(x: float, y: float, width: float, message: String, size: int, lines: int, color := CREAM) -> void:
		_say(message)
		var font := ThemeDB.fallback_font
		var height := font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, width, size).y
		if size < 24 or height > font.get_height(size) * lines + 1:
			problems.append("Small or clipped text: " + message)
		_area(Rect2(x, y - size, width, height), message)
		_note_line(x, y, message, size)
		super(x, y, width, message, size, lines, color)

	func _energy(type: String, center: Vector2, radius: float) -> void:
		_area(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), "energy " + type)
		super(type, center, radius)

	func _symbol(kind: String, center: Vector2, radius: float, color: Color) -> void:
		_area(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), "symbol " + kind)
		super(kind, center, radius, color)

	func _coin(center: Vector2, heads: bool, radius: float, width := 1.0) -> void:
		_area(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), "coin")
		super(center, heads, radius, width)

	func _picture(rect: Rect2, card: Variant) -> void:
		cards.append(card)
		_area(rect, "card %s" % card)
		super(rect, card)

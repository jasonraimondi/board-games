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
# Board OS draws its settings button here. The SDK cannot move, hide or locate it.
const KEPT := Rect2(1824, 16, 80, 80)
const EXIT := Rect2(1636, 58, 164, 82)
const POPUP := Rect2(180, 148, 1560, 872)
const GLOW := Color("8dff6a")
const RED := Color("c62f2f")
const SHADE := Color("08131f")
const SMALLEST := 24
const NEAR := Transform2D(Vector2(1, 0), Vector2(0, 1), Vector2(0, 540))
const FAR := Transform2D(Vector2(-1, 0), Vector2(0, -1), Vector2(1920, 540))
const AROUND := Transform2D(Vector2(-1, 0), Vector2(0, -1), Vector2(1920, 1080))
const HOLD := 450
const COMPUTER := "Computer"
# How long a person can look at one step of the computer, after its motion, before the next.
const COMPUTER_PAUSE := 900
# Areas of one half: x from the player's left, y from the center line to the player's edge.
const NAME := Rect2(40, 36, 508, 248)
const DETAILS := Rect2(560, 36, 278, 308)
const ACTIVE := Rect2(850, 36, 220, 307)
const ACTIONS := Rect2(1082, 36, 418, 308)
const ATTACKS := [Rect2(1082, 36, 418, 84), Rect2(1082, 140, 418, 84)]
const RETREAT := Rect2(1082, 260, 199, 84)
const END := Rect2(1301, 260, 199, 84)
# With a Pokémon Power between Retreat and End turn.
const THREE := [Rect2(1082, 260, 130, 84), Rect2(1226, 260, 130, 84), Rect2(1370, 260, 130, 84)]
const NEWS := Rect2(1528, 36, 364, 308)
const PRIZE := Rect2(128, 296, 80, 112)
const BENCH := Rect2(406, 356, 212, 172)
const DECK := Rect2(1540, 356, 123, 172)
const DISCARD := Rect2(1675, 356, 123, 172)
const MUTE := Rect2(1816, 354, 88, 72)
const MENU := Rect2(1816, 434, 88, 94)
const HAND := Vector2(150, 240)
const RESULT := Rect2(1082, 36, 810, 308)
const MARKS := {"Poisoned": Color("7a3d9c"), "Confused": Color("a8580f"), "Paralyzed": Color("8a7400"), "Protected": Color("2c6f78"),
	"Asleep": Color("3f5fa8"), "Defender": Color("4f6b33"), "Barrier": Color("2c6f78"), "Harden": Color("6e5a44"), "Sand-attack": Color("8a6a1e"),
	"Destiny Bond": Color("5b2d6e"), "Rain Dance": Color("1f63a8"), "Rain Dance off": Color("4a5560"),
	"Strikes Back": Color("9c3b2a"), "Strikes Back off": Color("4a5560"),
	"Weak": Color("7a4a1a"), "Resists": Color("2c5f4a"), "Damage Swap": Color("7b3f98"), "Damage Swap off": Color("4a5560"),
	"Buzzap": Color("8a6d00"), "Buzzap off": Color("4a5560")}
const SHORT := {"Sand-attack": "Sand", "Destiny Bond": "Bond", "Rain Dance": "Rain", "Rain Dance off": "Rain off", "Strikes Back": "Strikes", "Strikes Back off": "Str. off", "Damage Swap": "Swap",
	"Damage Swap off": "Swap off", "Buzzap": "Buzz", "Buzzap off": "No Buzz"}
# What a player can do with a Pokémon Power, for its line under the headline.
const USES := {"Rain Dance": "any number of Water", "Damage Swap": "move damage freely",
	"Buzzap": "Electrode becomes 2 Energy"}
const LASTS := {"Barrier": "%s is behind a Barrier", "Harden": "%s hardened", "Sand-attack": "%s has sand in its eyes",
	"Destiny Bond": "%s made a Destiny Bond"}
const ENERGY := {"Grass": Color("2f8f3a"), "Fire": Color("d6452a"), "Water": Color("2878c8"), "Lightning": Color("f2c81e"),
	"Psychic": Color("8a4fb0"), "Fighting": Color("8a5230"), "Colorless": Color("e9e4d4")}
const PROMPTS := {
	"Mulligan": ["Look at your phone", "%s has no Basic Pokémon. See the hand, then tap Seen."],
	"Bonus": ["Extra cards", "Choose 0, 1 or 2 on your phone."],
	"Active": ["Choose your Active", "Use your phone. Nobody sees it until both are ready."],
	"Bench": ["Choose your Bench", "Use your phone. Pick up to five Basic Pokémon."],
	"Prize": ["Take a Prize", "Tap a glowing Prize, or use your phone."],
	"Replace": ["Choose a new Active", "Tap a glowing Pokémon on your Bench, or use your phone."],
	"Lure": ["Lure", "Tap a glowing Pokémon on %s's Bench, or use your phone."],
	"Trade": ["Energy Retrieval", "Choose the card to trade on your phone."],
	"Retrieve": ["Energy Retrieval", "Choose up to two Energy on your phone."],
	"Lass": ["Look at your phone", "It shows %s's hand. Tap Seen when you are done."],
	"Discard": ["Pay two cards", "Choose two cards to discard on your phone."],
	"Search": ["Computer Search", "Choose any card from your deck on your phone."],
	"Offer": ["Pokémon Trader", "Choose a Pokémon from your hand on your phone."],
	"Fetch": ["Pokémon Trader", "Choose a Pokémon from your deck on your phone."],
	"Return": ["Maintenance", "Choose two cards for your deck on your phone."],
	"Target": ["Super Energy Removal", "Tap a glowing Pokémon on %s's side, or use your phone."],
}
const NOTICES := {"OtherVersion": "The game was updated, so the saved match cannot go on.", "Damaged": "The saved match could not be opened.",
	"Unsaved": "Saving failed. The table keeps trying."}
const HEADLINES := {"Mulligan": "Look at your phone", "Bonus": "Choose extra cards", "Active": "Choose your Active", "Bench": "Choose your Bench",
	"Prize": "Take a Prize", "Replace": "Choose a new Active", "Lure": "Choose for Lure", "Energy": "Choose an Energy",
	"Trade": "Choose a card to trade", "Retrieve": "Take back Energy", "Lass": "Look at your phone",
	"Discard": "Discard two cards", "Search": "Search your deck", "Target": "Choose a Pokémon", "Strip": "Remove up to 2 Energy",
	"Find": "Take back a Trainer", "Offer": "Choose a Pokémon to trade", "Fetch": "Search your deck",
	"Weakness": "Choose a Weakness", "Resistance": "Choose a Resistance", "Return": "Put back two cards", "Buzzap": "Choose the Energy type"}
const WAITS := {"Mulligan": "%s is looking at your hand.", "Bonus": "%s chooses extra cards.", "Active": "%s chooses an Active Pokémon.",
	"Bench": "%s chooses Pokémon for the Bench.", "Prize": "%s takes a Prize.", "Replace": "%s chooses a new Active.",
	"Lure": "%s chooses from your Bench.", "Energy": "%s chooses an Energy.", "Trade": "%s chooses a card to trade.",
	"Retrieve": "%s takes back Energy.", "Lass": "%s is looking at your hand.",
	"Discard": "%s discards two cards.", "Search": "%s searches the deck.", "Target": "%s chooses one of your Pokémon.",
	"Strip": "%s chooses Energy to remove.", "Find": "%s takes back a Trainer.", "Offer": "%s chooses a Pokémon to trade.",
	"Fetch": "%s searches the deck.", "Weakness": "%s chooses a new Weakness.", "Resistance": "%s chooses a new Resistance.",
	"Return": "%s puts two cards into the deck.", "Buzzap": "%s chooses the type of the Energy."}

var plugin: Object
# What the table draws. While motion runs it is behind `latest`.
var view: Dictionary = {}
var latest: Dictionary = {}
var code: ImageTexture
var failure := "Board SDK unavailable"
var active := {}
var next_refresh := 0
var previous := ""
var targets := {}
var block_until := 0
var modal := ""
var facing := 0
var retreating := false
var payment: Variant
# The Pokémon Power that a player uses on the table, and the Pokémon chosen for it so far.
var power := ""
var giver: Variant
var taker: Variant
var faces := {}
var calm_since := 0
var pictures := {}
var base := Transform2D.IDENTITY
var motion := Motion.new()
var sound := Sound.new()
var light := Node2D.new()
var resumed := false
var menu_offered := false
var menu_open := false

func _ready() -> void:
	add_child(sound)
	add_child(light)
	light.draw.connect(_shine)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_host()

func _host() -> void:
	faces = JSON.parse_string(plugin.cardFaces())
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
	Board.pause.set_context({"game_name": "Pokémon TCG", "offer_save_option": false})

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
		calm_since = Time.get_ticks_msec()
		_hold()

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
	_show_view()

func _show_view() -> void:
	view = latest
	if motion.running():
		view = latest.merged({"table": motion.table, "events": motion.past, "asks": [], "aim": null}, true)
	targets.clear()
	queue_redraw()
	light.queue_redraw()

func _process(delta: float) -> void:
	_offer_menu()
	_follow_menu()
	if menu_open:
		return
	light.queue_redraw()
	if motion.running():
		_advance(delta)
	if plugin and Time.get_ticks_msec() >= next_refresh:
		_refresh()
		_let_computer_move()

func _advance(delta: float) -> void:
	motion.advance(delta, faces)
	for cue in motion.due:
		sound.play(cue)
	if motion.running():
		_show_view()
	else:
		_settle()
		if modal.is_empty():
			_hold()

func _refresh() -> void:
	next_refresh = Time.get_ticks_msec() + 200
	var snapshot: String = plugin.tableBoard()
	var known := {} if resumed else latest
	resumed = false
	if snapshot == previous:
		return
	var incoming: Dictionary = JSON.parse_string(snapshot)
	if incoming.step != latest.get("step") or (incoming.table == null) != (latest.get("table") == null):
		block_until = maxi(block_until, Time.get_ticks_msec() + HOLD)
		if incoming.table == null:
			modal = ""
		motion.play(known, incoming, faces)
		calm_since = Time.get_ticks_msec()
	if incoming.step != latest.get("step") or incoming.aim or incoming.table == null:
		_stay()
	previous = snapshot
	latest = incoming
	_show_view()

func _is_computer(player: int) -> bool:
	return view.players[player].name == COMPUTER

func _let_computer_move() -> void:
	if motion.running() or latest.asks.is_empty():
		calm_since = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - calm_since >= COMPUTER_PAUSE and latest.asks.any(func(ask): return _is_computer(int(ask.player))):
		plugin.tableAct("think")

func _send(command: String) -> void:
	block_until = Time.get_ticks_msec() + HOLD
	modal = ""
	_stay()
	if plugin.tableAct(command) and command == "close":
		_read_code()
	_refresh()

func _stay() -> void:
	retreating = false
	payment = null
	_use("")

func _use(name: String, from: Variant = null, to: Variant = null) -> void:
	power = name
	giver = from
	taker = to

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
	if released and current.size() == 1 and press.x >= 0:
		_tap(get_viewport().get_screen_transform().affine_inverse() * press)

func _who(player: int) -> String:
	var given: String = view.players[player].name
	return "Player %d" % (player + 1) if given.is_empty() else given

func _tap(point: Vector2) -> void:
	if Time.get_ticks_msec() < block_until or KEPT.grow(8).has_point(point):
		return
	for key in targets:
		if targets[key].has_point(point):
			_activate(key)
			queue_redraw()
			return
	if motion.running() and modal.is_empty():
		_settle()
		_hold()

func _activate(tapped: String) -> void:
	var key := tapped.trim_suffix("@far")
	if modal.is_empty():
		facing = int(key != tapped)
	match key.get_slice(" ", 0):
		"exit":
			Board.application.quit()
		"sound":
			sound.toggle()
		"menu", "players", "ask-close", "ask-end", "ask-release", "ask-lose":
			_open(key)
		"back":
			_open("")
		"retreat":
			retreating = true
			var costs := _costs()
			payment = costs[0] if costs.size() == 1 else null
			_hold()
		"pay":
			payment = _costs()[int(key.get_slice(" ", 1))]
			_hold()
		"stay":
			_stay()
			_hold()
		"power":
			_use(key.trim_prefix("power "))
			_hold()
		"give":
			_use(power, int(key.get_slice(" ", 1)))
			_hold()
		"take":
			_use(power, giver, int(key.get_slice(" ", 1)))
			_hold()
		"swap":
			var chosen := [power, giver, taker]
			_send("answer " + key.trim_prefix("swap "))
			_use.callv(chosen)
		"rematch":
			_send("rematch")
		_:
			_send(key)

func _open(name: String) -> void:
	modal = name
	_hold()

func _hold() -> void:
	block_until = Time.get_ticks_msec() + HOLD

func _box(rect: Rect2, color: Color, radius := 22, border := Color.TRANSPARENT) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if border.a > 0:
		style.set_border_width_all(2)
		style.border_color = border
	draw_style_box(style, rect)

func _fit(message: String, width: float, size: int) -> int:
	while size > SMALLEST and ThemeDB.fallback_font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	return size

func _text(x: float, y: float, width: float, message: String, size: int, color := CREAM, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), message, align, width, _fit(message, width, size), color)

func _paragraph(x: float, y: float, width: float, message: String, size: int, lines: int, color := CREAM) -> void:
	draw_multiline_string(ThemeDB.fallback_font, Vector2(x, y), message, HORIZONTAL_ALIGNMENT_LEFT, width, size, lines, color)

func _target(key: String, rect: Rect2) -> void:
	if not motion.running() or not modal.is_empty() or key.trim_suffix("@far") in ["menu", "sound"]:
		targets[key] = base * rect

func _button(key: String, rect: Rect2, caption: String, fill := INK, size := 34) -> void:
	if not key.is_empty():
		_target(key, rect)
	_box(rect, fill, 20, MUTED if fill == INK else Color.TRANSPARENT)
	_text(rect.position.x + 8, rect.get_center().y + size * 0.34, rect.size.x - 16, caption, size, INK if fill == GOLD else CREAM)

static func _shape(kind: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	match kind:
		"Grass":
			points = [Vector2(-.7, .7), Vector2(-.66, -.05), Vector2(-.2, -.55), Vector2(.7, -.7), Vector2(.55, .2), Vector2(.05, .66)]
		"Fire":
			points = [Vector2(.05, -.85), Vector2(.3, -.35), Vector2(.48, -.5), Vector2(.65, .15), Vector2(.45, .6), Vector2(.15, .8),
				Vector2(-.2, .8), Vector2(-.5, .55), Vector2(-.62, .1), Vector2(-.42, -.3), Vector2(-.22, -.1)]
		"Water":
			points.append(Vector2(0, -.85))
			for i in 17:
				points.append(Vector2(0, .25) + Vector2.from_angle(lerpf(-.5, PI + .5, i / 16.0)) * .54)
		"Colorless":
			for i in 10:
				points.append(Vector2.from_angle(-PI / 2 + i * PI / 5) * (.36 if i % 2 else .8))
		"Paralyzed", "Lightning":
			points = [Vector2(.2, -.85), Vector2(-.5, .15), Vector2(-.05, .15), Vector2(-.2, .85), Vector2(.5, -.2), Vector2(.05, -.2)]
		"Psychic":
			for i in 13:
				points.append(Vector2(lerpf(-.88, .88, i / 12.0), -.62 * sin(i * PI / 12)))
			for i in range(11, 0, -1):
				points.append(Vector2(lerpf(-.88, .88, i / 12.0), .62 * sin(i * PI / 12)))
		"Fighting":
			points = [Vector2(-.62, -.3), Vector2(-.5, -.52), Vector2(-.28, -.46), Vector2(-.18, -.62), Vector2(.06, -.54), Vector2(.18, -.64),
				Vector2(.4, -.5), Vector2(.64, -.4), Vector2(.68, .12), Vector2(.42, .42), Vector2(.42, .74), Vector2(-.3, .74), Vector2(-.34, .36),
				Vector2(-.64, .12)]
		"Protected":
			points = [Vector2(0, -.8), Vector2(.65, -.55), Vector2(.58, .25), Vector2(0, .85), Vector2(-.58, .25), Vector2(-.65, -.55)]
	return points

func _symbol(kind: String, center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(Transform2D(0, Vector2.ONE * radius, 0, center) * _shape(kind), color)

func _energy_name(kind: String) -> String:
	return kind if kind in ENERGY else "Double Colorless" if kind == "Colorless2" else "Electrode: 2 %s" % kind.trim_suffix("2")

# `kind` is an Energy type, with a 2 at the end if one card is worth two Energy.
func _energy(kind: String, center: Vector2, radius: float) -> void:
	var type := kind.trim_suffix("2")
	draw_circle(center, radius, CREAM, true, -1, true)
	draw_circle(center, radius - 2, ENERGY[type], true, -1, true)
	_symbol(type, center, radius - 3, INK if type in ["Colorless", "Lightning"] else CREAM)
	if type == "Psychic":
		draw_circle(center, radius * .24, ENERGY[type], true, -1, true)
	if kind != type and radius > 21:
		_box(Rect2(center.x - 21, center.y + 2, 42, 27), INK, 10, CREAM)
		_text(center.x - 20, center.y + 24, 40, "×2", 24)

func _picture(rect: Rect2, card: Variant) -> void:
	if card == null:
		_back(rect)
		return
	if not pictures.has(card):
		var picture := Image.new()
		var bytes: PackedByteArray = plugin.cardImage(card)
		if bytes.is_empty() or picture.load_jpg_from_buffer(bytes) != OK:
			pictures[card] = null
		else:
			picture.generate_mipmaps()
			pictures[card] = ImageTexture.create_from_image(picture)
	if pictures[card]:
		draw_texture_rect(pictures[card], rect, false)
	else:
		_box(rect, INK, 10, MUTED)
		_paragraph(rect.position.x + 10, rect.position.y + 40, rect.size.x - 20, _card_name(card), SMALLEST, 4)

func _back(rect: Rect2) -> void:
	_box(rect, Color("27568a"), 8, MUTED)
	_box(rect.grow(-rect.size.x * .09), INK, 6, GOLD)
	draw_arc(rect.get_center(), rect.size.x * .22, 0, TAU, 40, GOLD, rect.size.x * .05, true)

func _glow(rect: Rect2) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = GLOW
	style.set_border_width_all(7)
	style.set_corner_radius_all(12)
	draw_style_box(style, rect.grow(5))

func _card_name(card: String) -> String:
	# The fallback font has no male sign.
	return faces[card].name.replace("♂", "(male)")

func _ask(player: int) -> Variant:
	for ask in view.asks:
		if int(ask.player) == player:
			return ask
	return null

func _menu(player: int) -> Array:
	var ask: Variant = _ask(player)
	return ask.options if ask and ask.kind == "Menu" else []

func _retreats() -> Array:
	return _menu(int(view.table.player)).filter(func(option): return option.pokemon != null and option.power == null)

# While motion runs, nothing is offered, and the choice so far stays.
func _uses(player: int) -> Array:
	return _menu(player).filter(func(option): return option.giver != null and power in ["", option.power])

func _giver() -> Variant:
	if power == "Buzzap" and giver == null:
		var electrodes := _uses(int(view.table.player)).map(func(option): return option.giver)
		return electrodes[0] if electrodes and electrodes.count(electrodes[0]) == electrodes.size() else null
	return giver if motion.running() or _uses(int(view.table.player)).any(func(option): return option.giver == giver) else null

func _taker() -> Variant:
	return taker if motion.running() or _uses(int(view.table.player)).any(func(option): return option.giver == giver and option.pokemon == taker) else null

func _costs() -> Array:
	var costs := []
	for option in _retreats():
		if option.energy not in costs:
			costs.append(option.energy)
	return costs

func _answer(ask: Dictionary, option: Dictionary) -> String:
	return "answer %d %s" % [ask.id, option.key]

func _pokemon_command(id: int) -> String:
	if view.aim:
		var command := "target %d %d" % [view.aim.id, id]
		return command if view.aim.targets.any(func(target): return int(target) == id) else ""
	if retreating:
		for option in _retreats():
			if int(option.pokemon) == id and option.energy == payment:
				return _answer(_ask(int(view.table.player)), option)
		return ""
	if power:
		for option in _uses(int(view.table.player)):
			if _giver() == null and int(option.giver) == id:
				return "give %d" % id
			if power == "Buzzap" and option.giver == _giver() and int(option.pokemon) == id:
				return ("ask-lose " if option.loses else "") + _answer(_ask(int(view.table.player)), option)
			if option.giver == _giver() and int(option.pokemon) == id and _taker() != option.pokemon:
				return "take %d" % id
		return ""
	for ask in view.asks:
		if ask.kind in ["Lure", "Replace", "Target"]:
			for option in ask.options:
				if int(option.pokemon) == id:
					return _answer(ask, option)
	return ""

# The Pokémon chosen so far for a Pokémon Power.
func _choice(rect: Rect2, id: int) -> void:
	if power and not motion.running() and (id == _giver() or id == _taker()):
		_box(rect.grow(9), Color.TRANSPARENT, 14, CREAM)
		_box(rect.grow(12), Color.TRANSPARENT, 16, CREAM)

func _offer(rect: Rect2, command: String) -> void:
	if not command.is_empty():
		_glow(rect)
		_target(command, rect)

func _half(player: int) -> void:
	_place(FAR if player else NEAR)
	var side: Dictionary = view.table.sides[player]
	var over: bool = view.table.result != null
	var turn := _has_turn(player)
	var color := Color(COLORS[player])
	var changing := _playing("Turn")
	var flash := .5 * (1 - motion.progress(changing)) if turn and changing else 0.0
	draw_rect(Rect2(0, 0, 1920, 540), INK.lerp(color, .1 + flash) if _acts(player) else BASE)
	if _acts(player):
		draw_rect(Rect2(6, 6, 1908, 528), color.darkened(.22), false, 12)
	_name_area(player, side)
	_active(side)
	if over:
		_result(player)
	else:
		_news(player)
		_actions(player, side, turn)
	_prizes(player, side)
	for i in 5:
		var tile := Rect2(BENCH.position + Vector2(224 * i, 0), BENCH.size)
		if i < side.bench.size():
			_benched(tile, side.bench[i])
		else:
			_box(Rect2(tile.position, Vector2(123, 172)), Color(SHADE, .45), 10, DIM)
	_pile(DECK, "Deck", int(side.deck), null)
	_pile(DISCARD, "Discard", side.discard.size(), side.discard.back() if side.discard else null)
	var mark := "@far" if player else ""
	_button("menu" + mark, MENU, "Menu", INK, 26)
	_button("sound" + mark, MUTE, "")
	_speaker(MUTE.get_center())

func _speaker(center: Vector2) -> void:
	var color := CREAM if sound.on else MUTED
	draw_colored_polygon(Transform2D(0, center) * PackedVector2Array([Vector2(-24, -8), Vector2(-14, -8), Vector2(0, -20), Vector2(0, 20),
		Vector2(-14, 8), Vector2(-24, 8)]), color)
	if sound.on:
		for radius in [10, 20]:
			draw_arc(center + Vector2(4, 0), radius, -.9, .9, 16, color, 4, true)
	else:
		draw_line(center + Vector2(8, -9), center + Vector2(26, 9), RED.lightened(.3), 5, true)
		draw_line(center + Vector2(8, 9), center + Vector2(26, -9), RED.lightened(.3), 5, true)

func _has_turn(player: int) -> bool:
	return view.table.player != null and int(view.table.player) == player and view.table.result == null

func _acts(player: int) -> bool:
	return _has_turn(player) if motion.running() else _ask(player) != null

func _awaited(player: int) -> Variant:
	var ask: Variant = _ask(1 - player)
	return ask if ask and ask.kind != "Menu" and _ask(player) == null else null

# What the computer did last in this turn, for the person who plays against it.
func _computer_does() -> String:
	for i in range(view.events.size() - 1, -1, -1):
		var event: Dictionary = view.events[i]
		if event.kind == "Turn":
			break
		var line := _line(event)
		if event.kind == "Attach":
			line = "Attached %s to %s" % [_card_name(event.card), _pokemon_name(event.pokemon)]
		if not line.is_empty():
			return line
	return "Thinking…"

# The computer has no reader on its side, so its half speaks to the person across the table.
func _computer_area(player: int, side: Dictionary) -> void:
	var acts := _acts(player)
	var own := Color(COLORS[player])
	_box(NAME, own if acts else SHADE, 18)
	var headline := "Match over" if view.table.result else "Computer plays" if acts else "Waits for you"
	_opposite(NAME.get_center(), func():
		_text(-230, -80, 460, COMPUTER, 38, INK if acts else own, HORIZONTAL_ALIGNMENT_LEFT)
		_text(-230, 4, 460, headline, 66, INK if acts else own, HORIZONTAL_ALIGNMENT_LEFT)
		_text(-230, 100, 460, "%d in hand" % side.hand, 28, INK if acts else CREAM, HORIZONTAL_ALIGNMENT_LEFT))

func _name_area(player: int, side: Dictionary) -> void:
	if _is_computer(player):
		_computer_area(player, side)
		return
	var acts := _acts(player)
	var other := 1 - player
	var own := Color(COLORS[player])
	var color := INK if acts else CREAM
	var ask: Variant = _ask(player)
	var headline := "Your turn"
	var lead := own
	var detail := ""
	if view.table.result:
		headline = "Match over"
	elif ask and ask.kind != "Menu":
		headline = HEADLINES[ask.kind]
	elif _awaited(player):
		headline = "Wait for %s" % _who(other)
		lead = Color(COLORS[other])
	elif not _has_turn(player):
		headline = "%s's turn" % _who(other)
		lead = Color(COLORS[other])
	else:
		detail = "Energy this turn: %s" % ("used" if side.energyUsed else "not used yet")
	_box(NAME, own if acts else SHADE, 18)
	var x := NAME.position.x + 24
	var width := NAME.size.x - 48
	var chip := _turn_chip(player) if ask and ask.kind != "Menu" or _awaited(player) else ""
	var use := _power_line(side) if detail else ""
	_text(x, 72 if use else 80, width - (238 if chip else 0), _who(player), 38, INK if acts else own, HORIZONTAL_ALIGNMENT_LEFT)
	if chip:
		var whose: Variant = view.table.player
		_box(Rect2(306, 48, 226, 44), INK if acts else SHADE if whose == null else Color(COLORS[int(whose)]), 22, MUTED if whose == null else Color.TRANSPARENT)
		_text(314, 80, 210, chip, 26, INK if not acts and whose != null else CREAM if whose == null else Color(COLORS[int(whose)]))
	var size := 66
	var font := ThemeDB.fallback_font
	while size > 46 and font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 2
	var wraps := font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width
	_paragraph(x, 136 if use else 146 if wraps else 158, width, headline, size, 2, INK if acts else lead)
	if detail:
		_text(x, 182 if use else 208, width, detail, 28, color, HORIZONTAL_ALIGNMENT_LEFT)
		_text(x, 224, width, use, 28, color, HORIZONTAL_ALIGNMENT_LEFT)
	var away: bool = not view.players[player].present
	if view.get("notice") == "Unsaved":
		_text(x + 170, 266, width - 170, "Not saved, retrying", 28, RED if acts else GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(x, 266, 165, "Phone away" if away else "%d in hand" % side.hand, 28, RED if away and acts else GOLD if away else color, HORIZONTAL_ALIGNMENT_LEFT)

func _power_line(side: Dictionary) -> String:
	var owners: Array = ([side.active] + side.bench).filter(func(pokemon): return pokemon and pokemon.power in USES)
	if owners.is_empty():
		return ""
	var name: String = owners[0].power
	if not owners.any(func(pokemon): return pokemon.powerWorks):
		return "%s is off: %s" % [name, owners[0].condition]
	if name == "Damage Swap" and ([side.active] + side.bench).all(func(pokemon): return pokemon == null or not pokemon.damage):
		return "Damage Swap: no damage to move"
	if name == "Buzzap" and side.bench.is_empty():
		return "Buzzap: needs another Pokémon"
	return "%s: %s" % [name, USES[name]]

func _turn_chip(player: int) -> String:
	if view.table.player == null:
		return "Setup"
	return "Your turn" if _has_turn(player) else "%s's turn" % _who(1 - player)

func _shine() -> void:
	if view.is_empty() or view.table == null or not modal.is_empty():
		return
	var seconds := Time.get_ticks_msec() / 1000.0
	for player in 2:
		if not _acts(player):
			continue
		light.draw_set_transform_matrix(FAR if player else NEAR)
		var color := Color(COLORS[player])
		for start in [0.0, .5]:
			for i in 40:
				light.draw_circle(_along(start + seconds / 7 - i * .0014), 6, Color(CREAM, 1 - i / 40.0), true, -1, true)
		if motion.running():
			continue
		var breath := fposmod(seconds / 1.3, 1)
		var halo := StyleBoxFlat.new()
		halo.draw_center = false
		halo.border_color = Color(color, 1 - breath)
		halo.set_border_width_all(6)
		halo.set_corner_radius_all(24)
		light.draw_style_box(halo, NAME.grow(2 + 9 * breath))

# A point on the frame of one half, for 0 to 1 of the way around.
static func _along(part: float) -> Vector2:
	var way := fposmod(part, 1) * 4872
	if way < 1908:
		return Vector2(6 + way, 6)
	if way < 2436:
		return Vector2(1914, 6 + way - 1908)
	if way < 4344:
		return Vector2(1914 - (way - 2436), 534)
	return Vector2(6, 534 - (way - 4344))

func _active(side: Dictionary) -> void:
	if side.active == null:
		_box(ACTIVE, Color(SHADE, .45), 14, DIM)
		_text(ACTIVE.position.x + 10, 200, 200, "No Active", 32, MUTED)
		return
	_card(ACTIVE, side.active)
	_offer(ACTIVE, _pokemon_command(int(side.active.id)))
	_choice(ACTIVE, int(side.active.id))
	if side.active.card == null:
		return
	var pokemon: Dictionary = side.active
	var x := DETAILS.position.x
	_box(DETAILS, SHADE, 18)
	_text(x + 14, 116, 160, str(int(pokemon.left)), 92, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(x + 184, 78, 90, "HP left", 26, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_text(x + 184, 114, 90, "of %d" % pokemon.hp, 28, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	if pokemon.damage:
		_box(Rect2(x + 14, 134, 170, 40), RED, 12)
		_text(x + 18, 164, 162, "%d damage" % pokemon.damage, 28)
	if pokemon.plusPower:
		_box(Rect2(x + 192, 134, 74, 40), GOLD, 12)
		_text(x + 194, 164, 70, "+%d" % (10 * pokemon.plusPower), 28, INK)
	_energies(pokemon.energy, Vector2(x + 36, 204), Vector2(91, 0), 21, 30)
	var marks := _marks(pokemon)
	for i in marks.size():
		if marks.size() > 3:
			_small_mark(Rect2(x + 14 + 127 * (i % 2), 235 + 36 * floori(i / 2.0), 123, 33), marks[i])
		else:
			_mark(Rect2(x + 14, 235 + 36 * i, 250, 33), marks[i], int(pokemon.defenders))

func _marks(pokemon: Dictionary) -> Array:
	var marks := []
	if pokemon.condition:
		marks.append(pokemon.condition)
	if pokemon.poisoned:
		marks.append("Poisoned")
	if pokemon.shielded:
		marks.append("Protected")
	if pokemon.defenders:
		marks.append("Defender")
	if pokemon.power:
		marks.append(pokemon.power + ("" if pokemon.powerWorks else " off"))
	if pokemon.weakness:
		marks.append("Weak " + pokemon.weakness)
	if pokemon.resistance:
		marks.append("Resists " + pokemon.resistance)
	return marks + pokemon.effects

func _small_mark(rect: Rect2, mark: String) -> void:
	_box(rect, _mark_color(mark), 10)
	var type := mark.get_slice(" ", 1)
	if type in ENERGY:
		_text(rect.position.x + 6, rect.position.y + 25, rect.size.x - 38, mark.get_slice(" ", 0), 24)
		_energy(type, Vector2(rect.end.x - 18, rect.get_center().y), 13)
	else:
		_text(rect.position.x + 2, rect.position.y + 25, rect.size.x - 4, SHORT.get(mark, mark), 24)

func _mark_color(mark: String) -> Color:
	return MARKS.get(mark, MARKS.get(mark.get_slice(" ", 0), DIM))

func _mark(rect: Rect2, mark: String, defenders: int) -> void:
	_box(rect, _mark_color(mark), 10)
	var center := rect.position + Vector2(22, rect.size.y / 2)
	var letter: String = {"Confused": "?", "Asleep": "Z", "Sand-attack": "?", "Destiny Bond": "!"}.get(mark, "")
	if mark.get_slice(" ", 1) in ENERGY:
		_energy(mark.get_slice(" ", 1), center, 14)
	elif letter:
		_text(center.x - 14, center.y + 10, 28, letter, 30)
	else:
		_symbol({"Poisoned": "Water", "Rain Dance": "Water", "Rain Dance off": "Water", "Strikes Back": "Fighting", "Strikes Back off": "Fighting", "Damage Swap": "Psychic", "Damage Swap off": "Psychic", "Buzzap": "Lightning", "Buzzap off": "Lightning", "Paralyzed": "Paralyzed"}.get(mark, "Protected"), center, 15, CREAM)
	if mark == "Defender":
		mark = "Defender -%d" % (20 * defenders)
	_text(rect.position.x + 42, rect.position.y + 26, rect.size.x - 44, mark, 27, CREAM, HORIZONTAL_ALIGNMENT_LEFT)

func _damage(center: Vector2, amount: int, radius: float) -> void:
	draw_circle(center, radius + 3, CREAM, true, -1, true)
	draw_circle(center, radius, RED, true, -1, true)
	_text(center.x - radius, center.y + radius * .36, radius * 2, str(amount), int(radius))

func _energies(energy: Dictionary, first: Vector2, step: Vector2, radius: float, size: int) -> void:
	var center := first
	for type in energy:
		if type in ENERGY or type == "Colorless2":
			_energy(type, center, radius)
		else:
			_picture(Rect2(center - Vector2(1, 1.38) * radius, Vector2(2, 2.76) * radius), Motion.buzzer(faces))
			_energy(type.trim_suffix("2"), center + Vector2(.35, .7) * radius, .75 * radius)
		var count := str(int(energy[type]))
		if type.ends_with("2"):
			count = "×2" if count == "1" else count + "×2"
		_text(center.x + radius + 4, center.y + size * .36, 44, count, size, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
		center += step

func _card(rect: Rect2, pokemon: Dictionary) -> void:
	if _moving(pokemon.id):
		_box(rect, Color(SHADE, .45), 10, DIM)
		return
	var revealed := _playing("First")
	if not revealed.is_empty():
		var turned := motion.progress(revealed)
		_picture(_flipped(rect, turned), pokemon.card if turned > .5 else null)
		return
	_face(rect, pokemon)

func _face(rect: Rect2, pokemon: Dictionary) -> void:
	_picture(rect, pokemon.card)
	if pokemon.card == null:
		return
	var large := rect.size.x > 170
	if pokemon.damage:
		_damage(rect.position + (Vector2(180, 118) if large else Vector2(96, 72)), int(pokemon.damage), 34 if large else 25)
	if not large:
		var strip := Rect2(rect.position + Vector2(0, rect.size.y - 38), Vector2(rect.size.x, 38))
		_box(strip, SHADE, 8)
		_opposite(strip.get_center(), func(): _text(-58, 10, 116, "%d HP" % pokemon.left, 30))
		if pokemon.defenders:
			_box(Rect2(rect.position + Vector2(2, 2), Vector2(60, 34)), MARKS.Defender, 8, CREAM)
			_text(rect.position.x + 4, rect.position.y + 28, 56, "-%d" % (20 * pokemon.defenders), 26)
		if pokemon.power:
			var named: String = SHORT[pokemon.power]
			var width := ThemeDB.fallback_font.get_string_size(named, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 10
			_box(Rect2(rect.position + Vector2(2, 100), Vector2(width, 32)), MARKS[pokemon.power], 8, CREAM)
			_text(rect.position.x + 4, rect.position.y + 125, width - 4, named, 24)

func _opposite(center: Vector2, paint: Callable) -> void:
	var own := base
	_place(own * Transform2D(PI, center))
	paint.call()
	_place(own)

func _place(where: Transform2D) -> void:
	base = where
	draw_set_transform_matrix(base)

func _benched(tile: Rect2, pokemon: Dictionary) -> void:
	_box(tile, SHADE, 12)
	_card(Rect2(tile.position, Vector2(123, 172)), pokemon)
	if pokemon.card != null:
		_text(tile.position.x + 127, tile.position.y + 42, 82, str(int(pokemon.left)), 44)
		_text(tile.position.x + 127, tile.position.y + 66, 82, "HP left", 24, MUTED)
		_energies(pokemon.energy, tile.position + Vector2(149, 88), Vector2(0, 34), 16, 28)
	_offer(tile, _pokemon_command(int(pokemon.id)))
	_choice(tile, int(pokemon.id))

func _prizes(player: int, side: Dictionary) -> void:
	var ask: Variant = _ask(player)
	var offered: Array = ask.options if ask and ask.kind == "Prize" else []
	for slot in side.prizes.size():
		var rect := Rect2(PRIZE.position + Vector2(92 * (slot % 3), 120 * floori(slot / 3.0)), PRIZE.size)
		if side.prizes[slot]:
			_back(rect)
		else:
			_box(rect, Color(SHADE, .45), 8, DIM)
		for option in offered:
			if int(option.number) == slot:
				_offer(rect, _answer(ask, option))

func _pile(rect: Rect2, title: String, count: int, card: Variant) -> void:
	if count:
		_picture(rect, card)
	else:
		_box(rect, Color(SHADE, .45), 10, DIM)
	_box(Rect2(rect.position + Vector2(0, 104), Vector2(123, 68)), SHADE, 8)
	_text(rect.position.x + 4, rect.position.y + 136, 115, str(count), 34)
	_text(rect.position.x + 4, rect.position.y + 163, 115, title, 24, MUTED)

func _actions(player: int, side: Dictionary, turn: bool) -> void:
	var ask: Variant = _ask(player)
	if _is_computer(player):
		if side.active and side.active.card != null:
			_moves(player, faces[side.active.card], false)
	elif _is_computer(1 - player) and _acts(1 - player) and _has_turn(1 - player) and ask == null:
		_prompt("Computer plays", _computer_does(), Color(COLORS[1 - player]))
	elif view.aim and int(view.aim.player) == player:
		_prompt("Play your card", "Tap a glowing Pokémon. To cancel, use your phone.")
	elif turn and retreating:
		_retreat()
	elif turn and power and (motion.running() or _uses(player)):
		_swapping(player)
	elif ask and ask.kind == "Energy":
		_prompt("Energy on %s" % _pokemon_name(ask.options[0].pokemon), "")
		for i in ask.options.size():
			var type: String = ask.options[i].energy[0]
			var rect := Rect2(1102, 108 + 76 * i, 378, 70)
			_button(_answer(ask, ask.options[i]), rect, "")
			_text(1174, rect.position.y + 46, 290, _energy_name(type), 32)
			_energy(type, rect.position + Vector2(44, 35), 23)
	elif ask and ask.kind == "Strip":
		_energy_choices("From %s" % _pokemon_name(ask.options[0].pokemon), ask.options.map(func(option): return option.energy),
			ask.options.map(func(option): return _answer(ask, option)), 6)
	elif ask and ask.kind == "Find":
		_trainer_choices(ask)
	elif ask and ask.kind == "Buzzap":
		_type_choices("2 Energy for %s" % _pokemon_name(ask.options[0].pokemon), ask)
	elif ask and ask.kind in ["Weakness", "Resistance"]:
		_type_choices("New %s of %s" % [ask.kind, _pokemon_name(ask.options[0].pokemon)], ask)
	elif ask and ask.kind != "Menu":
		var words: Array = PROMPTS[ask.kind]
		_prompt(words[0], words[1].replace("%s", _who(1 - player)))
	elif _awaited(player):
		_prompt("Wait", WAITS[_awaited(player).kind] % _who(1 - player), Color(COLORS[1 - player]))
	elif side.active and side.active.card != null:
		_moves(player, faces[side.active.card], turn)

func _prompt(title: String, detail: String, color := GLOW, area := ACTIONS) -> void:
	_box(area, SHADE, 18, color)
	_text(1106, 90, 370, title, 40, color, HORIZONTAL_ALIGNMENT_LEFT)
	_paragraph(1106, 146, 370, detail, 34, 4)

# More than `room` choices also take the place of the news.
func _energy_choices(title: String, choices: Array, keys: Array, room: int) -> void:
	var wide := choices.size() > room
	var columns := 4 if wide else 2
	_prompt(title, "", GLOW, RESULT if wide else ACTIONS)
	for i in choices.size():
		var rect := Rect2(1102 + 194 * (i % columns), 104 + 78 * floori(i / float(columns)), 184, 70)
		_button(keys[i], rect, "" if choices[i] else "Nothing", INK, 30)
		_energy_row(choices[i], rect.get_center())

func _swapping(player: int) -> void:
	var from: Variant = _giver()
	var to: Variant = _taker()
	if power == "Buzzap":
		if from == null:
			_prompt("Buzzap", "Tap the Electrode to Knock Out.")
		else:
			_prompt("Knock Out Electrode?", "The opponent takes a Prize. Tap who gets its 2 Energy.")
	elif from == null:
		_prompt("Damage Swap", "Tap the Pokémon that gives its damage away.")
	elif to == null:
		_prompt("From %s" % _pokemon_name(from), "Tap the Pokémon that takes the damage.")
	else:
		_prompt("%s to %s" % [_pokemon_name(from), _pokemon_name(to)], "")
		var moves := _uses(player).filter(func(option): return option.giver == from and option.pokemon == to)
		for i in moves.size():
			_button("swap " + _answer(_ask(player), moves[i]).trim_prefix("answer "), Rect2(1102 + 194 * i, 116, 184, 120), "Move %d" % moves[i].number, GOLD, 34)
	if power != "Buzzap" and from != null:
		_button("power Damage Swap", Rect2(1102, 266, 184, 70), "Back", INK, 30)
	_button("stay", Rect2(1296, 266, 184, 70), "Cancel" if power == "Buzzap" else "Done", INK, 30)

func _type_choices(title: String, ask: Dictionary) -> void:
	_prompt(title, "")
	for i in ask.options.size():
		var type: String = ask.options[i].energy[0]
		var rect := Rect2(1102 + 194 * (i % 2), 104 + 78 * floori(i / 2.0), 184, 70)
		_button(_answer(ask, ask.options[i]), rect, "")
		_energy(type, rect.position + Vector2(32, 35), 22)
		_text(rect.position.x + 60, rect.position.y + 45, 118, type.trim_suffix("2"), 28, CREAM, HORIZONTAL_ALIGNMENT_LEFT)

func _trainer_choices(ask: Dictionary) -> void:
	_prompt("Item Finder", "", GLOW, RESULT)
	var few: bool = ask.options.size() <= 5
	for i in ask.options.size():
		var option: Dictionary = ask.options[i]
		var rect := Rect2(1102 + 154 * i, 104, 144, 226) if few else Rect2(1102 + 194 * (i % 4), 104 + 78 * floori(i / 4.0), 184, 70)
		_button(_answer(ask, option), rect, "")
		if few:
			_picture(Rect2(rect.position + Vector2(5, 5), Vector2(134, 184)), option.card)
			_text(rect.position.x + 4, rect.end.y - 10, 136, "Take", 28)
		else:
			_paragraph(rect.position.x + 14, rect.position.y + 29, 166, _card_name(option.card), SMALLEST, 2)

func _retreat() -> void:
	if payment == null:
		var costs := _costs()
		_energy_choices("Retreat: pay with", costs, range(costs.size()).map(func(i): return "pay %d" % i), 4)
	else:
		_prompt("Retreat", "Tap your new Active. Nothing is paid until then.")
	_button("stay", Rect2(1102, 266, 184, 70), "Cancel", INK, 30)

func _energy_row(types: Array, center: Vector2) -> void:
	for i in types.size():
		_energy(types[i], center + Vector2(52 * (i - (types.size() - 1) / 2.0), 0), 23)

func _moves(player: int, face: Dictionary, turn: bool) -> void:
	var ask: Variant = _ask(player)
	var attacks := {}
	var end := ""
	var powers := []
	for option in _menu(player):
		if option.power != null:
			if option.power not in powers:
				powers.append(option.power)
		elif option.number != null:
			attacks[int(option.number)] = _answer(ask, option)
		elif option.pokemon == null:
			end = _answer(ask, option)
	for i in face.attacks.size():
		_attack(ATTACKS[i], face.attacks[i], attacks.get(i, ""))
	var cost: Array = []
	cost.resize(int(face.retreat))
	cost.fill("Colorless")
	var can_retreat := not _menu(player).is_empty() and not _retreats().is_empty()
	var leave: Rect2 = THREE[0] if powers else RETREAT
	var end_turn: Rect2 = THREE[2] if powers else END
	if powers:
		_plate(THREE[1], "power " + powers[0], MARKS[powers[0]])
		var words: PackedStringArray = powers[0].split(" ")
		for i in words.size():
			_text(THREE[1].position.x + 6, 314 - 17 * (words.size() - 1) + 34 * i, 118, words[i], 30)
	_plate(leave, "retreat" if can_retreat else "", INK)
	_text(leave.position.x + 6, 300 if cost else 314, leave.size.x - 12, "Retreat", 32, CREAM if can_retreat else MUTED)
	for i in cost.size():
		_energy("Colorless", Vector2(leave.get_center().x + 32 * (i - (cost.size() - 1) / 2.0), 324), 13)
	if turn:
		_plate(end_turn, end, INK)
		_text(end_turn.position.x + 6, 314, end_turn.size.x - 12, "End turn", 32, CREAM if end else MUTED)

func _plate(rect: Rect2, command: String, fill: Color) -> void:
	if command.is_empty():
		_box(rect, Color(SHADE, .6), 18)
	else:
		_target(command, rect)
		_box(rect, fill, 18, MUTED if fill == INK else Color.TRANSPARENT)

func _attack(rect: Rect2, attack: Dictionary, command: String) -> void:
	_plate(rect, command, GOLD)
	var color := INK if command else MUTED
	var place := rect.position
	_text(place.x + 18, place.y + 40, 290, attack.name, 34, color, HORIZONTAL_ALIGNMENT_LEFT)
	_text(place.x + 312, place.y + 58, 92, attack.damage, 46, color, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in attack.cost.size():
		_energy(attack.cost[i], place + Vector2(32 + 32 * i, 63), 13)

func _coins() -> Dictionary:
	var latest := {}
	var turns := 0
	for event in view.events:
		if event.kind == "Coins":
			latest = event
			turns = 0
		elif event.kind == "Turn":
			turns += 1
		if event.kind == "Attack" or turns > 1:
			latest = {}
	return latest

func _news(player: int) -> void:
	var opponent: Variant = view.table.sides[1 - player].active
	var top := 112
	if opponent and opponent.card != null:
		_box(Rect2(NEWS.position, Vector2(NEWS.size.x, 60)), SHADE, 14)
		_text(NEWS.position.x + 14, 78, 200, _card_name(opponent.card), 28, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		_text(NEWS.position.x + 216, 80, 134, "%d HP" % opponent.left, 38, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
		var marks := _marks(opponent)
		for i in marks.size():
			_small_mark(Rect2(NEWS.position.x + 122 * (i % 3), 100 + 34 * floori(i / 3.0), 118, 32), marks[i])
		if marks:
			top = 142 + 34 * floori((marks.size() - 1) / 3.0)
	var coins := _coins()
	if not coins.is_empty():
		for i in coins.coins.size():
			_coin(Vector2(NEWS.position.x + 60 + 124 * i, top + 58), coins.coins[i], 58)
		top += 122
	var font := ThemeDB.fallback_font
	var lines := []
	var room := NEWS.end.y - top
	for i in range(view.events.size() - 1, -1, -1):
		var line := _line(view.events[i])
		if line.is_empty():
			continue
		var height := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, NEWS.size.x, 27).y + 8
		if lines.size() == 3 or height > room:
			break
		room -= height
		lines.push_front([line, height])
	var y := top + font.get_ascent(27)
	for line in lines:
		_paragraph(NEWS.position.x + 4, y, NEWS.size.x, line[0], 27, 2)
		y += line[1]

func _coin(center: Vector2, heads: bool, radius: float, width := 1.0) -> void:
	var own := base
	_place(own * Transform2D(0, Vector2(width, 1), 0, center))
	draw_circle(Vector2.ZERO, radius, CREAM, true, -1, true)
	draw_circle(Vector2.ZERO, radius * .92, GOLD if heads else Color("b9c4cf"), true, -1, true)
	draw_arc(Vector2.ZERO, radius * .78, 0, TAU, 60, INK, 2, true)
	if width == 1:
		_text(-radius * .77, radius * .18, radius * 1.54, "Heads" if heads else "Tails", int(radius * .47), INK)
	_place(own)

func _pokemon_name(id: Variant) -> String:
	for side in view.table.sides:
		for pokemon in [side.active] + side.bench:
			if pokemon and pokemon.id == id and pokemon.card != null:
				return _card_name(pokemon.card)
	for event in view.events:
		if event.pokemon == id and event.kind in ["Bench", "Evolve", "Active", "KnockOut", "ScoopUp"]:
			return _card_name(event.card)
	return "Pokémon"

func _line(event: Dictionary) -> String:
	var who := _who(int(event.player))
	var pokemon := _pokemon_name(event.pokemon) if event.pokemon != null else ""
	var card := _card_name(event.card) if event.card != null else ""
	match event.kind:
		"Mulligan": return "%s has no Basic Pokémon" % who
		"First": return "%s goes first" % who
		"Draw": return "%s drew %d" % [who, event.amount] if event.amount > 1 else ""
		"Bench": return "%s joined the Bench" % card
		"Evolve": return "Evolved into %s" % card
		"Attach": return "%s: %s" % [pokemon, card] if event.text == "" else "%s: %s on %s" % [event.text, card, pokemon]
		"Trade": return "%s traded %s for %s" % [who, _card_name(event.cards[0]), _card_name(event.cards[1])]
		"Trainer": return "%s played %s" % [who, card]
		"Retreat": return "%s retreats" % pokemon
		"Active": return "%s is Active" % card
		"Attack": return "%s: %s" % [pokemon, event.text]
		"Coins": return "%s: %s" % [event.text, ", ".join(event.coins.map(func(heads): return "heads" if heads else "tails"))]
		"Damage": return "%s took %d %s" % [pokemon, event.amount, {"poison": "from poison", "Strikes Back": "from Strikes Back"}.get(event.text, "damage")]
		"Heal": return "%s healed %d" % [pokemon, event.amount]
		"Inflict": return "%s is %s" % [pokemon, event.text]
		"Cure": return "%s: no longer %s" % [pokemon, event.text]
		"Shield": return "%s is protected" % pokemon
		"Lasting": return LASTS[event.text] % pokemon
		"Weakness": return "%s is now weak to %s" % [pokemon, event.text]
		"Resistance": return "%s now resists %s" % [pokemon, event.text]
		"Bond": return "Destiny Bond takes %s too" % pokemon
		"Toss": return "%s discarded %d %s" % [who, event.cards.size(), "card" if event.cards.size() == 1 else "cards"]
		"Buzzap": return "Electrode: 2 %s Energy for %s" % [event.text.trim_suffix("2"), _pokemon_name(event.onto)]
		"Swap": return "%d damage: %s to %s" % [event.amount, pokemon, _pokemon_name(event.onto)]
		"Return": return "%s put %d cards into the deck" % [who, event.amount]
		"Search": return "%s took a card from the deck" % who
		"Discard": return "%s lost %s" % [pokemon, card]
		"KnockOut": return "%s Knocked Out" % card
		"Prize": return "%s took a Prize" % who
		"Retrieve", "ScoopUp": return "%s took back %s" % [who, card]
		"SuddenDeath": return "Sudden Death: one Prize each"
	return ""

func _result(player: int) -> void:
	var result: Dictionary = view.table.result
	var winner := int(result.winner)
	var won := winner == player
	_box(RESULT, SHADE, 24, Color(COLORS[winner]))
	_text(1112, 122, 750, "You won!" if won else "%s won" % _who(winner), 72, Color(COLORS[winner]), HORIZONTAL_ALIGNMENT_LEFT)
	var words := {"Prizes": "%s took the last Prize." % _who(winner), "NoPokemon": "%s has no Pokémon left." % _who(1 - winner),
		"EmptyDeck": "%s could not draw a card." % _who(1 - winner)}
	_paragraph(1112, 170, 750, "\n".join(result.reasons.map(func(reason): return words[reason])), 30, 2)
	_button("rematch %d" % player, Rect2(1112, 236, 418, 88), "Rematch", GOLD, 42)
	_button("change-decks" + ("@far" if player else ""), Rect2(1550, 236, 312, 88), "Change decks", INK, 36)

func _lobby(player: int) -> void:
	var computer := _is_computer(player)
	if computer:
		# Turned to the person, who sees to the computer too.
		_place(Transform2D.IDENTITY if player else AROUND)
	else:
		_place(FAR if player else NEAR)
	var mark := "@far" if player else ""
	var other := 1 - player
	var entry: Dictionary = view.players[player]
	var ready: bool = view.players.all(func(each): return each.joined and each.chosen)
	draw_rect(Rect2(0, 0, 1920, 540), INK)
	draw_line(Vector2.ZERO, Vector2(1920, 0), GOLD, 2)
	_text(130, 62, 370, "Scan to join", 40)
	draw_texture_rect(code, Rect2(145, 80, 340, 340), false)
	if view.get("notice"):
		_paragraph(130, 452, 370, NOTICES[view.notice], 26, 3, GOLD)
	else:
		_paragraph(130, 450, 370, "Use the same Wi-Fi. Rescan to recover your seat.", 24, 2, MUTED)
		_text(130, 520, 370, "Trusted Wi-Fi · Not encrypted", 24, MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_readiness(player, entry, ready)
	if ready:
		_button("start" + mark, Rect2(1384, 24, 416, 190), "Start", GOLD, 76)
	else:
		_box(Rect2(1384, 24, 416, 190), SHADE, 20, DIM)
		_text(1400, 118, 384, "Start", 60, MUTED)
		_text(1400, 172, 384, "when both sides are ready", 30, MUTED)
	if computer:
		_button("computer" + mark, Rect2(1384, 234, 416, 100), "Play a person", INK, 36)
	elif entry.joined and not view.players[other].joined:
		_button("computer %d" % other + mark, Rect2(1384, 234, 416, 100), "Play the computer", GOLD, 40)
	else:
		_button("swap-sides" + mark, Rect2(1384, 234, 416, 100), "Swap sides", INK, 36)
	_button("sound" + mark, Rect2(1384, 354, 198, 76), _sound_caption(), INK, 28)
	_button("ask-close" + mark, Rect2(1602, 354, 198, 76), "Close table", INK, 28)
	_button("exit" + mark, Rect2(1384, 440, 416, 76), "Exit", INK, 32)

func _readiness(player: int, entry: Dictionary, ready: bool) -> void:
	var rival := _who(1 - player)
	var done: bool = entry.joined and entry.chosen
	_box(Rect2(540, 24, 820, 492), BASE, 28, Color(COLORS[player]) if done else GOLD)
	var pile := Rect2(584, 118, 218, 305)
	if done:
		for i in 4:
			_picture(Rect2(pile.position + Vector2(8, -8) * i, pile.size), null)
	else:
		_box(pile, SHADE, 16, MUTED)
		_text(pile.position.x, pile.get_center().y + 34, pile.size.x, "?", 100, MUTED)
	_text(860, 96, 470, _who(player), 52, Color(COLORS[player]), HORIZONTAL_ALIGNMENT_LEFT)
	_text(860, 142, 470, "%s  ·  against %s" % [_presence(player), rival], 28, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	if done:
		_text(860, 316, 470, "Ready", 130, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		_paragraph(860, 390, 470, _ready_detail(player, ready), 32, 3)
		return
	_text(860, 254, 470, "Choose your deck" if entry.joined else "Scan the code", 64, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_text(860, 324, 470, "on your phone" if entry.joined else "to take this side", 56, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_paragraph(860, 390, 470, "Nobody else sees which one. Board shows only that you have chosen." if entry.joined
		else "Use the camera of your phone.", 32, 3)

func _ready_detail(player: int, ready: bool) -> String:
	var other := 1 - player
	if _is_computer(player):
		return "Choose its deck on your phone, or let it surprise you."
	if ready:
		return "Tap Start, here or on a phone."
	if view.players[other].joined:
		return "Wait for %s to choose a deck." % _who(other)
	return "A second phone can scan the code, or play the computer."

func _presence(player: int) -> String:
	var entry: Dictionary = view.players[player]
	return "Open seat" if not entry.joined else "No phone" if _is_computer(player) else "Phone here" if entry.present else "Phone away"

func _seat(rect: Rect2, player: int) -> void:
	var place := rect.position
	_box(rect, BASE, 20, DIM)
	_text(place.x + 24, place.y + 56, rect.size.x - 48, _who(player), 46, Color(COLORS[player]), HORIZONTAL_ALIGNMENT_LEFT)
	_text(place.x + 24, place.y + 104, rect.size.x - 48, "%s  ·  against %s" % [_presence(player), _who(1 - player)], 30, CREAM, HORIZONTAL_ALIGNMENT_LEFT)

func _players() -> void:
	_box(POPUP, INK, 36, GOLD)
	_text(210, 221, 560, "Scan to join", 48)
	draw_texture(code, Vector2(234, 252))
	_text(210, 820, 560, "One phone for each person", 35, GOLD)
	_text(210, 868, 560, "Use the same Wi-Fi. Rescan to recover your seat.", 24, MUTED)
	for i in 2:
		var player := absi(facing - i)
		var y := 252 + 280 * i
		_seat(Rect2(820, y, 880, 128), player)
		if view.players[player].joined and not _is_computer(player):
			_button("ask-release %d" % player, Rect2(1340, y + 142, 360, 84), "Connect new phone", INK, 30)
	_button("back", Rect2(820, 860, 880, 120), "Back to the match", GOLD, 44)

func _confirm(title: String, detail: String, command: String, caption: String) -> void:
	_box(Rect2(520, 380, 880, 340), INK, 36, GOLD)
	_text(550, 480, 820, title, 46)
	_text(550, 540, 820, detail, 30, MUTED)
	_button("back", Rect2(560, 590, 380, 100), "Cancel")
	_button(command, Rect2(980, 590, 380, 100), caption, GOLD)

func _pause_menu() -> void:
	_box(Rect2(660, 200, 600, 680), INK, 36, GOLD)
	_text(690, 280, 540, "Menu", 48)
	var rows := [["players", "Players and phones"], ["ask-end", "Change decks"], ["ask-close", "Close table"], ["exit", "Exit"]]
	for i in rows.size():
		_button(rows[i][0], Rect2(710, 316 + 106 * i, 500, 90), rows[i][1])
	_button("back", Rect2(710, 756, 500, 94), "Back to the match", GOLD)

func _sound_caption() -> String:
	return "Sound: on" if sound.on else "Sound: off"

func _header() -> void:
	_text(76, 117, 360, "Pokémon TCG", 51, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	_text(446, 110, 640, "Trusted family Wi-Fi only · Unencrypted HTTP", 25, GOLD)
	_button("exit", EXIT, "Exit")

func _draw() -> void:
	targets.clear()
	base = Transform2D.IDENTITY
	draw_rect(Rect2(0, 0, 1920, 1080), BASE)
	if view.is_empty():
		_header()
		_text(0, 500, 1920, failure, 48)
		_text(0, 590, 1920, "Automatic exit after 30 seconds", 33, MUTED)
		return
	if view.table:
		_half(1)
		_half(0)
		_place(Transform2D.IDENTITY)
		draw_line(Vector2(0, 540), Vector2(1920, 540), DIM, 2)
		for entry in motion.now():
			_place(FAR if int(entry.event.player) else NEAR)
			_play(entry, motion.progress(entry))
	else:
		_lobby(1)
		_lobby(0)
	if not modal.is_empty():
		targets.clear()
	_place(AROUND if facing else Transform2D.IDENTITY)
	match modal.get_slice(" ", 0):
		"menu":
			_pause_menu()
		"players":
			_players()
		"ask-close":
			_confirm("Close this table?", "Every phone loses its seat.", "close", "Close table")
		"ask-end":
			_confirm("Change decks?", "This match ends. Phones and names stay.", "end-match", "End match")
		"ask-lose":
			_confirm("Use Buzzap now?", "%s takes the last Prize, and you lose the match." % _who(1 - int(view.table.player)), modal.trim_prefix("ask-lose "), "Lose the match")
		"ask-release":
			var player := int(modal.get_slice(" ", 1))
			_confirm("Connect a new phone for %s?" % _who(player), "The old phone stops working. The next scan takes this side.",
				"release %d" % player, "Connect")

func _playing(kind: String) -> Dictionary:
	for entry in motion.now():
		if entry.event.kind == kind:
			return entry
	return {}

func _moving(id: Variant) -> bool:
	return motion.now().any(func(entry): return entry.event.pokemon == id and entry.event.kind in ["Attack", "Damage", "Evolve", "Active", "KnockOut", "ScoopUp", "Buzzap"] \
		or entry.event.kind == "Active" and id == _left_active(entry))

func _left_active(entry: Dictionary) -> Variant:
	var bench: Array = view.table.sides[int(entry.event.player)].bench
	return bench[entry.from].id if entry.swapped else null

static func _flipped(rect: Rect2, turned: float) -> Rect2:
	var width := maxf(2, rect.size.x * absf(cos(turned * PI)))
	return Rect2(rect.get_center().x - width / 2, rect.position.y, width, rect.size.y)

static func _between(from: Rect2, to: Rect2, part: float) -> Rect2:
	var eased := smoothstep(0, 1, part)
	return Rect2(from.position.lerp(to.position, eased), from.size.lerp(to.size, eased))

static func _tile(place: int) -> Rect2:
	return Rect2(BENCH.position + Vector2(224 * place, 0), Vector2(123, 172))

func _spot(id: Variant) -> Rect2:
	for side in view.table.sides:
		for i in side.bench.size():
			if side.bench[i].id == id:
				return _tile(i)
	return ACTIVE

func _card_at(center: Vector2) -> Rect2:
	return Rect2(center - Vector2(40, 56), Vector2(80, 112))

func _play(entry: Dictionary, part: float) -> void:
	var event: Dictionary = entry.event
	var side: Dictionary = view.table.sides[int(event.player)]
	var spot := _spot(event.pokemon)
	var pokemon: Variant = Motion.find(view.table, event.pokemon)
	if event.pokemon != null and pokemon == null and event.kind != "Bench":
		return
	match event.kind:
		"First":
			_banner("%s goes first" % _who(int(event.player)), "%s goes first" % _who(int(event.player)), GOLD, part)
		"Turn":
			_banner("Your turn", "%s's turn" % _who(int(event.player)), Color(COLORS[int(event.player)]), part)
		"SuddenDeath":
			_banner("Sudden Death: one Prize each", "Sudden Death: one Prize each", GOLD, part)
		"Draw":
			for i in range(int(event.amount) - 1, -1, -1):
				var flown := clampf((part * entry.time - .08 * i) / .4, 0, 1)
				if flown > 0 and flown < 1:
					_picture(_between(DECK, _card_at(HAND), flown), null)
		"Prize":
			var slot := int(event.amount)
			_picture(_between(Rect2(PRIZE.position + Vector2(92 * (slot % 3), 120 * floori(slot / 3.0)), PRIZE.size), _card_at(HAND), part), null)
		"Bench":
			_picture(_between(_card_at(HAND), _tile(mini(side.bench.size(), 4)), part), event.card)
		"Attach", "Discard", "Retrieve":
			_fly_energy(event, spot, part)
		"Evolve":
			_box(spot.grow(8), Color(GOLD, sin(part * PI)), 14)
			_picture(_flipped(spot, part), event.card if part > .5 else pokemon.card)
		"Active":
			if entry.swapped:
				_face(_between(ACTIVE, _tile(entry.from), part), side.bench[entry.from])
			_face(_between(_tile(entry.from), ACTIVE, part), side.active)
		"Attack":
			_face(Rect2(spot.position - Vector2(0, 46 * sin(part * PI)), spot.size), pokemon)
			_announce_attack(event)
		"Damage":
			_face(Rect2(spot.position + Vector2(12 * sin(part * 40) * (1 - part), 0), spot.size), pokemon)
			if event.text == "Strikes Back":
				_both_ways(spot.get_center(), "Strikes Back -%d" % event.amount, 38, MARKS["Strikes Back"], part)
			else:
				_both_ways(spot.get_center(), "-%d" % event.amount if event.amount else "0", 60, RED, part)
		"Heal":
			_both_ways(spot.get_center(), "+%d" % event.amount, 60, Color("2f8f3a"), part)
		"Inflict", "Lasting":
			_both_ways(spot.get_center(), event.text, 38, MARKS[event.text], part)
		"Bond":
			_both_ways(spot.get_center(), "Destiny Bond", 38, MARKS["Destiny Bond"], part)
		"Weakness", "Resistance":
			var short: String = {"Weakness": "Weak", "Resistance": "Resists"}[event.kind]
			_both_ways(spot.get_center(), "%s %s" % [short, event.text], 38, MARKS[short], part)
		"Toss":
			for i in event.cards.size():
				var flown := clampf((part * entry.time - .08 * i) / .4, 0, 1)
				if flown > 0 and flown < 1:
					_picture(_between(_card_at(HAND), DISCARD, flown), event.cards[i])
		"Buzzap":
			var flown := clampf((part - .35) / .65, 0, 1)
			var place := _between(spot, Rect2(_spot(event.onto).get_center() - Vector2(40, 56), Vector2(80, 112)), flown)
			_picture(place, event.card)
			_energy(event.text, place.get_center(), 24 + 14 * minf(1, part / .35))
			if flown == 0:
				_both_ways(spot.get_center() - Vector2(0, 90), "Buzzap: Knocked Out", 32, RED, part)
		"Swap":
			_damage(spot.get_center().lerp(_spot(event.onto).get_center(), smoothstep(0, 1, part)), int(event.amount), 44)
		"Return":
			for i in int(event.amount):
				var flown := clampf((part * entry.time - .1 * i) / .4, 0, 1)
				if flown > 0 and flown < 1:
					_picture(_between(_card_at(HAND), DECK, flown), null)
		"Search":
			_picture(_between(DECK, _card_at(HAND), part), null)
		"Shield":
			_both_ways(spot.get_center(), "Protected", 38, MARKS.Protected, part)
		"ScoopUp":
			_picture(_between(spot, _card_at(HAND), part), event.card)
		"KnockOut":
			var falling := clampf((part - .4) / .6, 0, 1)
			var rect := _between(spot, DISCARD, falling)
			_face(rect, pokemon)
			_box(rect, Color(BASE, .65 * minf(1, part / .3)), 10)
			if falling == 0:
				_both_ways(spot.get_center(), "Knocked Out", 32, RED, part)
		"Trainer":
			_trainer(event, part)
		"Trade":
			_trade(event, part)
		"Coins":
			_toss(event, part * entry.time)
		"Win":
			for i in 10:
				_symbol("Colorless", ACTIVE.get_center() + Vector2.from_angle(TAU * i / 10) * lerpf(60, 210, part), 26 * (1 - part * .5), GOLD)

func _fly_energy(event: Dictionary, spot: Rect2, part: float) -> void:
	var type: Variant = event.text if event.kind == "Discard" and event.text else Motion.energy(faces[event.card])
	var pile := DISCARD.get_center()
	var from: Vector2 = {"Attach": HAND, "Discard": spot.get_center(), "Retrieve": pile}[event.kind]
	var to: Vector2 = {"Attach": spot.get_center(), "Discard": pile, "Retrieve": HAND}[event.kind]
	var center := from.lerp(to, smoothstep(0, 1, part))
	if type:
		_energy(type, center, 38)
	else:
		_picture(_card_at(center), event.card)

func _both_ways(center: Vector2, message: String, size: int, color: Color, part: float) -> void:
	var width := ThemeDB.fallback_font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 36
	var shown := Color(color, minf(1, (1 - part) * 5))
	var height := size * 2.5
	_box(Rect2(center - Vector2(width, height) / 2, Vector2(width, height)), shown, 20, Color(CREAM, shown.a))
	var line := func(): _text(-width / 2 + 10, size * 1.06, width - 20, message, size, Color(CREAM, shown.a))
	_opposite(center, line)
	var own := base
	_place(own * Transform2D(0, center))
	line.call()
	_place(own)

func _banner(own: String, other: String, color: Color, part: float) -> void:
	var player := int(base == FAR)
	var shown := minf(1, minf(part, 1 - part) * 6)
	for half in 2:
		_place(FAR if half else NEAR)
		var size := Vector2(1840 * smoothstep(0, 1, minf(1, part * 5)), 200)
		_box(Rect2(Vector2(960, 190) - size / 2, size), Color(color, shown), 36)
		_text(100, 232, 1720, own if half == player else other, 120, Color(INK, shown * minf(1, part * 5)))

func _trainer(event: Dictionary, part: float) -> void:
	var player := int(event.player)
	var grown := smoothstep(0, 1, minf(1, minf(part * 9, (1 - part) * 9)))
	for half in 2:
		_place(FAR if half else NEAR)
		var size := Vector2(360, 495) * lerpf(.4, 1, grown)
		var rect := Rect2(Vector2(960, 270) - size / 2, size)
		_box(rect.grow(10), Color(COLORS[player]), 18)
		_picture(rect, event.card)

func _trade(event: Dictionary, part: float) -> void:
	var shown := minf(1, minf(part * 9, (1 - part) * 9))
	for half in 2:
		_place(FAR if half else NEAR)
		_box(Rect2(560, 14, 800, 512), Color(SHADE, shown), 24, Color(COLORS[int(event.player)], shown))
		for i in 2:
			var rect := Rect2(620 + 360 * i, 30, 320, 440)
			_picture(_flipped(rect, 1 - .5 * (1 - shown)), event.cards[i])
			_text(rect.position.x, 508, 320, ["Into the deck", "Into the hand"][i], 34, Color(CREAM, shown))

func _announce_attack(event: Dictionary) -> void:
	var color := Color(COLORS[int(event.player)])
	for half in 2:
		_place(FAR if half else NEAR)
		_box(ACTIONS, SHADE, 18, color)
		_text(1106, 124, 370, _pokemon_name(event.pokemon), 36)
		_text(1106, 176, 370, "attacks with", 28, MUTED)
		_text(1106, 252, 370, event.text, 56, color)

func _toss(event: Dictionary, elapsed: float) -> void:
	for half in 2:
		_place(FAR if half else NEAR)
		_box(ACTIONS, SHADE, 18, GOLD)
		_text(1106, 84, 370, "%s: %s" % [_who(int(event.player)), event.text], 32, GOLD)
		var count: int = event.coins.size()
		for i in count:
			var center := Vector2(ACTIONS.get_center().x + 196 * (i - (count - 1) / 2.0), 222)
			var spun := elapsed / Motion.FLIP - i
			if spun >= 1:
				_coin(center, event.coins[i], 92)
			elif spun <= 0:
				draw_arc(center, 90, 0, TAU, 60, DIM, 4, true)
			else:
				var turned := spun * 7 * PI
				_coin(center - Vector2(0, 24 * sin(spun * PI)), cos(turned) > 0, 92, maxf(.04, absf(cos(turned)) * .99))

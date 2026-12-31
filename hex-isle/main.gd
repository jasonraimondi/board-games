extends Node2D

const Island := preload("res://island.gd")
const Overlay := preload("res://overlay.gd")
const Paint := preload("res://paint.gd")
const Seat := preload("res://seat.gd")
const View := preload("res://view.gd")
const MIDDLE := Vector2(960, 540)
## A little to the left, to leave room for the port at the right end of the middle row.
const ISLAND := Vector2(918, 540)
const MENU := Rect2(488, 884, 130, 88)
## The card of this turn and the open Guards, clear of the island. The far side has the same, turned.
const SIGNS := [Vector2(558, 806), Vector2(1368, 164)]
const SIGN := Rect2(-74, -30, 148, 102)
const NO_TOUCH := "Board cannot read touches. The game closes in 15 seconds."
const NO_RULES := "The game cannot start. Tap Exit."
const LOOK_EVERY := 200
const NOTE_TIME := 3000

var game := View.new()
## The Kotlin part, or null when it is missing.
var plugin: Object
var island := Island.new()
var overlay := Overlay.new()
var seats: Array[Seat] = []
## A target that a second tap confirms, or nothing.
var chosen := []
## For each finger, the target that it went down on, and whether that was already chosen then.
var touches := {}
var is_menu_open := false
var menu_offered := false
var trouble := ""
var seen := ""
var next_look := 0
var note := ""
var note_until := 0

func _ready() -> void:
	# Board and its menu come first, so that nothing that breaks later can keep a player from leaving.
	if Board.is_on_device:
		_start_board()
	overlay.position = MIDDLE
	if not Engine.has_singleton("HexIsle"):
		trouble = NO_RULES
		add_child(overlay)
		_show_overlay()
		return
	plugin = Engine.get_singleton("HexIsle")
	plugin.open(FileAccess.get_file_as_string("res://phone/index.html"))
	View.learn(plugin.layout())
	island.position = ISLAND
	add_child(island)
	for index in 4:
		var seat := Seat.new()
		var is_upper := index < 2
		seat.position = Vector2(4 if index in [0, 3] else 1524, 4 if is_upper else 552)
		if is_upper:
			seat.position += Seat.SIZE
			seat.rotation = PI
		seat.place = index
		seat.game = game
		seats.append(seat)
		add_child(seat)
	add_child(overlay)
	look()

func _start_board() -> void:
	Board.initialize("00000000-0000-0000-0000-000000000000")
	Board.pause.pause_result_received.connect(_menu_closed)
	if not Board.input.activate("models/arcade_v1.4.2.tflite"):
		trouble = NO_TOUCH
		get_tree().create_timer(15.0).timeout.connect(Board.application.quit)
		return
	Board.input.subscribe()

func _process(_delta: float) -> void:
	# The SDK drops a context that is set before Board's services are bound, soon after initialize().
	if not menu_offered and Board.session.are_services_ready():
		menu_offered = true
		Board.pause.set_context({"game_name": "Hex Isle", "offer_save_option": false})
	if plugin and Time.get_ticks_msec() >= next_look:
		look()

func _menu_closed(result: BoardPauseResult) -> void:
	_drop_touches()
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		Board.application.quit()

## The SDK stops reading touches under Board's menu, so the end of a held touch may never come.
func _drop_touches() -> void:
	# First, because the SDK now lifts every held finger, and that must not count as a tap.
	touches.clear()
	Board.ui_input.set_enabled(false)
	Board.ui_input.set_enabled(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_drop_touches()

## Asks the Kotlin part for the state of the table, which phones change too.
func look() -> void:
	next_look = Time.get_ticks_msec() + LOOK_EVERY
	if note and Time.get_ticks_msec() >= note_until:
		note = ""
		queue_redraw()
	var text: String = plugin.view()
	if text == seen:
		return
	seen = text
	var step := game.step
	var link := game.link
	game.read(text)
	if game.step != step:
		chosen = []
		is_menu_open = is_menu_open and game.is_playing
	if game.link != link:
		_read_code()
	for seat in seats:
		seat.follow()
	refresh()

func _read_code() -> void:
	overlay.code = null
	if game.link:
		overlay.code = ImageTexture.create_from_image(Image.create_from_data(512, 512, false, Image.FORMAT_L8, plugin.code()))

func _input(event: InputEvent) -> void:
	if event is not InputEventScreenTouch:
		return
	if event.pressed:
		var target := _target_at(event.position)
		touches[event.index] = [target, target == chosen]
		return
	var began: Array = touches.get(event.index, [[], false])
	touches.erase(event.index)
	if not event.canceled and began[0] and _target_at(event.position) == began[0]:
		_tap(began[0], began[1])

## A button as [id, place at the table], or an option of the island as [kind, place].
func _target_at(point: Vector2) -> Array:
	if overlay.visible:
		var choice := overlay.button_at(point - MIDDLE)
		if choice:
			return [choice, -1]
		if overlay.box().has_point(point - MIDDLE):
			return []
	elif MENU.has_point(point):
		return ["menu", -1]
	for index in seats.size():
		var button := seats[index].button_at(seats[index].to_local(point))
		if button:
			return [button, index]
	return [] if overlay.visible else island.option_at(point - ISLAND)

func _tap(target: Array, was_chosen: bool) -> void:
	var is_place: bool = target[0] in ["path", "outpost", "town", "tile"]
	if (is_place or target[0] == "new game" or Seat.needs_second_tap(target[0])) and not was_chosen:
		chosen = target
		for seat in seats:
			seat.forget_trade()
		refresh()
		return
	chosen = []
	if is_place:
		_play(game.seated[game.turn], "%s:%d:%d" % [target[0], game.step, target[1]])
	elif target[1] < 0:
		_press(target[0])
	elif target[0] in ["sit", "let in", "keep out", "without phone"]:
		plugin.act("%s:%d" % target)
	else:
		var command := seats[target[1]].press(target[0])
		if command:
			_play(target[1], command)
	if plugin:
		look()
		refresh()

func _play(place: int, command: String) -> void:
	# The table does not say why, because the reason can lie in a secret hand.
	if bool(plugin.act("play:%d:%s" % [place, command])):
		return
	if place in game.phones:
		note = Paint.NAMES[place] + ": not possible now"
	elif command.begins_with("take"):
		note = "The supply has only one of these"
	note_until = Time.get_ticks_msec() + NOTE_TIME

func _press(choice: String) -> void:
	match choice:
		"menu":
			is_menu_open = true
		"close":
			is_menu_open = false
		"new game":
			is_menu_open = false
			plugin.act("new")
		"start":
			plugin.act("start")
		"exit":
			Board.application.quit()

func _options() -> Array:
	if not game.is_playing or is_menu_open:
		return []
	if game.phase == "bandit":
		return range(View.tile_spots.size()).filter(func(tile): return tile != game.bandit).map(func(tile): return ["tile", tile])
	var found := []
	for kind in View.KINDS:
		found.append_array(game.places(kind).map(func(place): return [kind, place]))
	return found

## Gives every part of the table what it shows, after each change.
func refresh() -> void:
	island.game = game
	island.colors = game.seated.map(func(place): return Paint.PLAYERS[place])
	island.options = _options()
	island.chosen = chosen
	island.queue_redraw()
	for seat in seats:
		seat.is_menu_open = is_menu_open
		seat.chosen = chosen[0] if chosen and chosen[1] == seat.place else ""
		seat.queue_redraw()
	_show_overlay()
	queue_redraw()

func _show_overlay() -> void:
	if not plugin:
		overlay.open("Hex Isle", trouble, {"exit": "Exit"}, "")
	elif not game.is_playing:
		var choices := {"start": "Start", "exit": "Exit"} if game.seated.size() >= 3 else {"exit": "Exit"}
		overlay.open("Hex Isle", "Tap your place, or scan for a secret hand.", choices, game.link, game.trouble)
	elif is_menu_open:
		overlay.open("Menu", "Scan to play on with a phone.",
			{"close": "Keep playing", "new game": "Tap again" if chosen == ["new game", -1] else "New game", "exit": "Exit"},
			game.link, game.trouble)
	else:
		overlay.hide()

func _name(player: int) -> String:
	return Paint.NAMES[game.seated[player]]

func _cards(count: int) -> String:
	return "%d card%s" % [count, "" if count == 1 else "s"]

## Whom the table waits for, and the one next step.
func message() -> String:
	if trouble:
		return trouble
	if note:
		return note
	if not game.is_playing:
		return "Tap your place, or scan" if game.seated.size() < 3 else "Tap Start"
	if game.unsaved:
		return "This game is not being saved."
	var names := game.waiting.map(_name)
	var who: String = names.pop_back() if names else ""
	if names:
		who = ", ".join(names) + " and " + who
	if game.is_acting:
		who += " played " + View.action_cards[game.played][0]
	match game.phase:
		"over": return "%s wins with %d points!" % [_name(game.turn), game.people[game.turn].points]
		"discard": return who + ": put cards back"
		"roll": return who + ": roll the dice"
		"steal": return who + ": choose whom to rob"
	if chosen and chosen[0] in ["path", "outpost", "town", "tile"]:
		return _name(game.turn) + ": tap it again"
	match game.phase:
		"outpost", "path": return "%s: place %s" % [who, "an outpost" if game.phase == "outpost" else "a path"]
		"bandit": return who + ": move the bandit"
		"free_paths": return who + (": place 2 paths" if game.free_paths == 2 else ": 1 more path")
		"bounty": return "%s: take %s" % [who, _cards(game.bounty)]
		"seizure": return who + ": name a resource"
	if game.offer:
		return who + (": choose a trade" if game.turn in game.waiting else ": answer %s" % _name(game.turn))
	return who + (": build, trade or end" if _can_do_more() else ": end your turn")

## Always true for a secret hand, because the answer would tell something about it.
func _can_do_more() -> bool:
	return game.is_secret(game.turn) or not island.options.is_empty() or game.open[game.turn].canBuy or game.open[game.turn].playable or range(5).any(func(give):
		return range(5).any(func(take): return game.can_trade(give, take)))

func _draw() -> void:
	var face := Paint.CELL
	if plugin and game.is_playing and game.phase != "discard":
		face = Paint.PLAYERS[game.seated[game.turn]]
	var words := message()
	# Each strip lies along one side of the table and is read from there.
	for strip in [[Vector2(960, 1037), 0.0, 1112.0, 78.0], [Vector2(960, 43), PI, 1112.0, 78.0],
			[Vector2(440, 540), PI / 2, 900.0, 72.0], [Vector2(1480, 540), -PI / 2, 900.0, 72.0]]:
		draw_set_transform(strip[0], strip[1])
		Paint.box(self, Rect2(-strip[2] / 2, -strip[3] / 2, strip[2], strip[3]), face, 20)
		var size := 62 if strip[3] > 75 else 56
		var width := Paint.font(800).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		Paint.text(self, Vector2.ZERO, words, floori(size * minf(1, (strip[2] - 40) / width)), 800, Paint.ink_on(face))
	draw_set_transform(Vector2.ZERO)
	if plugin and game.is_playing:
		Paint.button(self, MENU, "Menu", false, 36)
		_draw_dice(Vector2(1360, 910), 0.0)
		_draw_dice(Vector2(560, 170), PI)
		_draw_actions(SIGNS[0], 0.0)
		_draw_actions(SIGNS[1], PI)

func _draw_dice(middle: Vector2, angle: float) -> void:
	if game.dice.is_empty():
		return
	draw_set_transform(middle, angle)
	for index in 2:
		var die := Rect2(-70 + index * 74, -8, 66, 66)
		Paint.box(self, die, Paint.CHALK, 12)
		for pip in _pips(game.dice[index]):
			draw_circle(die.get_center() + pip * 18, 6, Paint.INK, true, -1, true)
	var sum: int = game.dice[0] + game.dice[1]
	Paint.text(self, Vector2(0, -48), str(sum), 64, 900, Paint.GOLD)
	if sum in [6, 9]:
		# From the other side of the table, a 6 looks like a 9.
		draw_line(Vector2(-18, -18), Vector2(18, -18), Paint.GOLD, 5)
	draw_set_transform(Vector2.ZERO)

## The action card of this turn, and the open Guards of each player with the holder of Largest Guard.
func _draw_actions(middle: Vector2, angle: float) -> void:
	draw_set_transform(middle, angle)
	if game.played >= 0:
		var color: Color = Paint.PLAYERS[game.seated[game.turn]]
		Paint.box(self, Rect2(-74, -30, 148, 54), color, 12)
		var ink := Paint.ink_on(color)
		Paint.text(self, Vector2(0, -15), "played" if game.seized < 0 else "took " + View.RESOURCES[game.seized], 18, 700, ink)
		Paint.text(self, Vector2(0, 7), View.action_cards[game.played][0], 25, 900, ink)
	var shown := range(game.people.size()).filter(func(player): return game.people[player].guards > 0)
	for index in shown.size():
		var player: int = shown[index]
		Paint.shield(self, Vector2((index - (shown.size() - 1) / 2.0) * 36, 47), Paint.PLAYERS[game.seated[player]],
			str(game.people[player].guards), player == game.guard_holder)
	draw_set_transform(Vector2.ZERO)

static func _pips(value: int) -> Array:
	var found := [Vector2.ZERO] if value % 2 else []
	if value > 1:
		found.append_array([Vector2(-1, -1), Vector2(1, 1)])
	if value > 3:
		found.append_array([Vector2(1, -1), Vector2(-1, 1)])
	if value == 6:
		found.append_array([Vector2(-1, 0), Vector2(1, 0)])
	return found

extends Node2D

const Island := preload("res://island.gd")
const Overlay := preload("res://overlay.gd")
const Paint := preload("res://paint.gd")
const Rules := preload("res://rules.gd")
const Saved := preload("res://saved.gd")
const Seat := preload("res://seat.gd")
const MIDDLE := Vector2(960, 540)
const MENU := Rect2(488, 884, 130, 88)
const NO_TOUCH := "Board cannot read touches. The game closes in 15 seconds."

var game := Rules.new()
var is_playing := false
## The places with a player, clockwise from the upper left. The index is the player's number.
var seated := []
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

func _ready() -> void:
	# Board and its menu come first, so that a broken saved game cannot keep a player from leaving.
	if Board.is_on_device:
		_start_board()
	island.position = MIDDLE
	add_child(island)
	for index in 4:
		var seat := Seat.new()
		var is_upper := index < 2
		seat.position = Vector2(4 if index in [0, 3] else 1524, 4 if is_upper else 552)
		if is_upper:
			seat.position += Seat.SIZE
			seat.rotation = PI
		seat.color = Paint.PLAYERS[index]
		seat.title = Paint.NAMES[index]
		seats.append(seat)
		add_child(seat)
	overlay.position = MIDDLE
	add_child(overlay)
	var found := Saved.read()
	if found:
		seated = found.seated
		game.restore(found.game)
		is_playing = true
	else:
		game.start(4)
	refresh()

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
		if is_menu_open or not is_playing and Rect2(MIDDLE - Overlay.SIZE / 2, Overlay.SIZE).has_point(point):
			return []
	elif MENU.has_point(point):
		return ["menu", -1]
	for index in 4:
		var button := seats[index].button_at(seats[index].to_local(point))
		if button:
			return [button, index]
	return [] if overlay.visible else island.option_at(point - MIDDLE)

func _tap(target: Array, was_chosen: bool) -> void:
	var is_place: bool = target[0] in ["path", "outpost", "town", "tile"]
	if (is_place or target[0] == "new game" and is_menu_open or Seat.needs_second_tap(target[0])) and not was_chosen:
		chosen = target
		for seat in seats:
			seat.give = -1
			seat.take = -1
		refresh()
		return
	chosen = []
	var went_on := false
	if is_place:
		went_on = game.move_bandit(target[1]) if target[0] == "tile" else game.build(target[0], target[1])
	elif target[1] >= 0:
		if target[0] == "sit":
			_sit(target[1])
		else:
			went_on = seats[target[1]].press(target[0])
	else:
		_press(target[0])
	if went_on:
		if game.phase != "discard":
			for seat in seats:
				seat.forget()
		Saved.write(seated, game.state())
	refresh()

func _press(choice: String) -> void:
	match choice:
		"menu":
			is_menu_open = true
		"close":
			is_menu_open = false
		"new game":
			is_menu_open = false
			is_playing = false
			game.start(4)
			Saved.clear()
			for seat in seats:
				seat.forget()
		"start":
			if seated.size() >= 3:
				game.start(seated.size())
				is_playing = true
				Saved.write(seated, game.state())
		"exit":
			Board.application.quit()

func _sit(place: int) -> void:
	if place in seated:
		seated.erase(place)
	else:
		seated.append(place)
		seated.sort()

func _options() -> Array:
	if not is_playing or is_menu_open:
		return []
	if game.phase == "bandit":
		return range(Rules.tile_spots.size()).filter(func(tile): return tile != game.bandit).map(func(tile): return ["tile", tile])
	var found := []
	for kind in Rules.COSTS:
		found.append_array(game.places(kind).map(func(place): return [kind, place]))
	return found

## Gives every part of the table what it shows, after each change.
func refresh() -> void:
	var colors := seated.map(func(place): return Paint.PLAYERS[place])
	var names := seated.map(func(place): return Paint.NAMES[place])
	island.game = game
	island.colors = colors
	island.options = _options()
	island.chosen = chosen
	island.queue_redraw()
	for index in 4:
		var seat := seats[index]
		seat.game = game
		seat.is_playing = is_playing
		seat.player = seated.find(index)
		seat.colors = colors
		seat.names = names
		# A player is known here by the place at the table, and to the seat by the player's number.
		seat.chosen = [chosen[0], seat.player] if chosen and chosen[1] == index else []
		seat.queue_redraw()
	_show_overlay()
	queue_redraw()

func _show_overlay() -> void:
	if not is_playing:
		var choices := {"start": "Start", "exit": "Exit"} if seated.size() >= 3 else {"exit": "Exit"}
		overlay.open("Hex Isle", "Tap your place. 3 or 4 can play.", choices)
	elif is_menu_open:
		overlay.open("Menu", "The game stays here when you exit.",
			{"close": "Keep playing", "new game": "Tap again" if chosen else "New game", "exit": "Exit"})
	elif game.phase == "over":
		overlay.open(_name(game.turn) + " wins!", "%d points" % game.points(game.turn), {"new game": "New game", "exit": "Exit"},
			island.colors[game.turn])
	else:
		overlay.hide()

func _name(player: int) -> String:
	return Paint.NAMES[seated[player]]

## Whom the table waits for, and the one next step.
func message() -> String:
	if trouble:
		return trouble
	if not is_playing:
		return "Tap your place" if seated.size() < 3 else "Tap Start"
	var who := " and ".join(game.waiting().map(_name))
	match game.phase:
		"over": return _name(game.turn) + " wins!"
		"discard": return who + ": put cards back"
		"roll": return who + ": roll the dice"
		"steal": return who + ": choose whom to rob"
	if chosen and chosen[0] in ["path", "outpost", "town", "tile"]:
		return who + ": tap it again"
	match game.phase:
		"outpost", "path": return "%s: place %s" % [who, "an outpost" if game.phase == "outpost" else "a path"]
		"bandit": return who + ": move the bandit"
	return who + (": build, trade or end" if _can_do_more() else ": end your turn")

func _can_do_more() -> bool:
	return not island.options.is_empty() or range(5).any(func(give):
		return range(5).any(func(take): return game.can_trade(give, take)))

func _draw() -> void:
	var face := Paint.CELL
	if is_playing and game.phase != "discard":
		face = Paint.PLAYERS[seated[game.turn]]
	var words := message()
	# Each strip lies along one side of the table and is read from there.
	for strip in [[Vector2(960, 1032), 0.0, 1112.0, 88.0], [Vector2(960, 48), PI, 1112.0, 88.0],
			[Vector2(440, 540), PI / 2, 880.0, 72.0], [Vector2(1480, 540), -PI / 2, 880.0, 72.0]]:
		draw_set_transform(strip[0], strip[1])
		Paint.box(self, Rect2(-strip[2] / 2, -strip[3] / 2, strip[2], strip[3]), face, 20)
		var size := 58 if strip[3] > 80 else 48
		var width := Paint.font(800).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		Paint.text(self, Vector2.ZERO, words, floori(size * minf(1, (strip[2] - 40) / width)), 800, Paint.ink_on(face))
	draw_set_transform(Vector2.ZERO)
	if is_playing:
		Paint.button(self, MENU, "Menu", false)
		_draw_dice(Vector2(1360, 910), 0.0)
		_draw_dice(Vector2(560, 170), PI)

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

static func _pips(value: int) -> Array:
	var found := [Vector2.ZERO] if value % 2 else []
	if value > 1:
		found.append_array([Vector2(-1, -1), Vector2(1, 1)])
	if value > 3:
		found.append_array([Vector2(1, -1), Vector2(-1, 1)])
	if value == 6:
		found.append_array([Vector2(-1, 0), Vector2(1, 0)])
	return found

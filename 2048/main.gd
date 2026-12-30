extends Node2D

const Feel := preload("res://feel.gd")
const Grid := preload("res://grid.gd")
const Paint := preload("res://paint.gd")
const Overlay := preload("res://panel.gd")
const Rules := preload("res://rules.gd")
const Saved := preload("res://saved.gd")
const Skins := preload("res://skins.gd")
const Sound := preload("res://sound.gd")
const Swipes := preload("res://swipes.gd")
## Board draws its settings button here.
const KEPT := Rect2(1824, 16, 80, 80)
const HINT := ["Swipe anywhere to slide", "the tiles. Two tiles with the", "same value become one."]
const HINT_MAX := ["Swipe anywhere to slide.", "Two equal tiles become one.", "Two 2048 tiles vanish."]
const NO_TOUCH := ["Board cannot read touches.", "The game closes in", "15 seconds."]

var saved: Saved
var game: Rules
var swipes := Swipes.new()
var grid := Grid.new()
var panel := Overlay.new()
var sound := Sound.new()
var now := Time.get_ticks_msec
## Shown instead of the hint.
var trouble := []
var shown_score := 0.0
var shown_best := 0.0
var held := ""
var menu_offered := false
var calm_until := 0
var _cue := ""
var _until_cue := 0.0
var _until_result := INF

func _ready() -> void:
	# Every movement of a finger must arrive in its own order, in the frame in which Board reports it.
	Input.use_accumulated_input = false
	saved = Saved.read()
	if saved.game == null:
		saved.game = Rules.new()
		saved.game.start()
	game = saved.game
	shown_score = game.score
	shown_best = saved.shown_best()
	add_child(sound)
	sound.muted = saved.muted
	grid.position = Vector2(520, 100)
	add_child(grid)
	Skins.prepare(saved.skin)
	grid.use_skin(saved.skin)
	grid.deal(game)
	# Over the bursts of the grid.
	panel.z_index = 2
	add_child(panel)
	if game.status != "playing":
		_open(game.status)
	if Board.is_on_device:
		_start_board()

func _start_board() -> void:
	Board.initialize("00000000-0000-0000-0000-000000000000")
	Board.pause.pause_result_received.connect(_menu_closed)
	if not Board.input.activate("models/arcade_v1.4.2.tflite"):
		trouble = NO_TOUCH
		get_tree().create_timer(15.0).timeout.connect(Board.application.quit)
		return
	Board.input.subscribe()

func _offer_menu() -> void:
	# The SDK drops a context that is set before Board's services are bound, soon after initialize().
	if menu_offered or not Board.session.are_services_ready():
		return
	menu_offered = true
	Board.pause.set_context({"game_name": "2048", "offer_save_option": false})

func _menu_closed(result: BoardPauseResult) -> void:
	_drop_touches()
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		Board.application.quit()

## The SDK stops reading touches under Board's menu, so the end of a held touch may never come.
func _drop_touches() -> void:
	Board.ui_input.set_enabled(false)
	Board.ui_input.set_enabled(true)
	swipes.touches.clear()
	calm_until = now.call() + Feel.AFTER_MENU

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		sound.hush()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_drop_touches()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_slide(swipes.move(event.index, event.position, now.call()))
	elif event is InputEventScreenTouch:
		if event.canceled:
			swipes.cancel(event.index)
		elif event.pressed:
			if now.call() >= calm_until and not KEPT.grow(8).has_point(event.position):
				swipes.down(event.index, event.position, now.call(), _button_at(event.position))
		else:
			var end := swipes.up(event.index, event.position, now.call())
			_slide(end.direction)
			if end.button and end.button == _button_at(event.position):
				_press(end.button)

func _buttons() -> Dictionary:
	var tiles := {"tiles": [_side(1), _tiles_label()]} if game.is_fresh() else {}
	return tiles.merged({
		"restart": [_side(0), "New game"],
		"mute": [_side(2), "Sound: off" if saved.muted else "Sound: on"],
		"exit": [_side(3), "Exit"],
	})

func _tiles_label() -> String:
	return "Tiles: " + Skins.name_of(saved.skin)

func _side(row: int) -> Rect2:
	return Rect2(1470, 372 + row * 104, 390, 84)

func _button_at(point: Vector2) -> String:
	var all := _buttons().merged(panel.buttons())
	for id in all:
		if all[id][0].has_point(point):
			return id
	return ""

func _press(button: String) -> void:
	match button:
		"restart", "tiles":
			_open("fresh" if game.is_fresh() else "restart")
		"again":
			_open("restart")
		"close":
			_open("" if game.status == "playing" else game.status)
		"start", "start max":
			game.is_max = button == "start max"
			game.start()
			_use_skin(panel.chosen)
			shown_score = 0
			shown_best = saved.shown_best()
			_until_result = INF
			grid.deal(game)
			_open("")
			sound.play("deal")
		"go on":
			game.go_on()
			_open("" if game.status == "playing" else game.status)
		"mute":
			saved.muted = not saved.muted
			sound.muted = saved.muted
			sound.hush()
			sound.play("slide")
		"exit":
			Board.application.quit()
		_:
			var skin := button.trim_prefix("skin ")
			Skins.prepare(skin)
			# A game with a slide keeps its tiles, so the choice waits for the start of the next one.
			if game.is_fresh():
				_use_skin(skin)
			_open(panel.kind, skin)
	saved.write()
	queue_redraw()

func _use_skin(skin: String) -> void:
	saved.skin = skin
	grid.use_skin(skin)

func _open(kind: String, skin := saved.skin) -> void:
	panel.open(kind, game.score, skin, game.is_max)

func _can_play() -> bool:
	return panel.kind.is_empty() and game.status == "playing"

func _slide(direction: Vector2i) -> void:
	if direction == Vector2i.ZERO or not _can_play():
		return
	var result := game.slide(direction)
	if result.is_empty():
		grid.refuse(direction)
		sound.play("blocked")
		return
	grid.slide(result)
	queue_redraw()
	saved.keep_best()
	saved.write()
	_play_cue()
	var biggest: int = result.merged.map(func(cell): return game.cells[cell]).max() if result.merged else 0
	_cue = "vanish" if result.vanished else Sound.merge_name(biggest) if biggest else "slide"
	_until_cue = Feel.CONTACT - Feel.SOUND_LEAD
	if game.status != "playing":
		_until_result = Feel.RESULT_AFTER

func _play_cue() -> void:
	if _cue:
		sound.play(_cue)
		_cue = ""

func _process(delta: float) -> void:
	_offer_menu()
	swipes.rest(now.call())
	grid.lean(swipes.lean() if _can_play() else Vector2.ZERO)
	grid.advance(delta)
	_until_cue -= delta
	if _until_cue <= 0:
		_play_cue()
	_show_result(delta)
	_count(delta)
	if swipes.held_button() != held:
		held = swipes.held_button()
		panel.held = held
		panel.queue_redraw()
		queue_redraw()

func _show_result(delta: float) -> void:
	_until_result -= delta
	if _until_result <= 0:
		_until_result = INF
		_open(game.status)
		panel.modulate.a = 0.0
		sound.play(game.status)
	panel.modulate.a = minf(1, panel.modulate.a + delta / Feel.RESULT_FADE)

func _count(delta: float) -> void:
	if shown_score == game.score and shown_best == saved.shown_best():
		return
	shown_score = _closer(shown_score, game.score, delta)
	shown_best = _closer(shown_best, saved.shown_best(), delta)
	queue_redraw()

static func _closer(shown: float, goal: float, delta: float) -> float:
	return goal if absf(goal - shown) < 1 else lerpf(shown, goal, 1 - exp(-delta * 5 / Feel.COUNT))

func _draw() -> void:
	var left := HORIZONTAL_ALIGNMENT_LEFT
	Paint.text(self, Vector2(56, 163), "2048", 136, 900, Paint.CHALK, left)
	Paint.text(self, Vector2(60, 244), Overlay.WAYS["start max" if game.is_max else "start"][0], 36, 700, Paint.GOLD, left)
	Paint.text(self, Vector2(60, 291), "Score", 28, 500, Paint.CHALK_DIM, left)
	Paint.text(self, Vector2(58, 348), str(roundi(shown_score)), 72, 700, Paint.CHALK, left)
	Paint.text(self, Vector2(60, 447), "Best", 28, 500, Paint.CHALK_DIM, left)
	Paint.text(self, Vector2(58, 504), str(roundi(shown_best)), 72, 700, Paint.CHALK, left)
	var hint: Array = trouble if trouble else HINT_MAX if game.is_max else HINT
	for line in hint.size():
		Paint.text(self, Vector2(60, 890 + line * 37), hint[line], 28, 500, Paint.CHALK_DIM, left)
	var all := _buttons()
	for id in all:
		Paint.button(self, all[id][0], all[id][1], false, id == held)
	if "tiles" not in all:
		Paint.text(self, _side(1).get_center(), _tiles_label(), 28, 500, Paint.CHALK_DIM)

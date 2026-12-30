extends Node2D

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Paint := preload("res://paint.gd")
const Shapes := preload("res://shapes.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const View := preload("res://view.gd")
## Board draws its settings button here.
const KEPT := Rect2(1824, 16, 80, 80)
const BOXES: Array[Rect2] = [Rect2(8, 400, 112, 280), Rect2(1800, 400, 112, 280)]
const EXIT := Rect2(1800, 976, 112, 88)
const MENU := {
	"game_name": "Wooden Trains",
	"offer_save_option": false,
	"custom_buttons": [
		{"id": "clear", "title": "Clear the table", "icon": "circulararrow"},
		{"id": "speed", "title": "Speed test", "icon": "square"},
	],
}
const NO_TOUCH := ["Board cannot read touches.", "The game closes in 15 seconds."]

var hands := Hands.new()
var view: View
var speed: Speed
var now := Time.get_ticks_msec
var trouble := []
var menu_offered := false
var calm_until := 0
## By finger, the button that it went down on.
var pressed := {}

func _ready() -> void:
	# Every movement of a finger must arrive in its own order, in the frame in which Board reports it.
	Input.use_accumulated_input = false
	# Board comes first, so that Exit and the menu work even if the table cannot be drawn.
	if Board.is_on_device:
		_start_board()
	view = View.new()
	add_child(view)
	view.add_boxes(BOXES)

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
	Board.pause.set_context(MENU)

func _menu_closed(result: BoardPauseResult) -> void:
	_drop_touches()
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		Board.application.quit()
	elif result.action == Board.pause.ACTION_CUSTOM_BUTTON:
		_press(result.custom_button_id)

## The SDK stops reading touches under Board's menu, so the end of a held touch may never come.
func _drop_touches() -> void:
	Board.ui_input.set_enabled(false)
	Board.ui_input.set_enabled(true)
	pressed.clear()
	hands.drop()
	calm_until = now.call() + Feel.AFTER_MENU
	if speed:
		speed.restart()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_drop_touches()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		hands.move(event.index, TableCamera.screen_to_ground(event.position))
	elif event is InputEventScreenTouch:
		if event.canceled:
			pressed.erase(event.index)
			hands.cancel(event.index)
		elif event.pressed:
			if now.call() >= calm_until and not KEPT.grow(8).has_point(event.position):
				_down(event.index, event.position)
		else:
			_up(event.index, event.position)
		queue_redraw()

func _down(finger: int, at: Vector2) -> void:
	var button := _button_at(at)
	if button:
		pressed[finger] = button
	elif speed:
		return
	elif BOXES.any(func(box): return box.has_point(at)):
		hands.carry(finger, TableCamera.screen_to_ground(at))
	else:
		hands.down(finger, TableCamera.screen_to_ground(at), TableCamera.screen_to_ground(at, Shapes.CAR_MIDDLE))

func _up(finger: int, at: Vector2) -> void:
	hands.up(finger, TableCamera.screen_to_ground(at))
	var button: String = pressed.get(finger, "")
	pressed.erase(finger)
	if button and button == _button_at(at):
		_press(button)

func _button_at(at: Vector2) -> String:
	var all := {"exit": EXIT}
	if speed:
		all.merge(Speed.buttons())
	for button in all:
		if all[button].has_point(at):
			return button
	return ""

func _press(button: String) -> void:
	match button:
		"exit":
			Board.application.quit()
		"clear":
			_leave_speed()
			hands.clear()
		"speed":
			if not speed:
				hands.drop()
				speed = Speed.new(view)
				add_child(speed)
		"back":
			_leave_speed()
		_:
			if speed and button.begins_with("setting "):
				speed.choose(int(button.trim_prefix("setting ")))
	queue_redraw()

func _leave_speed() -> void:
	if speed:
		speed.free()
		speed = null

func _process(delta: float) -> void:
	_offer_menu()
	if speed:
		speed.advance(delta)
	var active := speed.hands if speed else hands
	# A long frame must not throw a train across the table.
	active.trains.advance(minf(delta, 0.05))
	view.present(active, speed == null)

func _draw() -> void:
	Paint.button(self, EXIT, "Exit", "exit" in pressed.values())
	if speed:
		Paint.button(self, Speed.BACK, "Back", "back" in pressed.values())
	for line in trouble.size():
		Paint.text(self, Vector2(960, 500 + line * 70), trouble[line], 56, 700, Paint.CHALK)

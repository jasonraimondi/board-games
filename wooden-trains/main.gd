extends Node2D

const Feel := preload("res://feel.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Paint := preload("res://paint.gd")
const Shapes := preload("res://shapes.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const View := preload("res://view.gd")
## Board draws its settings button here.
const KEPT := Rect2(1824, 16, 80, 80)
const BOXES: Array[Rect2] = [Rect2(8, 400, 112, 280), Rect2(1800, 400, 112, 280)]
const EXIT := Rect2(1800, 976, 112, 88)
const SHOW_ALL := Rect2(8, 976, 112, 88)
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
## By finger, where on the screen it is, for all that went down on the floor or a box.
var places := {}
## By finger, when it went down on the floor.
var landed := {}
## The two fingers of the hand that slides and zooms the floor.
var pair := []
## Where the finger that draws alone came to rest, and when.
var rest_place := Vector2.ZERO
var rest_since := 0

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
	_drop_fingers()
	calm_until = now.call() + Feel.AFTER_MENU
	if speed:
		speed.restart()

func _drop_fingers() -> void:
	hands.drop()
	places.clear()
	landed.clear()
	pair.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_drop_touches()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_move(event.index, event.position)
	elif event is InputEventScreenTouch:
		if event.canceled:
			pressed.erase(event.index)
			hands.cancel(event.index)
			_let_go(event.index)
		elif event.pressed:
			if now.call() >= calm_until and not KEPT.grow(8).has_point(event.position):
				_down(event.index, event.position)
		else:
			_up(event.index, event.position)
		queue_redraw()

func _down(finger: int, at: Vector2) -> void:
	_let_go(finger)
	var button := _button_at(at)
	if button:
		pressed[finger] = button
	elif speed:
		return
	elif _is_in_box(at):
		places[finger] = at
		hands.carry(finger, view.camera.screen_to_ground(at))
	else:
		var partner := _same_hand(at)
		places[finger] = at
		landed[finger] = now.call()
		if partner < 0:
			hands.down(finger, view.camera.screen_to_ground(at), view.camera.screen_to_ground(at, Shapes.CAR_MIDDLE))
		elif partner not in pair:
			hands.cancel(partner)
			pair = [partner, finger]

func _is_in_box(at: Vector2) -> bool:
	return BOXES.any(func(box): return box.has_point(at))

## The finger that landed just before and beside this place, or -1.
func _same_hand(at: Vector2) -> int:
	for finger in landed:
		if now.call() - landed[finger] < Feel.HAND_TIME and places[finger].distance_to(at) <= Feel.HAND_WIDTH:
			return finger
	return -1

func _move(finger: int, at: Vector2) -> void:
	if not places.has(finger):
		return
	var before: Vector2 = places[finger]
	places[finger] = at
	if finger in pair:
		var other: Vector2 = places[pair[1] if finger == pair[0] else pair[0]]
		if not hands.is_drawing():
			view.camera.pull((before + other) / 2, (at + other) / 2, at.distance_to(other) / maxf(1, before.distance_to(other)))
			_floor_moved()
	else:
		_point(finger)

## A finger draws only once it is certain that no second finger of the same hand follows.
func _point(finger: int) -> void:
	if not landed.has(finger) or now.call() - landed[finger] >= Feel.HAND_TIME:
		hands.move(finger, view.camera.screen_to_ground(places[finger]))

func _floor_moved() -> void:
	for finger in places:
		hands.floor_moved(finger, view.camera.screen_to_ground(places[finger]))

## Moves the floor under the only finger, so that a line can go on beyond the side of the screen: at once if it heads for a near
## side, and otherwise once the finger rests there.
func _glide(delta: float) -> void:
	if places.size() != 1 or hands.strokes.size() != 1:
		return
	var stroke: RefCounted = hands.strokes.values()[0]
	var end: Vector3i = stroke.end()
	if not stroke.is_drawing or stroke.laid.is_empty() or stroke.finger.distance_to(Kinds.place_of(end)) > Feel.GLIDE_LEAD:
		return
	var at: Vector2 = places.values()[0]
	if at.distance_to(rest_place) > Feel.REST_WIDTH:
		rest_place = at
		rest_since = now.call()
	var ahead := Vector2(Kinds.STEPS[end.z])
	if _room(at, ahead) >= Feel.GLIDE_ZONE and now.call() - rest_since >= Feel.REST_TIME:
		ahead = Vector2(ahead.y, ahead.x)
		if _room(at, -ahead) < _room(at, ahead):
			ahead = -ahead
	var speed := clampf((Feel.GLIDE_ZONE - _room(at, ahead)) / (Feel.GLIDE_ZONE / 2), 0, 1) * Feel.GLIDE_SPEED
	if speed > 0:
		view.camera.pull(at, at - ahead * speed * delta)

## The pixels from a point to the side of the screen in this direction.
static func _room(at: Vector2, ahead: Vector2) -> float:
	return (TableCamera.SCREEN / 2 - (at - TableCamera.SCREEN / 2) * ahead).dot(ahead.abs())

func _let_go(finger: int) -> void:
	places.erase(finger)
	landed.erase(finger)
	if finger in pair:
		pair.clear()

func _up(finger: int, at: Vector2) -> void:
	if places.has(finger):
		hands.move(finger, view.camera.screen_to_ground(at))
		# The floor may have track below the box.
		if hands.carried.has(finger) and _is_in_box(at):
			hands.cancel(finger)
		else:
			hands.up(finger, view.camera.screen_to_ground(at))
		_let_go(finger)
	var button: String = pressed.get(finger, "")
	pressed.erase(finger)
	if button and button == _button_at(at):
		_press(button)

func _button_at(at: Vector2) -> String:
	var all := {"exit": EXIT}
	all.merge(Speed.buttons() if speed else {"show all": SHOW_ALL})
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
			_drop_fingers()
			hands.clear()
			view.camera.show_all([])
		"show all":
			if not hands.is_drawing():
				view.camera.show_all(hands.layout.cells())
				_floor_moved()
		"speed":
			if not speed:
				_drop_fingers()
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
	else:
		_glide(delta)
		for finger in places:
			_point(finger)
	var active := speed.hands if speed else hands
	# A long frame must not throw a train across the table.
	active.trains.advance(minf(delta, 0.05))
	view.present(active, speed == null)

func _draw() -> void:
	Paint.button(self, EXIT, "Exit", "exit" in pressed.values())
	if speed:
		Paint.button(self, Speed.BACK, "Back", "back" in pressed.values())
	else:
		Paint.show_all_button(self, SHOW_ALL, "show all" in pressed.values())
	for line in trouble.size():
		Paint.text(self, Vector2(960, 500 + line * 70), trouble[line], 56, 700, Paint.CHALK)

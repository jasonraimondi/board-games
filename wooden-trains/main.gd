extends Node2D

const Alternating := preload("res://alternating.gd")
const Bins := preload("res://bins.gd")
const Drawers := preload("res://drawers.gd")
const Eraser := preload("res://eraser.gd")
const Feel := preload("res://feel.gd")
const Follow := preload("res://follow.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Night := preload("res://night.gd")
const Paint := preload("res://paint.gd")
const Saved := preload("res://saved.gd")
const Seek := preload("res://seek.gd")
const SettingsPage := preload("res://settings_page.gd")
const Shapes := preload("res://shapes.gd")
const Sizes := preload("res://sizes.gd")
const Sound := preload("res://sound.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")
const Tables := preload("res://tables.gd")
const View := preload("res://view.gd")
## Board draws its settings button here.
const KEPT := Rect2(1824, 16, 80, 80)
## Pixels. A line that a finger leads so far into the racks and drawers moves the floor at full speed.
const INTO_CONTROLS := 56.0
## Only while Board's menu, which has Quit, does not work.
const EXIT := Rect2(1800, 976, 112, 88)
## Milliseconds after the start that Board's menu has to get ready.
const EXIT_AFTER := 5000
## Milliseconds from a change to the file.
const SAVE_AFTER := 500
## Milliseconds from a save that failed to the next try.
const SAVE_AGAIN := 3000
const MENU := {
	"game_name": "Wooden Trains",
	"offer_save_option": false,
	"custom_buttons": [
		{"id": "tables", "title": "Saved tables", "icon": "square"},
		{"id": "clear", "title": "Clear the table", "icon": "circulararrow"},
		{"id": "settings", "title": "Settings", "icon": "square"},
		{"id": "speed", "title": "Speed test", "icon": "square"},
	],
}
const NO_TOUCH := ["Board cannot read touches.", "The game closes in 15 seconds."]

var hands := Hands.new()
var drawers := Drawers.new()
var eraser := Eraser.new()
var bins := Bins.new()
## The numbers of the bins that are drawn.
var shown_bins := []
var view: View
var speed: Speed
## The page of the settings while it is open.
var page: SettingsPage
## The page of the saved tables while it is open. All stands still below it.
var tables: Tables
var follow := Follow.new()
var seek := Seek.new()
var alternating := Alternating.new()
## What the menu of the selected train shows, as Follow.shown() gives it.
var shown_menu := {}
var sound := Sound.new()
var has_night := true
## Seconds of play since the morning.
var day_time := 0.0
var now := Time.get_ticks_msec
var trouble := []
## The table before it was cleared, until new track lies on it.
var cleared := ""
## What lay on the table at the last look, apart from how far the trains have gone. Empty until the file has been read.
var known := []
## When the next save is due, or -1.
var save_at := -1
var menu_offered := false
var needs_exit := false
var exit_at := 0
var calm_until := 0
## By finger, the button that it went down on.
var pressed := {}
## By finger, where on the screen it is, for all that went down on the floor or beside the buttons of the racks and drawers.
var places := {}
## By finger, when and where on the screen it went down, for all that went down on the floor or a button: {time, at, plays}. It plays if
## that was on a musical track.
var landed := {}
## The fingers that have stayed where they went down on the floor.
var resting := {}
## The fingers that went down on bare floor without the track piece, and whether they slide the floor already.
var sliders := {}
## The two fingers of the hand that slides and zooms the floor.
var pair := []
## The middle and the cell of the camera before that.
var view_before_pair := []
## The touches of palms and sleeves, which do nothing until they end.
var palm := {}
## Where the finger that draws alone came to rest, and when.
var rest_place := Vector2.ZERO
var rest_since := 0

func _ready() -> void:
	# Every movement of a finger must arrive in its own order, in the frame in which Board reports it.
	Input.use_accumulated_input = false
	exit_at = now.call() + EXIT_AFTER
	# Board comes first, so that Exit and the menu work even if the table cannot be drawn.
	if Board.is_on_device:
		_start_board()
	Layout.lean = Vector2(0, tan(TableCamera.TILT))
	add_child(sound)
	alternating.show_behind_parent = true
	add_child(alternating)
	hands = Saved.read()
	known = _toys()
	view = View.new()
	add_child(view)
	sound.camera = view.camera
	view.camera.show_all(_cells())
	var settings := ConfigFile.new()
	settings.load(Sound.path)
	_let_crash(Sound.switch_in(settings, "trains", "crash", false))
	has_night = Sound.switch_in(settings, "table", "night", true)
	Sizes.show(settings.get_value("toys", "size", Sizes.USUAL))

func _start_board() -> void:
	Board.initialize("00000000-0000-0000-0000-000000000000")
	Board.pause.pause_result_received.connect(_menu_closed)
	if not Board.input.activate("models/arcade_v1.4.2.tflite"):
		trouble = NO_TOUCH
		get_tree().create_timer(15.0).timeout.connect(Board.application.quit)
		return
	Board.input.subscribe()

func _offer_menu() -> void:
	if menu_offered:
		return
	if not needs_exit and now.call() >= exit_at:
		needs_exit = true
		queue_redraw()
	# The SDK drops a context that is set before Board's services are bound, soon after initialize().
	if not Board.session.are_services_ready():
		return
	Board.pause.set_context(MENU)
	menu_offered = true
	needs_exit = false
	queue_redraw()

func _menu_closed(result: BoardPauseResult) -> void:
	# A train in a hand is kept where it stood, also by the save when Android pauses the app. Dropped touches would put it away.
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		_quit()
		return
	if result.action == Board.pause.ACTION_CUSTOM_BUTTON:
		_press(result.custom_button_id)
	_drop_touches()

func _quit() -> void:
	_save()
	Board.application.quit()

## Returns whether the file has the table as it is now.
func _save() -> bool:
	# A start that failed must not write its empty table over the file.
	if not known:
		return false
	var is_saved := Saved.write(hands)
	save_at = -1 if is_saved else now.call() + SAVE_AGAIN
	return is_saved

## Must follow whenever there is a new table.
func _let_crash(is_on: bool) -> void:
	hands.trains.seen_floor = _seen_floor
	hands.chimes.to_floor = view.camera.screen_to_ground
	hands.trains.let_crash(is_on)

## As Trains.seen_floor wants it.
func _seen_floor() -> Array:
	var top := 2 * Shapes.CAR_MIDDLE
	var on_floor := func(rect: Rect2, from_height := 0.0, to_height := top) -> Rect2:
		var from := view.camera.screen_to_ground(rect.position, from_height)
		return Rect2(from, view.camera.screen_to_ground(rect.end, to_height) - from)
	return [on_floor.call(Rect2(Vector2.ZERO, TableCamera.SCREEN), top, 0.0), (_covers() + Follow.EYES + [Follow.MENU_SHELF]).map(func(cover): return on_floor.call(cover))]

## The places on the screen of all controls that cover the table now, apart from the eyes and the bins.
func _covers() -> Array:
	return drawers.covers() + [KEPT, follow.shelf(hands.trains.all)] + ([EXIT] if needs_exit else [])

## All that has something on it, also a loose train far from the track.
func _cells(on := hands) -> Array:
	var found := on.layout.cells()
	for train in on.trains.loose:
		found.append_array(train.cells.keys())
	return found

func _toys() -> Array:
	var trains := hands.trains.all + hands.trains.loose
	return [hands.layout.version, trains, trains.map(func(train): return [train.pace, train.wagons, train.kinds.duplicate(), train.loads.keys(), train.loads.values().map(func(load): return load.kind)]), hands.carried.keys()]

func _keep_table() -> void:
	var toys := _toys()
	if toys != known:
		known = toys
		# What is built on an empty floor is a new table. It must not take the place of the one that was there.
		if Saved.is_empty(hands):
			hands.place = 0
		queue_redraw()
		if save_at < 0:
			save_at = now.call() + SAVE_AFTER
	if save_at >= 0 and now.call() >= save_at:
		_save()
	if cleared and hands.layout.pieces:
		cleared = ""
		queue_redraw()

## The SDK stops reading touches under Board's menu, so the end of a held touch may never come.
func _drop_touches() -> void:
	sound.wake()
	Board.ui_input.set_enabled(false)
	Board.ui_input.set_enabled(true)
	pressed.clear()
	_drop_fingers()
	calm_until = now.call() + Feel.AFTER_MENU
	if speed:
		speed.restart()

func _drop_fingers() -> void:
	hands.drop()
	drawers.drop()
	eraser.drop()
	bins.drop()
	if tables:
		tables.drop()
	if page:
		page.drop()
	places.clear()
	landed.clear()
	resting.clear()
	sliders.clear()
	palm.clear()
	pair.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		sound.rest()
		_save()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		view.refresh()
		if tables:
			tables.look_again()
		_drop_touches()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_move(event.index, event.position)
	elif event is InputEventScreenTouch:
		if event.canceled:
			pressed.erase(event.index)
			hands.cancel(event.index)
			_let_go(event.index)
			if tables:
				tables.let_go(event.index)
			if page:
				page.let_go(event.index)
		elif event.pressed:
			# Board says only when its menu closes, and not even that if someone taps beside it. So the sound rests from a touch on the
			# settings button until the next touch elsewhere.
			if KEPT.grow(8).has_point(event.position):
				sound.rest()
			elif now.call() >= calm_until:
				sound.wake()
				_down(event.index, event.position)
		else:
			_up(event.index, event.position)
		queue_redraw()

func _down(finger: int, at: Vector2) -> void:
	if tables:
		tables.down(finger, at)
		return
	if page:
		page.down(finger, at)
		return
	_let_go(finger)
	var button := _button_at(at)
	if not button and _is_in_drawers(at):
		if not speed:
			places[finger] = at
			_take_toy(finger, at)
		return
	var others := _palm_with(at)
	landed[finger] = {"time": now.call(), "at": at, "plays": false}
	if others:
		for touch in others + [finger]:
			_ignore(touch)
	elif button:
		pressed[finger] = button
		# The others act when the finger lifts.
		if button in ["horn", "bell"]:
			sound.play_signal(button, follow.selected)
			hands.birds.hear(button, follow.selected)
		elif button.begins_with("pace "):
			_pull_lever(button)
		else:
			drawers.pick(button)
	elif speed:
		return
	else:
		var on_floor := view.camera.screen_to_ground(at)
		var raised := view.camera.screen_to_ground(at, Shapes.CAR_MIDDLE)
		landed[finger].plays = hands.plays_at(on_floor, raised)
		var partner := _same_hand(finger, at)
		if partner >= 0 and hands.is_on_carousel(partner) and hands.carousel.under(hands.layout.piece_at(view.camera.screen_to_ground(at))):
			partner = -1
		places[finger] = at
		bins.down(finger, at)
		if partner < 0:
			resting[finger] = true
			# Only a tap is for the button of a switch, so that a finger can draw or slide the floor from there.
			var switch := alternating.switch_at(at)
			if switch:
				pressed[finger] = "switch %d" % switch
			hands.down(finger, on_floor, raised, drawers.picked != "", drawers.picked)
			if hands.is_on_floor(finger):
				sliders[finger] = false
		elif partner not in pair:
			hands.cancel(partner)
			sliders.erase(partner)
			pressed.erase(partner)
			pair = [partner, finger]
			view_before_pair = [view.camera.middle, view.camera.cell]

func _pull_lever(button: String) -> void:
	follow.selected.set_step(int(button.trim_prefix("pace ")))

func _is_in_drawers(at: Vector2) -> bool:
	return not follow.hides and drawers.has_point(at)

func _take_toy(finger: int, at: Vector2) -> void:
	if not eraser.down(finger, at):
		drawers.down(finger, at)

## Returns whether the finger is still busy in a drawer.
func _take_out(finger: int, at: Vector2) -> bool:
	if not drawers.has(finger):
		return false
	var toy := drawers.move(finger, at)
	if toy in Drawers.ENGINES:
		hands.carry(finger, view.camera.screen_to_ground(at), Drawers.ENGINES.find(toy))
	elif toy and not hands.bring(finger, toy, view.camera.screen_to_ground(at)):
		_seek(toy)
	return drawers.has(finger)

## Shows the only one of this kind, instead of a second one. In a hand it is on the screen already.
func _seek(kind: String) -> void:
	var layout := hands.layout
	var id := layout.find(kind)
	if id:
		_stop_following()
		seek.start(func(): return layout.walkers[id].at if layout.walkers.has(id) else Vector2.INF, func(): layout.walkers[id].hop(), view.camera)
		return
	var trains := hands.trains
	for train in trains.all + trains.loose:
		for place in train.loads:
			var load: Dictionary = train.loads[place]
			if load.kind == kind:
				_stop_following()
				seek.start(func(): return trains.cars(train)[place.x].origin if train.loads.get(place) == load and (train in trains.all or train in trains.loose) else Vector2.INF,
					func():
						load.erase("from")
						load.jumps = Feel.JUMP_TIME, view.camera)

## The touches that are one palm with a new touch at this place, or nothing.
func _palm_with(at: Vector2) -> Array:
	var beside := func(touch, time, width): return now.call() - landed[touch].time <= time and landed[touch].at.distance_to(at) <= width
	var known := palm.keys().filter(beside.bind(Feel.HAND_TIME, Feel.HAND_WIDTH))
	if known:
		return known
	var near := landed.keys().filter(beside.bind(Feel.PALM_TIME, Feel.PALM_WIDTH))
	for touch in near:
		var others := near.filter(func(other): return other != touch and landed[other].at.distance_to(landed[touch].at) <= Feel.PALM_WIDTH)
		if others:
			return [touch] + others
	return []

func _ignore(touch: int) -> void:
	palm[touch] = true
	pressed.erase(touch)
	hands.cancel(touch)
	places.erase(touch)
	sliders.erase(touch)
	if touch in pair:
		pair.clear()
		if not _is_floor_in_use() and not follow.train:
			view.camera.look_at_floor(view_before_pair[0], view_before_pair[1])
			_floor_moved()

## The finger that landed on the floor just before and beside this place, or -1. Two that play on a musical track are no hand.
func _same_hand(finger: int, at: Vector2) -> int:
	# A finger that rests while the floor follows a train draws nothing yet, so a slow second finger can still make it a pinch.
	var time := Feel.HOLD_TIME if follow.train else Feel.HAND_TIME
	for other in landed:
		if other != finger and places.has(other) and not (landed[finger].plays and landed[other].plays) and now.call() - landed[other].time < time and places[other].distance_to(at) <= Feel.HAND_WIDTH:
			return other
	return -1

func _move(finger: int, at: Vector2) -> void:
	if tables:
		tables.move(finger, at)
		return
	if page:
		return
	if pressed.get(finger, "").begins_with("pace "):
		var button := _button_at(at)
		if button.begins_with("pace ") and button != pressed[finger]:
			pressed[finger] = button
			_pull_lever(button)
	if not places.has(finger):
		return
	var before: Vector2 = places[finger]
	places[finger] = at
	bins.move(finger, at)
	if eraser.has(finger):
		if eraser.move(finger, at):
			drawers.picked = ""
			queue_redraw()
		# On a floor that moves, pieces would come to the tip by themselves.
		if eraser.is_out():
			_stop_following()
		return
	if _take_out(finger, at):
		return
	if resting.has(finger) and at.distance_to(landed[finger].at) > Feel.REST_WIDTH:
		resting.erase(finger)
		if pressed.erase(finger):
			queue_redraw()
	if finger in pair:
		var other: Vector2 = places[pair[1] if finger == pair[0] else pair[0]]
		if not _is_floor_in_use() and not follow.train:
			view.camera.pull((before + other) / 2, (at + other) / 2, at.distance_to(other) / maxf(1, before.distance_to(other)))
			_floor_moved()
	elif sliders.has(finger):
		_slide_alone(finger, before)
	else:
		_point(finger)

## One finger slides the floor only while no other one is on the floor or in a drawer, and once it is certain that it is no palm.
func _slide_alone(finger: int, before: Vector2) -> void:
	if places.size() > 1 or sliders[finger] and follow.train or now.call() - landed[finger].time <= Feel.PALM_TIME:
		return
	if not sliders[finger]:
		if places[finger].distance_to(landed[finger].at) <= (Feel.SLIDE_WIDTH if follow.train else Feel.REST_WIDTH):
			return
		sliders[finger] = true
		_stop_following()
	view.camera.pull(before, places[finger])

## A finger draws only once it is certain that no second finger of the same hand follows.
func _point(finger: int) -> void:
	var at := view.camera.screen_to_ground(places[finger])
	var age: int = now.call() - landed[finger].time if landed.has(finger) else Feel.HAND_TIME
	if (age >= Feel.HAND_TIME or hands.is_on_carousel(finger)) and not _rests_while_following(finger):
		hands.move(finger, at, age >= Feel.HAND_TIME)
		_stop_following_a_line()
	if age >= Feel.HOLD_TIME and not pressed.has(finger) and resting.erase(finger):
		hands.hold(finger, at)

## The floor must not move away under a line or an eraser.
func _is_floor_in_use() -> bool:
	return hands.is_drawing() or eraser.is_out()

func _floor_moved() -> void:
	for finger in places:
		hands.floor_moved(finger, view.camera.screen_to_ground(places[finger]))

## While the floor follows a train, a finger counts from where it landed on the screen. Returns whether it still is there, and
## otherwise puts what it began on the floor that is there now.
func _rests_while_following(finger: int) -> bool:
	if not follow.train or not landed.has(finger) or hands.has_toy(finger) or hands.carousel.fingers.has(finger):
		return false
	var is_still: bool = places[finger].distance_to(landed[finger].at) <= Feel.REST_WIDTH
	# On a merry-go-round a finger goes along with that, and not with the screen.
	if is_still or hands.is_on_carousel(finger):
		return is_still
	var from := view.camera.screen_to_ground(landed[finger].at)
	if view.camera.screen_to_ground(places[finger]).distance_to(from) <= Feel.START:
		return true
	hands.floor_moved(finger, from)
	return false

func _stop_following_a_line() -> void:
	if follow.train and hands.is_drawing():
		_stop_following()

func _stop_following() -> void:
	if not follow.train:
		return
	follow.stop(view.camera)
	for finger in places:
		if not hands.strokes.has(finger) or not hands.strokes[finger].is_drawing:
			hands.floor_moved(finger, view.camera.screen_to_ground(places[finger]))
	queue_redraw()

func _deselect() -> void:
	_stop_following()
	follow.selected = null
	queue_redraw()

## The button of a train selects it and brings it into the middle. If it is there already, the button deselects it.
func _press_follow(color: int) -> void:
	var train: RefCounted = hands.trains.all.filter(func(on_track): return on_track.color == color)[0]
	if train == follow.train:
		_deselect()
		return
	follow.selected = train
	if not _is_floor_in_use():
		follow.start(train, hands.trains, view.camera)

func _follow(delta: float) -> void:
	if follow.selected and follow.selected not in hands.trains.all:
		_deselect()
	var shown := follow.shown(hands.trains)
	if shown != shown_menu:
		shown_menu = shown
		queue_redraw()
	if not follow.train:
		return
	var is_certain: bool = pair.all(func(finger): return now.call() - landed[finger].time > Feel.PALM_TIME)
	if follow.hand_slides(pair, places, is_certain):
		_stop_following()
	else:
		follow.advance(hands.trains, view.camera, delta)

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

## The pixels from a point to the side of the screen in this direction. At the left and the right the controls hide the floor, so
## there it counts from a little way into them.
func _room(at: Vector2, ahead: Vector2) -> float:
	if ahead.x:
		var inside := at.x if ahead.x < 0 else TableCamera.SCREEN.x - at.x
		return inside - drawers.covered(int(ahead.x > 0), at.y) + INTO_CONTROLS
	return at.y if ahead.y < 0 else TableCamera.SCREEN.y - at.y

func _let_go(finger: int) -> void:
	places.erase(finger)
	drawers.let_go(finger)
	eraser.let_go(finger)
	bins.let_go(finger)
	landed.erase(finger)
	resting.erase(finger)
	sliders.erase(finger)
	palm.erase(finger)
	if finger in pair:
		pair.clear()

func _up(finger: int, at: Vector2) -> void:
	if tables:
		var wish := tables.up(finger, at)
		if wish:
			_press(wish)
			# The second tap of a child must not land on what is there now.
			calm_until = now.call() + Feel.AFTER_MENU
		return
	if page:
		_press(page.up(finger, at))
		if not page:
			calm_until = now.call() + Feel.AFTER_MENU
		return
	if places.has(finger) and pressed.has(finger):
		var switch: String = pressed[finger]
		pressed.erase(finger)
		# While the floor follows a train, the button has gone on below the finger.
		if at.distance_to(landed[finger].at) <= Feel.REST_WIDTH and not hands.has_toy(finger):
			hands.cancel(finger)
			_let_go(finger)
			_press(switch)
			return
	if places.has(finger):
		places[finger] = at
		bins.move(finger, at)
		if _take_out(finger, at) and hands.is_out(drawers.below(finger)):
			_seek(drawers.below(finger))
		if _rests_while_following(finger):
			hands.floor_moved(finger, view.camera.screen_to_ground(at))
		hands.move(finger, view.camera.screen_to_ground(at))
		if _can_play(finger):
			hands.chimes.lift(finger, at)
		_stop_following_a_line()
		_find_over_bins()
		if hands.over_bin.has(finger):
			hands.throw_away(finger)
		elif hands.has_toy(finger) and _is_in_drawers(at):
			# The floor may have track below the drawer.
			hands.put_away(finger)
		else:
			hands.up(finger, view.camera.screen_to_ground(at))
	_let_go(finger)
	var button: String = pressed.get(finger, "")
	pressed.erase(finger)
	if button and button == _button_at(at):
		_press(button)

func _button_at(at: Vector2) -> String:
	var all := follow.eyes()
	for bin in bins.shown(hands):
		all["bin %d" % bin] = Bins.PLACES[bin]
	if not follow.hides:
		if needs_exit:
			all["exit"] = EXIT
		if speed:
			all.merge(Speed.buttons())
		else:
			all.merge(follow.buttons(hands.trains.all))
			all.merge(Drawers.buttons())
			if not _can_take_back():
				all.erase("take back")
			all.shelf = follow.shelf(hands.trains.all)
	for button in all:
		if all[button].has_point(at):
			return button
	return ""

## Must follow whenever a finger has moved, before anybody asks where its toy would land.
func _find_over_bins() -> void:
	hands.over_bin.clear()
	var shown := bins.shown(hands)
	for finger in places:
		if hands.has_toy(finger) and Bins.bin_at(places[finger]) in shown:
			hands.over_bin[finger] = Bins.bin_at(places[finger])

func _can_take_back() -> bool:
	return cleared != "" or hands.can_take_back()

func _press(button: String) -> void:
	match button:
		"exit":
			_quit()
		"clear":
			_leave_speed()
			_leave_settings()
			if not _keep_before_clear():
				_open_tables()
				tables.say(Saved.NO_ROOM)
				return
			_leave_tables()
			if not Saved.is_empty(hands):
				cleared = Saved.to_text(hands)
			_drop_fingers()
			_deselect()
			hands.clear()
			view.camera.show_all([])
		"take back":
			if cleared:
				_change_table(Saved.from_text(cleared))
			else:
				hands.take_back()
		"sound":
			sound.toggle()
		"night":
			has_night = not has_night
			# So one sees at once what it does.
			day_time = Night.DAY if has_night else 0.0
			_keep_setting("table", "night", has_night)
		"crashes":
			_let_crash(not hands.trains.crashes)
			_keep_setting("trains", "crash", hands.trains.crashes)
		"sizes":
			Sizes.show(Sizes.next())
			_keep_setting("toys", "size", Sizes.shown)
		"show all":
			if not _is_floor_in_use():
				_stop_following()
				view.camera.show_all(_cells())
				_floor_moved()
		"speed":
			if not speed:
				_leave_tables()
				_leave_settings()
				_drop_fingers()
				_stop_following()
				speed = Speed.new(view)
				add_child(speed)
		"back":
			_leave_speed()
		"tables":
			_leave_speed()
			_leave_settings()
			_open_tables()
		"settings":
			_leave_speed()
			_leave_tables()
			_open_settings()
		"close":
			_leave_tables()
			_leave_settings()
		"keep":
			_keep_in_new_place()
		"bring back":
			Saved.bring_back(hands)
			tables.look_again()
		"turn":
			hands.trains.reverse(follow.selected)
		"fewer":
			hands.trains.take_wagon(follow.selected)
		"more":
			hands.trains.add_wagon(follow.selected)
		"kind":
			hands.trains.change_wagon(follow.selected)
		"caboose":
			hands.trains.change_caboose(follow.selected)
		"deselect":
			_deselect()
		"eye 0", "eye 1":
			follow.hides = not follow.hides
		_:
			if button.begins_with("go on "):
				_go_on_with(int(button.trim_prefix("go on ")))
			elif button.begins_with("throw away "):
				_throw_away(int(button.trim_prefix("throw away ")))
			elif speed and button.begins_with("setting "):
				speed.choose(int(button.trim_prefix("setting ")))
			elif button.begins_with("drawer "):
				drawers.press(int(button.get_slice(" ", 1)), int(button.get_slice(" ", 2)), now.call())
			elif button.begins_with("switch "):
				var id := int(button.trim_prefix("switch "))
				if hands.layout.pieces.has(id):
					hands.layout.let_alternate(id, not hands.layout.pieces[id].get("alternates", false))
			elif button.begins_with("follow "):
				_press_follow(int(button.trim_prefix("follow ")))
	if page:
		page.show_states(_settings())
	queue_redraw()

func _keep_setting(section: String, key: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load(Sound.path)
	settings.set_value(section, key, value)
	settings.save(Sound.path)

func _change_table(table: Hands) -> void:
	_drop_fingers()
	_deselect()
	var crashes := hands.trains.crashes
	hands = table
	cleared = ""
	view.camera.show_all(_cells())
	_let_crash(crashes)

func _open_tables() -> void:
	if tables:
		return
	_drop_fingers()
	_stop_following()
	Saved.check_place(hands)
	_save()
	tables = Tables.new(hands, view.picture_of(hands, _cells()))
	add_child(tables)
	# Nothing of it is seen.
	get_viewport().disable_3d = true

func _leave_tables() -> void:
	if tables:
		tables.free()
		tables = null
		get_viewport().disable_3d = false

func _settings() -> Dictionary:
	return {"night": has_night, "crashes": hands.trains.crashes, "sound": sound.is_on, "sizes": Sizes.shown}

func _open_settings() -> void:
	if page:
		return
	_drop_fingers()
	_stop_following()
	page = SettingsPage.new()
	page.show_states(_settings())
	add_child(page)
	# Nothing of it is seen.
	get_viewport().disable_3d = true

func _leave_settings() -> void:
	if page:
		page.free()
		page = null
		get_viewport().disable_3d = false

## A table with a place is there first, and then the floor is empty. Returns false if that cannot be written.
func _keep_before_clear() -> bool:
	Saved.check_place(hands)
	if not hands.place:
		return true
	# A train in a hand is saved where it stood, so the picture shows it there.
	var table := Saved.from_text(Saved.to_text(hands))
	return Saved.save_in(hands.place, hands, view.picture_of(table, _cells(table))) and Saved.write(Hands.new())

## The old place keeps the table as it is now, and play goes on in the new one.
func _keep_in_new_place() -> void:
	if hands.place and not Saved.save_in(hands.place, hands, tables.picture) or not Saved.save_in(tables.plus, hands, tables.picture):
		tables.say(Saved.NO_ROOM)
		return
	hands.place = tables.plus
	_save()
	tables.look_again()

func _go_on_with(place: int) -> void:
	var found := Saved.go_on_with(place, hands, tables.picture)
	if found.trouble:
		tables.say(found.trouble)
		return
	_leave_tables()
	_change_table(found.hands)

func _throw_away(place: int) -> void:
	# If the last save failed, the file of the floor may still name this place, and would go over the next table in it after a restart.
	if save_at >= 0 and not _save() or not Saved.throw_away(place):
		tables.say(Saved.NO_ROOM)
		return
	tables.look_again()

## The places on the floor below all fingers and erasers.
func _pointers() -> Array:
	return (places.values() + eraser.places_out()).map(func(at): return view.camera.screen_to_ground(at))

func _slides(finger: int) -> bool:
	return finger in pair or sliders.get(finger, false)

## Whether the finger is on the floor and does nothing else.
func _can_play(finger: int) -> bool:
	return landed.has(finger) and hands.is_idle(finger) and not _slides(finger)

func _play_fingers(on: Hands, delta: float) -> void:
	var fingers := {}
	for finger in places:
		if _slides(finger):
			on.chimes.pass_over(finger, places[finger])
		if _slides(finger) or _can_play(finger):
			fingers[finger] = places[finger]
	on.chimes.advance(delta, fingers)

func _leave_speed() -> void:
	if speed:
		speed.free()
		speed = null

func _process(delta: float) -> void:
	_offer_menu()
	_keep_table()
	if tables or page:
		sound.follow(hands, delta, false, null)
		return
	if speed:
		speed.advance(delta)
	else:
		_glide(delta)
		for finger in places:
			_point(finger)
		var faded := hands.fading.duplicate()
		eraser.advance(hands, view.camera, now.call(), func(at): return _is_in_drawers(at) or _button_at(at) != "")
		if hands.fading != faded:
			queue_redraw()
		drawers.advance(delta, now.call())
	_find_over_bins()
	var bins_now := bins.shown(hands)
	if shown_bins != bins_now:
		shown_bins = bins_now
		queue_redraw()
	var active := speed.hands if speed else hands
	# A long frame must not throw a train across the table.
	active.trains.advance(minf(delta, 0.05))
	active.rescue.advance(minf(delta, 0.05), _pointers())
	active.walkers.advance(minf(delta, 0.05), _pointers())
	active.measure(delta)
	active.ball.advance(minf(delta, 0.05), active.waiting())
	active.carousel.advance(minf(delta, 0.05), active.waiting())
	active.visits.advance(minf(delta, 0.05))
	active.herding.advance(minf(delta, 0.05), active.waiting())
	active.feeding.advance(minf(delta, 0.05), active.waiting())
	active.riders.advance(minf(delta, 0.05), active.waiting(), active.touched_places())
	active.work_cranes(minf(delta, 0.05))
	active.cars.advance(minf(delta, 0.05), active.waiting())
	active.boats.advance(minf(delta, 0.05), active.waiting())
	active.mills.advance(minf(delta, 0.05))
	active.motion.advance(minf(delta, 0.05))
	active.woofs.advance(minf(delta, 0.05))
	_play_fingers(active, minf(delta, 0.05))
	active.move_birds(minf(delta, 0.05), _pointers())
	if not speed:
		_follow(minf(delta, 0.05))
		if seek.advance(view.camera, minf(delta, 0.05), not _is_floor_in_use() and not follow.train):
			_floor_moved()
	if speed or follow.hides:
		alternating.hide_all()
	else:
		alternating.show_over(hands.layout, view.camera, _covers() + follow.eyes().values() + shown_bins.map(func(bin): return Bins.PLACES[bin]))
	sound.follow(active, delta, speed == null, follow.train)
	view.show_controls(speed.drawers if speed else drawers, active, follow.shelf(active.trains.all))
	view.show_erasers(eraser)
	view.show_bins(shown_bins, hands)
	view.present(active, speed.shows_controls() if speed else not follow.hides)
	if speed:
		view.show_night(float(speed.is_at_night()), active)
	else:
		day_time += minf(delta, 0.05)
		view.show_night(Night.level_at(day_time) if has_night else 0.0, active, places.values())

func _needs_first_step() -> bool:
	return hands.layout.pieces.is_empty() and hands.trains.loose.is_empty() and not trouble

## What to do on an empty table, for people at both long sides.
func _draw_first_step() -> void:
	var words := ["%s is picked." % drawers.picked.capitalize(), "Draw with a finger!"] if drawers.picked else ["Tap the track piece", "to build track."]
	Paint.box(self, Rect2(610, 340, 700, 400), Color(Paint.DARK, 0.85), 32)
	for turn in [0.0, PI]:
		draw_set_transform(TableCamera.SCREEN / 2, turn)
		for line in 2:
			Paint.text(self, Vector2(0, 65 + line * 75), words[line], 60, 700, Paint.CHALK)
	draw_set_transform(Vector2.ZERO)
	if drawers.picked:
		return
	for side in Drawers.SIDES:
		var piece := Drawers.tool(side, "track")
		var toward := 1 if side == 0 else -1
		var tip := piece.get_center() + Vector2(toward * 74, 0)
		# An open drawer would hide the piece from the arrow.
		if drawers.covered(side, tip.y) > piece.size.x + Drawers.BESIDE:
			continue
		draw_line(tip + Vector2(toward * 40, 0), tip + Vector2(toward * 200, 0), Paint.PICKED, 26)
		draw_colored_polygon([tip, tip + Vector2(toward * 60, -44), tip + Vector2(toward * 60, 44)], Paint.PICKED)

func _draw() -> void:
	follow.draw_eyes(self, pressed.values())
	if follow.hides:
		return
	if needs_exit:
		Paint.button(self, EXIT, "Exit", "exit" in pressed.values())
	if speed:
		Paint.button(self, Speed.BACK, "Back", "back" in pressed.values())
	else:
		for id in hands.fading:
			if hands.layout.pieces.has(id):
				Paint.erase_frame(self, view.rect_of(hands, id))
		follow.draw(self, hands.trains, pressed.values(), _can_take_back())
		if _needs_first_step():
			_draw_first_step()
	for line in trouble.size():
		Paint.text(self, Vector2(960, 500 + line * 70), trouble[line], 56, 700, Paint.CHALK)

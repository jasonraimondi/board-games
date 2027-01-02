extends SceneTree

## When night comes, what shines in it, and what lies over it.

const Castle := preload("res://tests/castle.gd")
const Night := preload("res://night.gd")
const Saved := preload("res://saved.gd")
const Sound := preload("res://sound.gd")
const Speed := preload("res://speed.gd")
const TableCamera := preload("res://table_camera.gd")

var check := preload("res://tests/check.gd").new()
var main: Node2D

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://night-test.json"
	Sound.path = "user://night-test.cfg"
	for test in [_level, _clock, _tried, _always_day, _page, _by_day, _shines, _rescue, _order, _speed]:
		_forget()
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		main.set_process(false)
		if test != _tried:
			main._process(0)
		test.call()
		main.free()
	_forget()
	check.finish(self, "Night")

func _forget() -> void:
	for file in [Saved.path, Saved.path + ".new", Sound.path]:
		DirAccess.remove_absolute(file)

func _play(seconds: float) -> void:
	for i in roundi(seconds * 20):
		main._process(0.05)

func _level() -> void:
	for moment in [[0, 0.0], [479, 0.0], [500, 0.5], [521, 1.0], [759, 1.0], [780, 0.5], [801, 0.0], [1279, 0.0], [1321, 1.0]]:
		check.same(Night.level_at(moment[0]), moment[1], "how dark it is after %d seconds" % moment[0])

func _clock() -> void:
	_play(479)
	check.same([main.view.night.visible, main.view.night.level], [false, 0.0], "it is day for eight minutes without a touch")
	_play(42)
	check.same([main.view.night.visible, main.view.night.level], [true, 1.0], "then it gets dark by itself")
	_play(280)
	check.same([main.view.night.visible, main.view.night.level], [false, 0.0], "and light again")

## So that neither the first dusk nor a moment of play has a long frame.
func _tried() -> void:
	var seen := []
	for i in 30:
		main._process(0.01)
		if main.view.night.visible:
			seen.append([i, main.view.night.level <= 0.002, main.view._headlights.visible])
	check.same(seen, [[0, true, true]], "only the first frame draws the night by day, too pale to see")

func _always_day() -> void:
	main.has_night = false
	main.day_time = Night.DAY + Night.DUSK + 1
	_play(1)
	check.same(main.view.night.visible, false, "no night comes if it is switched off")

func _page() -> void:
	_play(2)
	main.day_time = Night.DAY - 1
	main._press("tables")
	_play(10)
	main._press("close")
	_play(0.5)
	check.same(main.view.night.visible, false, "the time of day stands still while the page of the tables is open")
	_play(1)
	check.same(main.view.night.visible, true, "and goes on after that")

func _nodes_of_night(node: Node = main.view) -> Array:
	var found := [node] if node is VisualInstance3D and node.layers == Night.LAYER else []
	for child in node.get_children():
		found.append_array(_nodes_of_night(child))
	return found

func _seen() -> int:
	return _nodes_of_night().filter(func(node): return node.is_visible_in_tree()).size()

func _find_all_glass() -> void:
	while main.view.find_glass():
		pass

func _by_day() -> void:
	main.hands.layout.put("house", Vector2i(4, 4), 0)
	for x in range(0, 8):
		main.hands.layout.put("straight", Vector2i(x, 7), 0)
	Castle.place(main.hands, Vector2(4, 7.5), 2)
	main.hands.layout.put("shepherd", Vector2i(10, 2), 0)
	_play(2)
	main.hands.visits.heart = 0.5
	main.view.present(main.hands)
	check.yes(main.view._heart.visible, "a heart is over the shepherd")
	check.same([_seen(), main.view.night._picture.render_target_update_mode], [0, SubViewport.UPDATE_DISABLED], "by day nothing of the night is drawn")
	check.same(main.view._glows.size(), 0, "and no toy was searched for glass")
	main.day_time = Night.DAY + Night.DUSK
	main._process(0.01)
	check.same([_seen() > 1, main.view.night._picture.render_target_update_mode], [true, SubViewport.UPDATE_ALWAYS], "at night it is")
	check.yes(main.view._unsearched.size() > 200, "one frame searches few toys, so that none is long")
	_find_all_glass()
	main._process(0.01)
	main.day_time = 0
	main._process(0.01)
	check.same([_seen(), main.view.night._picture.render_target_update_mode], [0, SubViewport.UPDATE_DISABLED], "and in the next morning nothing again")

func _shines() -> void:
	for piece in [["castle", 2, 8, 0], ["house", 12, 2, 0], ["crane", 10, 8, 0], ["shed", 14, 8, 0], ["wash", 18, 8, 0], ["end_stop", 21, 8, 0], ["tree", 1, 1, 0], ["shepherd", 20, 3, 0]]:
		check.yes(main.hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3]) > 0, "a %s fits" % piece[0])
	main.hands.cranes.advance(0.01)
	main.day_time = Night.DAY + Night.DUSK
	main._process(0.01)
	_find_all_glass()
	var view: Node3D = main.view
	for shape in ["castle", "house", "shed", "end_stop"]:
		check.yes(view._glows.has(view._track[shape]) and view._glows[view._track[shape]].visible, "a %s on the table shines at once" % shape)
	check.yes(view._glows[view._rails_view.shapes.crane_arm].visible, "so does the cabin of the crane")
	check.yes(not view._glows.has(view._track.tree), "a tree does not")
	# Each has a bright spot on the map at its own place.
	for place in [["castle", Vector2(4.5, 6.5)], ["crane", Vector2(11.5, 8.3)], ["shed", Vector2(13.9, 8.5)], ["wash", Vector2(19.5, 8.5)]]:
		var on_screen: Vector2 = view.camera.ground_to_screen(place[1])
		check.yes(view.night._map.lamps.any(func(lamp): return lamp[0].distance_to(on_screen) < lamp[1].x and lamp[3] >= 0.5), "a lamp shines at the %s" % place[0])
	check.yes(not view.night._map.lamps.any(func(lamp): return lamp[0].distance_to(view.camera.ground_to_screen(Vector2(1.5, 1.5))) < lamp[1].x), "and none at the tree")
	var shepherd: RefCounted = main.hands.layout.walkers[main.hands.layout.find("shepherd")]
	for at in [Vector2(20.5, 3.5), Vector2(17, 4)]:
		shepherd.at = at
		view.show_night(1, main.hands)
		check.yes(view.night._map.lamps.any(func(lamp): return lamp[0].distance_to(view.camera.ground_to_screen(at)) < 20 and lamp[3] >= 0.3), "a light goes with the shepherd to %s" % at)
	main.hands.bring(1, "castle", Vector2(8, 3))
	view.present(main.hands)
	view.show_night(1, main.hands)
	check.yes(view._glows.has(view._held.castle) and view._glows[view._held.castle].visible, "the windows of a castle in a hand shine")

func _beams() -> int:
	return main.view.night._map.lamps.filter(func(lamp): return lamp[4]).size()

func _rescue() -> void:
	for x in range(0, 16):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	Castle.place(main.hands, Vector2(4, 5.5), 2)
	main.day_time = Night.DAY + Night.DUSK
	main._process(0.01)
	check.same([_beams(), main.view._headlights.multimesh.visible_instance_count], [1, 1], "an engine has a headlight")
	main.hands.rescue.cars = [Transform2D(0, Vector2(12, 5.5)), Transform2D(0, Vector2(11, 5.5))] as Array[Transform2D]
	main.hands.rescue.heights = [Vector2.ZERO, Vector2.ZERO] as Array[Vector2]
	main.view.present(main.hands)
	main.view.show_night(1, main.hands)
	check.same([_beams(), main.view._headlights.multimesh.visible_instance_count], [2, 2], "and so has the rescue train")

## How far a point lies from the eye.
func _depth(at: Vector3) -> float:
	return -(main.view.camera.global_transform.affine_inverse() * at).z

func _order() -> void:
	main.day_time = Night.DAY + Night.DUSK
	main.hands.layout.put("castle", Vector2i(5, 8), 0)
	for cell in [TableCamera.CELL_NEAR, 110.0, TableCamera.CELL_FAR]:
		# The eye is as high as it can be over the castle, whose towers then are the nearest to it.
		main.view.camera.look_at_floor(Vector2(7.5, 2), cell)
		main._process(0.01)
		var veil: float = _depth(main.view.night._veil.global_position)
		var controls: float = _depth(main.view._cabinet._edge.global_position)
		var bins: float = _depth(main.view._bin_tray.global_position)
		var tower := _depth(Vector3(7.48, 3.6, 6.36))
		check.yes(controls < bins and bins < veil and veil < tower, "at %d pixels for a cell, racks (%.2f), bins (%.2f), night (%.2f) and tower (%.2f) lie behind each other" % [cell, controls, bins, veil, tower])

func _speed() -> void:
	main.day_time = Night.DAY + Night.DUSK
	main._press("speed")
	main._process(0.01)
	check.same(main.view.night.visible, false, "the speed test is by day")
	main._press("setting 9")
	main._process(0.01)
	check.same([Speed.ROWS[9], main.view.night.level], ["At night", 1.0], "but for its last row")
	check.same(main.view._unsearched, [], "for which all glass is found before")
	check.yes(Speed.PANEL.encloses(Speed.buttons()["setting 9"]), "and that is on the panel")
	main._press("back")
	check.same(main.day_time, Night.DAY + Night.DUSK, "the time of day stood still")

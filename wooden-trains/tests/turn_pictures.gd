extends SceneTree

## Opens a window and saves pictures of trains on the tight curve, the short bends and the wide curve to a folder.

const Hands := preload("res://hands.gd")
const Saved := preload("res://saved.gd")
const View := preload("res://view.gd")
const PIECES := [["wide_curve", 3, 1, 0], ["curve", 3, 2, 0], ["tight_curve", 10, 1, 0], ["tight_curve", 17, 1, 0], ["tight_curve", 17, 2, 1],
	["short_right", 11, 7, 0], ["short_left", 15, 8, 0]]
## Straights from one cell to another.
const LINES := [[0, 1, 2, 1], [5, 4, 5, 9], [0, 2, 2, 2], [4, 4, 4, 9], [7, 1, 9, 1], [10, 2, 10, 5], [13, 1, 16, 1], [13, 2, 16, 2], [7, 7, 10, 7], [13, 8, 14, 8], [17, 7, 18, 7]]
## Where trains stand, one on each kind of turn.
const TRAINS := [Vector2(4.7, 2.1), Vector2(4.1, 2.9), Vector2(10.4, 1.6), Vector2(18, 2), Vector2(12, 8), Vector2(16, 8)]
## Two rings side by side, and a small one of tight curves and short bends inside them.
const RINGS := [["wide_curve", 13, 0, 0], ["wide_curve", 15, 6, 1], ["wide_curve", 2, 8, 2], ["wide_curve", 0, 2, 3],
	["curve", 13, 1, 0], ["curve", 14, 6, 1], ["curve", 2, 7, 2], ["curve", 1, 2, 3],
	["tight_curve", 11, 4, 0], ["tight_curve", 11, 5, 1], ["tight_curve", 3, 4, 2], ["tight_curve", 3, 3, 3], ["short_right", 7, 3, 0], ["short_right", 6, 5, 2]]
const RING_LINES := [[3, 0, 12, 0], [3, 1, 12, 1], [3, 7, 12, 7], [3, 8, 12, 8], [0, 3, 0, 5], [1, 3, 1, 5], [14, 3, 14, 5], [15, 3, 15, 5],
	[4, 3, 6, 3], [9, 4, 10, 4], [7, 5, 10, 5], [4, 4, 4, 4]]
const RING_TRAINS := [Vector2(14.2, 1.1), Vector2(13.6, 1.9), Vector2(11.9, 5), Vector2(1.2, 7.7)]

var folder := ""

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	var view := View.new()
	root.add_child(view)
	var hands := Hands.new()
	_lay(hands, PIECES, LINES, TRAINS)
	view.camera.look_at_floor(Vector2(9.5, 5), 100)
	for title in 6:
		view.present(hands, false)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/turns-%d.png" % [folder, title])
		for i in 9:
			hands.trains.advance(1 / 60.0)
	view.free()
	await _box()
	print("Turn pictures saved")
	quit()

func _lay(hands: Hands, pieces: Array, lines: Array, trains: Array) -> void:
	for piece in pieces:
		if not hands.layout.put(piece[0], Vector2i(piece[1], piece[2]), piece[3]):
			push_error("No room for a %s" % piece[0])
	for line in lines:
		for x in range(line[0], line[2] + 1):
			for y in range(line[1], line[3] + 1):
				hands.layout.put("straight", Vector2i(x, y), 0 if line[1] == line[3] else 1)
	for at in trains:
		var train := hands.trains.landing(at)
		if train:
			train.color = hands.next_color()
			train.goes = true
			hands.trains.add(train)
		else:
			push_error("No train at %s" % at)

## The whole screen, with the turns in the left box and the other track in the right one, and then with the end of both lists.
func _box() -> void:
	Saved.path = "user://turn-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	var main: Node2D = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	_lay(main.hands, RINGS, RING_LINES, RING_TRAINS)
	main.view.camera.look_at_floor(Vector2(8, 4.6), 86)
	for title in ["box", "box-slid"]:
		if title == "box":
			main._press("tab 1 1")
		else:
			main.boxes.slid = [600.0, 488.0]
		for i in 10:
			main._process(1 / 60.0)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/turns-%s.png" % [folder, title])
	main.free()
	DirAccess.remove_absolute(Saved.path)

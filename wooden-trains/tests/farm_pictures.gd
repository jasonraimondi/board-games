extends SceneTree

## Opens a window and saves pictures of a herd that the shepherd brings in and of animals that a farmer feeds to a folder.

const Feeding := preload("res://feeding.gd")
const Fences := preload("res://tests/fences.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const STEP := 1 / 60.0
const GATE := Vector2i(10, 6)
const AROUND := [["barn", 12, 9], ["tree", 2, 4], ["round_tree", 2, 9], ["house", 16, 2], ["bush", 8, 10], ["tree", 18, 7], ["round_tree", 13, 2]]

var folder := ""
var main: Node2D

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://farm-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	_farm([["shepherd", 14.5, 8.5, 180], ["sheep", 13.4, 5.2, 200], ["sheep", 15.3, 6.3, 90], ["sheep", 16.6, 7.3, 10], ["sheep", 14.8, 3.6, 10], ["sheep", 17.2, 5.2, 10], ["cow", 4.6, 7.4, 0], ["girl", 17, 9.6, 180]])
	main.hands.layout.change_way(main.hands.layout.fence_at(GATE))
	_until(func(): return main.hands.herding.members.any(func(one): return one.is_in))
	await _picture("herding", Vector2(11.2, 5.9), 118)
	_until(func(): return main.hands.visits.heart > 0.9 and main.hands.visits.heart < 1.2)
	await _picture("herd-is-in", Vector2(9.6, 6), 108)
	for scale in Sizes.SCALES:
		Sizes.show(scale)
		var name: String = scale.replace(" ", "-")
		_farm([["farmer", 9.6, 9.9, 0], ["sheep", 5.5, 6.2, 200], ["sheep", 8.4, 5.3, 90], ["cow", 7.0, 5.2, 10], ["pig", 8.5, 7.2, 180], ["horse", 14, 5.5, 180], ["duck", 13.6, 8.2, 180]])
		_until(func(): return _meal() and _meal().state == Feeding.THROWS and _meal().clock > 0.3)
		await _picture("farmer-throws-%s" % name, _meal().at, 150)
		var at: Vector2 = _meal().at + Vector2(0, 0.3)
		_until(func(): return _meal() and _meal().guests.values().all(func(guest): return guest.it.eats > 1))
		await _picture("animals-eat-%s" % name, at, 190)
		_until(func(): return main.hands.feeding.hearts and main.hands.feeding.hearts[0].age > 0.6)
		await _picture("small-hearts-%s" % name, at, 190)
	DirAccess.remove_absolute(Saved.path)
	print("Farm pictures saved")
	quit()

func _meal() -> RefCounted:
	return main.hands.feeding.meals.values()[0] if main.hands.feeding.meals else null

## A field with a shut gate beside a track, and toys as [kind, x, y, degrees].
func _farm(toys: Array) -> void:
	seed(5)
	main._press("clear")
	var layout: RefCounted = main.hands.layout
	for x in range(-6, 24):
		layout.put("straight", Vector2i(x, 1), 0)
	Fences.draw(main.hands, [Vector2(3.5, 3.5), Vector2(10.5, 3.5), Vector2(10.5, 8.5), Vector2(3.5, 8.5), Vector2(3.5, 4.5)])
	layout.take(layout.fence_at(GATE))
	layout.put("gate", GATE, 1)
	for toy in AROUND:
		layout.put(toy[0], Vector2i(toy[1], toy[2]), 0)
	for toy in toys:
		layout.stand(layout.put(toy[0], Vector2i(Vector2(toy[1], toy[2]).floor()), 0), Vector2(toy[1], toy[2]), deg_to_rad(toy[3]))

func _until(done: Callable) -> void:
	for i in 60 * 90:
		if done.call():
			return
		main._process(STEP)
	push_error("This never came")

func _picture(title: String, middle: Vector2, cell: float) -> void:
	main.view.camera.look_at_floor(middle, cell)
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

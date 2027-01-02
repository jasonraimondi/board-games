extends SceneTree

## Opens a window and saves pictures of fences, their gates and the rack with their tool to a folder.

const Fences := preload("res://tests/fences.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")

var folder := ""
var main: Node2D
var clock := 1000

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://fence-pictures-test.json"
	DirAccess.remove_absolute(Saved.path)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_farm()
	main.view.camera.look_at_floor(Vector2(8.5, 5.5), 100)
	main._press("drawer 0 2")
	main.drawers.pick("fence 0")
	await _picture("fence-rack", 20)
	main.drawers.pick("fence 0")
	main._press("drawer 0 2")
	main.view.camera.look_at_floor(Vector2(6.5, 4.7), 150)
	await _picture("fence-field", 20)
	main._press("clear")
	_crossings()
	main.view.camera.look_at_floor(Vector2(7.5, 5), 130)
	await _picture("fence-road", 12)
	main._press("clear")
	_buildings()
	main.view.camera.look_at_floor(Vector2(7, 5), 130)
	for scale in Sizes.SCALES:
		Sizes.show(scale)
		await _picture("fence-buildings-%s" % scale.replace(" ", "-"))
	DirAccess.remove_absolute(Saved.path)
	print("Fence pictures saved")
	quit()

func _put(toys: Array) -> void:
	for toy in toys:
		main.hands.layout.lay({"kind": toy[0], "cell": Vector2i(toy[1], toy[2]), "turn": toy[3], "way": toy[4] if toy.size() > 4 else 0})

func _farm() -> void:
	Fences.draw(main.hands, [Vector2(3.5, 2.5), Vector2(9.5, 2.5), Vector2(9.5, 7.5), Vector2(3.5, 7.5), Vector2(3.5, 4.5)])
	Fences.draw(main.hands, [Vector2(6.5, 2.5), Vector2(6.5, 7.5)])
	for cell in [Vector2i(5, 7), Vector2i(8, 7)]:
		main.hands.layout.take(main.hands.layout.fence_at(cell))
	_put([["gate", 5, 7, 0, 1], ["gate", 8, 7, 0, 0], ["cow", 4, 4, 0], ["horse", 5, 5, 2], ["sheep", 7, 4, 1], ["sheep", 8, 5, 0], ["pig", 8, 3, 2], ["farmer", 6, 9, 3], ["girl", 10, 5, 2],
		["barn", 11, 1, 0], ["tree", 2, 1, 0], ["bush", 11, 7, 0]])

func _crossings() -> void:
	Fences.draw(main.hands, [Vector2(3.5, 1.5), Vector2(11.5, 1.5), Vector2(11.5, 8.5), Vector2(3.5, 8.5), Vector2(3.5, 3.5)])
	Roads.draw(main.hands, [Vector2i(7, -1), Vector2i(7, 10)])
	for x in range(0, 15):
		main.hands.layout.put("straight", Vector2i(x, 5), 0)
	_put([["car", 7, 0, 1], ["cow", 5, 3, 0], ["sheep", 9, 6, 2], ["house", 9, 3, 0]])
	var train: RefCounted = main.hands.trains.landing(Vector2(1.5, 5.5))
	train.color = main.hands.next_color()
	train.goes = true
	main.hands.trains.add(train)

func _buildings() -> void:
	_put([["house", 2, 2, 0], ["barn", 8, 1, 0], ["windmill", 11, 5, 0], ["station", 5, 8, 0], ["house", 1, 5, 1]])
	Fences.draw(main.hands, [Vector2(3.5, 2.5), Vector2(8.5, 2.5)])
	Fences.draw(main.hands, [Vector2(9.5, 2.5), Vector2(11.5, 2.5), Vector2(11.5, 7.5), Vector2(7.5, 7.5)])
	Fences.draw(main.hands, [Vector2(5.5, 7.5), Vector2(1.5, 7.5), Vector2(1.5, 6.5)])
	Fences.draw(main.hands, [Vector2(1.5, 5.5), Vector2(1.5, 3.5), Vector2(2.5, 3.5), Vector2(2.5, 2.5)])
	Fences.draw(main.hands, [Vector2(6.5, 7.5), Vector2(6.5, 4.5)])
	_put([["cow", 4, 5, 0], ["sheep", 9, 4, 1]])

func _picture(title: String, frames := 0) -> void:
	for i in frames:
		clock += 33
		main._process(0.033)
	main._process(0.0)
	main.queue_redraw()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

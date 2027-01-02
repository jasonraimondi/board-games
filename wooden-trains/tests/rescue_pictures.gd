extends "res://tests/rail_pictures.gd"

## Opens a window and saves pictures of one rescue at six moments to a folder, and says how long its frames take.

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	seed(4)
	Saved.path = "user://pictures-test.json"
	Sound.path = "user://pictures-test.cfg"
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	main.hands.trains.let_crash(true)
	await _one_rescue()
	main.free()
	for file in [Saved.path, Sound.path]:
		DirAccess.remove_absolute(file)
	print("Rescue pictures saved")
	quit()

func _look(name: String) -> void:
	main.view.camera.look_at_floor(Vector2(7.5, 9.6), 210)
	await _picture(name)

func _one_rescue() -> void:
	_ring()
	_put("station", 3, 0)
	_put("tunnel", 9, 0)
	_fill_up()
	for thing in [["house", 8, 5], ["tree", 13, 5], ["tree", 2, 8], ["bush", 2, 3], ["round_tree", 13, 8], ["windmill", 5, 3], ["barn", 10, 2]]:
		_put(thing[0], thing[1], thing[2])
	var left := _train(Vector2(4.5, 10.5), [Stock.BOX, Stock.FLAT], 1)
	var right := _train(Vector2(12, 10.5), [Stock.COACH, Stock.FLAT], -1)
	main.hands.trains.put_on(left, Vector2i(2, 0), {"kind": "cow"})
	main.hands.trains.put_on(right, Vector2i(2, 0), {"kind": "truck"})
	var hands: RefCounted = main.hands
	var rescue: RefCounted = hands.rescue
	_until(func(): return hands.trains.loose.size() == 2)
	_wait(1.5)
	await _look("rescue-1-after-the-crash")
	_until(func(): return not rescue.cars.is_empty())
	_wait(0.35)
	await _look("rescue-2-comes")
	_until(func(): return hands.trains.all.size() == 1)
	_wait(0.9)
	await _look("rescue-3-hook-at-the-car")
	_wait(0.95)
	await _look("rescue-4-lifts")
	main._press("show all")
	await _picture("rescue-whole-table")
	_wait(1.15)
	await _look("rescue-5-others-hop")
	_until(func(): return rescue.in_air(hands.trains.all[0]).is_empty())
	_until(func(): return rescue.cars.is_empty())
	_wait(0.25)
	await _look("rescue-6-gone")
	_until(func(): return not rescue.cars.is_empty())
	var times := []
	while rescue.cars:
		var began := Time.get_ticks_usec()
		main._process(STEP)
		times.append((Time.get_ticks_usec() - began) / 1000.0)
		await process_frame
	times.sort()
	print("A frame of a rescue costs the game %.2f ms, and at most %.2f ms in 95 of 100" % [times[times.size() / 2], times[times.size() * 95 / 100]])
	_until(func(): return hands.trains.all.size() == 2 and not rescue.is_at_work())
	await _look("rescue-7-both-back")

func _wait(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		main._process(STEP)

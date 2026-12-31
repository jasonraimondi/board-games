extends SceneTree

## Opens a window and saves pictures of whole games to a folder.

const Bot := preload("res://tests/bot.gd")
const Saved := preload("res://saved.gd")

var folder := ""
var main: Node2D

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	Saved.path = "user://pictures.save"
	_run.call_deferred()

func _run() -> void:
	Saved.clear()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	seed(11)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _picture("choose-places")
	for seated in [[0, 1, 2, 3], [0, 2, 3]]:
		await _game(seated)
	Saved.clear()
	print("Pictures saved")
	quit()

func _game(seated: Array) -> void:
	var count := "%d-players-" % seated.size()
	main._press("new game")
	main.seated = seated
	main.refresh()
	await _picture(count + "ready")
	_play_until(func(): return main.game.placed == 0)
	await _picture(count + "start")
	_play_until(func(): return main.game.phase == "roll")
	await _picture(count + "roll")
	_play_until(func(): return main.game.phase == "discard" and main.game.waiting().size() > 1)
	await _picture(count + "put-back")
	_play_until(func(): return main.game.phase == "bandit")
	await _picture(count + "bandit")
	_play_until(func(): return main.game.phase == "steal")
	await _picture(count + "steal")
	_play_until(func(): return main.game.phase == "build" and main.game.paths.size() > main.seated.size() * 7)
	main.game.hands[main.game.turn] = [3, 2, 1, 4, 3]
	main.refresh()
	await _picture(count + "build")
	main._tap(["path", main.game.places("path")[0]], false)
	await _picture(count + "build-chosen")
	main._tap(["card 3", main.seated[main.game.turn]], false)
	main._tap(["card 2", main.seated[main.game.turn]], false)
	await _picture(count + "trade")
	_play_until(func(): return main.game.phase == "over")
	await _picture(count + "end")
	main.is_menu_open = true
	main.game.phase = "build"
	main.refresh()
	await _picture(count + "menu")
	main.is_menu_open = false

## Starts new games until one of them gets there.
func _play_until(is_there: Callable) -> void:
	main.chosen = []
	for seat in main.seats:
		seat.forget()
	for game in 50:
		main._press("start")
		for step in 5000:
			if is_there.call():
				main.refresh()
				return
			if main.game.phase == "over":
				break
			Bot.play(main.game, Bot.step(main.game))
	push_error("No game got there")

func _picture(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

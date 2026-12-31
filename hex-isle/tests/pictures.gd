extends SceneTree

## Opens a window and saves pictures of whole games to a folder.

const MacTable := preload("res://tests/mac_table.gd")

var folder := ""
var main: Node2D
var table := MacTable.new()

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	Engine.register_singleton("HexIsle", table)
	table.folder = ProjectSettings.globalize_path("user://pictures")
	table.port = 8779
	DirAccess.make_dir_recursive_absolute(table.folder)
	_run.call_deferred()

func _run() -> void:
	DirAccess.remove_absolute(table.folder + "/table.json")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	table.ask("seed 11")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _picture("choose-places")
	for places in [[0, 1, 2, 3], [0, 2, 3]]:
		await _game(places)
	main.free()
	table.close()
	print("Pictures saved")
	quit()

func _game(places: Array) -> void:
	var count := "%d-players-" % places.size()
	table.act("new")
	for place in 4:
		if (place in main.game.seated) != (place in places):
			table.act("sit:%d" % place)
	await _picture(count + "ready")
	_play_until(func(): return main.game.is_playing)
	await _picture(count + "start")
	_play_until(func(): return main.game.phase == "roll")
	await _picture(count + "roll")
	_play_until(func(): return main.game.phase == "discard" and main.game.waiting.size() > 1)
	await _picture(count + "put-back")
	_play_until(func(): return main.game.phase == "bandit")
	await _picture(count + "bandit")
	_play_until(func(): return main.game.phase == "steal")
	await _picture(count + "steal")
	_play_until(func(): return main.game.phase == "build" and not main.game.offer and main.game.paths.size() > places.size() * 7)
	var hands := places.map(func(_place): return [1, 1, 2, 0, 1])
	hands[main.game.turn] = [3, 2, 1, 4, 3]
	table.ask("load " + JSON.stringify({"hands": hands}))
	main.look()
	await _picture(count + "build")
	var turn: int = main.game.turn
	var place: int = main.game.seated[turn]
	main._tap(["path", main.game.places("path")[0]], false)
	await _picture(count + "build-chosen")
	main._tap(["offer", place], false)
	main._tap(["card 3", place], false)
	main._tap(["card 3", place], false)
	main._tap(["next", place], false)
	main._tap(["card 2", place], false)
	await _picture(count + "offer")
	main._tap(["ask", place], false)
	await _picture(count + "asked")
	var others := range(places.size()).filter(func(player): return player != turn)
	table.act("play:%d:yes:%d" % [places[others[0]], main.game.offer.id])
	table.act("play:%d:counter:%d:1,0,0,0,0:0,0,0,2,1" % [places[others[1]], main.game.offer.id])
	await _picture(count + "answers")
	await _cards(count, places)
	_play_until(func(): return main.game.phase == "over")
	await _picture(count + "end")

## Open hands of action cards, and each of them while it is carried out.
func _cards(count: String, places: Array) -> void:
	table.act("play:%d:withdraw:%d" % [places[main.game.turn], main.game.step])
	main.look()
	var turn: int = main.game.turn
	var place: int = places[turn]
	var held := places.map(func(_place): return [0, 4])
	held[turn] = [0, 0, 1, 2, 3, 4]
	# The next player has Largest Guard.
	var holder := (turn + 1) % places.size()
	var guards := places.map(func(_place): return 1)
	guards[holder] = 3
	table.ask("load " + JSON.stringify({"actions": {"stack": [0, 0, 1, 4], "held": held, "fresh": 1, "played": null, "isActing": false, "freePaths": 0,
		"seized": -1, "guards": guards, "guardHolder": holder}}))
	main.look()
	main._tap(["actions", place], false)
	main._tap(["play 0", place], false)
	await _picture(count + "cards")
	# Without the Hidden Point, so that no card wins.
	held[turn] = [0, 0, 1, 2, 3]
	for kind in 4:
		table.ask("load " + JSON.stringify({"actions": {"stack": [0, 0, 1, 4], "held": held, "fresh": 0, "played": null, "isActing": false,
			"freePaths": 0, "seized": -1, "guards": guards, "guardHolder": holder}}))
		main.look()
		table.act("play:%d:action:%d:%d" % [place, main.game.step, kind])
		await _picture(count + "card-%d" % kind)
		main.look()
		while main.game.is_acting:
			var next := table.ask("bot").split(" ")
			table.act("play:%d:%s" % [place, next[1]])
			main.look()
	await _picture(count + "after-a-card")

## Starts new games until one of them gets there.
func _play_until(is_there: Callable) -> void:
	for game in 50:
		if not main.game.is_playing or main.game.phase == "over":
			table.act("new")
			table.act("start")
		for step in 5000:
			main.look()
			if is_there.call():
				return
			if main.game.phase == "over":
				break
			var next := table.ask("bot").split(" ")
			table.act("play:%d:%s" % [main.game.seated[next[0].to_int()], next[1]])
	push_error("No game got there")

func _picture(title: String) -> void:
	main.look()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, title])

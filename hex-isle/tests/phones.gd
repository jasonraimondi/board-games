extends SceneTree

## Four phones in real browsers and the table play one game together, and pictures of it go to a folder.

const Fixture := preload("res://tests/board_fixture.gd")
const Island := preload("res://island.gd")
const MacTable := preload("res://tests/mac_table.gd")
const MIDDLE := Vector2(960, 540)
const ISLAND := Vector2(918, 540)
const START := Vector2(790, 906)
const NEW_GAME := Vector2(960, 906)
const Seat := preload("res://seat.gd")
## Each kind of step is made this often on a phone before the table makes it too, which is faster.
const ON_PHONE := 4
const NAMES := ["red", "blue", "white", "purple"]

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var table := MacTable.new()
var main: Node2D
var folder := ""
var next_id := 100

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	Engine.register_singleton("BoardSDK", board)
	Engine.register_singleton("HexIsle", table)
	table.folder = ProjectSettings.globalize_path("user://phones-test")
	table.port = 8777
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(table.folder)
	DirAccess.remove_absolute(table.folder + "/table.json")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Input.use_accumulated_input = false
	board.bound = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _join()
	await _put_back()
	await _new_phone()
	await _restart()
	await _action_cards()
	await _whole_game()
	for phone in NAMES:
		_browser(phone, ["close"])
	main.free()
	table.close()
	check.finish(self, "Phones")

func _browser(phone: String, command: Array) -> String:
	var output := []
	var code := OS.execute("agent-browser", ["--session", "hex-" + phone, "--allowed-domains", "127.0.0.1"] + command, output, true)
	check.same(code, 0, "%s: %s" % [phone, " ".join(command).left(80)])
	return output[0].strip_edges()

func _wait(phone: String, expression: String) -> void:
	_browser(phone, ["wait", "--timeout", "8000", "--fn", expression])

func _tap(at: Vector2) -> void:
	next_id += 1
	board.report([[next_id, 1, at.x, at.y]])
	board.report([[next_id, 3, at.x, at.y]])
	await process_frame

func _picture(title: String) -> Image:
	main.look()
	main.refresh()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s.png" % [folder, title])
	return image

func _phone_picture(phone: String, title: String) -> Image:
	var path := "%s/%s.png" % [folder, title]
	_browser(phone, ["screenshot", path])
	return Image.load_from_file(path)

## The table with phones below it, in one picture.
func _together(title: String, phones: Array) -> void:
	var whole := Image.create_empty(1920, 1080 + 24 + 664, false, Image.FORMAT_RGBA8)
	whole.fill(Color("0b1218"))
	var image := await _picture(title)
	image.convert(Image.FORMAT_RGBA8)
	whole.blit_rect(image, Rect2i(0, 0, 1920, 1080), Vector2i.ZERO)
	for index in phones.size():
		var phone := _phone_picture(phones[index], title + "-" + phones[index])
		phone.convert(Image.FORMAT_RGBA8)
		phone.resize(390, 664, Image.INTERPOLATE_LANCZOS)
		whole.blit_rect(phone, Rect2i(0, 0, 390, 664), Vector2i(72 + index * 462, 1092))
	whole.save_png("%s/%s-together.png" % [folder, title])

func _join() -> void:
	var link := table.ask("link")
	for index in 4:
		_browser(NAMES[index], ["open", link])
		_browser(NAMES[index], ["set", "viewport", "390", "664"])
		_wait(NAMES[index], "!!document.querySelector('#places')")
	await _picture("start")
	_phone_picture("red", "start-phone")
	for index in 4:
		_browser(NAMES[index], ["click", "[data-do='sit:%d']" % index])
		_wait(NAMES[index], "document.querySelector('#turn').textContent === 'You play %s'" % NAMES[index].capitalize())
	main.look()
	check.same([main.game.seated, main.game.phones], [[0, 1, 2, 3], [0, 1, 2, 3]], "four phones take four places")
	await _tap(START)
	check.same(main.game.is_playing, true, "the table starts the game")

func _put_back() -> void:
	table.ask("load " + JSON.stringify({"phase": "DISCARD", "turn": 2, "dice": [3, 4], "owed": [0, 4, 4, 0], "seven": 900, "step": 901, "lastId": 902,
		"hands": [[1, 0, 2, 0, 1], [3, 2, 1, 2, 1], [0, 4, 0, 3, 1], [1, 1, 0, 1, 0]]}))
	main.look()
	check.same(main.game.open, [null, null, null, null], "the table knows no hand")
	check.same(main.game.people.map(func(person): return person.cards), [4, 9, 8, 3], "but how many cards")
	var hands := {"red": "1,0,2,0,1", "blue": "3,2,1,2,1", "white": "0,4,0,3,1", "purple": "1,1,0,1,0"}
	for phone in hands:
		_wait(phone, "[...document.querySelectorAll('#hand b')].map(b => b.textContent).join() === '%s'" % hands[phone])
	# The page takes no taps just after the step changed.
	OS.delay_msec(400)
	for resource in [0, 0, 1, 3]:
		_browser("blue", ["click", "[data-do='put:%d']" % resource])
	for resource in [1, 1, 3, 3]:
		_browser("white", ["click", "[data-do='put:%d']" % resource])
	await _together("put-back", NAMES)
	# Both at once: neither waits for the answer to the other.
	var both := []
	for phone in ["blue", "white"]:
		both.append(OS.create_process("agent-browser", ["--session", "hex-" + phone, "click", "#actions .main"]))
	while both.any(func(process): return OS.is_process_running(process)):
		OS.delay_msec(10)
	_wait("blue", "[...document.querySelectorAll('#hand b')].map(b => b.textContent).join() === '1,1,1,1,1'")
	_wait("white", "[...document.querySelectorAll('#hand b')].map(b => b.textContent).join() === '0,2,0,1,1'")
	main.look()
	check.same([main.game.phase, main.message()], ["bandit", "White: move the bandit"], "both put their cards back, and the bandit moves")

## Blue's phone has lost its cookie, as it does when Board gets another address.
func _new_phone() -> void:
	_browser("blue", ["cookies", "clear"])
	_browser("blue", ["reload"])
	_wait("blue", "!!document.querySelector('#places')")
	OS.delay_msec(400)
	_browser("blue", ["click", "[data-do='sit:1']"])
	_wait("blue", "document.querySelector('#turn').textContent.includes('Let in')")
	await _together("let-in", NAMES)
	await _press(1, "let in")
	_wait("blue", "!!view.own && view.own.hand.join() === '1,1,1,1,1'")

func _restart() -> void:
	var before := table.ask("state")
	main.free()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	check.same(table.ask("state"), before, "the game is still there after a restart")
	var patience := 100
	main.look()
	while main.game.away and patience > 0:
		patience -= 1
		OS.delay_msec(50)
		main.look()
	check.same([main.game.phones, main.game.away], [[0, 1, 2, 3], []], "every phone is back by itself")

## White buys a Hidden Point and plays a Seizure, and the others see neither the card nor the hand.
func _action_cards() -> void:
	table.ask("load " + JSON.stringify({"phase": "BUILD", "turn": 2, "dice": [4, 5], "step": 2001, "lastId": 2002,
		"hands": [[2, 1, 2, 0, 1], [3, 0, 1, 2, 1], [1, 0, 1, 1, 1], [1, 1, 0, 1, 0]],
		"paths": [[8, 0], [9, 0], [30, 1], [31, 1], [40, 2], [41, 2], [60, 3], [61, 3]],
		"outposts": [[8, 0], [20, 1], [30, 2], [44, 3]], "towns": [[2, 0], [36, 2]],
		"actions": {"stack": [4, 0, 0, 1], "held": [[0], [2, 4], [0, 3, 1], []], "fresh": 0, "played": null, "isActing": false, "freePaths": 0,
			"seized": -1, "guards": [2, 1, 3, 0], "guardHolder": 2}}))
	main.look()
	_ready_for_step(2)
	_click(2, "cards")
	_click(2, "buy:", false)
	_wait("white", "view.own.actions.join() === '1,1,0,1,1' && mode === 'cards'")
	main.look()
	check.same([main.game.open, main.game.people[2].actions, main.game.people[2].points], [[null, null, null, null], 4, 5], "the table sees a fourth card, and no point")
	_ready_for_step(0)
	_click(0, "cards")
	await _together("cards", NAMES)
	_ready_for_step(2)
	for time in 2:
		_click(2, "action:%d:3" % main.game.step)
	_wait("white", "view.phase === 'seizure'")
	main.look()
	_ready_for_step(2)
	_click(2, "pick:0")
	await _together("seizure-choice", NAMES)
	_browser("white", ["click", "#actions .main"])
	_wait("blue", "view.phase === 'build' && view.own.hand.join() === '0,0,1,2,1'")
	_wait("white", "view.own.hand.join() === '7,0,0,0,0'")
	await _together("seized", NAMES)

func _whole_game() -> void:
	await _tap(main.MENU.get_center())
	for time in 2:
		await _tap(NEW_GAME)
	check.same([main.game.is_playing, main.game.phones], [false, [0, 1, 2, 3]], "a new game keeps the places and the phones")
	await _tap(START)
	check.same([main.game.phase, main.game.outposts], ["outpost", {}], "it begins with the start round")
	# Every kind of card comes early. The rest follows, to 25 in all.
	var stack := [1, 2, 3, 4, 0, 0, 0, 3, 2, 1, 4, 4]
	for kind in [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 4]:
		stack.append(kind)
	table.ask("load " + JSON.stringify({"actions": {"stack": stack, "held": [[], [], [], []], "fresh": 0, "played": null, "isActing": false,
		"freePaths": 0, "seized": -1, "guards": [0, 0, 0, 0], "guardHolder": -1}}))
	var played := {}
	var started := Time.get_ticks_msec()
	var done := {}
	var pictures := {}
	var steps := 0
	while main.game.phase != "over" and steps < 5000:
		steps += 1
		var title := _moment()
		if title and not pictures.has(title):
			pictures[title] = true
			for index in 4:
				_ready_for_step(index)
			await _together(title, NAMES)
		var before := table.ask("state")
		var next := table.ask("bot").split(" ")
		var place := next[0].to_int()
		var words := next[1].split(":")
		var kind := words[0]
		var is_counter: bool = kind == "choose" and main.game.offer.answers.any(func(answer): return answer.id == words[1].to_int() and answer.says == "counter")
		done[kind] = done.get(kind, 0) + 1
		if kind == "action":
			played[words[2]] = played.get(words[2], 0) + 1
		if done[kind] <= ON_PHONE or is_counter or kind in ["back", "trade", "offer", "yes", "counter", "action", "take"]:
			_on_phone(place, words)
		else:
			await _on_table(place, words)
		var patience := 200
		while table.ask("state") == before and patience > 0:
			patience -= 1
			OS.delay_msec(20)
		if patience == 0:
			check.yes(false, "%s does nothing in %s" % [next, main.game.phase])
			break
		main.look()
		if main.game.phase != "over":
			check.same(main.game.open, [null, null, null, null], "the table knows no hand")
	check.same(main.game.phase, "over", "the game ends")
	var winner: int = main.game.turn
	check.yes(main.message().begins_with("%s wins with 1" % NAMES[winner].capitalize()), "the table shows the winner")
	for index in 4:
		_wait(NAMES[index], "document.querySelector('#turn').textContent.startsWith('%s')" % ("You win" if index == winner else NAMES[winner].capitalize() + " wins"))
	await _together("end", NAMES)
	check.same(played.size(), 4, "every kind of card is played on a phone")
	check.yes(done.get("buy", 0) > ON_PHONE and done.get("seize", 0) > 0, "cards are bought on the phones and on the table")
	print("%d steps in %d seconds: %s, cards by kind: %s" % [steps, (Time.get_ticks_msec() - started) / 1000, done, played])

## A moment worth a picture, or "".
func _moment() -> String:
	var game = main.game
	if game.offer:
		return "asked" if game.waiting != [game.turn] else "answers" if game.offer.answers.any(func(answer): return answer.says == "counter") else ""
	if game.phase == "build" and game.paths.size() > 16:
		return "build"
	return game.phase if game.phase in ["roll", "bandit", "steal", "free_paths", "bounty", "seizure"] else ""

## Waits until this phone shows the step that the table shows, and takes taps.
func _ready_for_step(place: int) -> void:
	_wait(NAMES[place], "view.step === %d && (view.offer ? view.offer.answers.length : -1) === %d && !pending && performance.now() > guardUntil" %
		[main.game.step, main.game.offer.answers.size() if main.game.offer else -1])

func _click(place: int, id: String, is_whole := true) -> void:
	_browser(NAMES[place], ["click", "[data-do%s='%s']" % ["" if is_whole else "^", id]])

func _on_phone(place: int, words: PackedStringArray) -> void:
	_ready_for_step(place)
	if main.game.turn == place and _browser(NAMES[place], ["eval", "mode"]) == "\"cards\"":
		_click(place, "back out")
	match words[0]:
		"path", "outpost", "town", "tile":
			if main.game.phase == "build":
				_click(place, words[0])
			var point := _browser(NAMES[place], ["eval", "(() => { const [x, y] = spot(['%s', %s]); const at = new DOMPoint(x, y).matrixTransform(byId('map').getScreenCTM()); return Math.round(at.x) + ' ' + Math.round(at.y); })()" % [words[0], words[2]]])
			var at := point.replace("\"", "").split(" ")
			_browser(NAMES[place], ["mouse", "move", at[0], at[1]])
			_browser(NAMES[place], ["mouse", "down"])
			_browser(NAMES[place], ["mouse", "up"])
			_browser(NAMES[place], ["click", "#actions .main"])
		"steal", "choose", "end":
			var id := ":".join(words)
			_click(place, id)
			_click(place, id)
		"buy":
			_click(place, "cards")
			_click(place, ":".join(words))
		"action":
			_click(place, "cards")
			for time in 2:
				_click(place, ":".join(words))
		"take":
			_click_cards(place, "get", words[2])
			_browser(NAMES[place], ["click", "#actions .main"])
		"seize":
			_click(place, "pick:" + words[2])
			_browser(NAMES[place], ["click", "#actions .main"])
		"trade":
			_click(place, "trade")
			for time in main.game.people[place].rates[words[2].to_int()]:
				_click(place, "give:" + words[2])
			_click(place, "get:" + words[3])
			_click(place, "trade:", false)
		"offer", "counter":
			_click(place, "trade" if words[0] == "offer" else "counter")
			_click_cards(place, "give", words[2])
			_click_cards(place, "get", words[3])
			_click(place, words[0] + ":", false)
		"back":
			_click_cards(place, "put", words[2])
			_browser(NAMES[place], ["click", "#actions .main"])
		_: _click(place, words[0] + ":", false)

func _click_cards(place: int, id: String, cards: String) -> void:
	var counts := cards.split(",")
	for resource in 5:
		for time in counts[resource].to_int():
			_click(place, "%s:%d" % [id, resource])

func _on_table(place: int, words: PackedStringArray) -> void:
	match words[0]:
		"path", "outpost", "town", "tile":
			for time in 2:
				await _tap(ISLAND + Island.spot_of([words[0], words[2].to_int()]))
		"steal": await _press(place, "steal " + words[2])
		"choose": await _press(place, "answer " + words[1])
		"seize": await _press(place, "seize " + words[2])
		_: await _press(place, words[0])

func _press(place: int, id: String) -> void:
	main.look()
	var all: Dictionary = main.seats[place].buttons()
	if not all.has(id):
		check.yes(false, "%s has no button %s" % [NAMES[place], id])
		return
	var at: Vector2 = main.seats[place].transform * all[id][0].get_center()
	for time in 2 if Seat.needs_second_tap(id) else 1:
		await _tap(at)

extends SceneTree

## Four phones in real browsers and the table play one game together, and pictures of it go to a folder.

const Fixture := preload("res://tests/board_fixture.gd")
const Island := preload("res://island.gd")
const MacTable := preload("res://tests/mac_table.gd")
const MIDDLE := Vector2(960, 540)
const START := Vector2(790, 906)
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

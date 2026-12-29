extends SceneTree

class Bridge extends RefCounted:
	var socket := StreamPeerTCP.new()

	func ask(words: String) -> PackedByteArray:
		socket.put_utf8_string(words)
		var length: int = socket.get_u32()
		return socket.get_data(length)[1] if length else PackedByteArray()

	func tableBoard() -> String:
		return ask("board").get_string_from_utf8()

	func tableAct(command: String) -> bool:
		return ask("act " + command).get_string_from_utf8() == "true"

	func menuOpen() -> bool:
		return false

	func tableQr() -> PackedByteArray:
		return ask("qr")

	func deckList() -> String:
		return ask("decks").get_string_from_utf8()

	func cardFaces() -> String:
		return ask("faces").get_string_from_utf8()

	func cardImage(number: String) -> PackedByteArray:
		return ask("image " + number)

var bridge := Bridge.new()
var board
var viewport: SubViewport

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	bridge.socket.connect_to_host("127.0.0.1", int(OS.get_environment("LIVE_PORT")))
	while bridge.socket.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		bridge.socket.poll()
		await process_frame
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var container := SubViewportContainer.new()
	root.add_child(container)
	container.add_child(viewport)
	board = load("res://table.tscn").instantiate()
	board.set_script(load("res://tests/board_fixture.gd").Recorder)
	viewport.add_child(board)
	board.plugin = bridge
	board._host()
	while true:
		await process_frame
		bridge.socket.poll()
		if bridge.socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			quit()
			return
		var order := bridge.ask("order").get_string_from_utf8()
		if not order.is_empty():
			bridge.ask("done " + await _carry_out(order))

func _carry_out(order: String) -> String:
	var rest := order.substr(order.find(" ") + 1)
	var reply := ""
	match order.get_slice(" ", 0):
		"tap":
			reply = await _tap(rest)
		"words", "side":
			board._refresh()
			board._settle()
			await process_frame
			await process_frame
			reply = "\n".join(board.words if order == "words" else board.upright[int(rest)])
		"capture":
			board._refresh()
			board._settle()
			await process_frame
			await RenderingServer.frame_post_draw
			if viewport.get_texture().get_image().save_png(rest) != OK:
				reply = "!Not saved"
	if not board.problems.is_empty():
		return "!" + "; ".join(board.problems)
	return reply

func _tap(key: String) -> String:
	var deadline := Time.get_ticks_msec() + 10000
	while not board.targets.has(key) or Time.get_ticks_msec() < board.block_until:
		if Time.get_ticks_msec() > deadline:
			return "!Not on the table. It offers: %s" % [board.targets.keys()]
		await process_frame
	var pixel: Vector2 = viewport.get_screen_transform() * board.targets[key].get_center()
	board._contacts([{"contact_id": 31, "glyph_id": 0, "type_id": 1, "phase_id": 1, "x": pixel.x, "y": pixel.y}])
	board._contacts([])
	return ""

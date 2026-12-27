extends Node2D

var plugin: Object
var code: ImageTexture
var key_check := PackedStringArray()
var exit_timer: SceneTreeTimer
var remaining := 0
var last_report := ""
const EXIT_RECT := Rect2(560, 745, 800, 170)
var status := "Board SDK unavailable"
var finger_seen := false
const COLORS := ["ffd890", "9fd9ff", "ffb6c9", "bcf599", "e4b5ff", "96f9e8"]
var seats := PackedInt32Array()

func _arm_exit(seconds: float) -> void:
	exit_timer = get_tree().create_timer(seconds, true, false, true)
	exit_timer.timeout.connect(Board.application.quit)
	Board.pause.pause_result_received.connect(_pause_result)

func _pause_result(result: BoardPauseResult) -> void:
	if result.action in [Board.pause.ACTION_QUIT, Board.pause.ACTION_SAVE_AND_QUIT]:
		Board.application.quit()

func _ready() -> void:
	if OS.has_feature("family_table"):
		get_tree().change_scene_to_file.call_deferred("res://family.tscn")
		return
	if OS.has_feature("key_probe"):
		_arm_exit(60.0)
	if not Board.is_on_device:
		return
	Board.initialize("00000000-0000-0000-0000-000000000000")
	Board.input.contacts_received.connect(_contacts)
	if not Board.input.activate("models/arcade_v1.4.2.tflite"):
		status = "Input model unavailable"
		return
	Board.input.subscribe()
	if not Engine.has_singleton("SymbolTable"):
		status = "Phone server plugin unavailable"
		return
	plugin = Engine.get_singleton("SymbolTable")
	if exit_timer:
		status = "Starting key check"
		plugin.startKeyCheck()
		return
	var pixels: PackedByteArray = plugin.openTable(FileAccess.get_file_as_string("res://phone/index.html"))
	if pixels.size() != 512 * 512:
		status = "Cannot host table. Check Wi-Fi and restart."
		return
	var image := Image.create_from_data(512, 512, false, Image.FORMAT_L8, pixels)
	code = ImageTexture.create_from_image(image)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _contacts(contacts: Array) -> void:
	if exit_timer:
		for raw in contacts:
			if raw.get("glyph_id", -1) != 0 or raw.get("phase_id", 1) != BoardInputModule.PHASE_BEGAN:
				continue
			var pixel := Vector2(raw.get("x", -1), raw.get("y", -1))
			if EXIT_RECT.has_point(get_viewport().get_screen_transform().affine_inverse() * pixel):
				Board.application.quit()
				return
		return
	if finger_seen:
		return
	for raw in contacts:
		if raw.get("glyph_id", -1) == 0:
			finger_seen = true
			queue_redraw()
			return

func _process(_delta: float) -> void:
	if exit_timer:
		var seconds := ceili(exit_timer.time_left)
		var report: String = plugin.keyStatus() if plugin else ""
		if seconds != remaining or report != last_report:
			remaining = seconds
			last_report = report
			if not report.is_empty():
				key_check = report.split("\n")
			queue_redraw()
		return
	if code:
		var joined: PackedInt32Array = plugin.seatNumbers()
		if joined != seats:
			seats = joined
			queue_redraw()

func _line(y: int, message: String, size: int, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), message, HORIZONTAL_ALIGNMENT_CENTER, 1920, size, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color("08392e"))
	if exit_timer:
		_line(125, "Board key check", 70)
		_line(265, status if key_check.is_empty() else key_check[0], 38)
		if key_check.size() == 3:
			_line(360, "Public key fingerprint  /  SHA-256", 36)
			_line(450, key_check[1], 56)
			_line(530, key_check[2], 56)
			_line(640, "Signature verified · TLS engine initialized", 36, Color("acdfc9"))
		draw_rect(EXIT_RECT, Color.WHITE)
		_line(858, "Exit", 80, Color("08392e"))
		_line(995, "Automatic exit in %d seconds" % remaining, 38)
		return
	_line(118, "Symbol table", 76)
	if not code:
		_line(560, status, 52)
		return
	_line(208, "Scan with two phones on the same Wi-Fi", 44)
	draw_texture(code, Vector2(704, 265))
	if seats.is_empty():
		_line(880, "Waiting for phones", 52)
	for index in seats.size():
		var number := seats[index]
		var x := 960 - seats.size() * 120 + index * 240
		draw_string(ThemeDB.fallback_font, Vector2(x, 880), "Seat %d" % number,
			HORIZONTAL_ALIGNMENT_CENTER, 240, 46, Color(COLORS[number - 1]))
	_line(973, "Touch detected" if finger_seen else "Touch Board to test finger input", 34, Color("acdfc9"))

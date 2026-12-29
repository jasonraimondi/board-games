extends RefCounted

var steps := FileAccess.get_file_as_string("res://build/board-flow.txt").split("\n", false)
var index := 0
var failure := ""
var menu := false

# On Board a plugin's Boolean arrives as an int.
func menuOpen() -> int:
	return int(menu)

func familyBoard() -> String:
	return steps[index].get_slice("\t", 1)

func familyQr() -> PackedByteArray:
	return FileAccess.get_file_as_bytes("res://build/board-qr.bin")

func familyAction(command: String, revision: int) -> int:
	var expected := steps[index].get_slice("\t", 0)
	if command != expected or revision != JSON.parse_string(familyBoard()).revision:
		failure = "Expected %s at step %d, got %s or stale revision" % [expected, index, command]
		return 0
	index += 1
	return 1

func familyMix(_amount: int) -> PackedInt32Array:
	return PackedInt32Array([10, 8, 6, 8])

class System extends RefCounted:
	signal on_contacts(contacts: Array)
	signal pause_result_received(action: String, button: String, tracks: Array)

	var bound := false
	var contexts := []
	var quits := 0

	func initialize(_app_id: String) -> void:
		pass

	func are_services_ready() -> int:
		return int(bound)

	func set_pause_context(context: String) -> void:
		if bound:
			contexts.append(JSON.parse_string(context))

	func activate_touch(_model: String, _position: float, _rotation: float, _persistence: int, _fast: bool) -> int:
		return 1

	func subscribe_touch() -> void:
		pass

	func terminate_application() -> void:
		quits += 1

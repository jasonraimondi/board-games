extends RefCounted

var steps := FileAccess.get_file_as_string("res://build/board-flow.txt").split("\n", false)
var index := 0
var failure := ""

func familyBoard() -> String:
	return steps[index].get_slice("\t", 1)

func familyQr() -> PackedByteArray:
	return FileAccess.get_file_as_bytes("res://build/board-qr.bin")

func familyAction(command: String, revision: int) -> bool:
	var expected := steps[index].get_slice("\t", 0)
	if command != expected or revision != JSON.parse_string(familyBoard()).revision:
		failure = "Expected %s at step %d, got %s or stale revision" % [expected, index, command]
		return false
	index += 1
	return true

func familyMix(_amount: int) -> PackedInt32Array:
	return PackedInt32Array([10, 8, 6, 8])

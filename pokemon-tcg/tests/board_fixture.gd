extends RefCounted

var moment := "lobby"
var sent := []

func tableBoard() -> String:
	return JSON.stringify(JSON.parse_string(FileAccess.get_file_as_string("res://tests/samples/%s.json" % moment)).board)

func tableQr() -> PackedByteArray:
	var pixels := PackedByteArray()
	pixels.resize(512 * 512)
	return pixels

func tableAct(command: String) -> bool:
	sent.append(command)
	return true

func cardImage(number: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes("res://card-images/assets/cards/%s.jpg" % number)

func cardFaces() -> String:
	return FileAccess.get_file_as_string("res://tests/samples/cards.json")

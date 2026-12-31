extends RefCounted

const VERSION := 1

static var path := "user://hex-isle.save"

## Empty unless there is a game of this version to go on with.
static func read() -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var found: Variant = str_to_var(file.get_as_text()) if file else null
	return found if found is Dictionary and found.get("version") == VERSION else {}

## The app can be killed at any time, so the old file stays whole until the new one is.
static func write(seated: Array, game: Dictionary) -> void:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	file.store_string(var_to_str({"version": VERSION, "seated": seated, "game": game}))
	file.close()
	DirAccess.rename_absolute(path + ".new", path)

static func clear() -> void:
	DirAccess.remove_absolute(path)

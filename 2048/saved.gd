extends RefCounted

const Rules := preload("res://rules.gd")
const Skins := preload("res://skins.gd")

static var path := "user://2048.save"

var best := 0
var skin := "numbers"
var muted := false
## Null until there is a game to go on with.
var game: Rules

static func read() -> RefCounted:
	var saved := new()
	var file := FileAccess.open(path, FileAccess.READ)
	var found: Variant = str_to_var(file.get_as_text()) if file else null
	if found is not Dictionary or found.cells.size() != 16:
		return saved
	saved.best = found.best
	saved.skin = found.skin if Skins.has(found.skin) else "numbers"
	saved.muted = found.muted
	saved.game = Rules.new()
	saved.game.cells = found.cells
	saved.game.score = found.score
	saved.game.status = found.status
	saved.game.past_win = found.past_win
	return saved

## The app can be killed at any time, so the old file stays whole until the new one is.
func write() -> void:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	file.store_string(var_to_str({"best": best, "skin": skin, "muted": muted,
		"cells": game.cells, "score": game.score, "status": game.status, "past_win": game.past_win}))
	file.close()
	DirAccess.rename_absolute(path + ".new", path)

extends RefCounted

const Rules := preload("res://rules.gd")
const Skins := preload("res://skins.gd")

static var path := "user://2048.save"

var best := 0
var best_max := 0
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
	# Files from before "2048 max" lack its two keys.
	saved.best_max = found.get("best_max", 0)
	saved.skin = found.skin if Skins.has(found.skin) else "numbers"
	saved.muted = found.muted
	saved.game = Rules.new()
	saved.game.cells = found.cells
	saved.game.score = found.score
	saved.game.status = found.status
	saved.game.past_win = found.past_win
	saved.game.is_max = found.get("is_max", false)
	return saved

## The best score in the way of playing of the open game.
func shown_best() -> int:
	return best_max if game.is_max else best

func keep_best() -> void:
	if game.is_max:
		best_max = maxi(best_max, game.score)
	else:
		best = maxi(best, game.score)

## The app can be killed at any time, so the old file stays whole until the new one is.
func write() -> void:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	file.store_string(var_to_str({"best": best, "best_max": best_max, "skin": skin, "muted": muted,
		"cells": game.cells, "score": game.score, "status": game.status, "past_win": game.past_win,
		"is_max": game.is_max}))
	file.close()
	DirAccess.rename_absolute(path + ".new", path)

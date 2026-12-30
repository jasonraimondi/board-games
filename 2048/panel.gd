extends Node2D

const Paint := preload("res://paint.gd")
const Skins := preload("res://skins.gd")
const Tile := preload("res://tile.gd")
const WORDS := {
	"fresh": ["New game", "Choose the tiles and how to play."],
	"restart": ["Start again?", "This game and its score will be lost."],
	"won": ["You made 2048!", "Stop here, or see how far you can go."],
	"over": ["Game over", "No tile can move. You scored %d."],
}
const WAYS := {
	"start": ["Endless", "Tiles keep growing:", "4096, 8192 and more."],
	"start max": ["2048 max", "Two 2048 tiles vanish", "for 4096 points."],
}

## Which panel lies over the grid: a key of WORDS, or nothing.
var kind := ""
var score := 0
var chosen := ""
var is_max := false
var held := ""
var _samples := Node2D.new()

func _init() -> void:
	add_child(_samples)

func open(what: String, final_score: int, skin: String, max_now := false) -> void:
	kind = what
	score = final_score
	chosen = skin
	is_max = max_now
	modulate.a = 1.0
	for sample in _samples.get_children():
		sample.queue_free()
	if "start" in buttons():
		for index in Skins.list.size():
			for place in 3:
				var tile := Tile.new([2, 128, 2048][place], Skins.list[index].id, 64)
				tile.put(_card(index).position + Vector2(48 + place * 72, 83))
				_samples.add_child(tile)
	queue_redraw()

func buttons() -> Dictionary:
	match kind:
		"fresh": return _choices().merged({"close": [Rect2(780, 850, 360, 96), "Done"]})
		"restart": return _choices().merged({"close": [Rect2(780, 850, 360, 96), "Keep playing"]})
		"won": return {"go on": [_choice(0), "Keep going"], "again": [_choice(1), "New game"]}
		"over": return _choices()
	return {}

func _choices() -> Dictionary:
	var found := {"start": [Rect2(580, 620, 370, 200), ""], "start max": [Rect2(970, 620, 370, 200), ""]}
	for index in Skins.list.size():
		found["skin " + Skins.list[index].id] = [_card(index), Skins.list[index].name]
	return found

func _choice(column: int) -> Rect2:
	return Rect2(590 + column * 380, 620, 360, 96)

func _card(index: int) -> Rect2:
	var top := 360 if Skins.list.size() <= 3 else 290
	return Rect2(580 + index % 3 * 260, top + floori(index / 3.0) * 140, 240, 125)

func _draw() -> void:
	if kind.is_empty():
		return
	Paint.box(self, Rect2(520, 100, 880, 880), Color(Paint.WELL, 0.95), 28)
	var all := buttons()
	var top: int = 444 if kind == "won" else 160
	Paint.text(self, Vector2(960, top), WORDS[kind][0], 80, 900, Paint.CHALK)
	var message: String = WORDS[kind][1]
	Paint.text(self, Vector2(960, top + (92 if kind == "won" else 70)), message % score if "%d" in message else message, 34, 500, Paint.CHALK)
	if "start" in all:
		Paint.text(self, Vector2(960, _card(0).position.y - 28), "Tiles:", 28, 700, Paint.CHALK)
		Paint.text(self, Vector2(960, 590), "Start a new game:", 28, 700, Paint.CHALK)
	for id in all:
		var rect: Rect2 = all[id][0]
		if id.begins_with("skin "):
			var is_chosen: bool = id == "skin " + chosen
			Paint.box(self, rect, Paint.CELL.lightened(0.12) if id == held else Paint.CELL, 16, Paint.GOLD if is_chosen else Color.TRANSPARENT)
			Paint.text(self, rect.position + Vector2(120, 27), all[id][1], 28, 700, Paint.CHALK)
		elif id in WAYS:
			var is_now: bool = is_max == (id == "start max")
			Paint.box(self, rect, Paint.CELL.lightened(0.12) if id == held else Paint.CELL, 16, Paint.GOLD if is_now else Color.TRANSPARENT)
			Paint.text(self, rect.position + Vector2(185, 54), WAYS[id][0], 48, 800, Paint.GOLD)
			for line in [1, 2]:
				Paint.text(self, rect.position + Vector2(185, 80 + line * 38), WAYS[id][line], 28, 500, Paint.CHALK)
		else:
			Paint.button(self, rect, all[id][1], id in ["go on", "close"], id == held)

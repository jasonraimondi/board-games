extends Node2D

const Paint := preload("res://paint.gd")
const Skins := preload("res://skins.gd")
const Tile := preload("res://tile.gd")
const WORDS := {
	"restart": ["Start again?", "This game and its score will be lost."],
	"skins": ["Choose the tiles", ""],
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
	if kind == "skins":
		for index in Skins.list.size():
			for place in 4:
				var tile := Tile.new([2, 16, 128, 2048][place], Skins.list[index].id, 76)
				tile.put(_card(index).position + Vector2(56 + place * 86, 112))
				_samples.add_child(tile)
	queue_redraw()

func buttons() -> Dictionary:
	match kind:
		"restart": return _ways().merged({"close": [Rect2(780, 800, 360, 96), "Keep playing"]})
		"won": return {"go on": [_choice(0), "Keep going"], "again": [_choice(1), "New game"]}
		"over": return _ways()
		"skins":
			var found := {"close": [Rect2(780, 850, 360, 96), "Done"]}
			for index in Skins.list.size():
				found["skin " + Skins.list[index].id] = [_card(index), Skins.list[index].name]
			return found
	return {}

func _ways() -> Dictionary:
	return {"start": [Rect2(580, 520, 370, 210), ""], "start max": [Rect2(970, 520, 370, 210), ""]}

func _choice(column: int) -> Rect2:
	return Rect2(590 + column * 380, 620, 360, 96)

func _card(index: int) -> Rect2:
	return Rect2(580 + index % 2 * 390, 250 + floori(index / 2.0) * 190, 370, 170)

func _draw() -> void:
	if kind.is_empty():
		return
	Paint.box(self, Rect2(520, 100, 880, 880), Color(Paint.WELL, 1.0 if kind == "skins" else 0.95), 28)
	var all := buttons()
	var top: int = {"skins": 180, "won": 444}.get(kind, 260)
	Paint.text(self, Vector2(960, top), WORDS[kind][0], 80, 900, Paint.CHALK)
	var message: String = WORDS[kind][1]
	Paint.text(self, Vector2(960, top + 92), message % score if "%d" in message else message, 34, 500, Paint.CHALK)
	if "start" in all:
		Paint.text(self, Vector2(960, 466), "Start a new game:", 34, 700, Paint.CHALK)
	for id in all:
		var rect: Rect2 = all[id][0]
		if id.begins_with("skin "):
			var is_chosen: bool = id == "skin " + chosen
			Paint.box(self, rect, Paint.CELL.lightened(0.12) if id == held else Paint.CELL, 16, Paint.GOLD if is_chosen else Color.TRANSPARENT)
			Paint.text(self, rect.position + Vector2(185, 40), all[id][1], 32, 700, Paint.CHALK)
		elif id in WAYS:
			var is_now: bool = is_max == (id == "start max")
			Paint.box(self, rect, Paint.CELL.lightened(0.12) if id == held else Paint.CELL, 16, Paint.GOLD if is_now else Color.TRANSPARENT)
			Paint.text(self, rect.position + Vector2(185, 58), WAYS[id][0], 48, 800, Paint.GOLD)
			for line in [1, 2]:
				Paint.text(self, rect.position + Vector2(185, 86 + line * 38), WAYS[id][line], 28, 500, Paint.CHALK)
		else:
			Paint.button(self, rect, all[id][1], id == all.keys()[0] or kind == "restart", id == held)

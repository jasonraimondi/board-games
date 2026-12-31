extends Node2D

## The place of one player, drawn as that player sees it.

const Paint := preload("res://paint.gd")
const Rules := preload("res://rules.gd")
const SIZE := Vector2(392, 524)
## Board draws its settings button over this part of the upper right place, so it stays free in all.
const FREE := Rect2(0, 424, 104, 100)
const KINDS := ["path", "outpost", "town"]

var game: Rules
var color := Color.WHITE
var title := ""
## -1 when nobody sits here.
var player := -1
var is_playing := false
var chosen := []
## The colors and names of all players.
var colors := []
var names := []
## The cards of a trade with the supply, or -1.
var give := -1
var take := -1
## The cards chosen to put back after a 7.
var back := [0, 0, 0, 0, 0]

func forget() -> void:
	give = -1
	take = -1
	back = [0, 0, 0, 0, 0]

func _is_waited_for() -> bool:
	return is_playing and player in game.waiting()

func _must_put_back() -> bool:
	return game.phase == "discard" and _is_waited_for()

func _can_trade() -> bool:
	return game.phase == "build" and _is_waited_for()

func _card(resource: int) -> Rect2:
	return Rect2(12 + resource * 75, 130, 68, 146)

## Every button here as [rectangle, label, whether it is the main one].
func buttons() -> Dictionary:
	if not is_playing:
		return {"sit": [Rect2(Vector2.ZERO, SIZE), "", false]}
	if game.phase == "over" and player >= 0:
		return {"again": [_button(0, 1), "Tap again" if chosen == ["again", player] else "New game", true]}
	if not _is_waited_for():
		return {}
	var found := {}
	if _must_put_back() or _can_trade():
		for resource in 5:
			found["card %d" % resource] = [_card(resource), "", false]
	match game.phase:
		"roll":
			found["roll"] = [_button(0, 1), "Roll the dice", true]
		"discard":
			found["clear"] = [_button(0, 2), "Clear", false]
			if _count(back) == game.owed[player]:
				found["put back"] = [_button(1, 2), "Put back", true]
		"steal":
			var victims := game.victims()
			for index in victims.size():
				var is_chosen: bool = chosen == ["steal %d" % victims[index], player]
				found["steal %d" % victims[index]] = [_button(index, victims.size()), "Again" if is_chosen else names[victims[index]], is_chosen]
		"build":
			if give >= 0:
				found["cancel"] = [_button(0, 2), "Cancel", false]
				if take >= 0:
					found["trade"] = [_button(1, 2), "Trade", true]
			else:
				var is_chosen := chosen == ["end", player]
				found["end"] = [_button(0, 1), "Tap again to end" if is_chosen else "End turn", is_chosen]
	return found

func _button(index: int, count: int) -> Rect2:
	var width := (272.0 - 8 * (count - 1)) / count
	return Rect2(110 + index * (width + 8), 428, width, 84)

func button_at(point: Vector2) -> String:
	var all := buttons()
	for id in all:
		if all[id][0].has_point(point):
			return id
	return ""

## True for a button that acts only on a second tap.
static func needs_second_tap(button: String) -> bool:
	return button in ["end", "again"] or button.begins_with("steal")

## True when the game went on.
func press(button: String) -> bool:
	var number := button.get_slice(" ", 1).to_int()
	match button.get_slice(" ", 0):
		"roll": return game.roll()
		"end": return game.end_turn()
		"steal": return game.steal(number)
		"put":
			if game.discard(player, back):
				forget()
				return true
		"trade": return game.trade(give, take)
		"clear", "cancel": forget()
		"card":
			if _must_put_back():
				if back[number] < game.hands[player][number] and _count(back) < game.owed[player]:
					back[number] += 1
			elif give < 0:
				if game.hands[player][number] >= game.rate(player, number):
					give = number
			elif game.can_trade(give, number):
				take = number
	return false

static func _count(cards: Array) -> int:
	return cards.reduce(func(sum, count): return sum + count, 0)

func _draw() -> void:
	if not is_playing:
		_draw_empty()
		return
	if player < 0:
		return
	var has_won := game.phase == "over" and player == game.turn
	var is_marked := _is_waited_for() or has_won
	Paint.box(self, Rect2(Vector2.ZERO, SIZE), Paint.CELL, 24, color if is_marked else Color.TRANSPARENT)
	Paint.box(self, Rect2(10, 10, 372, 74), color, 16)
	var ink := Paint.ink_on(color)
	Paint.text(self, Vector2(26, 47), title, 50, 800, ink, HORIZONTAL_ALIGNMENT_LEFT)
	var points := game.points(player)
	Paint.text(self, Vector2(368, 47), "%d point%s" % [points, "" if points == 1 else "s"], 40, 800, ink, HORIZONTAL_ALIGNMENT_RIGHT)
	var holds := "Longest route +2" if game.route_holder == player else "Longest route %d" % game.route(player)
	Paint.text(self, Vector2(16, 107), "%d cards" % game.hand_size(player), 29, 700, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
	Paint.text(self, Vector2(378, 107), holds, 29, 700, Paint.GOLD if game.route_holder == player else Paint.CHALK, HORIZONTAL_ALIGNMENT_RIGHT)
	for resource in 5:
		_draw_card(resource)
	var lines := _lines()
	if has_won:
		Paint.text(self, Vector2(196, 348), "Winner!", 84, 900, Paint.GOLD)
	elif lines:
		for index in lines.size():
			Paint.text(self, Vector2(196, 308 + index * 42), lines[index], 31, 700, Paint.CHALK)
	else:
		for index in 3:
			_draw_cost(KINDS[index], 304 + index * 42)
	var all := buttons()
	for id in all:
		if all[id][1]:
			Paint.button(self, all[id][0], all[id][1], all[id][2], 26 if all[id][0].size.x < 100 else 31)

func _draw_empty() -> void:
	var is_taken := player >= 0
	Paint.box(self, Rect2(Vector2.ZERO, SIZE), color if is_taken else Paint.CELL, 24, color)
	var ink := Paint.ink_on(color) if is_taken else Paint.CHALK
	Paint.text(self, Vector2(196, 210), title, 90, 800, ink)
	Paint.text(self, Vector2(196, 300), "plays" if is_taken else "Tap to play", 54, 700, ink)

func _draw_card(resource: int) -> void:
	var rect := _card(resource)
	var face := Paint.LAND[resource]
	var count: int = game.hands[player][resource]
	var is_picked: bool = back[resource] > 0 or resource in [give, take]
	Paint.box(self, rect, face if count > 0 or is_picked else Color(face, 0.35), 12, Color.WHITE if is_picked else Color.TRANSPARENT)
	var ink := Paint.ink_on(face) if count > 0 else Paint.CHALK
	Paint.text(self, rect.position + Vector2(34, 19), Rules.RESOURCES[resource], 25, 700, ink)
	Paint.symbol(self, rect.position + Vector2(34, 48), resource, 13, ink)
	Paint.text(self, rect.position + Vector2(34, 87), str(count), 48, 800, ink)
	var change := ""
	if back[resource] > 0:
		change = "-%d" % back[resource]
	elif resource == give:
		change = "-%d" % game.rate(player, resource)
	elif resource == take:
		change = "+1"
	elif give < 0 and game.gained[player][resource] > 0:
		change = "+%d" % game.gained[player][resource]
	if change:
		var note := Rect2(rect.position + Vector2(6, 109), Vector2(56, 33))
		Paint.box(self, note, Paint.INK, 10)
		Paint.text(self, note.get_center(), change, 30, 800, Paint.GOLD)
	elif _can_trade():
		Paint.text(self, rect.position + Vector2(34, 126), "%d:1" % game.rate(player, resource), 30, 700, ink)

func _draw_cost(kind: String, y: float) -> void:
	var can_build := game.can_pay(player, kind) and game.left(player, kind) > 0
	var shade := Color.WHITE if can_build else Color(Color.WHITE, 0.75)
	Paint.text(self, Vector2(16, y), kind.capitalize(), 29, 700, Paint.CHALK * shade, HORIZONTAL_ALIGNMENT_LEFT)
	var x := 130.0
	for resource in 5:
		for card in Rules.COSTS[kind][resource]:
			Paint.box(self, Rect2(x, y - 16, 32, 32), Paint.LAND[resource] * shade, 6)
			Paint.symbol(self, Vector2(x + 16, y), resource, 10, Paint.ink_on(Paint.LAND[resource]) * shade)
			x += 34
	Paint.text(self, Vector2(380, y), "%d left" % game.left(player, kind), 27, 700, Paint.CHALK * shade, HORIZONTAL_ALIGNMENT_RIGHT)

## What this player can do now, in place of the costs.
func _lines() -> Array:
	if _must_put_back():
		return ["Put back %d cards." % game.owed[player], "Tap the cards to give up.", "%d of %d chosen" % [_count(back), game.owed[player]]]
	if not _is_waited_for():
		return []
	if game.phase == "steal":
		return ["Take one card from:"] if chosen.is_empty() else ["Tap again to take a card."]
	if give >= 0 and take < 0:
		return ["%d %s for 1 of:" % [game.rate(player, give), Rules.RESOURCES[give]], "Tap the card you want."]
	if give >= 0:
		return ["%d %s for 1 %s" % [game.rate(player, give), Rules.RESOURCES[give], Rules.RESOURCES[take]]]
	return []

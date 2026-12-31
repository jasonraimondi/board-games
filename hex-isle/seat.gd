extends Node2D

## The place of one player, drawn as that player sees it.

const Paint := preload("res://paint.gd")
const View := preload("res://view.gd")
const SIZE := Vector2(392, 524)
## Board draws its settings button over this part of the upper right place, so it stays free in all.
const FREE := Rect2(0, 424, 104, 100)
## The action card that is never played.
const HIDDEN_POINT := 4
const NONE := [0, 0, 0, 0, 0]

var game: View
var place := 0
var is_menu_open := false
## The button here that a second tap confirms, or nothing.
var chosen := ""
## The cards of a trade with the supply, or -1.
var give := -1
var take := -1
## The cards chosen to put back after a 7, or to take with a Bounty.
var picked := NONE.duplicate()
## True while the action cards of an open hand are in view.
var is_showing_actions := false
## An offer or counter-offer in the making: first the cards to give, then the cards to get.
var deal := {}
var made_for := []

func _color() -> Color:
	return Paint.PLAYERS[place]

## -1 when nobody sits here.
func _player() -> int:
	return game.seated.find(place)

func _has_phone() -> bool:
	return place in game.phones

## The cards of an open hand, and what can be done with them.
func _own() -> Dictionary:
	return game.open[_player()]

func _is_turn() -> bool:
	return game.turn == _player()

func _name(player: int) -> String:
	return Paint.NAMES[game.seated[player]]

func forget_trade() -> void:
	give = -1
	take = -1

## Drops what was chosen for a step or an offer that is over.
func follow() -> void:
	var now := [game.step, game.offer.get("id", 0), _has_phone()]
	if now != made_for:
		made_for = now
		forget_trade()
		picked = NONE.duplicate()
		deal = {}
		if not game.is_playing or _has_phone() or game.phase == "over" or _must_put_back() or _is_asked() or _is_turn() and game.phase != "build":
			is_showing_actions = false

func _is_waited_for() -> bool:
	return game.is_playing and _player() in game.waiting

func _must_put_back() -> bool:
	return game.phase == "discard" and _is_waited_for()

func _must_take() -> bool:
	return game.phase == "bounty" and _is_turn()

func _must_name() -> bool:
	return game.phase == "seizure" and _is_turn()

func _can_trade() -> bool:
	return game.phase == "build" and _is_turn() and not _has_phone() and not game.offer and not is_showing_actions

## True for a player who can answer the open offer.
func _is_asked() -> bool:
	return game.phase == "build" and not game.offer.is_empty() and not _is_turn()

func _card(resource: int) -> Rect2:
	return Rect2(12 + resource * 75, 136, 68, 140)

## The row of one kind of action card. Only the kinds in the hand have one, and fewer kinds make them higher.
func _action_row(index: int, count: int) -> Rect2:
	var height := minf(84, 340.0 / count)
	return Rect2(10, 84 + index * height, 372, height - 6)

func _held_kinds() -> Array:
	return range(View.action_cards.size()).filter(func(action): return _own().actions[action] > 0)

## Every button here as [rectangle, label, whether it is the main one].
func buttons() -> Dictionary:
	if place in game.claims:
		return {"keep out": [_button(0, 2), "No", false], "let in": [_button(1, 2), "Tap again" if chosen == "let in" else "Let in", true]}
	if _has_phone() and place in game.away and (is_menu_open or not game.is_playing):
		var label := "Show my cards here" if game.is_playing else "Free this place"
		return {"without phone": [_button(0, 1), "Tap again" if chosen == "without phone" else label, false]}
	if not game.is_playing:
		return {} if _has_phone() else {"sit": [Rect2(Vector2.ZERO, SIZE), "", false]}
	if _player() < 0 or is_menu_open:
		return {}
	if game.phase == "over":
		return {"again": [_button(0, 1), "Tap again" if chosen == "again" else "New game", true]}
	if _is_asked():
		return _answer_buttons()
	if is_showing_actions:
		return _action_buttons()
	var has_actions: bool = not _has_phone() and not _held_kinds().is_empty()
	if not _is_waited_for() and not (_is_turn() and game.offer):
		return {"actions": [_button(0, 1), "My action cards", false]} if has_actions else {}
	var found := {}
	if not _has_phone() and (_must_put_back() or _must_take() or _can_trade()):
		_add_cards(found)
	match game.phase:
		"roll":
			if has_actions:
				found["actions"] = [_button(0, 2), "Cards", false]
				found["roll"] = [_button(1, 2), "Roll", true]
			else:
				found["roll"] = [_button(0, 1), "Roll the dice", true]
		"discard", "bounty":
			if not _has_phone():
				found["clear"] = [_button(0, 2), "Clear", false]
				if _count(picked) == _wanted():
					found["put back" if game.phase == "discard" else "take"] = [_button(1, 2), "Put back" if game.phase == "discard" else "Take", true]
		"seizure":
			for resource in 5:
				found["seize %d" % resource] = [_card(resource), "", false]
		"steal":
			for index in game.victims.size():
				var id := "steal %d" % game.victims[index]
				found[id] = [_button(index, game.victims.size()), "Again" if chosen == id else _name(game.victims[index]), chosen == id]
		"build":
			if game.offer:
				_add_answers(found)
			elif deal:
				_add_deal_buttons(found)
			elif give >= 0:
				found["cancel"] = [_button(0, 2), "Cancel", false]
				if take >= 0:
					found["trade"] = [_button(1, 2), "Trade", true]
			elif _has_phone():
				# Always there while cards are left, because a secret hand may not have the resources for one.
				if game.stack > 0:
					found["buy"] = [_button(0, 2), "Tap again" if chosen == "buy" else "Buy card", chosen == "buy"]
				found["end"] = [_button(1, 2), "Tap again" if chosen == "end" else "End turn", chosen == "end"]
			else:
				if _count(_own().hand) > 0:
					found["offer"] = [_button(0, 3), "Offer", false]
				found["actions"] = [_button(1, 3), "Cards", false]
				found["end"] = [_button(2, 3), "Again" if chosen == "end" else "End", chosen == "end"]
	return found

func _add_cards(found: Dictionary) -> void:
	for resource in 5:
		found["card %d" % resource] = [_card(resource), "", false]

func _action_buttons() -> Dictionary:
	var found := {"hide actions": [_button(0, 2), "Back", false]}
	if not _is_turn():
		return found
	if _own().canBuy:
		found["buy"] = [_button(1, 2), "Tap again" if chosen == "buy" else "Buy", true]
	var kinds := _held_kinds()
	for index in kinds.size():
		if kinds[index] in _own().playable:
			found["play %d" % kinds[index]] = [_action_row(index, kinds.size()), "", false]
	return found

func _add_deal_buttons(found: Dictionary) -> void:
	_add_cards(found)
	found["cancel"] = [_button(0, 2), "Cancel", false]
	if _count(deal[deal.stage]) > 0:
		found["next" if deal.stage == "give" else "ask"] = [_button(1, 2), "Next" if deal.stage == "give" else "Offer it", true]

## A secret hand answers on its phone, but a no tells nothing about the cards.
func _answer_buttons() -> Dictionary:
	if _has_phone():
		return {} if game.answer_of(_player()).get("says") == "no" else {"no": [_button(0, 1), "No, thanks", false]}
	var found := {}
	if deal:
		_add_deal_buttons(found)
		return found
	var count := 3 if _own().canAccept else 2
	found["no"] = [_button(0, count), "No", false]
	found["other"] = [_button(1, count), "Other", false]
	if count == 3:
		found["yes"] = [_button(2, 3), "Yes", true]
	return found

func _add_answers(found: Dictionary) -> void:
	found["withdraw"] = [_button(0, 1), "Take back", false]
	for index in game.offer.answers.size():
		var answer: Dictionary = game.offer.answers[index]
		if answer.says == "yes" or answer.says == "counter" and not _has_phone() and answer.id in _own().agreeable:
			found["answer %d" % answer.id] = [_row(index), "", false]

func _row(index: int) -> Rect2:
	return Rect2(10, 284 + index * 47, 372, 43)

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
	return button in ["end", "again", "let in", "without phone", "buy"] or button.begins_with("play") or button.begins_with("seize") or button.begins_with("steal") or button.begins_with("answer")

func _owed() -> int:
	return game.people[_player()].owed

## How many cards to put back or to take now.
func _wanted() -> int:
	return game.bounty if _must_take() else _owed()

## The command for the rules, or nothing when the tap only chooses something here.
func press(button: String) -> String:
	var number := button.get_slice(" ", 1).to_int()
	match button.get_slice(" ", 0):
		"roll", "end", "withdraw", "again", "buy": return "%s:%d" % [button, game.step]
		"steal": return "steal:%d:%d" % [game.step, number]
		"put": return "back:%d:%s" % [game.seven, _text(picked)]
		"take": return "take:%d:%s" % [game.step, _text(picked)]
		"play": return "action:%d:%d" % [game.step, number]
		"seize": return "seize:%d:%d" % [game.step, number]
		"trade": return "trade:%d:%d:%d" % [game.step, give, take]
		"yes", "no": return "%s:%d" % [button, game.offer.id]
		"answer": return "choose:%d" % number
		"ask":
			var kind := "counter:%d" % game.offer.id if game.offer else "offer:%d" % game.step
			var command := "%s:%s:%s" % [kind, _text(deal.give), _text(deal.get)]
			deal = {}
			return command
		"offer", "other": deal = {"stage": "give", "give": NONE.duplicate(), "get": NONE.duplicate()}
		"next": deal.stage = "get"
		"clear": picked = NONE.duplicate()
		"actions": is_showing_actions = true
		"hide": is_showing_actions = false
		"cancel":
			forget_trade()
			deal = {}
		"card": _press_card(number)
	return ""

func _press_card(resource: int) -> void:
	if deal:
		var is_there: bool = deal.give[resource] < _own().hand[resource] if deal.stage == "give" else deal.give[resource] == 0
		if is_there and deal[deal.stage][resource] < 9:
			deal[deal.stage][resource] += 1
	elif _must_put_back():
		if picked[resource] < _own().hand[resource] and _count(picked) < _owed():
			picked[resource] += 1
	elif _must_take():
		if resource in _own().gets and _count(picked) < _wanted():
			picked[resource] += 1
	elif give < 0:
		if resource in _own().gives:
			give = resource
	elif game.can_trade(give, resource):
		take = resource

static func _count(cards: Array) -> int:
	return cards.reduce(func(sum, count): return sum + count, 0)

static func _text(cards: Array) -> String:
	return ",".join(cards)

func _draw() -> void:
	if not game.is_playing:
		_draw_empty()
		_draw_buttons()
		return
	if _player() < 0:
		return
	var person: Dictionary = game.people[_player()]
	var has_won := game.phase == "over" and _is_turn()
	var is_marked := _is_waited_for() or has_won or place in game.claims
	Paint.box(self, Rect2(Vector2.ZERO, SIZE), Paint.CELL, 24, _color() if is_marked else Color.TRANSPARENT)
	Paint.box(self, Rect2(10, 10, 372, 66), _color(), 16)
	var ink := Paint.ink_on(_color())
	Paint.text(self, Vector2(26, 43), Paint.NAMES[place], 48, 800, ink, HORIZONTAL_ALIGNMENT_LEFT)
	Paint.text(self, Vector2(368, 43), "%d point%s" % [person.points, "" if person.points == 1 else "s"], 40, 800, ink, HORIZONTAL_ALIGNMENT_RIGHT)
	if is_showing_actions:
		_draw_action_cards()
		_draw_buttons()
		return
	var is_holder := game.holder == _player()
	var holds := "Longest route %d%s" % [person.route, " +2" if is_holder else ""]
	Paint.text(self, Vector2(16, 93), "%d card%s" % [person.cards, "" if person.cards == 1 else "s"], 26, 700, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
	Paint.text(self, Vector2(378, 93), holds, 26, 700, Paint.GOLD if is_holder else Paint.CHALK, HORIZONTAL_ALIGNMENT_RIGHT)
	var hidden := "Hidden +%d" % person.hiddenPoints
	Paint.text(self, Vector2(16, 120), hidden if person.hiddenPoints > 0 else "%d action card%s" % [person.actions, "" if person.actions == 1 else "s"], 24, 700,
		Paint.GOLD if person.hiddenPoints > 0 else Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
	var is_guard_holder := game.guard_holder == _player()
	Paint.text(self, Vector2(378, 120), "Largest Guard +2" if is_guard_holder else "Guards %d" % person.guards, 24, 700,
		Paint.GOLD if is_guard_holder else Paint.CHALK, HORIZONTAL_ALIGNMENT_RIGHT)
	if _must_name() and _has_phone():
		for resource in 5:
			_draw_choice(resource)
	elif _has_phone():
		_draw_secret_hand(person)
	else:
		for resource in 5:
			_draw_card(resource)
	var is_choosing := _is_turn() and not game.offer.is_empty()
	var lines := _lines()
	if place in game.claims:
		_draw_lines(["Another phone wants", "to play %s." % Paint.NAMES[place], "Is it yours?"])
	elif has_won:
		Paint.text(self, Vector2(196, 348), "Winner!", 84, 900, Paint.GOLD)
	elif is_choosing:
		_draw_answers()
	elif deal:
		_draw_cards("Give", deal.give, 308)
		_draw_cards("Get", deal.get, 350)
		_draw_lines(["Tap the cards you %s." % ("give" if deal.stage == "give" else "want")], 2)
	elif _is_asked() and not _has_phone() and not game.answer_of(_player()):
		_draw_cards("You give", game.offer.get, 308)
		_draw_cards("You get", game.offer.give, 350)
		_draw_lines(["%s offers this." % _name(game.turn)], 2)
	elif lines:
		_draw_lines(lines)
	else:
		for index in 4:
			_draw_cost(index, 300 + index * 35)
	_draw_buttons()

func _draw_lines(lines: Array, from := 0) -> void:
	for index in lines.size():
		Paint.text(self, Vector2(196, 308 + (from + index) * 42), lines[index], 31, 700, Paint.CHALK)

func _draw_buttons() -> void:
	var all := buttons()
	for id in all:
		if all[id][1]:
			Paint.button(self, all[id][0], all[id][1], all[id][2], 26 if all[id][0].size.x < 100 else 31)

func _draw_empty() -> void:
	var is_taken := _player() >= 0
	Paint.box(self, Rect2(Vector2.ZERO, SIZE), _color() if is_taken else Paint.CELL, 24, _color())
	var ink := Paint.ink_on(_color()) if is_taken else Paint.CHALK
	Paint.text(self, Vector2(196, 210), Paint.NAMES[place], 90, 800, ink)
	var words := "Tap to play"
	if place in game.claims:
		words = "Another phone?"
	elif _has_phone():
		words = "phone is away" if place in game.away else "has a phone"
	elif is_taken:
		words = "plays"
	Paint.text(self, Vector2(196, 300), words, 50, 700, ink)

## Only the number of cards, because the cards are on the phone.
func _draw_secret_hand(person: Dictionary) -> void:
	Paint.box(self, Rect2(12, 136, 368, 140), Paint.INK, 12)
	var is_away := place in game.away
	Paint.text(self, Vector2(110, 206), str(person.cards), 104, 900, Paint.CHALK)
	Paint.text(self, Vector2(280, 184), "phone away" if is_away else "on the phone", 28, 700, Paint.GOLD if is_away else Paint.CHALK)
	if person.got > 0:
		Paint.text(self, Vector2(280, 232), "+%d" % person.got, 44, 800, Paint.GOLD)

## The action cards of an open hand, in place of its resources and the costs.
func _draw_action_cards() -> void:
	var kinds := _held_kinds()
	if kinds.is_empty():
		Paint.text(self, Vector2(196, 200), "No action cards yet", 31, 700, Paint.CHALK)
	for index in kinds.size():
		var kind: int = kinds[index]
		var row := _action_row(index, kinds.size())
		var top := row.get_center() - Vector2(row.size.x / 2 - 16, 13)
		var count: int = _own().actions[kind]
		var is_playable: bool = _is_turn() and kind in _own().playable
		Paint.box(self, row, Paint.GOLD if is_playable else Paint.INK, 12)
		Paint.box(self, row.grow(-3), Paint.INK, 10)
		var title: String = View.action_cards[kind][0]
		Paint.text(self, top, title if count == 1 else "%s × %d" % [title, count], 28, 800, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
		Paint.text(self, top + Vector2(0, 28), View.action_cards[kind][1], 22, 600, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
		var state := ""
		if is_playable:
			state = "Tap again" if chosen == "play %d" % kind else "Play"
		elif _is_turn() and kind != HIDDEN_POINT and _own().fresh.count(kind) == count:
			state = "new"
		Paint.text(self, top + Vector2(row.size.x - 32, 0), state, 28, 800, Paint.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)

## A resource that a Seizure can take.
func _draw_choice(resource: int) -> void:
	var rect := _card(resource)
	var ink := Paint.ink_on(Paint.LAND[resource])
	Paint.box(self, rect, Paint.LAND[resource], 12, Color.WHITE if chosen == "seize %d" % resource else Color.TRANSPARENT)
	Paint.text(self, rect.position + Vector2(34, 19), View.RESOURCES[resource], 25, 700, ink)
	Paint.symbol(self, rect.position + Vector2(34, 75), resource, 24, ink)

func _draw_card(resource: int) -> void:
	var own := _own()
	var rect := _card(resource)
	var face := Paint.LAND[resource]
	var count: int = own.hand[resource]
	var change := _change(resource)
	var is_picked := change != "" or chosen == "seize %d" % resource
	Paint.box(self, rect, face if count > 0 or is_picked else Color(face, 0.35), 12, Color.WHITE if is_picked else Color.TRANSPARENT)
	var ink := Paint.ink_on(face) if count > 0 else Paint.CHALK
	Paint.text(self, rect.position + Vector2(34, 19), View.RESOURCES[resource], 25, 700, ink)
	Paint.symbol(self, rect.position + Vector2(34, 48), resource, 13, ink)
	Paint.text(self, rect.position + Vector2(34, 84), str(count), 46, 800, ink)
	if not is_picked and give < 0 and not deal and own.gained[resource] > 0 and not _must_put_back():
		change = "+%d" % own.gained[resource]
	if change:
		var note := Rect2(rect.position + Vector2(6, 104), Vector2(56, 32))
		Paint.box(self, note, Paint.INK, 10)
		Paint.text(self, note.get_center(), change, 30, 800, Paint.GOLD)
	elif _can_trade():
		Paint.text(self, rect.position + Vector2(34, 121), "%d:1" % _rate(resource), 30, 700, ink)

func _rate(resource: int) -> int:
	return game.people[_player()].rates[resource]

## What the player has chosen to do with a card, or nothing.
func _change(resource: int) -> String:
	if deal:
		var count: int = deal.get[resource] - deal.give[resource]
		return "%+d" % count if count else ""
	if picked[resource] > 0:
		return "%s%d" % ["+" if _must_take() else "-", picked[resource]]
	if resource == give:
		return "-%d" % _rate(resource)
	return "+1" if resource == take else ""

func _draw_symbol(resource: int, middle: Vector2, shade := Color.WHITE) -> void:
	Paint.box(self, Rect2(middle - Vector2(15, 15), Vector2(30, 30)), Paint.LAND[resource] * shade, 6)
	Paint.symbol(self, middle, resource, 10, Paint.ink_on(Paint.LAND[resource]) * shade)

## The costs of the pieces, and then of an action card.
func _draw_cost(index: int, y: float) -> void:
	var is_piece := index < 3
	var kind: String = View.KINDS[index] if is_piece else "action"
	var left: int = game.people[_player()].left[index] if is_piece else game.stack
	# Whether a secret hand can pay is not for the table.
	var can_build: bool = left > 0 if _has_phone() else _own().affords[index]
	var shade := Color.WHITE if can_build else Color(Color.WHITE, 0.75)
	Paint.text(self, Vector2(16, y), kind.capitalize() if is_piece else "Card", 28, 700, Paint.CHALK * shade, HORIZONTAL_ALIGNMENT_LEFT)
	var x := 146.0
	for resource in 5:
		for card in View.costs[kind][resource]:
			_draw_symbol(resource, Vector2(x, y), shade)
			x += 34
	Paint.text(self, Vector2(380, y), "%d left" % left, 27, 700, Paint.CHALK * shade, HORIZONTAL_ALIGNMENT_RIGHT)

## A number and a symbol for each kind of card, and where they end.
func _draw_counts(cards: Array, x: float, y: float, step := 60.0) -> float:
	for resource in 5:
		if cards[resource] > 0:
			Paint.text(self, Vector2(x, y), str(cards[resource]), 31, 800, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
			_draw_symbol(resource, Vector2(x + step * 0.6, y))
			x += step
	return x

func _draw_cards(label: String, cards: Array, y: float) -> void:
	Paint.text(self, Vector2(16, y), label, 29, 700, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
	_draw_counts(cards, 136, y)

func _draw_answers() -> void:
	var others := range(game.people.size()).filter(func(player): return player != game.turn)
	var answers: Array = game.offer.answers
	var all := buttons()
	for index in others.size():
		# Those who answered stand first, in the order of their buttons.
		var is_there := index < answers.size()
		var player: int = answers[index].player if is_there else others.filter(func(other): return not game.answer_of(other))[index - answers.size()]
		var row := _row(index)
		var y := row.get_center().y
		var id := "answer %d" % answers[index].id if is_there else ""
		if all.has(id):
			Paint.box(self, row, Paint.GOLD.darkened(0.5) if chosen != id else Paint.INK, 12, Paint.GOLD)
		var words := "..."
		if is_there:
			words = {"yes": "yes", "no": "no", "counter": "" if answers[index].has("give") else "offers"}[answers[index].says]
			if chosen == id:
				words = "tap again"
		Paint.text(self, Vector2(24, y), "%s: %s" % [_name(player), words], 28, 700, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
		if is_there and answers[index].says == "counter" and chosen != id:
			if answers[index].has("give"):
				var kinds: int = 10 - answers[index].give.count(0) - answers[index].get.count(0)
				var step := minf(60, 216.0 / kinds)
				var x := _draw_counts(answers[index].give, 118, y, step)
				Paint.text(self, Vector2(x + 2, y), "for", 24, 600, Paint.CHALK, HORIZONTAL_ALIGNMENT_LEFT)
				_draw_counts(answers[index].get, x + 40, y, step)
			else:
				Paint.text(self, Vector2(372, y), "on phone", 26, 600, Paint.CHALK, HORIZONTAL_ALIGNMENT_RIGHT)

## What this player can do now, in place of the costs.
func _lines() -> Array:
	if _must_put_back():
		if _has_phone():
			return ["Put back %d cards," % _owed(), "on your phone."]
		return ["Put back %d cards." % _owed(), "Tap the cards to give up.", "%d of %d chosen" % [_count(picked), _owed()]]
	if _must_take():
		return ["Take %d, on your phone." % _wanted()] if _has_phone() else ["Tap the cards you want.", "%d of %d chosen" % [_count(picked), _wanted()]]
	if _must_name():
		return ["Tap again to take all %s." % View.RESOURCES[chosen.get_slice(" ", 1).to_int()]] if chosen else ["Take all cards of one", "resource from everybody."]
	if _is_asked():
		var answer := game.answer_of(_player())
		if answer:
			return [{"yes": "You said yes.", "no": "You said no.", "counter": "You made another offer."}[answer.says], "%s decides." % _name(game.turn)]
		return ["%s offers a trade." % _name(game.turn), "Answer on your phone."]
	if not _is_waited_for():
		return []
	if game.phase == "steal":
		return ["Tap again to take a card."] if chosen else ["Take one card from:"]
	if give >= 0 and take < 0:
		return ["%d %s for 1 of:" % [_rate(give), View.RESOURCES[give]], "Tap the card you want."]
	if give >= 0:
		return ["%d %s for 1 %s" % [_rate(give), View.RESOURCES[give], View.RESOURCES[take]]]
	return []

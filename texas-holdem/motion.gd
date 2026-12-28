extends RefCounted

const DEAL_STEP := 0.055
const DEAL := 0.26
const CARD_STEP := 0.09
const CARD := 0.42
const CHIPS := 0.36
const POT_STEP := 0.22
const ACT := 0.4
const WIN := 0.9
const LEVEL := 2.0
const LATE := 0.25

var due := []
var events := []
var held := {}
var length := 0.0
var clock := 0.0

static func between(before: Dictionary, after: Dictionary) -> Array:
	var found := _table(before, after)
	if before.get("night") and after.get("night"):
		return _night(before, after, found) + found
	return found

static func _night(before: Dictionary, after: Dictionary, table: Array) -> Array:
	var found := []
	if after.night.over and after.action == "over":
		if before.action != "over":
			found.append({"kind": "champion", "spot": 0, "at": 0.0, "time": WIN, "sound": "win"})
		return found
	if after.night.raised and before.hand != after.hand and not table.is_empty():
		found.append({"kind": "level", "spot": 0, "at": 0.0, "time": LEVEL, "sound": "level"})
	var at := 0.0
	for event in table:
		at = maxf(at, event.at + event.time)
	var known: Array = before.night.places.map(func(entry): return entry.seat)
	for entry in after.night.places:
		if entry.out and entry.seat not in known:
			var event := {"kind": "out", "spot": int(entry.seat), "at": at, "time": ACT}
			if found.is_empty() or found[-1].kind != "out":
				event.sound = "out"
			found.append(event)
	return found

static func _table(before: Dictionary, after: Dictionary) -> Array:
	if before.is_empty() or after.action in ["setup", "deal", "over"]:
		return []
	var fresh: bool = before.hand != after.hand
	if fresh and (after.action == "end" or not after.community.is_empty()):
		return []
	var found := []
	var t := 0.0
	var old := {}
	if fresh:
		var order: Array = after.seats.filter(func(seat): return seat.playing).map(func(seat): return int(seat.number))
		order = order.filter(func(n): return n > after.button) + order.filter(func(n): return n <= after.button)
		for i in order.size() * 2:
			found.append({"kind": "deal", "spot": order[i % order.size()], "second": i >= order.size(), "at": i * DEAL_STEP, "time": DEAL, "sound": "deal"})
			t = i * DEAL_STEP + DEAL
	else:
		for seat in before.seats:
			old[int(seat.number)] = seat
		found.append_array(_wordless(before, after, old))
	var paying := t
	var sounded := false
	var refunds := []
	for seat in after.seats:
		if not seat.playing:
			continue
		var n := int(seat.number)
		var was: Dictionary = old.get(n, {})
		var added := int(seat.total + seat.refund - was.get("total", 0) - was.get("refund", 0))
		var returned := int(seat.refund - was.get("refund", 0))
		if added > 0:
			var event := {"kind": "bet", "spot": n, "amount": added, "at": t, "time": CHIPS}
			if not sounded:
				event.sound = "allin" if not fresh and added == int(was.get("stack", 0)) else "chips"
			sounded = true
			found.append(event)
			paying = t + CHIPS
		if returned > 0:
			refunds.append({"kind": "refund", "spot": n, "amount": returned, "at": 0.0, "time": CHIPS})
	var act := t if fresh else minf(paying, 0.2)
	t = paying
	for i in range(0 if fresh else before.community.size(), after.community.size()):
		found.append({"kind": "card", "spot": i, "at": t, "time": CARD, "sound": "card"})
		act = t + CARD
		t += CARD_STEP
	t = maxf(paying, act if after.community.size() > before.community.size() else 0.0)
	for refund in refunds:
		refund.at = t
	found.append_array(refunds)
	var ending: bool = after.action == "end" and before.action != "end"
	if ending and t > 0:
		found.append({"kind": "hold", "spot": 0, "at": 0.0, "time": t})
	var turned := false
	for seat in after.seats:
		if not seat.shown.is_empty() and old.get(int(seat.number), {}).get("shown", []).is_empty():
			var event := {"kind": "show", "spot": int(seat.number), "at": t, "time": CARD}
			if not turned:
				event.sound = "card"
			turned = true
			found.append(event)
	if ending:
		found.append_array(_payment(after, t + 0.12))
	elif after.actor and (fresh or after.actor != before.actor):
		found.append({"kind": "act", "spot": int(after.actor), "from": 0 if fresh else int(before.actor), "at": act, "time": ACT, "sound": "next"})
	return found

static func _wordless(before: Dictionary, after: Dictionary, old: Dictionary) -> Array:
	if before.action == "end":
		return []
	var now := {}
	for seat in after.seats:
		now[int(seat.number)] = seat
	var found := []
	var left := false
	for n in old:
		if not old[n].playing or old[n].folded:
			continue
		var gone: bool = not now.has(n) or not now[n].playing
		left = left or gone
		if gone or now[n].folded:
			found.append({"kind": "fold", "spot": n, "at": 0.0, "time": 0.0, "sound": "fold"})
	var actor := int(before.actor)
	if actor and not left and after.actor != actor and not now[actor].folded and now[actor].total + now[actor].refund == old[actor].total + old[actor].refund:
		found.append({"kind": "check", "spot": actor, "at": 0.0, "time": 0.0, "sound": "check"})
	return found

static func _payment(after: Dictionary, start: float) -> Array:
	var found := []
	var t := start
	for pot in after.payouts:
		for award in pot.awards:
			found.append({"kind": "award", "spot": int(award.seat), "amount": int(award.amount), "at": t, "time": CHIPS})
		found[-pot.awards.size()].sound = "chips"
		t += POT_STEP
	for win in after.winners:
		found.append({"kind": "win", "spot": int(win.seat), "at": start, "time": WIN})
	found[-after.winners.size()].sound = "win"
	return found

func play(before: Dictionary, after: Dictionary) -> void:
	finish()
	events = between(before, after)
	clock = 0.0
	for event in events:
		length = maxf(length, event.at + event.time)
	if pending("hold"):
		held = before.duplicate(true)
		held.community = after.community
		held.action = "held"
		held.actor = 0

func finish() -> void:
	events = []
	due = []
	held = {}
	length = 0.0

func running() -> bool:
	return not events.is_empty()

func pending(kind: String, spot := 0) -> bool:
	return events.any(func(event): return event.kind == kind and event.spot == spot and clock < event.at + event.time)

func progress(event: Dictionary) -> float:
	return clampf((clock - event.at) / event.time, 0, 1) if event.time else 1.0

func advance(delta: float) -> bool:
	due = []
	if events.is_empty():
		return false
	var last := clock if clock else -1.0
	clock += delta
	var landed := false
	for event in events:
		var end: float = event.at + event.time
		landed = landed or (event.time and end > last and end <= clock)
		if event.has("sound") and event.at > last and event.at <= clock and clock - event.at < LATE and event.sound not in due:
			due.append(event.sound)
	if clock >= length:
		events = []
		return true
	return landed

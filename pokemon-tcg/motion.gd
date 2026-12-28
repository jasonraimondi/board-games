extends RefCounted

const LATE := 0.25
const SOUNDS := {"Draw": "card", "Turn": "next", "Win": "win"}

var due := []
var events := []
var length := 0.0
var clock := 0.0

static func between(before: Dictionary, after: Dictionary) -> Array:
	if before.is_empty():
		return []
	var seen := 0
	if after.step >= before.step:
		for event in before.events:
			seen = maxi(seen, int(event.n))
	return after.events.filter(func(event): return event.n > seen and SOUNDS.has(event.kind)) \
		.map(func(event): return {"kind": event.kind, "at": 0.0, "time": 0.0, "sound": SOUNDS[event.kind]})

func play(before: Dictionary, after: Dictionary) -> void:
	finish()
	events = between(before, after)
	clock = 0.0
	for event in events:
		length = maxf(length, event.at + event.time)

func finish() -> void:
	events = []
	due = []
	length = 0.0

func running() -> bool:
	return not events.is_empty()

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

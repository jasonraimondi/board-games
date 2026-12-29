extends RefCounted

const LATE := 0.25
const MOST := 4.0
const HURRY := 2.0
const FLIP := 0.85
const COIN_REST := 0.35
const FOLLOW := {"Turn Draw": 0.75, "Discard Discard": 0.12, "Retrieve Retrieve": 0.12}
const TIMES := {"First": 1.1, "Turn": 1.2, "Draw": 0.4, "Bench": 0.45, "Attach": 0.45, "Evolve": 0.7, "Trainer": 1.8, "Active": 0.55,
	"Attack": 0.9, "Damage": 0.7, "Heal": 0.7, "Inflict": 0.8, "Shield": 0.8, "Discard": 0.3, "KnockOut": 0.9, "Prize": 0.5,
	"Retrieve": 0.4, "SuddenDeath": 1.6, "Win": 1.4, "Lasting": 0.8, "Bond": 1.0, "Toss": 0.4, "Search": 0.4, "ScoopUp": 0.6, "Trade": 2.6,
	"Weakness": 1.0, "Resistance": 1.0, "Swap": 0.45, "Return": 0.5, "Buzzap": 1.6}
# The part of the time after which the table shows the event as done. The others show it from the start.
const LANDS := {"Draw": 1.0, "Bench": 1.0, "Attach": 1.0, "Evolve": 0.5, "Trainer": 1.0, "Coins": 1.0, "Damage": 0.2, "Heal": 0.2,
	"Discard": 1.0, "KnockOut": 1.0, "Search": 1.0, "ScoopUp": 1.0, "Swap": 1.0, "Buzzap": 1.0}
const CUES := {"First": [0.35, "card"], "Turn": [0.0, "next"], "Draw": [0.0, "card"], "Bench": [0.35, "card"], "Attach": [0.35, "attach"],
	"Evolve": [0.0, "evolve"], "Trainer": [0.0, "trainer"], "Active": [0.4, "card"], "Attack": [0.05, "attack"], "Damage": [0.05, "hit"],
	"Heal": [0.05, "heal"], "Inflict": [0.05, "status"], "Shield": [0.05, "status"], "KnockOut": [0.1, "out"], "Prize": [0.0, "prize"],
	"Retrieve": [0.0, "card"], "SuddenDeath": [0.0, "sudden"], "Win": [0.0, "win"],
	"Lasting": [0.05, "status"], "Bond": [0.05, "status"], "Toss": [0.0, "card"], "Search": [0.0, "card"], "ScoopUp": [0.0, "card"], "Trade": [0.0, "trainer"],
	"Weakness": [0.05, "status"], "Resistance": [0.05, "status"], "Swap": [0.3, "attach"], "Return": [0.0, "card"], "Buzzap": [0.05, "out"]}

var due := []
var timeline := []
var landed := 0
var table: Dictionary
var past := []
var clock := 0.0
var length := 0.0
var rate := 1.0

static func _last(events: Array) -> int:
	return int(events.back().n) if events else 0

static func fresh(before: Dictionary, after: Dictionary) -> Array:
	if before.is_empty() or before.table == null or after.table == null:
		return []
	var seen := _last(before.events)
	if after.step < before.step or _last(after.events) < seen:
		return []
	var found: Array = after.events.filter(func(event): return event.n > seen)
	return [] if found and found[0].n > seen + 1 else found

static func schedule(events: Array, start := 0.0) -> Array:
	var found := []
	var end := start
	for event in events:
		var time: float = TIMES.get(event.kind, 0.0)
		var cues := [CUES[event.kind]] if CUES.has(event.kind) else []
		if event.kind == "Coins":
			time = FLIP * event.coins.size() + COIN_REST
			for i in event.coins.size():
				cues.append([FLIP * i, "toss"])
				cues.append([FLIP * (i + 1), "heads" if event.coins[i] else "tails"])
		elif event.kind == "Draw":
			time += 0.08 * (event.amount - 1)
		elif event.kind == "Toss":
			time += 0.08 * (event.cards.size() - 1)
		var at := end
		if found:
			var last: Dictionary = found.back()
			at = last.at + FOLLOW.get("%s %s" % [last.event.kind, event.kind], end - last.at)
		found.append({"event": event, "at": at, "time": time, "land": at + time * LANDS.get(event.kind, 0.0), "cues": cues})
		end = maxf(end, at + time)
	return found

func play(before: Dictionary, after: Dictionary, faces: Dictionary) -> void:
	var events := fresh(before, after)
	if events.is_empty():
		if after.table == null or after.step < before.get("step", 0) or _last(after.events) != _last(before.get("events", [])):
			finish()
		return
	var hurried := running()
	if not hurried:
		finish()
		table = before.table.duplicate(true)
		past = before.events.duplicate()
	for entry in schedule(events, length):
		entry.after = after.table
		timeline.append(entry)
		length = maxf(length, entry.at + entry.time)
	rate = maxf(HURRY if hurried else 1.0, (length - clock) / MOST)
	_land(faces)

func finish() -> void:
	timeline = []
	due = []
	landed = 0
	clock = 0.0
	length = 0.0

func running() -> bool:
	return clock < length

func now() -> Array:
	return timeline.filter(func(entry): return entry.time and entry.at <= clock and clock < entry.at + entry.time)

func progress(entry: Dictionary) -> float:
	return clampf((clock - entry.at) / entry.time, 0, 1)

func advance(delta: float, faces: Dictionary) -> void:
	due = []
	var last := clock if clock else -1.0
	clock += delta * rate
	for entry in timeline:
		for cue in entry.cues:
			var at: float = entry.at + cue[0]
			if at > last and at <= clock and clock - at < LATE * rate and cue[1] not in due:
				due.append(cue[1])
	_land(faces)

func _land(faces: Dictionary) -> void:
	while landed < timeline.size() and timeline[landed].land <= clock:
		var entry: Dictionary = timeline[landed]
		if entry.event.kind == "Active":
			var side: Dictionary = table.sides[int(entry.event.player)]
			entry.from = side.bench.find_custom(func(pokemon): return pokemon.id == entry.event.pokemon)
			entry.swapped = side.active != null
			if entry.from < 0:
				entry.time = 0.0
		if entry.event.kind in ["First", "SuddenDeath", "Win"]:
			table = entry.after.duplicate(true)
			for later in timeline.slice(landed + 1):
				if later.event.kind == "Draw":
					_move(table.sides[int(later.event.player)], -int(later.event.amount))
		apply(table, entry.event, faces)
		past.append(entry.event)
		landed += 1

static func _move(side: Dictionary, cards: int) -> void:
	side.deck -= cards
	side.hand += cards

static func find(shown: Dictionary, id: Variant) -> Variant:
	for side in shown.sides:
		for pokemon in [side.active] + side.bench:
			if pokemon and pokemon.id == id:
				return pokemon
	return null

# The name under which the views count this card on a Pokémon, or null for a Trainer.
static func energy(face: Dictionary) -> Variant:
	return null if face.kind != "Energy" else face.type if face.units == 1 else "%s%d" % [face.type, face.units]

# The card that becomes Energy by its Buzzap.
static func buzzer(faces: Dictionary) -> String:
	return faces.keys().filter(func(number): return faces[number].power and faces[number].power.name == "Buzzap")[0]

static func _calm(pokemon: Dictionary) -> void:
	pokemon.merge({"condition": null, "poisoned": false, "shielded": false, "effects": [], "powerWorks": pokemon.power != null,
		"weakness": null, "resistance": null}, true)

static func _hurt(pokemon: Dictionary, amount: int) -> void:
	pokemon.damage = maxi(0, int(pokemon.damage) + amount)
	pokemon.left = maxi(0, int(pokemon.hp - pokemon.damage))

static func _remains(pokemon: Dictionary, faces: Dictionary) -> Array:
	var cards := []
	for number in faces:
		if faces[number].kind == "Energy":
			for i in int(pokemon.energy.get(energy(faces[number]), 0)):
				cards.append(number)
		elif faces[number].name in ["PlusPower", "Defender"]:
			for i in int(pokemon.plusPower if faces[number].name == "PlusPower" else pokemon.defenders):
				cards.append(number)
	for kind in pokemon.energy:
		if kind.ends_with("2") and kind != "Colorless2":
			for i in int(pokemon.energy[kind]):
				cards.append(buzzer(faces))
	return cards + pokemon.under + [pokemon.card]

static func apply(shown: Dictionary, event: Dictionary, faces: Dictionary) -> void:
	var side: Dictionary = shown.sides[int(event.player)]
	var pokemon: Variant = find(shown, event.get("pokemon"))
	match event.kind:
		"Turn":
			shown.player = event.player
			shown.turn = event.amount
			for each in shown.sides:
				each.energyUsed = false
		"Draw":
			_move(side, int(event.amount))
		"Bench":
			side.hand -= 1
			if pokemon == null:
				side.bench.append({"id": event.pokemon, "card": event.card, "hp": faces[event.card].hp, "left": faces[event.card].hp, "damage": 0,
					"energy": {}, "plusPower": 0, "condition": null, "poisoned": false, "shielded": false, "defenders": 0, "effects": [], "usedUp": false,
					"under": [], "power": null, "powerWorks": false, "weakness": null, "resistance": null})
		"Trainer":
			side.hand -= 1
			if faces[event.card].name not in ["PlusPower", "Defender"]:
				side.discard.append(event.card)
		"Prize":
			side.prizes[int(event.amount)] = false
			side.hand += 1
		"Toss":
			side.hand -= event.cards.size()
			side.discard.append_array(event.cards)
		"Search":
			_move(side, 1)
		"Return":
			_move(side, -int(event.amount))
		"Retrieve":
			side.discard.erase(event.card)
			side.hand += 1
	if pokemon == null:
		return
	match event.kind:
		"Evolve":
			side.hand -= 1
			pokemon.under.append(pokemon.card)
			pokemon.card = event.card
			pokemon.power = faces[event.card].power.name if faces[event.card].power else null
			pokemon.hp = faces[event.card].hp
			_calm(pokemon)
			_hurt(pokemon, 0)
		"Attach":
			var type: Variant = energy(faces[event.card])
			if type:
				side.hand -= 1
				if event.text == "":
					side.energyUsed = true
				pokemon.energy[type] = pokemon.energy.get(type, 0) + 1
			elif faces[event.card].name == "Defender":
				pokemon.defenders += 1
			else:
				pokemon.plusPower += 1
		"Active":
			var place: int = side.bench.find(pokemon)
			if place >= 0:
				if side.active:
					_calm(side.active)
					side.bench[place] = side.active
				else:
					side.bench.remove_at(place)
				side.active = pokemon
		"Damage":
			_hurt(pokemon, int(event.amount))
		"Swap":
			_hurt(pokemon, -int(event.amount))
			_hurt(find(shown, event.onto), int(event.amount))
		"Heal":
			_hurt(pokemon, -int(event.amount))
		"Inflict", "Cure":
			var on: bool = event.kind == "Inflict"
			if event.text == "Poisoned":
				pokemon.poisoned = on
			else:
				pokemon.condition = event.text if on else null
				pokemon.powerWorks = pokemon.power != null and not on
		"Weakness", "Resistance":
			pokemon[event.kind.to_lower()] = event.text
		"Shield":
			pokemon.shielded = true
		"Lasting":
			if event.text not in pokemon.effects:
				pokemon.effects.append(event.text)
		"Discard":
			var type: Variant = event.text if event.text else energy(faces[event.card])
			if type and pokemon.energy.has(type):
				pokemon.energy[type] -= 1
				if not pokemon.energy[type]:
					pokemon.energy.erase(type)
			elif faces[event.card].name == "Defender":
				pokemon.defenders = maxi(0, int(pokemon.defenders) - 1)
			elif type == null:
				pokemon.plusPower = maxi(0, int(pokemon.plusPower) - 1)
			side.discard.append(event.card)
		"KnockOut", "ScoopUp", "Buzzap":
			var gone := _remains(pokemon, faces)
			if event.kind == "Buzzap":
				gone.erase(event.card)
				var holder: Dictionary = find(shown, event.onto)
				holder.energy[event.text] = holder.energy.get(event.text, 0) + 1
			if event.kind == "ScoopUp":
				gone.erase(event.card)
				side.hand += 1
			side.discard.append_array(gone)
			if side.active == pokemon:
				side.active = null
			else:
				side.bench.erase(pokemon)

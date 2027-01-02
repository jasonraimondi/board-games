extends RefCounted

## Tables as files that a person can read and write: the one on the floor, and those in the nine places of the page of saved tables. A place
## is taken if its table is there. Its picture can be missing.

const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Lanes := preload("res://lanes.gd")
const Layout := preload("res://layout.gd")
const Scenery := preload("res://scenery.gd")
const Stock := preload("res://stock.gd")
const Trains := preload("res://trains.gd")
const FORMAT := 1
## Joints are half cells in 32 bits, so no cell may lie further out.
const FAR := 1 << 29
const PLACES := 9
const PICTURE_QUALITY := 0.9
## What can keep a table from being saved, continued or thrown away.
enum {NO_TROUBLE, NO_ROOM, NO_PLACE, UNREADABLE}

static var path := "user://table.json"
## The day for tables that are saved now, as 2027-01-31. Empty for that of the clock.
static var day := ""

## A file that is not a whole table is put aside, and the table is empty.
static func read() -> Hands:
	if not FileAccess.file_exists(path):
		return Hands.new()
	var hands := from_text(FileAccess.get_file_as_string(path))
	if hands:
		return hands
	DirAccess.rename_absolute(path, path.get_basename() + ".bad.json")
	return Hands.new()

## Returns whether the table is in the file.
static func write(hands: Hands) -> bool:
	return _stage(path, to_text(hands).to_utf8_buffer()) and _put_in_place(path)

## The app can be killed at any time, so the old file stays whole until the new one is.
static func _stage(file: String, bytes: PackedByteArray) -> bool:
	var made := FileAccess.open(file + ".new", FileAccess.WRITE)
	if not made:
		return false
	made.store_buffer(bytes)
	made.close()
	if is_written(file + ".new", bytes):
		return true
	DirAccess.remove_absolute(file + ".new")
	return false

static func _put_in_place(file: String) -> bool:
	return DirAccess.rename_absolute(file + ".new", file) == OK

## Storing on a full disk reports no error, so only reading back shows what the file has.
static func is_written(file: String, bytes: PackedByteArray) -> bool:
	return FileAccess.get_file_as_bytes(file) == bytes

static func today() -> String:
	return day if day else Time.get_date_string_from_system()

static func folder() -> String:
	return path.get_basename() + "s"

static func _file(name: Variant, ending := "json") -> String:
	return "%s/%s.%s" % [folder(), name, ending]

static func is_taken(place: int) -> bool:
	return FileAccess.file_exists(_file(place))

## The first place without a table, apart from that of the table on the floor, or 0.
static func free_place(hands: Hands) -> int:
	for place in range(1, PLACES + 1):
		if place != hands.place and not is_taken(place):
			return place
	return 0

## Returns null if there is no whole table.
static func table_in(place: int) -> Hands:
	var hands := from_text(FileAccess.get_file_as_string(_file(place))) if is_taken(place) else null
	if hands:
		hands.place = place
	return hands

## The day on which the table in this place was saved, or "" if its file does not say.
static func day_of(place: int) -> String:
	var saved: Variant = _look_in(_file(place)).get("saved")
	return saved if saved is String else ""

## Returns null if there is none.
static func picture_in(place: int) -> Image:
	var bytes := FileAccess.get_file_as_bytes(_file(place, "jpg")) if FileAccess.file_exists(_file(place, "jpg")) else PackedByteArray()
	var picture := Image.new()
	return picture if bytes and picture.load_jpg_from_buffer(bytes) == OK else null

static func is_empty(hands: Hands) -> bool:
	return not (hands.layout.pieces or hands.trains.all or hands.trains.loose or hands.carried.values().any(func(it): return it.has("train")) or hands.held.values().any(func(it): return it.id))

## Must be asked before the table on the floor is saved in its place. An empty one would take the place of the last one there, and a file
## that cannot be read may be a table for a newer game.
static func check_place(hands: Hands) -> void:
	if is_empty(hands) or is_taken(hands.place) and not table_in(hands.place):
		hands.place = 0

## The picture can be null. Either all of it is saved, or the place is as it was.
static func save_in(place: int, hands: Hands, picture: Image) -> bool:
	DirAccess.make_dir_recursive_absolute(folder())
	if not _stage(_file(place), to_text(hands, place, today()).to_utf8_buffer()):
		return false
	if not picture:
		DirAccess.remove_absolute(_file(place, "jpg"))
	elif not (_stage(_file(place, "jpg"), picture.save_jpg_to_buffer(PICTURE_QUALITY)) and _put_in_place(_file(place, "jpg"))):
		DirAccess.remove_absolute(_file(place) + ".new")
		return false
	return _put_in_place(_file(place))

## Saves the table on the floor in its place, or the first free one, and makes the one in `place` the table on the floor. Its file changes
## last and at once, so that both tables are there whenever the app is killed. Returns {trouble}, and the new {hands} if there is none.
static func go_on_with(place: int, hands: Hands, picture: Image) -> Dictionary:
	var wanted := table_in(place)
	if not wanted:
		return {"trouble": UNREADABLE}
	check_place(hands)
	var own := hands.place if hands.place else free_place(hands)
	if not is_empty(hands) and not own:
		return {"trouble": NO_PLACE}
	if not _stage(path, to_text(wanted).to_utf8_buffer()):
		return {"trouble": NO_ROOM}
	if not is_empty(hands) and not save_in(own, hands, picture):
		DirAccess.remove_absolute(path + ".new")
		return {"trouble": NO_ROOM}
	return {"trouble": NO_TROUBLE, "hands": wanted} if _put_in_place(path) else {"trouble": NO_ROOM}

## Only the last one that was thrown away can come back.
static func throw_away(place: int) -> bool:
	# Without its own picture, it must not show that of the one before it.
	DirAccess.remove_absolute(_file("thrown", "jpg"))
	if DirAccess.rename_absolute(_file(place), _file("thrown")) != OK:
		return false
	DirAccess.rename_absolute(_file(place, "jpg"), _file("thrown", "jpg"))
	return true

## Where the last one that was thrown away would go: to its old place, or the first free one. 0 if there is none.
static func place_to_bring_back(hands: Hands) -> int:
	if not FileAccess.file_exists(_file("thrown")):
		return 0
	var old := _place_in(_look_in(_file("thrown")))
	return old if old and old != hands.place and not is_taken(old) else free_place(hands)

static func bring_back(hands: Hands) -> bool:
	var place := place_to_bring_back(hands)
	if not place:
		return false
	# One that was left when the app was killed in the middle of a throw is that of the thrown table, if it is in its old place.
	if FileAccess.file_exists(_file("thrown", "jpg")) or place != _place_in(_look_in(_file("thrown"))):
		DirAccess.remove_absolute(_file(place, "jpg"))
	if DirAccess.rename_absolute(_file("thrown"), _file(place)) != OK:
		return false
	DirAccess.rename_absolute(_file("thrown", "jpg"), _file(place, "jpg"))
	return true

## Whether people have changed nothing since the table was saved in its place. What moves by itself does not count.
static func is_as_saved(hands: Hands) -> bool:
	var saved := table_in(hands.place) if hands.place else null
	return saved != null and _without_motion(saved) == _without_motion(hands)

static func _without_motion(hands: Hands) -> Array:
	var found := []
	for piece in hands.layout.pieces.values():
		if _moves_by_itself(piece.kind):
			found.append(piece.kind)
		else:
			found.append("%s %s %d %d %s" % [piece.kind, piece.cell, piece.turn, 0 if Kinds.is_switch(piece.kind) else piece.get("way", 0), piece.get("alternates", false)])
	for train in hands.trains.all + hands.trains.loose:
		found.append("train %d %d %d %s" % [train.color, train.engine, train.pace, range(train.wagons).map(func(i): return train.kind(i + 1))])
		for place in train.loads:
			var kind: String = train.loads[place].kind
			found.append(kind if _moves_by_itself(kind) else "%s on %d at %s" % [kind, train.color, place])
	found.sort()
	return found

## Also from the floor onto a train, and back.
static func _moves_by_itself(kind: String) -> bool:
	return Scenery.WALKERS.has(kind) or kind in Scenery.DRIVERS or kind in Scenery.BOATS

## What a file says, also if the table in it is not whole.
static func _look_in(file: String) -> Dictionary:
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(file)) == OK and json.data is Dictionary else {}

static func _place_in(found: Dictionary) -> int:
	var place := _whole([found.get("place")], 1)
	return place[0] if place and place[0] in range(1, PLACES + 1) else 0

## Gives the fences beside a gate that is in a hand the arms that they had before it was lifted.
static func _join_as_before(layout: Layout, gate: Dictionary, pieces: Dictionary) -> void:
	for heading in 4:
		var other: Vector2i = gate.cell + Kinds.STEPS[heading]
		var back := 1 << (heading + 2) % 4
		if gate.get("joined", 0) & 1 << heading and layout.fence_at(other) and layout.takes_fence(other, back) and pieces[layout.fence_at(other)].kind == "fence":
			var fence: Dictionary = pieces[layout.fence_at(other)]
			pieces[layout.fence_at(other)] = fence.merged({"way": fence.way | back, "turn": Kinds.fence_turn(fence.way | back)}, true)

## What is in a hand counts as lying in its old place. `saved` is the day, for a table in a place.
static func to_text(hands: Hands, place := hands.place, saved := "") -> String:
	var pieces := hands.layout.pieces.duplicate()
	var in_hands := hands.held.values().filter(func(it): return it.id)
	# The old place of a car can be taken by now. Then it lies beside all others, so it comes after them.
	for it in in_hands.filter(func(it): return it.piece.kind not in Scenery.DRIVERS) + in_hands.filter(func(it): return it.piece.kind in Scenery.DRIVERS):
		pieces[it.id] = it.piece
		_join_as_before(hands.layout, it.piece, pieces)
	var taken := {}
	var trains: Array = hands.trains.all + hands.trains.loose
	# Where trains can crash, two of them can share a piece.
	var is_shared := trains.filter(func(train): return not _claim(taken, train, pieces)).size() > 0
	# The old place of a train in a hand may be gone or taken by now. Then it is back in its drawer.
	for it in hands.carried.values().filter(func(it): return it.has("train")):
		if _claim(taken, it.train, pieces):
			trains.append(it.train)
		else:
			_add_loads(pieces, hands, it)
	var table := {
		"format": FORMAT,
		"pieces": pieces.keys().map(func(id):
			var found := {"id": id, "kind": pieces[id].kind, "cell": _pair(pieces[id].cell), "turn": pieces[id].turn}
			# As before fences had corners. That a straight one has no way also lets an older game read it.
			var is_plain: bool = pieces[id].kind == "fence" and pieces[id].way in [5, 10]
			found.merge({"way": pieces[id].way} if pieces[id].has("way") and not is_plain else {})
			found.merge({"alternates": true} if pieces[id].get("alternates", false) else {})
			if hands.layout.walkers.has(id):
				var it: Layout.Walker = hands.layout.walkers[id]
				found.merge({"at": [it.at.x, it.at.y], "heading": rad_to_deg(it.heading)})
			if hands.layout.boats.has(id):
				var boat: Layout.Boat = hands.layout.boats[id]
				found.merge({"cell": _pair(boat.cell), "at": [boat.at.x, boat.at.y], "heading": rad_to_deg(boat.heading)}, true)
			if hands.layout.cars.has(id):
				var car: Layout.Car = hands.layout.cars[id]
				found.merge({"cell": _pair(car.cell), "turn": car.to, "from": car.from, "along": car.at}, true)
			return found),
		"trains": trains.map(_describe),
	}
	table.merge({"shared": true} if is_shared else {})
	table.merge({"place": place} if place else {})
	table.merge({"saved": saved} if saved else {})
	return JSON.stringify(table, "", false, true)

## What rides on a train in a hand whose place is gone. It stands on the floor near that.
static func _add_loads(pieces: Dictionary, hands: Hands, it: Dictionary) -> void:
	var taken := {}
	for id in pieces:
		if not hands.layout.pieces.has(id):
			taken[pieces[id].cell] = true
	for place in it.train.loads:
		var cell := hands.trains.floor_near(it.stood[place.x].origin, taken)
		taken[cell] = true
		pieces[pieces.keys().max() + 1 if pieces else 1] = {"kind": it.train.loads[place].kind, "cell": cell, "turn": 0}

static func _describe(train: Trains.Train) -> Dictionary:
	var found := {"color": Trains.COLORS[train.color], "way": train.heads()}
	# As in a file from before trains had a lever and more or fewer wagons.
	var usual := Trains.Train.new()
	found.merge({"pace": Trains.STEPS[train.pace]} if train.pace != usual.pace else {})
	found.merge({"wagons": train.wagons} if train.wagons != usual.wagons else {})
	found.merge({"engine": Stock.NAMES[train.engine]} if train.engine != usual.engine else {})
	# The usual wagons of this engine were others once, so a file always names them.
	if train.kinds or train.engine == Stock.WESTERN and train.wagons:
		found.kinds = range(train.wagons).map(func(i): return Stock.NAMES[train.kind(i + 1)])
	if train.loads:
		found.loads = train.loads.keys().map(func(place):
			var load := {"wagon": place.x, "kind": train.loads[place].kind}
			load.merge({"seat": place.y} if place.y else {})
			load.merge({"rides": true} if train.loads[place].get("rides", false) else {})
			return load)
	if train.stands:
		found.loose = train.stands.map(func(car): return [car.origin.x, car.origin.y, rad_to_deg(car.get_rotation())])
		found.cells = train.cells.keys().map(_pair)
		if train.decks:
			found.decks = train.decks.keys().map(_pair)
	else:
		found.track = train.track.map(func(entry): return [entry.x, absi(entry.y) - 1, signi(entry.y)])
		found.at = train.at
	return found

static func _pair(cell: Vector2i) -> Array:
	return [cell.x, cell.y]

## Takes the cells under a train for it, apart from those of a deck. Returns false if its track is gone or another train is there.
static func _claim(taken: Dictionary, train: Trains.Train, pieces: Dictionary) -> bool:
	var below := {}
	for cell in train.cells:
		below[[cell, false]] = true
	for cell in train.decks:
		below[[cell, true]] = true
	for entry in train.track if not train.stands else []:
		if not pieces.has(entry.x):
			return false
		var piece: Dictionary = pieces[entry.x]
		var cells := Kinds.cells(piece.kind, piece.cell, piece.turn)
		for i in cells.size():
			below[[cells[i], Kinds.is_deck(piece.kind, i)]] = true
	if below.keys().any(func(place): return taken.has(place)):
		return false
	taken.merge(below)
	return true

## Returns null if anything in the text cannot be on a table.
static func from_text(text: String) -> Hands:
	var json := JSON.new()
	if json.parse(text) != OK or json.data is not Dictionary:
		return null
	var found: Dictionary = json.data
	if _whole([found.get("format")], 1) != [FORMAT] or found.get("pieces") is not Array or found.get("trains") is not Array:
		return null
	var hands := Hands.new()
	hands.place = _place_in(found)
	var taken := {}
	# A car may have driven onto a road that is younger than itself, and a boat onto such water.
	var drives := func(piece: Variant) -> bool: return piece is Dictionary and (piece.has("from") or piece.get("kind") is String and piece.kind in Scenery.BOATS)
	var pieces: Array = found.pieces.filter(func(piece): return not drives.call(piece)) + found.pieces.filter(drives)
	if pieces.all(func(piece): return _lay(hands, piece)) and found.trains.all(func(train): return _stand(hands, taken, train, found.get("shared") is bool and found.shared)):
		return hands
	return null

static func _lay(hands: Hands, found: Variant) -> bool:
	if found is not Dictionary or not Kinds.ALL.has(found.get("kind")):
		return false
	var cell := _whole(found.get("cell"), 2)
	var numbers := _whole([found.get("id"), found.get("turn")], 2)
	if not cell or not numbers or numbers[0] < 1 or numbers[1] not in range(4) or hands.layout.pieces.has(numbers[0]):
		return false
	var way := _whole([found.get("way", 0)], 1)
	if not way or way[0] not in range(Kinds.ways(found.kind)):
		return false
	if found.get("alternates", false) is not bool or found.get("alternates", false) and not Kinds.is_switch(found.kind):
		return false
	if found.kind == "street" and numbers[1] != Kinds.street_turn(way[0]):
		return false
	if found.kind == "fence" and found.has("way") and (way[0] == 0 or numbers[1] != Kinds.fence_turn(way[0])):
		return false
	if hands.is_out(found.kind):
		return true
	if found.kind in Scenery.WALKERS:
		return _stand_walker(hands.layout, found, Vector2i(cell[0], cell[1]), numbers[1], numbers[0])
	if found.kind in Scenery.DRIVERS and hands.layout.street_at(Vector2i(cell[0], cell[1])):
		return _start_car(hands.layout, found, Vector2i(cell[0], cell[1]), numbers[1], numbers[0])
	if found.kind in Scenery.BOATS and hands.layout.water_at(Vector2i(cell[0], cell[1])):
		return _launch(hands.layout, found, Vector2i(cell[0], cell[1]), numbers[1], numbers[0])
	if found.kind in Scenery.DRIVERS + Scenery.BOATS:
		return hands.layout.lay({"kind": found.kind, "cell": Vector2i(cell[0], cell[1]), "turn": numbers[1]}, numbers[0]) > 0
	var id := hands.layout.put(found.kind, Vector2i(cell[0], cell[1]), numbers[1], numbers[0], way[0])
	if id and found.get("alternates", false):
		hands.layout.pieces[id].alternates = true
	return id > 0

static func _start_car(layout: Layout, found: Dictionary, cell: Vector2i, turn: int, id: int) -> bool:
	var from := _whole([found.get("from", (turn + 2) % 4)], 1)
	if not from or from[0] not in range(4) or from[0] == turn or not _are_numbers([found.get("along", 0)], 1):
		return false
	var along := clampf(found.get("along", 0), 0, Lanes.length(from[0], turn))
	if layout.has_room_on_road(Lanes.spot(cell, from[0], turn, along), 0, Lanes.CAR.x * 0.75):
		layout.lay_on_road(id, found.kind, cell, Vector2i(from[0], turn), along)
	else:
		layout.lay({"kind": found.kind, "cell": cell, "turn": turn}, id)
	return true

## One that was below a bridge comes back beside it, since the bridge is closed now.
static func _launch(layout: Layout, found: Dictionary, cell: Vector2i, turn: int, id: int) -> bool:
	var at: Variant = found.get("at", [cell.x + 0.5, cell.y + 0.5])
	var heading: Variant = found.get("heading", turn * 90)
	if not _are_numbers(at, 2) or not _are_numbers([heading], 1):
		return false
	layout.lay({"kind": found.kind, "cell": cell, "turn": turn}, id)
	if layout.boats.has(id) and layout.boats[id].cell == cell:
		layout.boats[id].heading = deg_to_rad(heading)
		if layout.is_sea(Vector2i(Vector2(at[0], at[1]).floor())) and Vector2(at[0], at[1]).distance_to(layout.berth(cell)) < 1:
			layout.boats[id].at = Vector2(at[0], at[1])
			layout.boats[id].rests = false
			layout.boats[id].curve.assign([layout.boats[id].at, (layout.boats[id].at + layout.berth(cell)) / 2, layout.berth(cell)])
	return true

## In a table from before they walked, they have no place but their cell.
static func _stand_walker(layout: Layout, found: Dictionary, cell: Vector2i, turn: int, id: int) -> bool:
	var at: Variant = found.get("at", [cell.x + 0.5, cell.y + 0.5])
	var heading: Variant = found.get("heading", turn * 90)
	if not _are_numbers(at, 2) or not _are_numbers([heading], 1):
		return false
	layout.lay({"kind": found.kind, "cell": cell, "turn": turn}, id)
	layout.stand(id, Vector2(at[0], at[1]), deg_to_rad(heading))
	return true

static func _stand(hands: Hands, taken: Dictionary, found: Variant, may_share: bool) -> bool:
	if found is not Dictionary or found.get("color") not in Trains.COLORS:
		return false
	var train := Trains.Train.new()
	train.color = Trains.COLORS.find(found.color)
	var way := _whole([found.get("way", 1)], 1)
	if way not in [[1], [-1]] or (hands.trains.all + hands.trains.loose).any(func(other): return other.color == train.color):
		return false
	train.way = way[0]
	var pace := Trains.STEPS.find(found.get("pace", Trains.STEPS[train.pace]))
	var wagons := _whole([found.get("wagons", train.wagons)], 1)
	if pace < 1 or not wagons or wagons[0] not in range(Trains.MOST_WAGONS + 1):
		return false
	train.pace = pace
	train.wagons = wagons[0]
	var engine := Stock.NAMES.find(found.get("engine", Stock.NAMES[train.engine]))
	var kinds: Variant = found.get("kinds", [])
	if engine not in range(Stock.ENGINES) or kinds is not Array or kinds.size() not in [0, train.wagons]:
		return false
	train.engine = engine
	for name in kinds:
		var kind := Stock.NAMES.find(name)
		if kind < Stock.ENGINES or Stock.is_caboose(kind) and train.kinds.size() < kinds.size() - 1:
			return false
		train.kinds.append(kind)
	if engine == Stock.WESTERN:
		if not train.kinds:
			train.kinds.assign(range(train.wagons).map(func(i): return Stock.FLAT if i else Stock.COAL_CAR))
		if train.ordinary() == train.wagons and hands.trains.has_usual_wagons(train):
			train.kinds.clear()
	if not _read_loads(hands, train, found.get("loads", [])):
		return false
	if found.has("loose"):
		if not _read_loose(train, found) or not _claim(taken, train, {}) and not may_share:
			return false
		hands.trains.loose.append(train)
		return true
	if not _read_track(train, found, hands.layout.pieces) or not _claim(taken, train, hands.layout.pieces) and not may_share or not hands.trains.is_on_track(train):
		return false
	hands.trains.add(train)
	return true

static func _read_loads(hands: Hands, train: Trains.Train, found: Variant) -> bool:
	if found is not Array:
		return false
	for load in found:
		if load is not Dictionary or load.get("kind") is not String or load.get("rides", false) is not bool:
			return false
		var place := _whole([load.get("wagon"), load.get("seat", 0)], 2)
		if not place or place[0] not in range(1, train.wagons + 1):
			return false
		if not hands.is_out(load.kind) and not hands.trains.put_on(train, Vector2i(place[0], place[1]), {"kind": load.kind, "rides": load.get("rides", false)}):
			return false
	return true

static func _read_loose(train: Trains.Train, found: Dictionary) -> bool:
	var cars: Variant = found.loose
	var cells: Variant = found.get("cells")
	var decks: Variant = found.get("decks", [])
	if cars is not Array or cars.size() != train.wagons + 1 or not cars.all(func(car): return _are_numbers(car, 3)):
		return false
	if [cells, decks].any(func(list): return list is not Array or not list.all(func(cell): return _whole(cell, 2) != [])):
		return false
	for car in cars:
		train.stands.append(Transform2D(deg_to_rad(car[2]), Vector2(car[0], car[1])))
	for cell in cells:
		train.cells[Vector2i(cell[0], cell[1])] = true
	for cell in decks:
		train.decks[Vector2i(cell[0], cell[1])] = true
	return true

static func _read_track(train: Trains.Train, found: Dictionary, pieces: Dictionary) -> bool:
	var track: Variant = found.get("track")
	if track is not Array or track.is_empty() or not _are_numbers([found.get("at")], 1):
		return false
	for entry in track:
		var numbers := _whole(entry, 3)
		if not numbers or numbers[2] not in [1, -1] or not pieces.has(numbers[0]) or numbers[1] not in range(Kinds.paths[pieces[numbers[0]].kind].size()):
			return false
		train.track.append(Vector2i(numbers[0], (numbers[1] + 1) * numbers[2]))
	train.at = found.at
	return true

static func _are_numbers(value: Variant, count: int) -> bool:
	return value is Array and value.size() == count and value.all(func(number): return (number is float or number is int) and absf(number) <= FAR)

## JSON gives every number as a float. Returns nothing if these are not this many whole numbers.
static func _whole(value: Variant, count: int) -> Array:
	if not _are_numbers(value, count) or value.any(func(number): return number != floorf(number)):
		return []
	return value.map(func(number): return int(number))

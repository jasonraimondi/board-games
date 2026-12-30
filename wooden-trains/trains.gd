extends RefCounted

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const Shapes := preload("res://shapes.gd")

const MOST := 8
## By number of the color, its name in a file.
const COLORS := ["red", "blue", "green", "purple", "orange", "pink", "turquoise", "gray"]
const LENGTH := 2.7
const CAR := 0.82
## The middle of the engine and of each wagon, from the front of the train.
const CARS := [0.41, 1.35, 2.29]
const AXLE := 0.25

class Train:
	## The pieces under the train, from the engine back. Each is Vector2i(id, way), as Layout.next gives it.
	var track: Array[Vector2i] = []
	## How far the front of the engine is along the first piece.
	var at := 0.0
	var goes := false
	## 1 with the engine ahead, -1 with the wagons ahead.
	var way := 1
	var speed := 0.0
	var waits := 0.0
	var color := 0
	## Only for a loose train: where its cars stand, and the cells of the track that it stood on.
	var stands: Array[Transform2D] = []
	var cells := {}
	## The cells where it stood on the deck of a bridge.
	var decks := {}

var layout: Layout
var all: Array[Train] = []
## Trains that lost the track below them. They stand still, and no other train may pass through them.
var loose: Array[Train] = []

func _init(on: Layout) -> void:
	layout = on
	layout.loose_trains = loose

func clear() -> void:
	all.clear()
	loose.clear()
	layout.busy.clear()

## Where a train that is dropped here would stand, or null.
func landing(at: Vector2) -> Train:
	var nearest := Feel.REACH_TRACK
	var best := Vector2i.ZERO
	var along := 0.0
	var covered := layout.raised_at(at)
	for id in [covered] if covered and layout.pieces[covered].kind == "bridge" else _pieces_near(at):
		var kind: String = layout.pieces[id].kind
		for path in Kinds.paths[kind].size():
			var length := layout.length(id, path)
			for i in ceili(length / 0.1) + 1:
				var here := minf(i * 0.1, length)
				var distance := (at + Layout.lean * Kinds.height(kind, here)).distance_to(layout.spot(id, here, path).origin)
				if distance < nearest:
					nearest = distance
					best = Vector2i(id, path + 1)
					along = here
	if best == Vector2i.ZERO:
		return null
	var train := Train.new()
	train.track = [best]
	train.at = along
	_extend_back(train)
	_forward(train, LENGTH / 2 + maxf(0, LENGTH / 2 - _covered(train)))
	if _covered(train) < LENGTH - 0.001 or train.track.any(func(entry): return _is_taken(entry.x)):
		return null
	return train

func add(train: Train) -> void:
	all.append(train)
	_claim(train)

## Whether the pieces under a train from a file lie in one line and are long enough for it.
func is_on_track(train: Train) -> bool:
	for i in range(1, train.track.size()):
		if layout.next(_near(train.track[i - 1])) != _back(train.track[i]):
			return false
	return train.at >= 0 and train.at <= _length(train.track[0]) + 0.001 and _covered(train) >= LENGTH - 0.01

func remove(train: Train) -> void:
	all.erase(train)
	loose.erase(train)
	_let_go(train)

## Must be called before a piece is lifted. A train that has only claimed the piece finds the end of its track there. A train that
## falls from a bridge onto another one goes back into its box.
func free_piece(id: int) -> void:
	var train: Train = layout.busy.get(id)
	layout.busy.erase(id)
	if train and train.track.any(func(entry): return entry.x == id):
		train.stands = cars(train)
		for entry in train.track:
			for cell in layout.ground_cells_of(entry.x):
				train.cells[cell] = true
			if layout.pieces[entry.x].kind == "bridge":
				train.decks[layout.cells_of(entry.x)[Kinds.FLAT]] = true
		remove(train)
		loose.append(train)
	var under := layout.below(id)
	if under and (layout.has_loose_train(under) or _stands_on(under)):
		for other in loose.filter(func(other): return other.decks.has(layout.pieces[under].cell)):
			loose.erase(other)

func _stands_on(id: int) -> bool:
	return all.any(func(train): return train.track.any(func(entry): return entry.x == id))

## `at` is the place that the finger points at on the height of a train on the floor. A deck hides the trains below it.
func train_at(at: Vector2) -> Train:
	var nearest := Feel.REACH_TRAIN
	var found: Train = null
	var floor := at - Layout.lean * Shapes.CAR_MIDDLE
	var deck := Vector2i((floor + Layout.lean * (Kinds.BRIDGE_HEIGHT + Kinds.TRACK_HEIGHT)).floor())
	var is_on_deck := layout.is_bridged(deck) and layout.raised_at(floor) == layout.owner_of(deck)
	for train in all + loose:
		var cars := cars(train)
		var ups := heights(train)
		for i in cars.size():
			var up := (ups[i].x + ups[i].y) / 2
			var distance := (at + Layout.lean * up).distance_to(cars[i].origin)
			if distance <= nearest and (up > 0 or not is_on_deck):
				nearest = distance
				found = train
	return found

## How high the track lies below the front and the back axle of each car.
func heights(train: Train) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var is_flat := train.decks.is_empty() and not train.track.any(func(entry): return layout.pieces.has(entry.x) and layout.pieces[entry.x].kind == "bridge")
	for i in CARS.size():
		if is_flat:
			found.append(Vector2.ZERO)
		elif train.stands:
			var axle := train.stands[i].x * AXLE
			found.append(Vector2(_height_at(train, train.stands[i].origin + axle), _height_at(train, train.stands[i].origin - axle)))
		else:
			found.append(Vector2(_height(train, CARS[i] - AXLE), _height(train, CARS[i] + AXLE)))
	return found

func _height(train: Train, behind: float) -> float:
	var on := _along(train, behind)
	return Kinds.height(layout.pieces[on[0].x].kind, on[1])

## Below a loose train, which stands on a bridge again if someone has put it back.
func _height_at(train: Train, at: Vector2) -> float:
	for cell in train.decks:
		if layout.is_bridged(cell):
			var bridge: Dictionary = layout.pieces[layout.owner_of(cell)]
			var from := Vector2(bridge.cell) + Vector2(0.5, 0.5) - Vector2.RIGHT.rotated(bridge.turn * PI / 2) / 2
			return Kinds.height("bridge", (at - from).rotated(-bridge.turn * PI / 2).x)
	return 0.0

## The middle of each car, turned along the train.
func cars(train: Train) -> Array[Transform2D]:
	if train.stands:
		return train.stands
	var found: Array[Transform2D] = []
	for middle in CARS:
		var chord: Vector2 = _spot(train, middle - AXLE) - _spot(train, middle + AXLE)
		found.append(Transform2D(chord.angle(), _spot(train, middle)))
	return found

func advance(delta: float) -> void:
	for train in all:
		_drive(train, delta)
		_claim(train)

func _drive(train: Train, delta: float) -> void:
	if train.waits > 0:
		train.waits -= delta
		if train.waits <= 0:
			train.way = -train.way
		return
	train.speed = move_toward(train.speed, Feel.CRUISE if train.goes else 0.0, delta * (Feel.SPEED_UP if train.goes else Feel.BRAKE))
	if train.speed == 0:
		return
	var ahead := layout.next(_joint_ahead(train)).x
	var room := INF
	if not ahead:
		room = _to_joint(train)
	elif _is_taken(ahead, train):
		room = maxf(0, _to_joint(train) - Feel.KEEP_OFF)
	train.speed = minf(train.speed, sqrt(2 * Feel.BRAKE * room) + Feel.CREEP)
	var step := minf(room, train.speed * delta)
	if train.way > 0:
		_forward(train, step)
	else:
		_backward(train, step)
	if room - step < 0.0001:
		train.speed = 0
		train.waits = Feel.WAIT_FOR_TRAIN if ahead else Feel.TURN_BACK_AFTER

func _to_joint(train: Train) -> float:
	return maxf(0, _length(train.track[0]) - train.at if train.way > 0 else _covered(train) - LENGTH)

func _joint_ahead(train: Train) -> Vector3i:
	return layout.far_joint(train.track[0]) if train.way > 0 else _near(train.track.back())

func _forward(train: Train, step: float) -> void:
	train.at += step
	while train.at > _length(train.track[0]):
		var entry := layout.next(layout.far_joint(train.track[0]))
		if entry == Vector2i.ZERO:
			train.at = _length(train.track[0])
			break
		train.at -= _length(train.track[0])
		train.track.push_front(entry)
	while train.track.size() > 1 and _covered(train) - _length(train.track.back()) >= LENGTH:
		train.track.pop_back()

func _backward(train: Train, step: float) -> void:
	train.at -= step
	_extend_back(train)
	while train.at < 0:
		train.track.pop_front()
		train.at += _length(train.track[0])

func _extend_back(train: Train) -> void:
	while _covered(train) < LENGTH:
		var entry := layout.next(_near(train.track.back()))
		if entry == Vector2i.ZERO:
			return
		train.track.push_back(_back(entry))

## The length of the track from the front of the engine to the end of the last piece under the train.
func _covered(train: Train) -> float:
	var length := train.at
	for i in range(1, train.track.size()):
		length += _length(train.track[i])
	return length

func _length(entry: Vector2i) -> float:
	return layout.length(entry.x, absi(entry.y) - 1)

static func _back(entry: Vector2i) -> Vector2i:
	return Vector2i(entry.x, -entry.y)

func _near(entry: Vector2i) -> Vector3i:
	return layout.far_joint(_back(entry))

func _spot(train: Train, behind: float) -> Vector2:
	var on := _along(train, behind)
	return layout.spot(on[0].x, on[1], absi(on[0].y) - 1).origin

## The piece at this distance behind the front of the train, as its entry in the track, and the distance from the first end of the path.
func _along(train: Train, behind: float) -> Array:
	var along := train.at - behind
	var i := 0
	while along < 0 and i + 1 < train.track.size():
		i += 1
		along += _length(train.track[i])
	var entry := train.track[i]
	return [entry, along if entry.y > 0 else _length(entry) - along]

## The pieces under the train, and the next one from shortly before the joint.
func _claim(train: Train) -> void:
	_let_go(train)
	for entry in train.track:
		_take(train, entry)
	var ahead := layout.next(_joint_ahead(train))
	if ahead.x and train.speed > 0 and _to_joint(train) <= Feel.CLAIM_AHEAD and not _is_taken(ahead.x):
		_take(train, ahead)

func _take(train: Train, entry: Vector2i) -> void:
	layout.busy[entry.x] = train
	layout.set_way(entry)

## By another train than this one, also one that crosses here, or by a loose train that stands there.
func _is_taken(id: int, by: Train = null) -> bool:
	return layout.busy.get(id, by) != by or layout.busy.get(layout.across(id), by) != by or layout.has_loose_train(id)

func _let_go(train: Train) -> void:
	for id in layout.busy.keys():
		if layout.busy[id] == train:
			layout.busy.erase(id)

func _pieces_near(at: Vector2) -> Dictionary:
	var found := {}
	var reach := Vector2.ONE * Feel.REACH_TRACK
	var from := Vector2i((at - reach).floor())
	var to := Vector2i((at + reach + Layout.lean * Kinds.BRIDGE_HEIGHT).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for id in layout.owners_of(Vector2i(x, y)):
				found[id] = true
	return found

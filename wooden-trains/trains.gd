extends RefCounted

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")

const MOST := 8
## By number of the color, its name in a file.
const COLORS := ["red", "blue", "green", "purple", "orange", "pink", "turquoise", "gray"]
const LENGTH := 2.7
const CAR := 0.82
## The middle of the engine and of each wagon, from the front of the train.
const CARS := [0.41, 1.35, 2.29]
const AXLE := 0.25

class Train:
	## The pieces under the train, from the engine back. Each is Vector2i(id, direction), as Layout.next gives it.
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
	var best := 0
	var along := 0.0
	for id in _pieces_near(at):
		var length := layout.length(id)
		for i in ceili(length / 0.1) + 1:
			var distance := at.distance_to(layout.spot(id, minf(i * 0.1, length)).origin)
			if distance < nearest:
				nearest = distance
				best = id
				along = minf(i * 0.1, length)
	if best == 0:
		return null
	var train := Train.new()
	train.track = [Vector2i(best, 1)]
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
		if layout.next(_near(train.track[i - 1])) != Vector2i(train.track[i].x, -train.track[i].y):
			return false
	return train.at >= 0 and train.at <= layout.length(train.track[0].x) + 0.001 and _covered(train) >= LENGTH - 0.01

func remove(train: Train) -> void:
	all.erase(train)
	loose.erase(train)
	_let_go(train)

## Must be called before a piece is lifted. A train that has only claimed the piece finds the end of its track there.
func free_piece(id: int) -> void:
	var train: Train = layout.busy.get(id)
	layout.busy.erase(id)
	if train and train.track.any(func(entry): return entry.x == id):
		train.stands = cars(train)
		for entry in train.track:
			for cell in layout.cells_of(entry.x):
				train.cells[cell] = true
		remove(train)
		loose.append(train)

func train_at(at: Vector2) -> Train:
	var nearest := Feel.REACH_TRAIN
	var found: Train = null
	for train in all + loose:
		for car in cars(train):
			var distance := at.distance_to(car.origin)
			if distance <= nearest:
				nearest = distance
				found = train
	return found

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
	return maxf(0, layout.length(train.track[0].x) - train.at if train.way > 0 else _covered(train) - LENGTH)

func _joint_ahead(train: Train) -> Vector3i:
	return _far(train.track[0]) if train.way > 0 else _near(train.track.back())

func _forward(train: Train, step: float) -> void:
	train.at += step
	while train.at > layout.length(train.track[0].x):
		var entry := layout.next(_far(train.track[0]))
		if entry == Vector2i.ZERO:
			train.at = layout.length(train.track[0].x)
			break
		train.at -= layout.length(train.track[0].x)
		train.track.push_front(entry)
	while train.track.size() > 1 and _covered(train) - layout.length(train.track.back().x) >= LENGTH:
		train.track.pop_back()

func _backward(train: Train, step: float) -> void:
	train.at -= step
	_extend_back(train)
	while train.at < 0:
		train.track.pop_front()
		train.at += layout.length(train.track[0].x)

func _extend_back(train: Train) -> void:
	while _covered(train) < LENGTH:
		var entry := layout.next(_near(train.track.back()))
		if entry == Vector2i.ZERO:
			return
		train.track.push_back(Vector2i(entry.x, -entry.y))

## The length of the track from the front of the engine to the end of the last piece under the train.
func _covered(train: Train) -> float:
	var length := train.at
	for i in range(1, train.track.size()):
		length += layout.length(train.track[i].x)
	return length

func _far(entry: Vector2i) -> Vector3i:
	return layout.ends(entry.x)[1 if entry.y > 0 else 0]

func _near(entry: Vector2i) -> Vector3i:
	return layout.ends(entry.x)[0 if entry.y > 0 else 1]

func _spot(train: Train, behind: float) -> Vector2:
	var along := train.at - behind
	var i := 0
	while along < 0 and i + 1 < train.track.size():
		i += 1
		along += layout.length(train.track[i].x)
	var entry := train.track[i]
	return layout.spot(entry.x, along if entry.y > 0 else layout.length(entry.x) - along).origin

## The pieces under the train, and the next one from shortly before the joint.
func _claim(train: Train) -> void:
	_let_go(train)
	for entry in train.track:
		layout.busy[entry.x] = train
	var ahead := layout.next(_joint_ahead(train)).x
	if ahead and train.speed > 0 and _to_joint(train) <= Feel.CLAIM_AHEAD and not _is_taken(ahead):
		layout.busy[ahead] = train

## By another train than this one, or by a loose train that stands there.
func _is_taken(id: int, by: Train = null) -> bool:
	return layout.busy.get(id, by) != by or loose.any(func(train): return layout.cells_of(id).any(func(cell): return train.cells.has(cell)))

func _let_go(train: Train) -> void:
	for id in layout.busy.keys():
		if layout.busy[id] == train:
			layout.busy.erase(id)

func _pieces_near(at: Vector2) -> Dictionary:
	var found := {}
	var reach := Vector2.ONE * Feel.REACH_TRACK
	var from := Vector2i((at - reach).floor())
	var to := Vector2i((at + reach).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var id := layout.owner_of(Vector2i(x, y))
			if layout.pieces.has(id):
				found[id] = true
	return found

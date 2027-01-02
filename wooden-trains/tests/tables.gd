extends SceneTree

## The page of the saved tables, with Board's touches.

const Fixture := preload("res://tests/board_fixture.gd")
const Saved := preload("res://saved.gd")
const Sizes := preload("res://sizes.gd")
const Sound := preload("res://sound.gd")
const Tables := preload("res://tables.gd")
const BEGAN := 1
const MOVED := 2
const ENDED := 3
const CANCELED := 4
const FRAME := 16
## The middles of the nine places.
const MIDDLES := [Vector2(456, 246), Vector2(960, 246), Vector2(1464, 246), Vector2(456, 540), Vector2(960, 540), Vector2(1464, 540), Vector2(456, 834), Vector2(960, 834), Vector2(1464, 834)]
const CROSS := Vector2(154, 480)
const ARROW := Vector2(1766, 600)
const BIN := Vector2(1766, 894)
const NOWHERE := Vector2(40, 200)

var check := preload("res://tests/check.gd").new()
var board := Fixture.new()
var main: Node2D
var clock := 0
var next_id := 100

func _init() -> void:
	Engine.register_singleton("BoardSDK", board)
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://tables-test.json"
	Sound.path = "user://tables-test.cfg"
	Saved.day = "2027-01-31"
	board.bound = true
	for test in [_page, _old_file, _save, _go_on, _days, _without_a_place, _empty_floor, _erased_by_hand, _clear, _no_room, _no_room_for_the_floor, _unreadable, _throw_away, _slip, _pull_from_beside_a_bin, _bring_back, _bring_back_beside_the_floor, _cancelled, _settings, _menu, _stands_still, _random]:
		_forget()
		DirAccess.make_dir_absolute(Saved.folder())
		test.call()
		if main:
			main.free()
			main = null
	_forget()
	check.finish(self, "Tables")

func _files() -> Array:
	return Array(DirAccess.get_files_at(Saved.folder()))

func _forget() -> void:
	for file in [Saved.path, Saved.path + ".new", Sound.path]:
		DirAccess.remove_absolute(file)
	if DirAccess.dir_exists_absolute(Saved.folder()):
		for file in _files():
			DirAccess.remove_absolute(Saved.folder() + "/" + file)
		DirAccess.remove_absolute(Saved.folder())

func _open() -> void:
	if main:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.now = func(): return clock
	root.add_child(main)
	main.set_process(false)
	_frame()

func _frame(contacts := []) -> void:
	clock += FRAME
	if contacts:
		board.report(contacts)
	main._process(FRAME / 1000.0)

func _wait(milliseconds: int) -> void:
	for i in ceili(float(milliseconds) / FRAME):
		_frame()

func _pull(places: Array, last := ENDED) -> void:
	next_id += 1
	_frame([[next_id, BEGAN, places[0].x, places[0].y]])
	for at in places.slice(1):
		_frame([[next_id, MOVED, at.x, at.y]])
	_frame([[next_id, last, places.back().x, places.back().y]])

func _tap(at: Vector2) -> void:
	_wait(400)
	_pull([at, at + Vector2(3, 0)])

func _menu_button(button: String) -> void:
	board.pause_result_received.emit("CUSTOM_ACTION", button, [])
	_wait(400)

func _page_open() -> void:
	_menu_button("tables")

func _text(file: String) -> String:
	return FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""

func _in_place(place: Variant) -> String:
	return "%s/%s.json" % [Saved.folder(), place]

func _store(text: String, file: String) -> void:
	var made := FileAccess.open(file, FileAccess.WRITE)
	made.store_string(text)
	made.close()

func _old(name: String) -> String:
	return FileAccess.get_file_as_string("res://tests/table-%s.json" % name)

func _row(length: int, place := 0) -> String:
	var hands := Saved.Hands.new()
	for x in length:
		hands.layout.put("straight", Vector2i(x, 0), 0)
	return Saved.to_text(hands, place)

func _add(x: int, kind := "tree") -> void:
	main.hands.layout.put(kind, Vector2i(x, 12), 0)
	_wait(600)

func _pieces() -> int:
	return main.hands.layout.pieces.size()

## By place, how many pieces its file has.
func _saved() -> Dictionary:
	var found := {}
	for place in range(1, 10):
		if Saved.is_taken(place):
			var hands := Saved.table_in(place)
			found[place] = hands.layout.pieces.size() if hands else -1
	return found

func _trains() -> int:
	return main.hands.trains.all.size() + main.hands.trains.loose.size()

func _all_bytes() -> Dictionary:
	var found := {"floor": _text(Saved.path)}
	for file in _files():
		found[file] = FileAccess.get_file_as_bytes(Saved.folder() + "/" + file)
	return found

func _page() -> void:
	check.same([Tables.place(1), Tables.place(9)], [Rect2(216, 111, 480, 270), Rect2(1224, 699, 480, 270)], "the first place and the last")
	var places := range(1, 10).map(Tables.place)
	check.same(places.map(func(rect): return rect.get_center()), MIDDLES, "three by three")
	var all: Array = places + Tables.CROSSES + Tables.ARROWS + Tables.BINS
	for i in all.size():
		check.yes(Rect2(0, 0, 1920, 1080).encloses(all[i]) and not all[i].intersects(Rect2(1824, 16, 80, 80)), "%s is on the screen and clear of Board's button" % all[i])
		check.yes(range(i).all(func(other): return not all[i].intersects(all[other])), "and overlaps nothing")
	check.same([Tables.in_words("2027-01-31"), Tables.in_words("2026-12-01"), Tables.in_words(""), Tables.in_words("2027-13-01"), Tables.in_words("2027-00-05"), Tables.in_words("soon"), Tables.in_words("a-b-c")],
		["January 31, 2027", "December 1, 2026", "", "", "", "", ""], "the days in words")

func _old_file() -> void:
	_store(_old("d18bcc8"), Saved.path)
	DirAccess.remove_absolute(Saved.folder())
	_open()
	check.same([_trains(), main.hands.place, main.tables, DirAccess.dir_exists_absolute(Saved.folder())], [8, 0, null, false], "the table of before lies on the floor, and nothing is asked")
	_page_open()
	check.same([main.tables.plus, main.tables.tables.keys(), main.tables.words()], [1, [], ["Tap the plus to save this table."]], "the page offers the first place for it")
	_tap(CROSS)
	check.same([main.tables, _trains()], [null, 8], "the cross goes back to it")

func _save() -> void:
	_store(_row(5), Saved.path)
	_open()
	_page_open()
	_tap(MIDDLES[0])
	_pull([MIDDLES[0]])
	check.same([_files(), main.hands.place, JSON.parse_string(_text(Saved.path)).place, main.tables.plus], [["1.json"], 1, 1.0, 0], "the plus saves the table once, and the page stays open")
	check.same([main.tables.own, main.tables.tables[1].day], [1, "January 31, 2027"], "in the yellow frame, with the day")
	_tap(MIDDLES[1])
	check.same([_files(), main.tables != null], [["1.json"], true], "a place without a plus does nothing")
	_tap(MIDDLES[0])
	check.same([main.tables, main.hands.place, _pieces()], [null, 1, 5], "a tap on the yellow frame goes back to play")
	_page_open()
	check.same(main.tables.plus, 0, "there is no plus while nothing has changed")
	_tap(CROSS)
	_add(1)
	_page_open()
	check.same(main.tables.plus, 2, "after one more piece there is one")
	_tap(MIDDLES[1])
	check.same([_saved(), main.hands.place], [{1: 6, 2: 6}, 2], "the old place has the table as it is now, and the new one too")
	_tap(CROSS)
	_add(2)
	_page_open()
	_tap(MIDDLES[0])
	check.same([_saved(), main.hands.place, _pieces()], [{1: 6, 2: 7}, 1, 6], "play went on in the new one")

func _go_on() -> void:
	_store(_old("4c15113"), _in_place(1))
	_store(_old("d18bcc8"), _in_place(2))
	var first := Saved.table_in(1)
	_store(Saved.to_text(first), Saved.path)
	_open()
	_add(60)
	_page_open()
	_tap(MIDDLES[1])
	check.same([main.tables, _trains(), main.hands.place, _saved()[1]], [null, 8, 2, first.layout.pieces.size() + 1], "a tap on a picture continues it, and the one before has its new piece")
	check.yes(main.hands.trains.all.all(func(train): return not train.goes), "all its trains are parked")
	_open()
	check.same([_trains(), main.hands.place], [8, 2], "also after a restart at once")
	_page_open()
	_tap(MIDDLES[0])
	check.same([main.hands.place, _pieces()], [1, first.layout.pieces.size() + 1], "and back")
	_wait(600)
	_pull([Vector2(960, 300)])
	check.same(main.tables, null, "touches go to the table again")

func _days() -> void:
	_store(_row(5, 1), Saved.path)
	_store(_row(5).replace('{"format"', '{"saved":"2026-12-27","format"'), _in_place(1))
	_store(_row(6), _in_place(2))
	_open()
	_page_open()
	check.same([main.tables.tables[1].day, main.tables.tables[2].day], ["December 27, 2026", ""], "each has its day, and one from a file without a day has none")
	_tap(CROSS)
	_add(1)
	_page_open()
	check.same(main.tables.tables[1].day, "January 31, 2027", "the picture of a table that has changed is of today")
	_tap(MIDDLES[1])
	_page_open()
	check.same([main.tables.tables[1].day, main.tables.tables[2].day], ["January 31, 2027", ""], "a table that was continued and saved again has the new day")
	_tap(MIDDLES[0])
	check.same(Saved.day_of(2), "2027-01-31", "the one without a day gets one when it is saved")

func _without_a_place() -> void:
	for place in [1, 2, 3]:
		_store(_row(place), _in_place(place))
	_store(_row(12), Saved.path)
	_open()
	_page_open()
	_tap(MIDDLES[1])
	check.same([_saved(), _pieces(), main.hands.place], [{1: 1, 2: 2, 3: 3, 4: 12}, 2, 2], "a table without a place goes into the first free one")
	for place in range(5, 10):
		_store(_row(place), _in_place(place))
	_menu_button("clear")
	_add(1)
	_add(2)
	_add(3)
	_page_open()
	check.same([main.tables.plus, main.tables.words()], [0, ["All places are taken.", "Throw a table away first."]], "with nine tables there is no plus, and the words say why")
	var before := _all_bytes()
	_tap(MIDDLES[6])
	check.same([_all_bytes(), _pieces(), main.tables.words()], [before, 3, ["All places are taken.", "Throw a table away first."]], "nothing changes")

func _empty_floor() -> void:
	_open()
	_page_open()
	check.same([main.tables.plus, main.tables.words()], [0, ["Build something first.", "Then you can save it here."]], "an empty floor has no plus")
	_tap(MIDDLES[0])
	_tap(CROSS)
	_store(_row(4), _in_place(2))
	_page_open()
	var before := _text(_in_place(2))
	_tap(MIDDLES[1])
	check.same([_files(), _text(_in_place(2)), _pieces()], [["2.json"], before, 4], "a table is continued from it, and nothing is saved")

func _erased_by_hand() -> void:
	_store(_row(2, 1), Saved.path)
	_store(_row(2), _in_place(1))
	_store(_row(3), _in_place(2))
	_open()
	for id in main.hands.layout.pieces.keys():
		main.hands.erase(id)
	_wait(600)
	check.same([main.hands.place, _saved()], [0, {1: 2, 2: 3}], "a table whose toys were all erased by hand stays in its place")
	_page_open()
	check.same([main.tables.own, main.tables.plus], [0, 0], "no frame is around it")
	_tap(CROSS)
	_add(1)
	_page_open()
	_tap(MIDDLES[1])
	check.same(_saved(), {1: 2, 2: 3, 3: 1}, "and what is built after that is another table")

func _clear() -> void:
	_store(_row(2, 1), Saved.path)
	_store(_row(2), _in_place(1))
	_store(_row(3), _in_place(2))
	_open()
	main.hands.layout.put("tree", Vector2i(1, 12), 0)
	_menu_button("clear")
	check.same([_saved(), main.hands.place, _pieces()], [{1: 3, 2: 3}, 0, 0], "Clear the table saves it in its place first")
	_open()
	check.same([_pieces(), main.hands.place], [0, 0], "and the floor stays empty after a restart")
	_page_open()
	_tap(MIDDLES[0])
	_menu_button("clear")
	main._press("take back")
	check.same([_pieces(), main.hands.place], [3, 1], "the arrow of the shelf brings it back with its place")
	_menu_button("clear")
	_page_open()
	_tap(MIDDLES[1])
	check.same([main._can_take_back(), _pieces()], [false, 3], "after another table is continued there is no arrow")
	_menu_button("clear")
	_add(1)
	_menu_button("clear")
	check.same(_saved(), {1: 3, 2: 3}, "a table that was never saved takes no place when it is cleared")
	main._press("take back")
	check.same(_pieces(), 1, "but the arrow brings it back")

func _no_room() -> void:
	_store(_row(2, 1), Saved.path)
	_store(_row(2), _in_place(1))
	_store(_row(3), _in_place(2))
	_open()
	main.hands.layout.put("tree", Vector2i(1, 12), 0)
	_wait(600)
	_page_open()
	var before := _all_bytes()
	for file in [Saved.path + ".new", _in_place(1) + ".new"]:
		DirAccess.make_dir_recursive_absolute(file + "/full")
		_tap(MIDDLES[1])
		check.same([main.tables.words(), _pieces(), main.hands.place], [["Board has no room.", "Nothing has changed."], 3, 1], "no switch without room for %s" % file.get_file())
		if file != Saved.path + ".new":
			_tap(MIDDLES[2])
			check.same([main.tables.words()[0], main.hands.place, main.tables.plus], ["Board has no room.", 1, 3], "nor a save")
			_tap(CROSS)
			_menu_button("clear")
			check.same([_pieces(), main.tables != null and main.tables.words()[0] == "Board has no room."], [3, true], "nor a clear, and the page says why")
		DirAccess.remove_absolute(file + "/full")
		DirAccess.remove_absolute(file)
		check.same(_all_bytes(), before, "and all files are as they were")
	_tap(MIDDLES[1])
	check.same([_pieces(), main.hands.place, _saved()], [3, 2, {1: 3, 2: 3}], "with room it works")

## The file of the floor still names the old place. After a restart it would go over whatever lies there by then.
func _no_room_for_the_floor() -> void:
	_store(_row(2, 1), Saved.path)
	_store(_row(2), _in_place(1))
	_open()
	_add(1)
	_page_open()
	DirAccess.make_dir_absolute(Saved.path + ".new")
	_tap(MIDDLES[1])
	_wait(400)
	_pull([MIDDLES[0], BIN])
	check.same([_saved(), main.hands.place, main.tables.words()[0]], [{1: 3, 2: 3}, 2, "Board has no room."], "the old place of a table is not thrown away while the file of the floor still names it")
	DirAccess.remove_absolute(Saved.path + ".new")
	_wait(400)
	_pull([MIDDLES[0], BIN])
	check.same([_saved(), JSON.parse_string(_text(Saved.path)).place], [{2: 3}, 2.0], "and with room it is")

func _unreadable() -> void:
	var bad := {"half a file": _old("d18bcc8").left(500), "a newer format": _row(3).replace('"format":1', '"format":2'), "an unknown kind": _row(3).replace("straight", "rocket")}
	for what in bad:
		_store(_row(2, 1), Saved.path)
		_store(_row(2), _in_place(1))
		_store(bad[what], _in_place(3))
		_open()
		_page_open()
		_tap(MIDDLES[2])
		check.same([main.tables.words(), _pieces(), _text(_in_place(3)) == bad[what], _files()], [["This table cannot be opened.", "It stays here."], 2, true, ["1.json", "3.json"]], "%s stays, and the floor too" % what)
		_wait(400)
		_pull([MIDDLES[2], Vector2(1600, 850), BIN])
		check.same([_files(), _text(_in_place("thrown")) == bad[what]], [["1.json", "thrown.json"], true], "it can be thrown away")
		DirAccess.remove_absolute(_in_place("thrown"))

func _throw_away() -> void:
	_store(_row(1, 1), Saved.path)
	for place in [1, 2, 3]:
		_store(_row(place, place), _in_place(place))
	_open()
	_page_open()
	_wait(400)
	_pull([MIDDLES[2], MIDDLES[2] + Vector2(30, 0), Vector2(960, 540)])
	_pull([MIDDLES[2], BIN, NOWHERE])
	_pull([MIDDLES[0], Vector2(960, 540), BIN])
	_pull([MIDDLES[4], BIN])
	check.same([_saved(), main.tables != null, main.hands.place], [{1: 1, 2: 2, 3: 3}, true, 1], "a pull to elsewhere throws nothing away, nor one of the yellow frame or of an empty place")
	next_id += 1
	_frame([[next_id, BEGAN, MIDDLES[2].x, MIDDLES[2].y]])
	check.same(main.tables.words()[0], "Tap a table to play with it.", "before a pull the words are the usual ones")
	_frame([[next_id, MOVED, 1600, 840]])
	check.same([main.tables.words(), _saved().size()], [["Drop it on the bin", "to throw it away."], 3], "during it they say what to do")
	_frame([[next_id, MOVED, BIN.x, BIN.y]])
	_wait(2000)
	check.same(_saved().size(), 3, "above the bin it is still there")
	_frame([[next_id, ENDED, BIN.x, BIN.y]])
	check.same([_saved(), _files(), main.tables != null], [{1: 1, 2: 2}, ["1.json", "2.json", "thrown.json"], true], "the finger lifts, and it is gone")
	_wait(400)
	_pull([MIDDLES[1], Vector2(154, 894)])
	check.same(_saved(), {1: 1}, "the other bin does the same")
	_store(_row(2, 2), _in_place(2))
	main.tables.look_again()
	next_id += 1
	_wait(400)
	_frame([[next_id, BEGAN, MIDDLES[1].x, MIDDLES[1].y]])
	_wait(2000)
	_frame([[next_id, ENDED, MIDDLES[1].x, MIDDLES[1].y]])
	check.same([_saved(), main.hands.place, _pieces()], [{1: 1, 2: 2}, 2, 2], "a finger that rests for two seconds throws nothing away. It continues the table, as a tap does")

## The bins come up right beside the pictures at the two bottom corners, and a little over them.
func _open_beside_the_bins() -> void:
	for place in [1, 7, 9]:
		_store(_row(place, place), _in_place(place))
	_store(_row(1, 1), Saved.path)
	_open()
	_page_open()

## What the page wants after a finger went this way.
func _wish(way: Array) -> String:
	main.tables.down(1, way[0])
	for at in way.slice(1):
		main.tables.move(1, at)
	return main.tables.up(1, way.back())

func _slip() -> void:
	_open_beside_the_bins()
	for end in [[7, 216, -1], [9, 1703, 1]]:
		var button := "go on %d" % end[0]
		var out := Vector2(end[2], 0)
		var edge := Vector2(end[1], 900)
		var wishes := {}
		for inside in range(0, 49, 3):
			for y in range(790, 969, 8):
				for width in range(4, 41, 4):
					for angle in range(0, 360, 30):
						var from := Vector2(end[1] - end[2] * inside, y)
						wishes[_wish([from, from + Vector2.from_angle(deg_to_rad(angle)) * width])] = true
		check.same(wishes.keys().filter(func(wish): return wish not in ["", button]), [], "no slip of up to 11 mm at the edge of picture %d is more than a tap" % end[0])
		check.same(_wish([edge, edge - out * 3]), button, "one that starts where the bin lies over the picture and stays on it is a tap")
		check.same(_wish([edge - out * 9, edge + out * 120, edge + out * 8]), "", "a finger that wanders across the bin and lifts beside its start throws nothing away")
		check.same(_wish([edge - out * 9, edge + Vector2(0, -300), edge + out * 8]), "", "nor one that wanders elsewhere")
		check.same(_wish([edge - out * 9, edge + out * 120, edge - out * 9]), button, "back on its start it is a tap")
		_wait(400)
		_pull([edge - out * 9, edge + out * 8])
		check.same([_saved(), main.tables != null], [{1: 1, 7: 7, 9: 9}, true], "a finger that slips off the edge of picture %d throws nothing away, and the page stays" % end[0])

func _pull_from_beside_a_bin() -> void:
	_open_beside_the_bins()
	for end in [[7, Vector2(154, 894)], [9, BIN]]:
		var rect := Tables.place(end[0])
		var missed := []
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y, 3):
				if _wish([Vector2(x, y), end[1]]) != "throw away %d" % end[0]:
					missed.append(Vector2(x, y))
		check.same(missed.size(), 0, "from everywhere in picture %d, a pull to the middle of the bin beside it throws the table away" % end[0])
		_wait(400)
		_pull([Vector2(217 if end[0] == 7 else 1703, 894), end[1]])
		check.same(_saved().has(end[0]), false, "also with Board's touches, from the very edge")

func _bring_back() -> void:
	_store(_row(1, 1), Saved.path)
	for place in [1, 2, 3]:
		_store(_row(place, place), _in_place(place))
	_open()
	_page_open()
	_tap(ARROW)
	check.same([main.tables.can_bring_back, _saved()], [false, {1: 1, 2: 2, 3: 3}], "at first the arrow does nothing")
	_pull([MIDDLES[2], BIN])
	_tap(ARROW)
	check.same([_saved(), _files(), main.tables.can_bring_back], [{1: 1, 2: 2, 3: 3}, ["1.json", "2.json", "3.json"], false], "it brings back the last one")
	_wait(400)
	_pull([MIDDLES[2], BIN])
	_open()
	_page_open()
	_tap(Vector2(154, 600))
	check.same(_saved(), {1: 1, 2: 2, 3: 3}, "also after a restart, and at the other end")
	_wait(400)
	_pull([MIDDLES[1], BIN])
	_tap(CROSS)
	_add(1)
	_page_open()
	_tap(MIDDLES[1])
	_tap(ARROW)
	check.same([_saved(), main.hands.place], [{1: 2, 2: 2, 3: 3, 4: 2}, 2], "if its place is taken, it goes to the first free one")

## Cleared, thrown away and taken back from the shelf, a table has its place again, but no file there.
func _bring_back_beside_the_floor() -> void:
	_store(_row(2, 1), Saved.path)
	_store(_row(2), _in_place(1))
	_open()
	_menu_button("clear")
	_page_open()
	_wait(400)
	_pull([MIDDLES[0], BIN])
	_tap(CROSS)
	main._press("take back")
	_add(1)
	_page_open()
	check.same([main.hands.place, _saved()], [1, {}], "the table on the floor has a place without a file")
	_tap(ARROW)
	check.same([main.hands.place, _saved()], [1, {2: 2}], "what comes back does not go into that place")
	_tap(MIDDLES[1])
	check.same([main.hands.place, _saved()], [2, {1: 3, 2: 2}], "so both are there once the floor is saved")

func _cancelled() -> void:
	_store(_row(1, 1), Saved.path)
	for place in [1, 2]:
		_store(_row(place, place), _in_place(place))
	_open()
	_page_open()
	_wait(400)
	_pull([MIDDLES[1], BIN], CANCELED)
	check.same([_saved(), main.tables.words()[0]], [{1: 1, 2: 2}, "Tap a table to play with it."], "a touch that Board takes back throws nothing away")
	_frame([[7, BEGAN, MIDDLES[1].x, MIDDLES[1].y]])
	_frame([[7, MOVED, BIN.x, BIN.y], [8, BEGAN, MIDDLES[1].x, MIDDLES[1].y]])
	_frame([[7, MOVED, BIN.x, BIN.y], [8, ENDED, MIDDLES[1].x, MIDDLES[1].y]])
	check.same([main.tables != null, main.hands.place], [true, 1], "while one finger pulls, a second one does nothing")
	board.pause_result_received.emit("RESUME", "", [])
	_frame([[7, ENDED, BIN.x, BIN.y]])
	check.same(_saved(), {1: 1, 2: 2}, "a pull under Board's menu ends there")
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check.same(main.tables.tables.keys(), [1, 2], "the page is there after another app was in front")

func _settings() -> void:
	_store(_row(1, 1), Saved.path)
	for place in [1, 2]:
		_store(_row(place, place), _in_place(place))
	_open()
	Fixture.tap_setting(main, "crashes")
	while Sizes.shown != "big":
		Fixture.tap_setting(main, "sizes")
	_page_open()
	_tap(MIDDLES[1])
	check.same([main.hands.place, main.hands.trains.crashes, Sizes.shown], [2, true, "big"], "another table changes neither crashes nor the size of the toys")
	Sizes.show(Sizes.USUAL)

func _menu() -> void:
	_store(_row(1, 1), Saved.path)
	_store(_row(1, 1), _in_place(1))
	_open()
	_page_open()
	_page_open()
	check.same(main.get_children().filter(func(child): return child is Tables).size(), 1, "the page opens once")
	check.same(root.disable_3d, true, "and nothing is drawn below it")
	_menu_button("settings")
	check.same([main.tables, main.page != null, root.disable_3d], [null, true, true], "the page of the settings closes it")
	_page_open()
	check.same([main.tables != null, main.page, root.disable_3d], [true, null, true], "and it closes the page of the settings")
	_menu_button("speed")
	check.same([main.tables, main.speed != null, root.disable_3d], [null, true, false], "the speed test closes it")
	_page_open()
	check.same([main.tables != null, main.speed], [true, null], "and it closes the speed test")
	_menu_button("clear")
	check.same([main.tables, _pieces(), _saved()], [null, 0, {1: 1}], "Clear the table closes it")

func _stands_still() -> void:
	_store(_old("4c15113"), Saved.path)
	_open()
	for train in main.hands.trains.all:
		train.goes = true
	_wait(1000)
	_page_open()
	var places := func() -> Array: return main.hands.trains.all.map(func(train): return main.hands.trains.cars(train)[0])
	var before: Array = places.call()
	_wait(2000)
	check.same(places.call(), before, "trains stand still while the page is open")
	_tap(CROSS)
	_wait(1000)
	check.yes(places.call() != before, "and go on after that")

## All that was ever built and not thrown away is somewhere, whatever is tapped, and whenever the app is killed.
func _random() -> void:
	seed(4)
	_open()
	var made := 0
	var known := {}
	var thrown := 0
	for step in 400:
		var toys := func(hands: RefCounted) -> Array: return hands.layout.pieces.values().filter(func(piece): return piece.kind == "house").map(func(piece): return piece.cell.x)
		var choice := randi() % 12
		if choice < 3:
			if main.tables:
				_tap(CROSS)
			made += 1
			main.hands.layout.put("house", Vector2i(made * 2, 20), 0)
			known[made * 2] = true
			_wait(600)
		elif choice == 3 and main.hands.place:
			_menu_button("clear")
		elif choice == 4:
			_open()
		else:
			if not main.tables:
				_page_open()
			_wait(400)
			if choice == 5:
				var place := randi_range(1, 9)
				var lost: Array = toys.call(Saved.table_in(place)) if Saved.is_taken(place) and place != main.hands.place else []
				_pull([MIDDLES[place - 1], BIN])
				if lost:
					thrown += 1
				for it in lost:
					known.erase(it)
			elif choice == 6:
				_tap(ARROW)
			else:
				if randi() % 4 == 0:
					DirAccess.make_dir_absolute([Saved.path, _in_place(randi_range(1, 9))].pick_random() + ".new")
				_tap(MIDDLES[randi() % 9])
				for file in [Saved.path] + range(1, 10).map(_in_place):
					if DirAccess.dir_exists_absolute(file + ".new"):
						DirAccess.remove_absolute(file + ".new")
		var found := {}
		for place in range(1, 10):
			if Saved.is_taken(place):
				for it in toys.call(Saved.table_in(place)):
					found[it] = true
		for it in toys.call(Saved.read()):
			found[it] = true
		var gone := known.keys().filter(func(it): return not found.has(it))
		for it in found:
			known[it] = true
		if gone:
			check.same(gone, [], "step %d, choice %d: no house is lost" % [step, choice])
			return
	check.yes(made > 50 and thrown > 10, "after 400 steps, with %d houses and %d tables thrown away, none is lost" % [made, thrown])

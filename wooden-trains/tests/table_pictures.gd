extends SceneTree

## Opens a window and saves pictures of the page of saved tables to a folder.

const Saved := preload("res://saved.gd")
const Tables := preload("res://tables.gd")
## By place, a table and its day.
const SAVED := [["everything-a7e4d87", "2026-12-27"], ["water-48e76e8", "2026-12-30"], ["table-4c15113", "2026-12-28"], ["table-d18bcc8", "2026-12-31"], ["wagons-60542fd", "2027-01-01"],
	["table-f541bd6", "2027-01-02"], ["full-table-f16b131", "2027-01-02"], ["table-1ec1f6d", "2027-01-03"], ["engines-a7e4d87", "2027-01-03"]]

var folder := ""
var main: Node2D

func _init() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	await process_frame
	Saved.path = "user://table-pictures-test.json"
	_forget()
	await _open(1)
	main._press("tables")
	await _picture("first-time")
	# The game itself makes every picture.
	for i in SAVED.size():
		await _open(i + 1)
		Saved.day = SAVED[i][1]
		Saved.save_in(i + 1, main.hands, main.view.picture_of(main.hands, main._cells()))
	Saved.day = "2027-01-04"
	for place in range(6, 10):
		DirAccess.rename_absolute("%s/%d.json" % [Saved.folder(), place], "%s/kept-%d.json" % [Saved.folder(), place])
	await _open(2, 2)
	main.hands.layout.put("tree", Vector2i(12, 14), 0)
	main._press("tables")
	await _picture("several-and-plus")
	main._press("keep")
	await _picture("kept")
	main.tables.down(1, Tables.place(5).get_center())
	main.tables.move(1, Vector2(1500, 760))
	await _picture("pull")
	main.tables.move(1, Vector2(1766, 894))
	await _picture("throw-away")
	main._press(main.tables.up(1, Vector2(1766, 894)))
	await _picture("thrown-away")
	main._press("bring back")
	for place in range(7, 10):
		DirAccess.rename_absolute("%s/kept-%d.json" % [Saved.folder(), place], "%s/%d.json" % [Saved.folder(), place])
	await _open(4)
	main._press("tables")
	await _picture("full")
	# One that cannot be read and has no picture, and one that the page itself saves as it closes.
	DirAccess.remove_absolute("%s/5.jpg" % Saved.folder())
	var broken := FileAccess.open("%s/5.json" % Saved.folder(), FileAccess.WRITE)
	broken.store_string("{")
	broken.close()
	main._press("close")
	main.hands.place = 2
	main._press("tables")
	main._press("clear")
	main._press("tables")
	main._press("go on 5")
	await _picture("cannot-be-opened")
	main._press("go on 3")
	await _picture("continued")
	main.free()
	_forget()
	print("Table pictures saved")
	quit()

func _forget() -> void:
	DirAccess.remove_absolute(Saved.path)
	if DirAccess.dir_exists_absolute(Saved.folder()):
		for file in DirAccess.get_files_at(Saved.folder()):
			DirAccess.remove_absolute(Saved.folder() + "/" + file)
		DirAccess.remove_absolute(Saved.folder())

## Starts the game with one of these tables on the floor.
func _open(number: int, place := 0) -> void:
	if main:
		main.free()
	var hands := Saved.from_text(FileAccess.get_file_as_string("res://tests/%s.json" % SAVED[number - 1][0]))
	hands.place = place
	Saved.write(hands)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_process(false)
	# The light is there from the first frame on.
	for i in 3:
		main._process(0)
		await process_frame

func _picture(title: String) -> void:
	main._process(1 / 60.0)
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/tables-%s.png" % [folder, title])

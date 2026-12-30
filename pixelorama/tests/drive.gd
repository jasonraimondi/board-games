extends Node
## Started by build.sh test. Taps through the app at 1920x1080 as on Board: draws, saves, opens, exports, copies.
## Pictures and results go to the folder named after `--`.

const SETTINGS_BUTTON := Rect2(1824, 16, 80, 80)

var out := ""
var failed := 0


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	run()


func run() -> void:
	await wait(4.0)
	get_window().size = Vector2i(1920, 1080)
	await wait(1.0)
	await picture("1-start")
	await tap(Global.control.splash_dialog.get_node("%OpenLastBtn").get_parent().get_child(0))
	await wait(1.0)
	await picture("2-new")
	var new_dialog: ConfirmationDialog = Global.top_menu_container.new_image_dialog.node
	await tap(new_dialog.get_ok_button())
	await wait(1.0)
	var project: Project = Global.current_project
	check(project.name.begins_with("picture 20"), "a new picture has a name of its own")
	await picture("3-canvas")
	check_settings_button()

	var before := colored_pixels(project)
	await stroke([Vector2i(12, 50), Vector2i(12, 28), Vector2i(32, 10), Vector2i(52, 28), Vector2i(52, 50), Vector2i(12, 50)])
	Tools.assign_color(Color.CRIMSON, MOUSE_BUTTON_LEFT)
	await stroke([Vector2i(27, 49), Vector2i(27, 36), Vector2i(37, 36), Vector2i(37, 49)])
	var after := colored_pixels(project)
	check(before == 0 and after > 20, "the pencil draws (%s pixels)" % after)
	await picture("4-drawn")

	var top := Global.top_menu_container
	await tap(top.get_node("MarginContainer/HBoxContainer/QuickAccessButtons/Save"))
	await wait(1.0)
	await picture("5-save")
	await tap(Global.control.save_sprite_dialog.get_ok_button())
	await wait(1.0)
	var folder := ProjectSettings.globalize_path("user://pictures")
	var saved := folder.path_join(project.name + ".pxo")
	check(FileAccess.file_exists(saved), "Save makes " + saved.get_file())

	top.file_menu_id_pressed(Global.FileMenu.EXPORT)
	await wait(1.0)
	await picture("6-export")
	await tap(Global.export_dialog.get_ok_button())
	await wait(1.0)
	var png := folder.path_join(project.name + ".png")
	var exported := Image.load_from_file(png)
	check(exported != null and count(exported) == after, "Export makes the same picture as a PNG")

	Global.tabs.tab_close_pressed.emit(Global.tabs.current_tab)
	await wait(0.5)
	OpenSave.open_pxo_file(saved)
	await wait(1.0)
	check(colored_pixels(Global.current_project) == after, "the saved picture opens again")
	await picture("7-opened")

	top.file_menu_id_pressed(top.file_menu.get_item_id(top.file_menu.item_count - 1))
	await wait(1.0)
	await picture("8-copy")
	var page := (await fetch("/")).get_string_from_utf8()
	check(page.contains(project.name + ".png"), "the page lists the PNG")
	var body := await fetch("/" + (project.name + ".png").uri_encode())
	check(body == FileAccess.get_file_as_bytes(png), "the page gives the PNG unchanged")
	check((await fetch("/..%2Fconfig.ini")).get_string_from_utf8() == "Not found", "no other file")
	print("%s failed" % failed)
	get_tree().quit(failed)


func check(passed: bool, what: String) -> void:
	print(("ok      " if passed else "FAILED  ") + what)
	failed += int(not passed)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func count(image: Image) -> int:
	var found := 0
	for x in image.get_width():
		for y in image.get_height():
			found += int(image.get_pixel(x, y).a > 0)
	return found


func colored_pixels(project: Project) -> int:
	return count(project.frames[0].cels[0].get_image())


func check_settings_button() -> void:
	for node in Global.control.find_children("*", "Control", true, false):
		var control := node as Control
		var usable := control is BaseButton or control is Range or control is LineEdit or control is TabBar
		if usable and control.is_visible_in_tree() and control.get_viewport() == get_window():
			var place := Rect2(at(control, Vector2.ZERO), control.size * get_window().content_scale_factor)
			if place.intersects(SETTINGS_BUTTON):
				check(false, "%s is under the settings button" % control.get_path())
	print("ok      looked under the settings button")


## Where a point of a control, from 0 to 1, is on the screen.
func at(control: Control, point: Vector2) -> Vector2:
	var place := control.get_global_transform_with_canvas() * (control.size * point)
	var window := control.get_viewport() as Window
	if window != get_window():
		place += Vector2(window.position)
	return place * get_window().content_scale_factor


func touch(place: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = place
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait(0.1)


func tap(control: Control) -> void:
	var place := at(control, Vector2(0.5, 0.5))
	await touch(place, true)
	await touch(place, false)


## In canvas pixels. On a desktop the canvas follows the real mouse pointer, so a simulated finger
## cannot draw there: this gives the tool its events directly. An emulator tests the finger itself.
func stroke(points: Array[Vector2i]) -> void:
	var canvas: Canvas = Global.canvas
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	Tools.handle_draw(points[0], button)
	for point in points:
		Tools.handle_draw(point, InputEventMouseMotion.new())
	button = button.duplicate()
	button.pressed = false
	Tools.handle_draw(points[-1], button)
	canvas.queue_redraw()
	canvas.update_selected_cels_textures()
	await wait(0.2)


func fetch(path: String) -> PackedByteArray:
	var request := HTTPRequest.new()
	add_child(request)
	request.request("http://127.0.0.1:8080" + path)
	var result: Array = await request.request_completed
	request.queue_free()
	return result[3]


func picture(title: String) -> void:
	await get_tree().process_frame
	RenderingServer.force_draw()
	get_window().get_texture().get_image().save_png(out.path_join(title + ".png"))

extends Node
## Makes Pixelorama usable by finger on Board, a 23.8 inch 1920x1080 table screen without a
## keyboard. It loads before [Global], so that its defaults are there when Global reads them.

const PICTURES := "user://pictures"
## Made by build.sh from pixelorama_data.
const DATA := "res://src/Board/data.zip"
const CONFIG_PATH := "user://config.ini"
const DEFAULTS := {
	"shrink": 1.5,
	"tool_button_size": 1,
	"collapse_main_menu": false,
	"autosave_interval": 0.5,
	# Board's menu can take the focus and give it back without a word, which would leave it paused.
	"pause_when_unfocused": false,
}
## Board draws its settings button at x 1824 to 1904, y 16 to 96, over the app.
const BUTTON_BOTTOM := 100.0
const BUTTON_WIDTH := 100.0
const ShareDialog := preload("res://src/Board/share_dialog.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(PICTURES)
	if FileAccess.file_exists(CONFIG_PATH):
		return
	var config := ConfigFile.new()
	for preference: String in DEFAULTS:
		config.set_value("preferences", preference, DEFAULTS[preference])
	config.set_value("data", "current_dir", ProjectSettings.globalize_path(PICTURES))
	config.save(CONFIG_PATH)


func _ready() -> void:
	_unpack_data()
	# Pixelorama restores the window of the last time, which on Android ends the full screen.
	for key in ["maximized", "position", "size"]:
		if Global.config_cache.has_section_key("window", key):
			Global.config_cache.erase_section_key("window", key)
	# Android's own file picker may be missing on Board, and Global always turns it on for Android.
	Global.ready.connect(func(): Global.use_native_file_dialogs = false)
	Global.project_created.connect(_name_by_time, CONNECT_DEFERRED)
	Global.pixelorama_opened.connect(_start)


## An APK has no folder beside the program, where Pixelorama looks for its palettes and brushes.
func _unpack_data() -> void:
	var zip := ZIPReader.new()
	if DirAccess.dir_exists_absolute(Global.home_data_directory) or zip.open(DATA) != OK:
		return
	for path in zip.get_files():
		var target := Global.home_data_directory.path_join(path)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		FileAccess.open(target, FileAccess.WRITE).store_buffer(zip.read_file(path))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_keep_work()


## Board can end the app without a warning while it is in the background.
func _keep_work() -> void:
	OpenSave._on_Autosave_timeout()
	if not Global.projects.any(func(project: Project) -> bool: return project.has_changed):
		DirAccess.remove_absolute(Global.RUNNING_FILE_PATH)


## Without a keyboard, every new picture needs a name of its own.
func _name_by_time(project: Project) -> void:
	if project.name != tr("untitled"):
		return
	var now := Time.get_datetime_string_from_system().replace("T", " ").replace(":", ".")
	project.name = "picture " + now
	project.export_profile.file_name = project.name


## Pixelorama takes the backup folder of a restored picture for the folder to save and export to.
func leave_backup_folder(project: Project) -> void:
	var pictures := ProjectSettings.globalize_path(PICTURES)
	project.has_changed = true
	if project.export_profile.directory_path.begins_with(OpenSave.BACKUPS_DIRECTORY):
		project.export_profile.directory_path = pictures
	Global.config_cache.set_value("data", "current_dir", pictures)
	Global.config_cache.erase_section_key("data", "last_project_path")
	Global.config_cache.save(CONFIG_PATH)


func _start() -> void:
	# As icons, names that differ only in the time all look the same.
	for dialog: FileDialog in get_tree().get_nodes_in_group("FileDialogs"):
		dialog.display_mode = FileDialog.DISPLAY_LIST
	_add_share_menu()
	_clear_settings_button()
	get_window().size_changed.connect(_clear_settings_button)


## A taller top bar with an empty right end keeps every panel out from under the button.
func _clear_settings_button() -> void:
	var top_bar := Global.top_menu_container
	var content: MarginContainer = top_bar.get_node("MarginContainer")
	top_bar.custom_minimum_size.y = BUTTON_BOTTOM / get_window().content_scale_factor
	content.add_theme_constant_override(
		"margin_right", ceili(BUTTON_WIDTH / get_window().content_scale_factor)
	)


func _add_share_menu() -> void:
	var dialog := ShareDialog.new()
	Global.control.get_node("Dialogs").add_child(dialog)
	ExtensionsApi.menu.add_menu_item(ExtensionsApi.menu.FILE, "Copy to computer...", dialog)

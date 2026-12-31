extends RefCounted

## Stands in for the Android plugin: the same Kotlin, run by the Java of this Mac. Like the plugin, it returns a Boolean as an int.

var pipe: FileAccess
var process := 0
var folder := ""
var port := 8767
## Empty for a table without a network.
var address := "127.0.0.1"

func _init() -> void:
	folder = ProjectSettings.globalize_path("user://")
	var classes := FileAccess.get_file_as_string("res://build/mac-table.classpath")
	var started := OS.execute_with_pipe(OS.get_environment("JAVA_HOME") + "/bin/java", ["-cp", classes, "isle.MacTableKt"])
	pipe = started.stdio
	process = started.pid

func ask(line: String) -> String:
	pipe.store_line(line)
	pipe.flush()
	return pipe.get_line()

func open(_page: String) -> void:
	ask("open %s|%d|%s" % [folder, port, address])

func layout() -> String:
	return ask("layout")

func view() -> String:
	return ask("view")

func act(command: String) -> int:
	return ask("act " + command).to_int()

func code() -> PackedByteArray:
	return Marshalls.base64_to_raw(ask("code"))

func close() -> void:
	pipe.close()
	OS.kill(process)

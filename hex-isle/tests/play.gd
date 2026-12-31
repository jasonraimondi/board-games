extends SceneTree

## The game in a window on the Mac, with the same Kotlin as on Board. Click with the mouse to tap.

func _init() -> void:
	Engine.register_singleton("HexIsle", preload("res://tests/mac_table.gd").new())
	change_scene_to_file.call_deferred("res://main.tscn")

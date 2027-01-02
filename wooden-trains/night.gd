extends Node3D

## Night as one dark veil over the picture of the day. A small picture says how bright each part of the screen is: blue for the moon, and
## warm where a lamp shines. No rule knows of it, and by day it is not drawn. It is a child of the camera.

const TableCamera := preload("res://table_camera.gd")
const Cabinet := preload("res://cabinet.gd")
## Pixels of the small picture.
const SIZE := Vector2i(480, 270)
const MOON := Color(0.36, 0.43, 0.66)
## The light of lamps.
const WARM := Color(1.0, 0.8, 0.46)
## The controls lie nearer to the eye, so they stay as bright as by day.
const DISTANCE := Cabinet.DISTANCE + 0.02
const LAYER := 8
## Seconds of a day, of a dusk or a dawn, and of a night.
const DAY := 480.0
const DUSK := 40.0
const NIGHT := 240.0

class Map extends Node2D:
	var level := 0.0
	## Each is [place on the screen, half of its width and height, turn, strength, whether it is a beam].
	var lamps := []
	var spot := _spot()
	var beam := _beam()

	func _init() -> void:
		material = CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	static func _spot() -> Texture2D:
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var far := Vector2(x - 31.5, y - 31.5).length() / 31.5
				image.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1 - far, 0, 1), 1.3)))
		return ImageTexture.create_from_image(image)

	static func _beam() -> Texture2D:
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var along := x / 63.0
				var aside := absf(y - 31.5) / 31.5 / (0.16 + 0.84 * along)
				image.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.35, aside) * pow(1 - along, 0.8) * smoothstep(0.0, 0.06, along)))
		return ImageTexture.create_from_image(image)

	func _draw() -> void:
		for lamp in lamps:
			draw_set_transform(lamp[0], lamp[2])
			var size: Vector2 = lamp[1]
			draw_texture_rect(beam if lamp[4] else spot, Rect2(Vector2(0, -size.y) if lamp[4] else -size, Vector2(size.x, size.y * 2) if lamp[4] else size * 2), false, Color(WARM, lamp[3] * level))

## How dark it is after so many seconds of play. Play begins in the morning.
static func level_at(seconds: float) -> float:
	var now := fposmod(seconds, DAY + NIGHT + 2 * DUSK)
	return smoothstep(0, 1, (now - DAY) / DUSK) - smoothstep(0, 1, (now - DAY - DUSK - NIGHT) / DUSK)

var level := 0.0
var _picture := SubViewport.new()
var _sky := ColorRect.new()
var _map := Map.new()
var _veil := MeshInstance3D.new()

func _ready() -> void:
	_picture.size = SIZE
	_picture.disable_3d = true
	_picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_picture)
	_sky.size = TableCamera.SCREEN
	_picture.add_child(_sky)
	_picture.add_child(_map)
	_picture.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(SIZE) / TableCamera.SCREEN)
	_veil.mesh = QuadMesh.new()
	_veil.material_override = ShaderMaterial.new()
	_veil.material_override.shader = preload("res://veil.gdshader")
	_veil.material_override.set_shader_parameter("light", _picture.get_texture())
	_veil.material_override.render_priority = -100
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.layers = LAYER
	_veil.position.z = -DISTANCE
	add_child(_veil)
	visible = false

func present(new_level: float, lamps: Array, cell: float) -> void:
	level = new_level
	visible = level > 0
	_picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if not visible:
		return
	_veil.mesh.size = TableCamera.SCREEN / cell * 1.01
	_sky.color = Color.WHITE.lerp(MOON, level)
	_map.level = level
	_map.lamps = lamps
	_map.queue_redraw()

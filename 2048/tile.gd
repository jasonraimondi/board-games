extends Node2D

const Feel := preload("res://feel.gd")
const Paint := preload("res://paint.gd")
const Skins := preload("res://skins.gd")
const FACES := {2: "f6f1e3", 4: "f7dfa6", 8: "fbb562", 16: "ff9155", 32: "ff7867", 64: "d8334a", 128: "b32b78", 256: "7d3cb5",
	512: "4a4fc4", 1024: "1f6fc0", 2048: "ffc531", 4096: "10131f"}
const PALE := [64, 128, 256, 512, 1024]
const CORNER := 0.08

static var _rounded: ShaderMaterial

var value := 0
var skin := ""
var size := 200.0
var home := Vector2.ZERO
var lean := Vector2.ZERO
var picture := Sprite2D.new()
var _start := Vector2.ZERO
var _slide := INF
var _kick := Vector2.ZERO
var _kicked := INF
var _grown := INF
var _popped := INF

func _init(tile_value: int, tile_skin: String, tile_size := 200.0) -> void:
	if _rounded == null:
		_rounded = ShaderMaterial.new()
		_rounded.shader = load("res://rounded.gdshader")
		_rounded.set_shader_parameter("corner", CORNER)
	size = tile_size
	picture.show_behind_parent = true
	picture.material = _rounded
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(picture)
	paint(tile_value, tile_skin)

func paint(tile_value: int, tile_skin: String) -> void:
	value = tile_value
	skin = tile_skin
	picture.texture = Skins.picture(skin, value)
	if picture.texture:
		picture.scale = Vector2.ONE * size / picture.texture.get_size()
	queue_redraw()

func put(place: Vector2) -> void:
	home = place
	position = place

func slide_to(place: Vector2) -> void:
	_start = position
	home = place
	_slide = 0.0
	lean = Vector2.ZERO
	_kick = Vector2.ZERO

func let_go() -> void:
	if lean != Vector2.ZERO:
		_kick = lean + _kick * Feel.spring(_kicked)
		_kicked = 0.0
		lean = Vector2.ZERO

func bump(direction: Vector2) -> void:
	lean = lean if lean.length() > Feel.BUMP else direction * Feel.BUMP
	let_go()

func grow(wait: float) -> void:
	_grown = -wait
	scale = Vector2.ZERO

func pop() -> void:
	_popped = 0.0

func advance(delta: float) -> void:
	_slide += delta
	_kicked += delta
	_grown += delta
	_popped += delta
	var at := _start.lerp(home, Feel.eased(_slide / Feel.SLIDE)) if _slide < Feel.SLIDE else home
	position = at + lean + _kick * Feel.spring(_kicked)
	var bigger := sin(PI * _popped / Feel.POP) * Feel.POP_SIZE if _popped < Feel.POP else 0.0
	scale = Vector2.ONE * (Feel.eased(_grown / Feel.GROW) + bigger)

func _draw() -> void:
	var rect := Rect2(-Vector2.ONE * size / 2, Vector2.ONE * size)
	var label := str(value)
	if picture.texture:
		var is_shared := value > Skins.largest(skin)
		var letters := roundi(size * (0.2 if is_shared else 0.15))
		var wide := Paint.font(800).get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + letters * 0.8
		var corner := Rect2(rect.end - Vector2(wide, letters * 1.4), Vector2(wide, letters * 1.4))
		if is_shared:
			Paint.box(self, rect, Color.TRANSPARENT, size * CORNER, Paint.GOLD)
		Paint.box(self, corner, Paint.GOLD if is_shared else Paint.CHALK, size * CORNER)
		Paint.text(self, corner.get_center(), label, letters, 800, Paint.INK)
		return
	Paint.box(self, rect, Color(FACES[mini(value, 4096)]), size * CORNER)
	var color := Color.WHITE if value in PALE else Paint.GOLD if value > 2048 else Paint.INK
	Paint.text(self, Vector2.ZERO, label, roundi(size * minf(0.5, 1.45 / maxi(label.length(), 2))), 800, color)

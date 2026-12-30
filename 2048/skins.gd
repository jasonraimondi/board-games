extends RefCounted

## `id` is also the name of the folder with the pictures: skins/<id>/2.png, 4.png, 8.png and so on.
static var list := [
	{"id": "numbers", "name": "Numbers"},
	{"id": "egypt", "name": "Ancient Egypt"},
	{"id": "homes", "name": "Through Time"},
]

static var folder := "res://skins"
static var _pictures := {}

## Values past the skin's largest picture share that one. Returns null for a gap below it, and for a skin
## without pictures: the plain number tile shows.
static func picture(skin: String, value: int) -> Texture2D:
	return _own_picture(skin, mini(value, largest(skin)))

## The highest value with a picture of its own, or 0.
static func largest(skin: String) -> int:
	for power in range(17, 0, -1):
		if _own_picture(skin, 1 << power):
			return 1 << power
	return 0

static func _own_picture(skin: String, value: int) -> Texture2D:
	var key := "%s/%d" % [skin, value]
	if not _pictures.has(key):
		_pictures[key] = null
		for type in ["png", "jpg", "webp", "svg"]:
			var path := "%s/%s.%s" % [folder, key, type]
			if ResourceLoader.exists(path):
				_pictures[key] = load(path)
				break
	return _pictures[key]

## Loads every picture early, so that the first merge into a value does not wait for one.
static func prepare(skin: String) -> void:
	for power in range(1, 18):
		picture(skin, 1 << power)

static func has(skin: String) -> bool:
	return list.any(func(entry): return entry.id == skin)

static func name_of(skin: String) -> String:
	return list.filter(func(entry): return entry.id == skin)[0].name

extends SceneTree

## Water: rivers, lakes, what may lie over it, boats, and a file.

const Boxes := preload("res://boxes.gd")
const Hands := preload("res://hands.gd")
const Kinds := preload("res://kinds.gd")
const Pictures := preload("res://tests/water_pictures.gd")
const Roads := preload("res://tests/roads.gd")
const Saved := preload("res://saved.gd")
const Shapes := preload("res://shapes.gd")

var check := preload("res://tests/check.gd").new()

func _init() -> void:
	_draw()
	_past_a_house()
	_over()
	_dry()
	_boats()
	_file()
	_shapes()
	check.finish(self, "Water")

static func _is_water(hands: Hands, cells: Array) -> bool:
	return cells.all(func(cell): return hands.layout.water_at(cell) > 0)

func _draw() -> void:
	var hands := Hands.new()
	Pictures.flood(hands, [Vector2i(1, 1), Vector2i(4, 1), Vector2i(4, 2), Vector2i(1, 2)])
	check.same(hands.layout.pieces.size(), 8, "a finger that goes to and fro lays each cell once")
	check.same(hands.layout.shores(Vector2i(2, 1)), Vector2i(7, 3), "two rows side by side are one lake")
	check.same(hands.layout.shores(Vector2i(1, 1)), Vector2i(3, 1), "with a corner")
	hands.erase(hands.layout.water_at(Vector2i(2, 2)))
	check.same(hands.layout.shores(Vector2i(2, 1)), Vector2i(5, 0), "where water is erased, a shore comes")
	hands.take_back()
	check.same(hands.layout.shores(Vector2i(2, 1)), Vector2i(7, 3), "and it goes when the water is back")
	hands.down(0, Vector2(1.5, 1.5), Vector2(-99, -99), false)
	check.yes(hands.is_on_floor(0), "a finger that does not draw slides the floor from a lake")
	hands.hold(0, Vector2(1.5, 1.5))
	check.same(hands.held.size(), 0, "and water is never carried")

func _past_a_house() -> void:
	var hands := Hands.new()
	hands.layout.put("house", Vector2i(3, 1), 0)
	Pictures.flood(hands, [Vector2i(1, 1), Vector2i(7, 1)])
	check.same(range(1, 8).map(func(x): return hands.layout.water_at(Vector2i(x, 1)) > 0), [true, true, false, false, true, true, true], "water goes on behind a house")

func _over() -> void:
	var hands := Hands.new()
	for y in range(0, 5):
		Pictures.flood(hands, [Vector2i(0, y), Vector2i(8, y)])
	var layout := hands.layout
	check.yes(layout.put("straight", Vector2i(1, 1), 0) > 0 and layout.put("curve", Vector2i(2, 1), 0) > 0, "track goes over water")
	check.same(layout.pieces[layout.owner_of(Vector2i(1, 1))].kind, "straight", "and lies on top of it")
	Roads.draw(hands, [Vector2i(5, 0), Vector2i(5, 4), Vector2i(8, 4)])
	check.same(layout.arms(Vector2i(5, 4)), 9, "so does a road")
	check.yes(_is_water(hands, [Vector2i(1, 1), Vector2i(5, 4)]), "the water stays below")
	for kind in ["house", "tree", "station", "tunnel", "turntable", "drawbridge"]:
		check.same(layout.put(kind, Vector2i(6, 2), 1), 0, "a %s cannot stand in water" % kind)
	for kind in ["bridge", "drawbridge"]:
		var other := Hands.new()
		other.layout.put(kind, Vector2i(0, 5), 0)
		var middle: int = Kinds.ALL[kind].cells.size() / 2
		Pictures.flood(other, [Vector2i(middle, 3), Vector2i(middle, 7)])
		check.yes(_is_water(other, range(3, 8).map(func(y): return Vector2i(middle, y))), "a river runs below a %s" % kind)

func _dry() -> void:
	var hands := Hands.new()
	hands.layout.put("cow", Vector2i(3, 3), 0)
	for y in range(2, 5):
		Pictures.flood(hands, [Vector2i(2, y), Vector2i(4, y)])
	hands.walkers.advance(0.016)
	var cow: RefCounted = hands.layout.walkers.values()[0]
	check.same(hands.layout.water_at(Vector2i(cow.at.floor())), 0, "a cow jumps out of new water")
	check.same([hands.layout.is_open("duck", Vector2(3.5, 3.5)), hands.layout.is_open("girl", Vector2(3.5, 3.5))], [true, false], "a duck swims, and a girl does not")

func _boats() -> void:
	var hands := Hands.new()
	var layout := hands.layout
	Pictures.flood(hands, [Vector2i(0, 0), Vector2i(4, 0)])
	var boat := layout.put("boat", Vector2i(2, 0), 0)
	check.yes(boat > 0, "a boat lies on water")
	check.same(layout.put("boat", Vector2i(2, 0), 0), 0, "and no other one there")
	check.same(layout.piece_at(Vector2(2.5, 0.5)), boat, "a finger takes it, not the water")
	layout.take(layout.water_at(Vector2i(2, 0)))
	check.same(layout.pieces.has(boat), true, "it stays when the water goes")
	Pictures.flood(hands, [Vector2i(1, 0), Vector2i(3, 0)])
	check.yes(_is_water(hands, [Vector2i(2, 0)]), "and water comes below it")
	layout.take(boat)
	check.yes(_is_water(hands, [Vector2i(2, 0)]), "which stays when the boat goes")

func _file() -> void:
	var hands := Hands.new()
	Pictures.flood(hands, [Vector2i(0, 0), Vector2i(4, 0), Vector2i(4, 1), Vector2i(0, 1)])
	Roads.draw(hands, [Vector2i(3, -1), Vector2i(3, 2)])
	hands.layout.put("boat", Vector2i(2, 0), 3)
	var text := Saved.to_text(hands)
	var read := Saved.from_text(text)
	check.yes(read != null and Saved.to_text(read) == text, "a table with water, a boat and a road over it is the same after a restart")

func _shapes() -> void:
	var names := Shapes.water_shapes()
	check.yes(names.size() == 15 and names.all(func(shape): return Shapes.piece(shape).get_aabb().size.x > 0.9), "each shape of a shore has a mesh, found %d" % names.size())

extends RefCounted

var count := 0
var failures := 0

func same(found: Variant, wanted: Variant, what: String) -> void:
	count += 1
	if typeof(found) != typeof(wanted) or found != wanted:
		failures += 1
		printerr("FAILED %s\n  found  %s\n  wanted %s" % [what, found, wanted])

func yes(found: bool, what: String) -> void:
	same(found, true, what)

func finish(tree: SceneTree, name: String) -> void:
	if failures == 0:
		print("%s passed: %d checks" % [name, count])
	tree.quit(1 if failures else 0)

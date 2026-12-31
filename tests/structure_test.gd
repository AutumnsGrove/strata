extends SceneTree

## S8: a structure template is pure data (D111). Named, rotatable block template authored as
## bottom-to-top text layers like the textures: `.` is explicit air, a space is leave-untouched,
## any other char comes from a legend mapping to a block id.
##
## Run: godot --headless --path . --script res://tests/structure_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var legend := {"b": BlockTable.DARK_BRICK, "m": BlockTable.DARK_METAL}
	var layers := [
		[
			"bbb",
			"b.b",
			"bbb",
		],
		[
			"mbm",
			"b b",
			"mbm",
		],
	]
	var structure := Structure.from_layers("box", legend, layers)
	_check("a valid template builds", structure != null)
	if structure == null:
		_finish()
		return
	_check("the size follows the layers", structure.size == Vector3i(3, 2, 3),
		str(structure.size))
	_check("a layer char maps to its block",
		structure.block_at(Vector3i(0, 0, 0)) == BlockTable.DARK_BRICK)
	_check("a dot is explicit air",
		structure.block_at(Vector3i(1, 0, 1)) == BlockTable.AIR)
	_check("a space is left untouched",
		structure.block_at(Vector3i(1, 1, 1)) == Structure.LEAVE)
	_check("outside the template is left untouched",
		structure.block_at(Vector3i(-1, 0, 0)) == Structure.LEAVE
		and structure.block_at(Vector3i(0, 9, 0)) == Structure.LEAVE)
	_check("the top layer is the higher y",
		structure.block_at(Vector3i(1, 1, 0)) == BlockTable.DARK_BRICK)

	_check("an unknown legend char is refused",
		Structure.from_layers("bad", legend, [["b?b"]]) == null)
	_check("a legend with an unknown block is refused",
		Structure.from_layers("bad", {"z": 200}, [["z"]]) == null)
	_check("a ragged layer is refused",
		Structure.from_layers("bad", legend, [["bb", "b"]]) == null)
	_check("an empty template is refused",
		Structure.from_layers("bad", legend, []) == null)
	_check("a reserved legend char is refused",
		Structure.from_layers("bad", {".": BlockTable.STONE}, [["b"]]) == null)

	# Rotation is quarter turns about y and four turns are identity.
	var turned := structure.rotated(1)
	_check("one turn swaps x and z", turned.size == Vector3i(3, 2, 3), str(turned.size))
	var tall := Structure.from_layers("tall", legend, [
		["bb", "b ", "bb"],
		["mm", "m ", "mm"],
		["  ", "  ", "  "],
	])
	var tall_turn := tall.rotated(1)
	_check("a turn swaps width and depth", tall_turn.size == Vector3i(3, 3, 2),
		str(tall_turn.size))
	_check("every block moves with the turn", _rotated_blocks_match(tall, tall_turn))
	_check("four turns are identity", _blocks_equal(structure, structure.rotated(4)))
	_check("three turns match one turn the other way",
		_blocks_equal(structure.rotated(1), structure.rotated(5)))
	var turned_footprint := tall_turn.footprint()
	_check("the footprint rotates with it", turned_footprint.size() == tall.footprint().size()
		and turned_footprint.has(Vector2i(0, 0)) and turned_footprint.has(Vector2i(0, 1))
		and not turned_footprint.has(Vector2i(2, 2)),
		str(turned_footprint))

	_check("a template with a hole in its floor is not grounded",
		not structure.is_grounded())
	_check("a grounded template has a solid floor under every column",
		tall.is_grounded())
	var floating := Structure.from_layers("float", legend, [[
		"b.b",
	]])
	_check("a template without a floor is not grounded", not floating.is_grounded())
	var eave := Structure.from_layers("eave", legend, [
		["b  "],
		["   "],
		["bbb"],
	])
	_check("a roof eave overhanging untouched ground is grounded", eave.is_grounded())
	_check("an eave column has no footing", eave.has_footing(0, 0)
		and not eave.has_footing(1, 0) and not eave.has_footing(2, 0))

	_finish()


func _rotated_blocks_match(a: Structure, b: Structure) -> bool:
	for x in a.size.x:
		for y in a.size.y:
			for z in a.size.z:
				var id := a.block_at(Vector3i(x, y, z))
				if id == Structure.LEAVE:
					continue
				var rotated := Vector3i(a.size.z - 1 - z, y, x)
				if b.block_at(rotated) != id:
					return false
	return true


func _blocks_equal(a: Structure, b: Structure) -> bool:
	if a.size != b.size:
		return false
	for x in a.size.x:
		for y in a.size.y:
			for z in a.size.z:
				if a.block_at(Vector3i(x, y, z)) != b.block_at(Vector3i(x, y, z)):
					return false
	return true


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])


func _finish() -> void:
	print("structure_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

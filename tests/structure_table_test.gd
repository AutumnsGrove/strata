extends SceneTree

## S8: the structure table is pure data (D111). Every named template builds, is well formed and
## grounded, the dark ruins carry dark brick/metal with a machine variant and an unlit portal
## frame variant, and the village buildings are cobble, planks and wood with a water well.
##
## Run: godot --headless --path . --script res://tests/structure_table_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ids := StructureTable.ids()
	var unique := {}
	for id in ids:
		unique[id] = true
		var template := StructureTable.template(id)
		_check("%s builds" % id, template != null)
		if template == null:
			continue
		_check("%s is non-empty and grounded" % id,
			template.size.x > 0 and template.size.y > 0 and template.size.z > 0
			and template.is_grounded())
	_check("template ids are unique", unique.size() == ids.size())
	_check("an unknown template is null", StructureTable.template("nope") == null)
	_check("has names the known templates",
		StructureTable.has(StructureTable.HOUSE_SMALL) and not StructureTable.has("nope"))
	var copy_a := StructureTable.template(StructureTable.RUIN_ROOM)
	copy_a.blocks[Vector3i(0, 0, 0)] = BlockTable.MACHINE
	var copy_b := StructureTable.template(StructureTable.RUIN_ROOM)
	_check("template copies do not share blocks", copy_b.block_at(Vector3i(0, 0, 0))
		== BlockTable.DARK_BRICK)

	# The dark ruins are dark brick and metal, with a doorway gap.
	var room := StructureTable.template(StructureTable.RUIN_ROOM)
	var has_brick := false
	var has_metal := false
	for key in room.blocks:
		var cell: Vector3i = key
		match int(room.blocks[key]):
			BlockTable.DARK_BRICK:
				has_brick = true
			BlockTable.DARK_METAL:
				has_metal = true
	_check("a ruin is dark brick and dark metal", has_brick and has_metal)
	_check("a ruin has a doorway in its wall", room.block_at(Vector3i(3, 1, 0)) == BlockTable.AIR
		and room.block_at(Vector3i(3, 2, 0)) == BlockTable.AIR)
	_check("a ruin's interior is open air above the floor",
		room.block_at(Vector3i(1, 1, 1)) == BlockTable.AIR)

	var machine := StructureTable.template(StructureTable.RUIN_MACHINE)
	_check("the machine ruin holds a stacked machine",
		machine.block_at(Vector3i(3, 1, 3)) == BlockTable.MACHINE
		and machine.block_at(Vector3i(3, 2, 3)) == BlockTable.MACHINE)
	_check("the plain ruin holds no machine", not _has_block(room, BlockTable.MACHINE))

	# The portal ruin carries a valid unlit 4×5 frame in one vertical plane, opening clear.
	var portal := StructureTable.template(StructureTable.RUIN_PORTAL)
	var ring_ok := true
	var opening_ok := true
	for row in 5:
		for lx in 4:
			var id := portal.block_at(Vector3i(2 + lx, 1 + row, 3))
			var edge := lx == 0 or lx == 3 or row == 0 or row == 4
			if edge:
				if not BlockTable.is_frame_block(id):
					ring_ok = false
			elif id != BlockTable.AIR:
				opening_ok = false
	_check("the portal ruin's frame is a 4×5 ring of frame blocks", ring_ok)
	_check("the portal ruin's frame has a clear 2×3 opening", opening_ok)
	_check("the portal ruin carries no portal block yet",
		not _has_block(portal, BlockTable.PORTAL))

	# Village buildings: cobble floors, plank walls and roofs, wood corners, and a water well.
	var house := StructureTable.template(StructureTable.HOUSE_SMALL)
	_check("a house floor is cobble", house.block_at(Vector3i(1, 0, 1)) == BlockTable.COBBLE)
	_check("a house has wood corners", house.block_at(Vector3i(1, 1, 1)) == BlockTable.WOOD)
	_check("a house has a doorway two blocks tall",
		house.block_at(Vector3i(4, 1, 1)) == BlockTable.AIR
		and house.block_at(Vector3i(4, 2, 1)) == BlockTable.AIR)
	_check("a house has tall windows in its plank walls",
		house.block_at(Vector3i(2, 2, 1)) == BlockTable.AIR
		and house.block_at(Vector3i(2, 3, 1)) == BlockTable.AIR)
	_check("a house has plank walls and roof",
		_has_block(house, BlockTable.PLANKS)
		and house.block_at(Vector3i(4, 4, 3)) == BlockTable.PLANKS)
	_check("a house's roof overhangs its walls with no footing",
		house.block_at(Vector3i(0, 4, 0)) == BlockTable.PLANKS
		and house.block_at(Vector3i(0, 0, 0)) == Structure.LEAVE
		and not house.has_footing(0, 0) and house.has_footing(1, 1))
	_check("a house's roof is a stepped gable with a wood ridge",
		house.block_at(Vector3i(2, 4, 0)) == BlockTable.PLANKS
		and house.block_at(Vector3i(1, 5, 0)) == Structure.LEAVE
		and house.block_at(Vector3i(4, 5, 0)) == BlockTable.PLANKS
		and house.block_at(Vector3i(4, 6, 0)) == BlockTable.WOOD)
	_check("a house has a cobble chimney rising past the roof",
		house.block_at(Vector3i(6, 1, 5)) == BlockTable.COBBLE
		and house.block_at(Vector3i(6, 7, 5)) == BlockTable.COBBLE
		and house.size.y == 8)
	_check("a house's interior is open air", house.block_at(Vector3i(4, 1, 3)) == BlockTable.AIR)
	var long_house := StructureTable.template(StructureTable.HOUSE_LONG)
	_check("the long house is wider than the small house",
		long_house.size.x > house.size.x and long_house.size.z == house.size.z)
	_check("the long house is grounded and has a doorway",
		long_house.is_grounded() and long_house.block_at(Vector3i(6, 1, 1)) == BlockTable.AIR
		and long_house.block_at(Vector3i(6, 2, 1)) == BlockTable.AIR)
	var well := StructureTable.template(StructureTable.WELL)
	_check("the well holds a water source in a cobble rim",
		well.block_at(Vector3i(1, 1, 1)) == BlockTable.WATER
		and well.block_at(Vector3i(0, 1, 1)) == BlockTable.COBBLE)
	_check("the well is open to the sky so its water shows",
		well.size.y == 2 and well.block_at(Vector3i(1, 2, 1)) == Structure.LEAVE)

	_finish()


func _has_block(template: Structure, wanted: int) -> bool:
	for key in template.blocks:
		if int(template.blocks[key]) == wanted:
			return true
	return false


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])


func _finish() -> void:
	print("structure_table_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

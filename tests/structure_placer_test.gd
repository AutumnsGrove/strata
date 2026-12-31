extends SceneTree

## S8: the structure placer stamps pure templates into a terrain deterministically (D111). A
## placement governs its footprint columns from the ground up: a foundation fills below the floor
## where the ground dips, explicit template air clears, and outside the footprint the terrain shows
## through. Path cells swap the top terrain block for path. Chunk stamping matches `block_at`.
##
## Run: godot --headless --path . --script res://tests/structure_placer_test.gd

var _passed := 0
var _failed := 0


## Flat-ish test terrain: height 41 for x >= 5, height 39 otherwise, grass on top.
class StepTerrain extends TerrainGen:
	func height_at(x: int, _z: int) -> int:
		return 41 if x >= 5 else 39

	func surface_block(_x: int, _z: int) -> int:
		return BlockTable.GRASS

	func block_at(x: int, y: int, z: int) -> int:
		if y > height_at(x, z):
			return BlockTable.AIR
		return surface_block(x, z) if y == height_at(x, z) else BlockTable.STONE


class TestPlacer extends StructurePlacer:
	func _compute_placements(cell: Vector2i) -> Array[Dictionary]:
		if cell != Vector2i.ZERO:
			return []
		var structure := StructureTable.template(StructureTable.HOUSE_SMALL)
		return [make_placement(structure, 3, 3, BlockTable.COBBLE)]

	func _compute_path_cells(cell: Vector2i) -> Array[Vector2i]:
		if cell != Vector2i.ZERO:
			return []
		return [Vector2i(12, 3), Vector2i(13, 3)]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var terrain := StepTerrain.new()
	var placer := TestPlacer.new(terrain, 11, 24, 7)
	var other := TestPlacer.new(StepTerrain.new(), 11, 24, 7)
	_check("the same cell places the same structure",
		placer.placements(Vector2i.ZERO).size() == 1
		and _placement_signature(placer.placements(Vector2i.ZERO))
		== _placement_signature(other.placements(Vector2i.ZERO)))
	_check("an empty cell has no placements", placer.placements(Vector2i(1, 0)).is_empty())
	# The house sits on x 3..11, z 3..9 (eaves included) and the terrain max under it is 41.
	var floor_y: int = placer.placements(Vector2i.ZERO)[0]["floor_y"]
	_check("the floor is the highest ground under the footprint", floor_y == 41,
		str(floor_y))
	_check("the floor block sits at floor level",
		placer.block_at(4, 41, 4) == BlockTable.COBBLE)
	_check("a foundation fills the dip below a footing column",
		placer.block_at(4, 40, 4) == BlockTable.COBBLE)
	_check("an eave overhang has no foundation under it",
		placer.block_at(3, 40, 3) == Structure.LEAVE)
	_check("no foundation above the floor, the wall is the template",
		placer.block_at(5, 42, 4) == BlockTable.COBBLE)
	_check("outside the footprint the placer leaves the terrain alone",
		placer.block_at(2, 40, 3) == Structure.LEAVE and placer.block_at(12, 40, 3) == Structure.LEAVE)
	_check("under a high column the terrain shows through", placer.block_at(6, 40, 3) == Structure.LEAVE)
	_check("the doorway is cleared air",
		placer.block_at(7, 42, 4) == BlockTable.AIR)
	_check("the interior is cleared air", placer.block_at(5, 42, 5) == BlockTable.AIR)
	_check("the roof is planks at the top of the house",
		placer.block_at(6, 46, 5) == BlockTable.PLANKS)
	_check("above the roof the placer leaves go",
		placer.block_at(6, 48, 5) == Structure.LEAVE)

	_check("the footprint is occupied", placer.footprint_occupied(6, 5))
	_check("outside columns are not occupied", not placer.footprint_occupied(2, 5))
	_check("a path cell is occupied", placer.footprint_occupied(12, 3))
	_check("the path swaps the top terrain block only",
		placer.block_at(12, 41, 3) == BlockTable.PATH
		and placer.block_at(12, 40, 3) == Structure.LEAVE
		and placer.block_at(12, 42, 3) == Structure.LEAVE)
	_check("the structure wins over a path cell",
		placer.block_at(4, 41, 4) == BlockTable.COBBLE)

	# A stamped chunk matches the block lookup everywhere.
	var chunk := _flat_chunk(Vector2i(0, 0), terrain)
	placer.stamp_chunk(chunk, Vector2i(0, 0))
	var matches := true
	for z in Section.SIZE:
		for x in Section.SIZE:
			var surface := terrain.height_at(x, z)
			for y in range(surface + 1, 56):
				var expected := placer.block_at(x, y, z)
				if expected == Structure.LEAVE:
					expected = BlockTable.AIR
				if chunk.get_block(x, y, z) != expected:
					matches = false
					break
			if not matches:
				break
		if not matches:
			break
	_check("a stamped chunk matches the one-block lookup", matches)
	_check("the stamped chunk has the path block", chunk.get_block(12, 41, 3) == BlockTable.PATH)
	_check("the stamped chunk has the well of planks on top",
		chunk.get_block(6, 46, 5) == BlockTable.PLANKS)

	# Fits-in-cell keeps one block margin inside the cell on every side.
	var house := StructureTable.template(StructureTable.HOUSE_SMALL)
	_check("a placement inside the cell margin fits", placer.fits_in_cell(Vector2i.ZERO, 1, 1, house))
	_check("a placement touching the cell edge is refused",
		not placer.fits_in_cell(Vector2i.ZERO, 0, 1, house))
	_check("a placement crossing the far edge is refused",
		not placer.fits_in_cell(Vector2i.ZERO, 17, 1, house))
	_check("the far corner with a margin fits", placer.fits_in_cell(Vector2i.ZERO, 14, 16, house))

	_finish()


func _placement_signature(placements: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for placement in placements:
		var structure: Structure = placement["structure"]
		parts.append("%s@%d,%d,%d,%d" % [structure.id, placement["x0"], placement["z0"],
			placement["floor_y"], placement["foundation"]])
	return "|".join(parts)


func _flat_chunk(position: Vector2i, terrain: TerrainGen) -> Chunk:
	var chunk := Chunk.new(position)
	var origin_x := position.x * Section.SIZE
	var origin_z := position.y * Section.SIZE
	for z in Section.SIZE:
		for x in Section.SIZE:
			var world_x := origin_x + x
			var world_z := origin_z + z
			var surface := terrain.height_at(world_x, world_z)
			for y in range(Chunk.MIN_Y, surface + 1):
				var id := terrain.block_at(world_x, y, world_z)
				var section := chunk.sections[Chunk.section_for_y(y)]
				section.blocks[Section.index(x, Chunk.local_y(y), z)] = id
				section.set_count(section.count() + 1)
	return chunk


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])


func _finish() -> void:
	print("structure_placer_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

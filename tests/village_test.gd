extends SceneTree

## S8: overworld villages (D111). Deterministic from the seed: 64×64 cells roll a lane of path
## blocks, two or three houses facing the lane and a well, all on dry grass with a cobble
## foundation levelling each footprint, all kept inside the cell, no tree trunk through a
## footprint, and generated chunks matching the one-block lookup.
##
## Run: godot --headless --path . --script res://tests/village_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gen := WorldGen.new(7)
	var other := WorldGen.new(7)
	var villages := 0
	var houses := 0
	var wells := 0
	var paths := 0
	var inside_cells := true
	var dry_grass := true
	var overlapping := false
	var grounded := true
	var first_house := {}
	var first_well := {}
	var axis_seen := {0: false, 1: false}
	var path_ok := true
	var dry_path_checked := false
	for cz in range(-3, 4):
		for cx in range(-3, 4):
			var cell := Vector2i(cx, cz)
			var placements := gen.placements_in_cell(cell)
			var lane := gen.path_cells_in_cell(cell)
			if placements.is_empty():
				continue
			villages += 1
			paths += lane.size()
			for placement in placements:
				var structure: Structure = placement["structure"]
				var x0: int = placement["x0"]
				var z0: int = placement["z0"]
				var floor_y: int = placement["floor_y"]
				if structure.id == StructureTable.WELL:
					wells += 1
					if first_well.is_empty():
						first_well = placement
				else:
					houses += 1
					if first_house.is_empty():
						first_house = placement
				if x0 <= cx * VillagePlacer.CELL or z0 <= cz * VillagePlacer.CELL \
						or x0 + structure.size.x - 1 >= (cx + 1) * VillagePlacer.CELL - 1 \
						or z0 + structure.size.z - 1 >= (cz + 1) * VillagePlacer.CELL - 1:
					inside_cells = false
				for column in structure.footprint():
					var x := x0 + column.x
					var z := z0 + column.y
					if gen.surface_block(x, z) != BlockTable.GRASS:
						dry_grass = false
					var ground := gen.height_at(x, z)
					if gen.block_at(x, floor_y, z) == Structure.LEAVE:
						grounded = false
					if ground > floor_y:
						grounded = false
			for point in gen.path_cells_in_cell(cell):
				var top := gen.height_at(point.x, point.y)
				if gen.block_at(point.x, top, point.y) != BlockTable.PATH:
					path_ok = false
				if gen.surface_block(point.x, point.y) != BlockTable.GRASS:
					path_ok = false
				dry_path_checked = true
			# Which way the main lane runs: the longer axis of the lane bounding box.
			if lane.size() >= 2:
				var min_x := lane[0].x
				var max_x := lane[0].x
				var min_z := lane[0].y
				var max_z := lane[0].y
				for point in lane:
					min_x = mini(min_x, point.x)
					max_x = maxi(max_x, point.x)
					min_z = mini(min_z, point.y)
					max_z = maxi(max_z, point.y)
				if max_x - min_x > max_z - min_z:
					axis_seen[0] = true
				else:
					axis_seen[1] = true

			# No two buildings in a village overlap.
			for a in placements.size():
				for b in range(a + 1, placements.size()):
					if _overlaps(placements[a], placements[b]):
						overlapping = true

	_check("a seed has villages", villages > 0, "%d villages" % villages)
	_check("villages have houses", houses >= villages * 2, "%d houses" % houses)
	_check("villages have wells", wells > 0, "%d wells" % wells)
	_check("villages have path lanes", paths > 0, "%d path cells" % paths)
	_check("every village placement stays inside its 96×96 cell", inside_cells)
	_check("no two village buildings overlap", not overlapping)
	_check("every building stands on dry grass", dry_grass)
	_check("every building's ground sits at or below its floor", grounded)
	_check("path cells swap only the top dry-grass block for path",
		path_ok and dry_path_checked)
	_check("both lane directions occur", axis_seen[0] and axis_seen[1], str(axis_seen))

	_check("a house was found for checks", not first_house.is_empty())
	if not first_house.is_empty():
		var house: Structure = first_house["structure"]
		var x0: int = first_house["x0"]
		var z0: int = first_house["z0"]
		var floor_y: int = first_house["floor_y"]
		var dipped := false
		var foundation_ok := true
		for column in house.footprint():
			if not house.has_footing(column.x, column.y):
				continue
			var x := x0 + column.x
			var z := z0 + column.y
			var ground := gen.height_at(x, z)
			for y in range(ground + 1, floor_y):
				if gen.block_at(x, y, z) != BlockTable.COBBLE:
					foundation_ok = false
				dipped = true
		_check("a house's cobble foundation fills the dip under it",
			dipped and foundation_ok, "dipped %s" % str(dipped))
		var floor_column := house.footprint()[0]
		for column in house.footprint():
			if house.has_footing(column.x, column.y):
				floor_column = column
				break
		_check("a house's floor block is at floor level",
			gen.block_at(x0 + floor_column.x, floor_y, z0 + floor_column.y) == BlockTable.COBBLE)
		# The roof eave overhangs past the walls with nothing under it.
		var eave_ok := false
		for column in house.footprint():
			if house.has_footing(column.x, column.y):
				continue
			var ex := x0 + column.x
			var ez := z0 + column.y
			if gen.block_at(ex, floor_y + 4, ez) == BlockTable.PLANKS:
				eave_ok = true
				break
		_check("a house's roof overhangs with no foundation under the eave", eave_ok)
		# No tree roots inside any house footprint.
		var tree_free := true
		for column in house.footprint():
			var x := x0 + column.x
			var z := z0 + column.y
			var tree_cell := Vector2i(floori(float(x) / WorldGen.TREE_CELL),
				floori(float(z) / WorldGen.TREE_CELL))
			var tree := gen.tree_in_cell(tree_cell)
			if not tree.is_empty() and int(tree["x"]) == x and int(tree["z"]) == z:
				tree_free = false
		_check("no tree trunk roots in a house footprint", tree_free)

		# Generated chunks around the village match the one-block lookup everywhere.
		var data := WorldData.new(7)
		var chunk_pos := WorldData.chunk_position_of(x0, z0)
		var chunk := data.chunk_at(chunk_pos)
		var matches := true
		var origin_x := chunk_pos.x * Section.SIZE
		var origin_z := chunk_pos.y * Section.SIZE
		for z in Section.SIZE:
			for x in Section.SIZE:
				for y in range(Chunk.MIN_Y, Chunk.MAX_Y + 1):
					if chunk.get_block(x, y, z) != gen.block_at(origin_x + x, y, origin_z + z):
						matches = false
						break
				if not matches:
					break
			if not matches:
				break
		_check("a generated village chunk matches the one-block lookup", matches)

	_check("a well was found for checks", not first_well.is_empty())
	if not first_well.is_empty():
		var well: Structure = first_well["structure"]
		var wx: int = first_well["x0"]
		var wz: int = first_well["z0"]
		var wy: int = first_well["floor_y"]
		_check("a village well holds water", gen.block_at(wx + 1, wy + 1, wz + 1) == BlockTable.WATER)

	# Deterministic from the seed alone.
	_check("the same seed builds the same villages",
		_village_signature(gen) == _village_signature(other))

	_finish()


func _overlaps(a: Dictionary, b: Dictionary) -> bool:
	var sa: Structure = a["structure"]
	var sb: Structure = b["structure"]
	var ax0: int = a["x0"]
	var az0: int = a["z0"]
	var bx0: int = b["x0"]
	var bz0: int = b["z0"]
	return ax0 < bx0 + sb.size.x and bx0 < ax0 + sa.size.x \
		and az0 < bz0 + sb.size.z and bz0 < az0 + sa.size.z


func _village_signature(gen: WorldGen) -> String:
	var parts: Array[String] = []
	for cz in range(-2, 3):
		for cx in range(-2, 3):
			var cell := Vector2i(cx, cz)
			var placements := gen.placements_in_cell(cell)
			if placements.is_empty():
				continue
			var cell_parts: Array[String] = []
			for placement in placements:
				var structure: Structure = placement["structure"]
				cell_parts.append("%s@%d,%d,%d" % [structure.id, placement["x0"],
					placement["z0"], placement["floor_y"]])
			var lane := gen.path_cells_in_cell(cell)
			parts.append("cell %d,%d: %s | path %d" % [cx, cz, ",".join(cell_parts), lane.size()])
	return "\n".join(parts)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])


func _finish() -> void:
	print("village_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

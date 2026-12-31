class_name StructurePlacer
extends RefCounted

## S8: the deterministic cell-grid structure placer (D111). A subclass decides what a cell holds
## (ruins, villages) by implementing `_compute_placements` and optionally
## `_compute_path_cells`; this base answers block lookups and stamps chunks the same way, so a
## position's blocks depend only on the seed, its cell and the terrain, and chunk seams always
## match.
##
## A placement is `{structure, x0, z0, floor_y, foundation}`: the rotated template's min corner at
## world x0/z0, its local y 0 sitting at world floor_y (the highest ground under its footprint),
## and `foundation` (a block id, or -1 for none) filling below the floor where the ground dips.
## Every placement stays at least one block inside its own cell. A path cell is a ground cover:
## its top terrain block becomes `BlockTable.PATH`.

var seed: int
var cell_size: int
var salt: int
var terrain: TerrainGen

var _placement_cache: Dictionary = {}
var _path_cache: Dictionary = {}


func _init(terrain_gen: TerrainGen, world_seed: int, world_cell_size: int, cell_salt: int) -> void:
	terrain = terrain_gen
	seed = world_seed
	cell_size = world_cell_size
	salt = cell_salt


## The cell holding world x, z.
func cell_of(x: int, z: int) -> Vector2i:
	return Vector2i(floori(float(x) / cell_size), floori(float(z) / cell_size))


## The placements in a cell, cached. Deterministic from the seed and the cell alone.
func placements(cell: Vector2i) -> Array[Dictionary]:
	if not _placement_cache.has(cell):
		_placement_cache[cell] = _compute_placements(cell)
	return _placement_cache[cell]


## The ground-cover path cells in a cell, cached.
func path_cells(cell: Vector2i) -> Array[Vector2i]:
	if not _path_cache.has(cell):
		_path_cache[cell] = _compute_path_cells(cell)
	return _path_cache[cell]


## A placement dict whose floor level is the highest ground under the template's footprint.
func make_placement(structure: Structure, x0: int, z0: int, foundation: int) -> Dictionary:
	var floor_y: int = terrain.height_at(x0, z0)
	for column in structure.footprint():
		var height := terrain.height_at(x0 + column.x, z0 + column.y)
		if height > floor_y:
			floor_y = height
	return {"structure": structure, "x0": x0, "z0": z0, "floor_y": floor_y,
		"foundation": foundation}


## Whether a placement keeps one block margin inside its own cell on every side.
func fits_in_cell(cell: Vector2i, x0: int, z0: int, structure: Structure) -> bool:
	var min_x := cell.x * cell_size + 1
	var min_z := cell.y * cell_size + 1
	var max_x := (cell.x + 1) * cell_size - 2
	var max_z := (cell.y + 1) * cell_size - 2
	return x0 >= min_x and z0 >= min_z \
		and x0 + structure.size.x - 1 <= max_x and z0 + structure.size.z - 1 <= max_z


## The block a structure or path governs at world x, y, z, or `Structure.LEAVE` when the terrain
## shows through.
func block_at(x: int, y: int, z: int) -> int:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return Structure.LEAVE
	var cell := cell_of(x, z)
	for placement in placements(cell):
		var id := _placement_block_at(placement, x, y, z)
		if id != Structure.LEAVE:
			return id
	if _is_path_cell(cell, x, z) and y == terrain.height_at(x, z):
		return BlockTable.PATH
	return Structure.LEAVE


## Whether a structure footprint or a path cell covers world x, z (so no tree grows there).
func footprint_occupied(x: int, z: int) -> bool:
	var cell := cell_of(x, z)
	for placement in placements(cell):
		var structure: Structure = placement["structure"]
		var lx := x - int(placement["x0"])
		var lz := z - int(placement["z0"])
		if structure.covers_column(lx, lz):
			return true
	return _is_path_cell(cell, x, z)


## Stamp every placement and path cell of the cells overlapping this chunk into it.
func stamp_chunk(chunk: Chunk, chunk_position: Vector2i) -> void:
	var origin_x := chunk_position.x * Section.SIZE
	var origin_z := chunk_position.y * Section.SIZE
	# Paths first, so a building always wins over a lane beside it.
	var first_cell := cell_of(origin_x, origin_z)
	var last_cell := cell_of(origin_x + Section.SIZE - 1, origin_z + Section.SIZE - 1)
	for cz in range(first_cell.y, last_cell.y + 1):
		for cx in range(first_cell.x, last_cell.x + 1):
			var cell := Vector2i(cx, cz)
			for p in path_cells(cell):
				if p.x < origin_x or p.x >= origin_x + Section.SIZE \
						or p.y < origin_z or p.y >= origin_z + Section.SIZE:
					continue
				_set_generated(chunk, p.x - origin_x, terrain.height_at(p.x, p.y),
					p.y - origin_z, BlockTable.PATH)
			for placement in placements(cell):
				_stamp_placement(chunk, origin_x, origin_z, placement)


## What a cell holds. The base places nothing.
func _compute_placements(_cell: Vector2i) -> Array[Dictionary]:
	return []


## What ground-cover path cells a cell holds. The base has none.
func _compute_path_cells(_cell: Vector2i) -> Array[Vector2i]:
	return []


func _is_path_cell(cell: Vector2i, x: int, z: int) -> bool:
	for p in path_cells(cell):
		if p.x == x and p.y == z:
			return true
	return false


func _placement_block_at(placement: Dictionary, x: int, y: int, z: int) -> int:
	var structure: Structure = placement["structure"]
	var lx := x - int(placement["x0"])
	var lz := z - int(placement["z0"])
	if lx < 0 or lz < 0 or lx >= structure.size.x or lz >= structure.size.z:
		return Structure.LEAVE
	if not structure.covers_column(lx, lz):
		return Structure.LEAVE
	var floor_y: int = placement["floor_y"]
	var ly := y - floor_y
	if ly < 0:
		var foundation: int = placement["foundation"]
		if foundation >= 0 and structure.has_footing(lx, lz) and y > terrain.height_at(x, z):
			return foundation
		return Structure.LEAVE
	if ly >= structure.size.y:
		return Structure.LEAVE
	return structure.block_at(Vector3i(lx, ly, lz))


func _stamp_placement(chunk: Chunk, origin_x: int, origin_z: int, placement: Dictionary) -> void:
	var structure: Structure = placement["structure"]
	var x0: int = placement["x0"]
	var z0: int = placement["z0"]
	var floor_y: int = placement["floor_y"]
	var foundation: int = placement["foundation"]
	var start_x := maxi(x0, origin_x)
	var end_x := mini(x0 + structure.size.x - 1, origin_x + Section.SIZE - 1)
	var start_z := maxi(z0, origin_z)
	var end_z := mini(z0 + structure.size.z - 1, origin_z + Section.SIZE - 1)
	for world_z in range(start_z, end_z + 1):
		for world_x in range(start_x, end_x + 1):
			var lx := world_x - x0
			var lz := world_z - z0
			if not structure.covers_column(lx, lz):
				continue
			var surface := terrain.height_at(world_x, world_z)
			if foundation >= 0 and structure.has_footing(lx, lz):
				for y in range(surface + 1, floor_y):
					if y >= Chunk.MIN_Y and y <= Chunk.MAX_Y:
						_set_generated(chunk, world_x - origin_x, y, world_z - origin_z, foundation)
			for ly in structure.size.y:
				var id := structure.block_at(Vector3i(lx, ly, lz))
				if id == Structure.LEAVE:
					continue
				var y := floor_y + ly
				if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
					continue
				_set_generated(chunk, world_x - origin_x, y, world_z - origin_z, id)


func _set_generated(chunk: Chunk, x: int, y: int, z: int, id: int) -> void:
	var section := chunk.sections[Chunk.section_for_y(y)]
	var offset := Section.index(x, Chunk.local_y(y), z)
	var existing := section.blocks[offset]
	if existing == id:
		return
	if existing == BlockTable.AIR and id != BlockTable.AIR:
		section.set_count(section.count() + 1)
	elif existing != BlockTable.AIR and id == BlockTable.AIR:
		section.set_count(section.count() - 1)
	section.blocks[offset] = id

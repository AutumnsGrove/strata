class_name VillagePlacer
extends StructurePlacer

## S8: overworld villages (D111). A 64×64 grid of cells each hash-rolls for a small village: a
## path lane of `PATH` blocks, two or three cobble-and-plank houses facing the lane, and a well.
## Only dry grass builds; each building checks its own footprint is dry and gentle enough to level
## with a cobble foundation, and a village needs at least two houses to stand. The layout is
## authored along an x lane and rolled a quarter turn for z lanes, so every placement stays one
## block inside its own cell and chunk seams always match.

const CELL := 64
const CHANCE := 0.45
const LANE_LENGTH := 26
const LANE_START_MIN := 14
const LANE_START_SPAN := 8
const LANE_Z_CENTER := CELL / 2
const LANE_Z_SPAN := 30
const HOUSE_MIN := 2
const HOUSE_MAX := 3
const LONG_HOUSE_CHANCE := 0.35
const MAX_SITE_RELIEF := 4
const FOUNDATION := BlockTable.COBBLE
## Salts keep each hash roll independent within one cell.
const SALT_CHANCE := 101
const SALT_AXIS := 102
const SALT_LANE_START := 103
const SALT_LANE_Z := 104
const SALT_HOUSE_COUNT := 105
const SALT_HOUSE_SIZE := 110
const SALT_HOUSE_SIDE := 120

var _village_cache: Dictionary = {}


func _init(terrain_gen: TerrainGen, world_seed: int) -> void:
	super(terrain_gen, world_seed, CELL, 2)


func _compute_placements(cell: Vector2i) -> Array[Dictionary]:
	var village := _village(cell)
	var result: Array[Dictionary] = village["placements"]
	return result


func _compute_path_cells(cell: Vector2i) -> Array[Vector2i]:
	var village := _village(cell)
	var result: Array[Vector2i] = village["path"]
	return result


func _village(cell: Vector2i) -> Dictionary:
	if _village_cache.has(cell):
		return _village_cache[cell]
	var built := _build_village(cell)
	_village_cache[cell] = built
	return built


func _build_village(cell: Vector2i) -> Dictionary:
	var no_placements: Array[Dictionary] = []
	var no_path: Array[Vector2i] = []
	var empty := {"placements": no_placements, "path": no_path}
	if TerrainGen.hash01(seed, cell.x, cell.y, SALT_CHANCE) >= CHANCE:
		return empty
	var axis := TerrainGen.hash_int(seed, cell.x, cell.y, SALT_AXIS) % 2
	var lane_start := LANE_START_MIN \
		+ TerrainGen.hash_int(seed, cell.x, cell.y, SALT_LANE_START) % LANE_START_SPAN
	var lane_z := LANE_Z_CENTER \
		+ TerrainGen.hash_int(seed, cell.x, cell.y, SALT_LANE_Z) % LANE_Z_SPAN - LANE_Z_SPAN / 2
	var parts: Array[Dictionary] = []
	var cursor := lane_start
	var house_count := HOUSE_MIN \
		+ TerrainGen.hash_int(seed, cell.x, cell.y, SALT_HOUSE_COUNT) % (HOUSE_MAX - HOUSE_MIN + 1)
	for index in house_count:
		var template_id := StructureTable.HOUSE_LONG \
			if TerrainGen.hash01(seed, cell.x, cell.y, SALT_HOUSE_SIZE + index) < LONG_HOUSE_CHANCE \
			else StructureTable.HOUSE_SMALL
		var base := StructureTable.template(template_id)
		if cursor + base.size.x - 1 >= lane_start + LANE_LENGTH:
			break
		var south := TerrainGen.hash01(seed, cell.x, cell.y, SALT_HOUSE_SIDE + index) < 0.5
		var rotation := 0 if south else 2
		var z0 := lane_z + 1 if south else lane_z - base.size.z
		parts.append({"template_id": template_id, "rotation": rotation,
			"x0": cursor, "z0": z0})
		cursor += base.size.x + 2
	# The well sits just past the far end of the lane, centred on it.
	var well := StructureTable.template(StructureTable.WELL)
	parts.append({"template_id": StructureTable.WELL, "rotation": 0,
		"x0": lane_start + LANE_LENGTH + 1, "z0": lane_z})

	var placements: Array[Dictionary] = []
	var houses := 0
	for part in parts:
		var template_id: String = part["template_id"]
		var base_rotation: int = part["rotation"]
		var base := StructureTable.template(template_id)
		var canonical := base.rotated(base_rotation)
		var local_x0: int = part["x0"]
		var local_z0: int = part["z0"]
		var rotation := base_rotation
		if axis == 1:
			# Turn the whole layout a quarter clockwise about the cell so the lane runs along z.
			local_x0 = CELL - local_z0 - canonical.size.z
			local_z0 = int(part["x0"])
			rotation = (base_rotation + 1) % 4
		var structure := base.rotated(rotation)
		var x0 := cell.x * CELL + local_x0
		var z0 := cell.y * CELL + local_z0
		if not fits_in_cell(cell, x0, z0, structure):
			continue
		if not _site_ok(structure, x0, z0):
			continue
		placements.append(make_placement(structure, x0, z0, FOUNDATION))
		if template_id == StructureTable.HOUSE_SMALL or template_id == StructureTable.HOUSE_LONG:
			houses += 1
	if houses < HOUSE_MIN:
		return empty

	var path: Array[Vector2i] = []
	for index in LANE_LENGTH:
		var lx := lane_start + index
		var lz := lane_z
		if axis == 1:
			lx = CELL - 1 - lane_z
			lz = lane_start + index
		var world_x := cell.x * CELL + lx
		var world_z := cell.y * CELL + lz
		if terrain.surface_block(world_x, world_z) != BlockTable.GRASS:
			continue
		var covered := false
		for placement in placements:
			var structure: Structure = placement["structure"]
			if structure.covers_column(world_x - int(placement["x0"]),
					world_z - int(placement["z0"])):
				covered = true
				break
		if not covered:
			path.append(Vector2i(world_x, world_z))
	return {"placements": placements, "path": path}


## A building only stands on dry grass, and only where the ground spread across its footprint is
## gentle enough for its foundation to level.
func _site_ok(structure: Structure, x0: int, z0: int) -> bool:
	var low := 1 << 30
	var high := -(1 << 30)
	for column in structure.footprint():
		var x := x0 + column.x
		var z := z0 + column.y
		if terrain.surface_block(x, z) != BlockTable.GRASS:
			return false
		var height := terrain.height_at(x, z)
		if height < low:
			low = height
		if height > high:
			high = height
	return high - low <= MAX_SITE_RELIEF

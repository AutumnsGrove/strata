class_name VillagePlacer
extends StructurePlacer

## S8: overworld villages (D111, D112). A 96×96 grid of cells each hash-rolls for a dense little
## village: two 46-block, 2-wide path lanes crossing in a plus, a 5×5 path plaza with an open well on the
## north arm, and up to four quadrants of gabled houses facing the lanes (one larger house or two
## small ones per quadrant). Only dry grass builds; each building checks its own footprint is dry
## and gentle enough to level with a cobble foundation, and a village needs at least three houses
## to stand. The layout is authored along an x lane and rolled a quarter turn for z lanes, so every
## placement stays one block inside its own cell and chunk seams always match.

const CELL := 96
const CHANCE := 0.45
const LANE_LENGTH := 46
const LANE_START_MIN := 24
const LANE_START_SPAN := 5
const LANE_Z_CENTER := 48
const LANE_Z_SPAN := 20
const CROSS_HALF := 12
const LANE_WIDTH := 2
const PLAZA_RADIUS := 2
const HOUSE_MIN := 3
const QUADRANT_SKIP_CHANCE := 0.15
const TWO_HOUSE_CHANCE := 0.45
const LONG_HOUSE_CHANCE := 0.4
const MAX_SITE_RELIEF := 5
const MAX_WELL_RELIEF := 2
const FOUNDATION := BlockTable.COBBLE
## Salts keep each hash roll independent within one cell.
const SALT_CHANCE := 201
const SALT_AXIS := 202
const SALT_LANE_START := 203
const SALT_LANE_Z := 204
const SALT_SKIP := 210
const SALT_COUNT := 220
const SALT_LONG := 230
const SALT_POS := 240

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
	var lane_end := lane_start + LANE_LENGTH - 1
	var lane_z := LANE_Z_CENTER \
		+ TerrainGen.hash_int(seed, cell.x, cell.y, SALT_LANE_Z) % LANE_Z_SPAN - LANE_Z_SPAN / 2
	var cross_x := lane_start + LANE_LENGTH / 2 - 1
	var well_center := Vector2i(cross_x, lane_z - CROSS_HALF + 2)

	# Paths: the plus of two 2-wide lanes and a small plaza around the well.
	var path_local := {}
	for x in range(lane_start, lane_end + 1):
		for wz in range(lane_z, lane_z + LANE_WIDTH):
			path_local[Vector2i(x, wz)] = true
	for z in range(lane_z - CROSS_HALF, lane_z + CROSS_HALF + 1):
		for wx in range(cross_x, cross_x + LANE_WIDTH):
			path_local[Vector2i(wx, z)] = true
	for dz in range(-PLAZA_RADIUS, PLAZA_RADIUS + 1):
		for dx in range(-PLAZA_RADIUS, PLAZA_RADIUS + 1):
			path_local[well_center + Vector2i(dx, dz)] = true

	var parts: Array[Dictionary] = []
	parts.append({"template_id": StructureTable.WELL, "rotation": 0,
		"x0": well_center.x - 1, "z0": well_center.y - 1})

	# Four quadrants around the crossroads: south-west, south-east, north-west, north-east.
	var west_min := lane_start
	var west_max := cross_x - 1
	var east_min := cross_x + LANE_WIDTH
	var east_max := lane_end
	var quadrants := [
		{"south": true, "x_min": west_min, "x_max": west_max},
		{"south": true, "x_min": east_min, "x_max": east_max},
		{"south": false, "x_min": west_min, "x_max": west_max},
		{"south": false, "x_min": east_min, "x_max": east_max},
	]
	for index in quadrants.size():
		var quadrant: Dictionary = quadrants[index]
		if TerrainGen.hash01(seed, cell.x, cell.y, SALT_SKIP + index) < QUADRANT_SKIP_CHANCE:
			continue
		var x_min: int = quadrant["x_min"]
		var x_max: int = quadrant["x_max"]
		var south: bool = quadrant["south"]
		var rotation := 0 if south else 2
		var z0 := lane_z + 1 if south else lane_z - 6
		var span := x_max - x_min + 1
		var two := TerrainGen.hash01(seed, cell.x, cell.y, SALT_COUNT + index) < TWO_HOUSE_CHANCE
		if two:
			# Two small houses side by side: 9 + 2 gap + 9 = 20 blocks in a 22-wide quadrant.
			var small := StructureTable.template(StructureTable.HOUSE_SMALL)
			var start := x_min + TerrainGen.hash_int(seed, cell.x, cell.y, SALT_POS + index) \
				% maxi(1, span - small.size.x * 2 - 1)
			parts.append({"template_id": StructureTable.HOUSE_SMALL, "rotation": rotation,
				"x0": start, "z0": z0})
			parts.append({"template_id": StructureTable.HOUSE_SMALL, "rotation": rotation,
				"x0": start + small.size.x + 2, "z0": z0})
		else:
			var template_id := StructureTable.HOUSE_LONG \
				if TerrainGen.hash01(seed, cell.x, cell.y, SALT_LONG + index) < LONG_HOUSE_CHANCE \
				else StructureTable.HOUSE_SMALL
			var house := StructureTable.template(template_id)
			var x0 := x_min + TerrainGen.hash_int(seed, cell.x, cell.y, SALT_POS + index) \
				% maxi(1, span - house.size.x + 1)
			parts.append({"template_id": template_id, "rotation": rotation,
				"x0": x0, "z0": z0})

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
		var relief := MAX_WELL_RELIEF if template_id == StructureTable.WELL else MAX_SITE_RELIEF
		if not _site_ok(structure, x0, z0, relief):
			continue
		placements.append(make_placement(structure, x0, z0, FOUNDATION))
		if template_id != StructureTable.WELL:
			houses += 1
	if houses < HOUSE_MIN:
		return empty

	# Path cells: only dry grass, and never under a building's footing (an eave overhang is fine).
	var path: Array[Vector2i] = []
	for key in path_local:
		var point: Vector2i = key
		var lx := point.x
		var lz := point.y
		if axis == 1:
			lx = CELL - 1 - point.y
			lz = point.x
		var world_x := cell.x * CELL + lx
		var world_z := cell.y * CELL + lz
		if terrain.surface_block(world_x, world_z) != BlockTable.GRASS:
			continue
		var covered := false
		for placement in placements:
			var structure: Structure = placement["structure"]
			if structure.has_footing(world_x - int(placement["x0"]),
					world_z - int(placement["z0"])):
				covered = true
				break
		if not covered:
			path.append(Vector2i(world_x, world_z))
	path.sort()
	return {"placements": placements, "path": path}


## A building only stands on dry grass, and only where the ground spread across its footprint is
## gentle enough (within `relief`) for its foundation to level.
func _site_ok(structure: Structure, x0: int, z0: int, relief: int) -> bool:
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
	return high - low <= relief

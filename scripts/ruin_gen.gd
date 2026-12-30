class_name RuinGen
extends TerrainGen

## S7: the dark dimension's generator (D26, D107). Pure data like `WorldGen` — the same seed makes
## the same ruined plain, and `block_at` answers for any position so chunk seams always match.
##
## The plain rolls gently around base height 48 with stone ground and dark-brick paving patches.
## A 24×24 grid of cells each hash-roll for a broken ruin kept entirely inside its own cell, so a
## position's blocks depend only on its cell's hash and the terrain. A ruin is a hollow, roofless
## ring of dark-brick walls with metal corners and broken tops, a dark-brick floor levelled to the
## highest ground in its footprint, a machine block inside some of them, and now and then an unlit
## 4×5 dark-brick portal frame standing in the room.

const BASE_HEIGHT := 48.0
const RELIEF_AMPLITUDE := 6.0
const RELIEF_FREQUENCY := 0.014
const GRAIN_AMPLITUDE := 1.5
const GRAIN_FREQUENCY := 0.06
const PAVING_FREQUENCY := 0.045
const PAVING_CUTOFF := 0.12
const RUIN_CELL := 24
const RUIN_CHANCE := 0.55
const RUIN_MIN_SIZE := 6
const RUIN_MAX_SIZE := 13
const RUIN_MIN_HEIGHT := 4
const RUIN_MAX_HEIGHT := 8
const RUIN_WALL_GAP := 0.22
const RUIN_CORNER_GAP := 0.12
const RUIN_WINDOW_CHANCE := 0.45
const MACHINE_CHANCE := 0.55
const MACHINE_STACK_CHANCE := 0.25
const PORTAL_RUIN_CHANCE := 0.16
## The unlit frame a rare ruin carries: 4 wide × 5 tall outer, 2×3 inside (D107).
const FRAME_WIDTH := 4
const FRAME_HEIGHT := 5

var _relief := FastNoiseLite.new()
var _grain := FastNoiseLite.new()
var _paving := FastNoiseLite.new()


func _init(world_seed: int = 0) -> void:
	seed = world_seed
	_relief.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_relief.frequency = RELIEF_FREQUENCY
	_relief.seed = world_seed
	_grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_grain.frequency = GRAIN_FREQUENCY
	_grain.seed = world_seed + 6151
	_paving.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_paving.frequency = PAVING_FREQUENCY
	_paving.seed = world_seed + 3571


## World y of the plain's surface block at world x, z.
func height_at(x: int, z: int) -> int:
	var rise := _relief.get_noise_2d(float(x), float(z))
	var grain := _grain.get_noise_2d(float(x), float(z))
	return roundi(BASE_HEIGHT + RELIEF_AMPLITUDE * rise + GRAIN_AMPLITUDE * grain)


## Whether a column is paved with dark brick rather than bare stone.
func is_paved(x: int, z: int) -> bool:
	return _paving.get_noise_2d(float(x), float(z)) > PAVING_CUTOFF


## The plain's top block: dark brick on a paving patch, stone elsewhere.
func surface_block(x: int, z: int) -> int:
	return BlockTable.DARK_BRICK if is_paved(x, z) else BlockTable.STONE


## The terrain block at world x, y, z, before any ruin: air above the surface, a paving block on
## a patch, stone all the way down to the world floor.
func terrain_block_at(x: int, y: int, z: int) -> int:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return BlockTable.AIR
	var surface := height_at(x, z)
	if y > surface:
		return BlockTable.AIR
	if y == surface:
		return surface_block(x, z)
	return BlockTable.STONE


## The ruin rooted in one 24×24 cell, as a dictionary, or {} when the cell has no ruin. Pure from
## the seed and the cell: {x0, z0, width, depth, height, floor_y, portal}. The footprint stays at
## least one block inside its cell, so no ruin ever crosses a cell boundary.
func ruin_in_cell(cell: Vector2i) -> Dictionary:
	if WorldGen.hash01(seed, cell.x, cell.y, 11) >= RUIN_CHANCE:
		return {}
	var width := RUIN_MIN_SIZE + WorldGen.hash_int(seed, cell.x, cell.y, 12) \
		% (RUIN_MAX_SIZE - RUIN_MIN_SIZE + 1)
	var depth := RUIN_MIN_SIZE + WorldGen.hash_int(seed, cell.x, cell.y, 13) \
		% (RUIN_MAX_SIZE - RUIN_MIN_SIZE + 1)
	var span_x := RUIN_CELL - width - 2
	var span_z := RUIN_CELL - depth - 2
	var x0 := cell.x * RUIN_CELL + 1 + WorldGen.hash_int(seed, cell.x, cell.y, 14) % span_x
	var z0 := cell.y * RUIN_CELL + 1 + WorldGen.hash_int(seed, cell.x, cell.y, 15) % span_z
	var height := RUIN_MIN_HEIGHT + WorldGen.hash_int(seed, cell.x, cell.y, 16) \
		% (RUIN_MAX_HEIGHT - RUIN_MIN_HEIGHT + 1)
	var floor_y := height_at(x0, z0)
	for z in range(z0, z0 + depth):
		for x in range(x0, x0 + width):
			var up := height_at(x, z)
			if up > floor_y:
				floor_y = up
	var portal := WorldGen.hash01(seed, cell.x, cell.y, 17) < PORTAL_RUIN_CHANCE
	return {"x0": x0, "z0": z0, "width": width, "depth": depth, "height": height,
		"floor_y": floor_y, "portal": portal}


## The block a ruin puts at world x, y, z, or -1 when no ruin governs that position (so the
## terrain shows through).
func ruin_block_at(x: int, y: int, z: int) -> int:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return -1
	var cell := Vector2i(floori(float(x) / RUIN_CELL), floori(float(z) / RUIN_CELL))
	var ruin := ruin_in_cell(cell)
	if ruin.is_empty():
		return -1
	var x0: int = ruin["x0"]
	var z0: int = ruin["z0"]
	var width: int = ruin["width"]
	var depth: int = ruin["depth"]
	var height: int = ruin["height"]
	var floor_y: int = ruin["floor_y"]
	var lx := x - x0
	var lz := z - z0
	if lx < 0 or lx >= width or lz < 0 or lz >= depth:
		return -1
	var surface := height_at(x, z)
	var on_wall := lx == 0 or lx == width - 1 or lz == 0 or lz == depth - 1
	if on_wall:
		var top := floor_y + height - WorldGen.hash_int(seed, x, z, 22) % 3
		if y > top or y <= surface:
			return -1
		var corner := (lx == 0 or lx == width - 1) and (lz == 0 or lz == depth - 1)
		var gap := 0.0
		if corner:
			gap = WorldGen.hash01(seed, x, z, 20) < RUIN_CORNER_GAP and y > surface + 1
		else:
			gap = WorldGen.hash01(seed, x, z, 21) < RUIN_WALL_GAP
			if not gap and y == floor_y + 2 and WorldGen.hash01(seed, x, z, 23) < RUIN_WINDOW_CHANCE:
				gap = true
		if gap:
			return BlockTable.AIR
		if corner or y == top or y == floor_y or (y != surface + 1 and y % 4 == 0):
			return BlockTable.DARK_METAL
		return BlockTable.DARK_BRICK
	# Inside the ring: a flat floor filled up to floor_y, air above it, then machine and frame.
	if y <= floor_y:
		if y <= surface:
			return -1
		return BlockTable.DARK_BRICK
	var frame := _frame_block_at(ruin, x, y, z)
	if frame >= 0:
		return frame
	var machine := _machine_at(ruin, cell)
	if not machine.is_empty():
		if x == int(machine["x"]) and z == int(machine["z"]):
			var tall := bool(machine["tall"])
			if y == floor_y + 1 or (tall and y == floor_y + 2):
				return BlockTable.MACHINE
	return BlockTable.AIR


## The block at any world position: a ruin's block where one governs, the terrain otherwise.
func block_at(x: int, y: int, z: int) -> int:
	var ruin_block := ruin_block_at(x, y, z)
	if ruin_block >= 0:
		return ruin_block
	return terrain_block_at(x, y, z)


## The unlit 4×5 portal frame a portal ruin carries, or -1 when this cell is not part of it.
func _frame_block_at(ruin: Dictionary, x: int, y: int, z: int) -> int:
	if not bool(ruin["portal"]):
		return -1
	var x0: int = ruin["x0"]
	var z0: int = ruin["z0"]
	var depth: int = ruin["depth"]
	var floor_y: int = ruin["floor_y"]
	var plane_z := z0 + depth / 2
	if z != plane_z:
		return -1
	var lx := x - x0
	var row := y - (floor_y + 1)
	if lx < 1 or lx >= 1 + FRAME_WIDTH or row < 0 or row >= FRAME_HEIGHT:
		return -1
	var edge := lx == 1 or lx == 1 + FRAME_WIDTH - 1 or row == 0 or row == FRAME_HEIGHT - 1
	var corner := (lx == 1 or lx == 1 + FRAME_WIDTH - 1) \
		and (row == 0 or row == FRAME_HEIGHT - 1)
	if edge:
		return BlockTable.DARK_METAL if corner or row == 0 else BlockTable.DARK_BRICK
	return BlockTable.AIR


## The machine a ruin holds, as {x, z, tall}, or {} when it holds none.
func _machine_at(ruin: Dictionary, cell: Vector2i) -> Dictionary:
	if WorldGen.hash01(seed, cell.x, cell.y, 24) >= MACHINE_CHANCE:
		return {}
	var x0: int = ruin["x0"]
	var z0: int = ruin["z0"]
	var width: int = ruin["width"]
	var depth: int = ruin["depth"]
	var lx := 1 + WorldGen.hash_int(seed, cell.x, cell.y, 25) % (width - 2)
	var lz := 1 + WorldGen.hash_int(seed, cell.x, cell.y, 26) % (depth - 2)
	var tall := WorldGen.hash01(seed, cell.x, cell.y, 27) < MACHINE_STACK_CHANCE
	return {"x": x0 + lx, "z": z0 + lz, "tall": tall}


## Generate one chunk column from the seed alone, writing straight into the section arrays and
## setting their counts afterwards like `WorldGen.generate_chunk`.
func generate_chunk(chunk_position: Vector2i) -> Chunk:
	var chunk := Chunk.new(chunk_position)
	var origin_x := chunk_position.x * Section.SIZE
	var origin_z := chunk_position.y * Section.SIZE
	var counts := PackedInt32Array()
	counts.resize(Chunk.SECTIONS)
	for z in Section.SIZE:
		for x in Section.SIZE:
			var world_x := origin_x + x
			var world_z := origin_z + z
			var surface := height_at(world_x, world_z)
			var top := surface_block(world_x, world_z)
			var section_index := 0
			var section := chunk.sections[0]
			var offset := z * Section.SIZE + x
			for y in range(Chunk.MIN_Y, surface + 1):
				var id := top if y == surface else BlockTable.STONE
				section.blocks[offset] = id
				counts[section_index] += 1
				offset += 256
				if offset >= Section.VOLUME:
					section_index += 1
					if section_index >= Chunk.SECTIONS:
						break
					section = chunk.sections[section_index]
					offset = z * Section.SIZE + x
	for index in Chunk.SECTIONS:
		if counts[index] > 0:
			chunk.sections[index].set_count(counts[index])
	# Stamp the ruins of every cell overlapping this chunk (a ruin never leaves its own cell).
	var first_cell := Vector2i(floori(float(origin_x) / RUIN_CELL), floori(float(origin_z) / RUIN_CELL))
	var last_cell := Vector2i(floori(float(origin_x + Section.SIZE - 1) / RUIN_CELL),
		floori(float(origin_z + Section.SIZE - 1) / RUIN_CELL))
	for cell_z in range(first_cell.y, last_cell.y + 1):
		for cell_x in range(first_cell.x, last_cell.x + 1):
			var ruin := ruin_in_cell(Vector2i(cell_x, cell_z))
			if ruin.is_empty():
				continue
			var x0: int = ruin["x0"]
			var z0: int = ruin["z0"]
			var width: int = ruin["width"]
			var depth: int = ruin["depth"]
			var height: int = ruin["height"]
			var floor_y: int = ruin["floor_y"]
			var start_x := maxi(x0, origin_x)
			var end_x := mini(x0 + width - 1, origin_x + Section.SIZE - 1)
			var start_z := maxi(z0, origin_z)
			var end_z := mini(z0 + depth - 1, origin_z + Section.SIZE - 1)
			var top_y := mini(floor_y + maxi(height, FRAME_HEIGHT) + 1, Chunk.MAX_Y)
			for world_z in range(start_z, end_z + 1):
				for world_x in range(start_x, end_x + 1):
					var surface := height_at(world_x, world_z)
					for y in range(surface + 1, top_y + 1):
						var id := ruin_block_at(world_x, y, world_z)
						if id < 0:
							continue
						_set_generated(chunk, world_x - origin_x, y, world_z - origin_z, id)
	return chunk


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

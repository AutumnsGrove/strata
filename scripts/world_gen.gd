class_name WorldGen
extends TerrainGen

## S3: the seeded terrain generator (D6, D11, D66). Pure data — no node, no tree, no wall clock —
## so a fixed seed is a contained test world and the same seed always produces the same blocks.
##
## The shape is D18's default without caves yet: rolling hills around sea level 64, lakes where
## the hills dip below sea level, sand on the shore and lake bed, grass elsewhere, and scattered
## simple trees on dry grass. A tree is rooted by its own column's hash in a 5×5 cell, so it can
## be stamped from whichever chunk is being generated and never depends on generation order.

const SEA_LEVEL := 64
const BASE_HEIGHT := 68.0
const HILL_AMPLITUDE := 26.0
const HILL_FREQUENCY := 0.008
const DETAIL_AMPLITUDE := 3.0
const DETAIL_FREQUENCY := 0.031
const DIRT_DEPTH := 3
const SAND_DEPTH := 3
const SHORE_HEIGHT := SEA_LEVEL + 1
const TREE_CELL := 5
const TREE_CHANCE := 0.18
const TRUNK_MIN := 4
const TRUNK_MAX := 6
const LEAF_REACH := 2

var _hills := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _structures: StructurePlacer


func _init(world_seed: int = 0) -> void:
	seed = world_seed
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = HILL_FREQUENCY
	_hills.seed = world_seed
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail.frequency = DETAIL_FREQUENCY
	_detail.seed = world_seed + 7919
	_structures = VillagePlacer.new(self, world_seed)


## World y of the top terrain block (before water) at world x, z.
func height_at(x: int, z: int) -> int:
	var rise := _hills.get_noise_2d(float(x), float(z))
	var grain := _detail.get_noise_2d(float(x), float(z))
	return roundi(BASE_HEIGHT + HILL_AMPLITUDE * rise + DETAIL_AMPLITUDE * grain)


## Whether a column is under water (its terrain dips below sea level).
func is_lake(x: int, z: int) -> bool:
	return height_at(x, z) < SEA_LEVEL


## The top solid block of a column: sand on the shore and lake bed, grass elsewhere.
func surface_block(x: int, z: int) -> int:
	return BlockTable.SAND if height_at(x, z) <= SHORE_HEIGHT else BlockTable.GRASS


## The terrain block at world x, y, z, ignoring trees (air above the surface and water).
func terrain_block_at(x: int, y: int, z: int) -> int:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return BlockTable.AIR
	var surface := height_at(x, z)
	if y > surface:
		return BlockTable.WATER if y <= SEA_LEVEL else BlockTable.AIR
	var top := surface_block(x, z)
	var depth := surface - y
	if depth == 0:
		return top
	if top == BlockTable.SAND:
		if depth <= SAND_DEPTH:
			return BlockTable.SAND
	else:
		if depth <= DIRT_DEPTH:
			return BlockTable.DIRT
	return BlockTable.STONE


## The tree rooted in the 5×5 cell containing x, z, as {x, z, base, top}, or {} when the cell has
## no tree. Deterministic from the seed and the cell alone.
func tree_in_cell(cell: Vector2i) -> Dictionary:
	if hash01(seed, cell.x, cell.y, 1) >= TREE_CHANCE:
		return {}
	var ox := hash_int(seed, cell.x, cell.y, 2) % TREE_CELL
	var oz := hash_int(seed, cell.x, cell.y, 3) % TREE_CELL
	var x := cell.x * TREE_CELL + ox
	var z := cell.y * TREE_CELL + oz
	var surface := height_at(x, z)
	if surface <= SHORE_HEIGHT:
		return {}
	if _structures.footprint_occupied(x, z):
		return {}
	var trunk := TRUNK_MIN + hash_int(seed, x, z, 4) % (TRUNK_MAX - TRUNK_MIN + 1)
	return {"x": x, "z": z, "base": surface + 1, "top": surface + trunk}


## The block a tree puts at world x, y, z, or AIR when no tree covers that position. Wood wins over
## a neighbouring tree's leaves, so overlapping canopies never hide a trunk.
func tree_block_at(x: int, y: int, z: int) -> int:
	var cell := Vector2i(floori(float(x) / TREE_CELL), floori(float(z) / TREE_CELL))
	var trees: Array[Dictionary] = []
	for cz in range(cell.y - 1, cell.y + 2):
		for cx in range(cell.x - 1, cell.x + 2):
			var tree := tree_in_cell(Vector2i(cx, cz))
			if not tree.is_empty():
				trees.append(tree)
	for tree in trees:
		var tx: int = tree["x"]
		var tz: int = tree["z"]
		if x == tx and z == tz and y >= int(tree["base"]) and y < int(tree["top"]):
			return BlockTable.WOOD
	for tree in trees:
		var tx: int = tree["x"]
		var tz: int = tree["z"]
		var dx := x - tx
		var dz := z - tz
		if absi(dx) > LEAF_REACH or absi(dz) > LEAF_REACH:
			continue
		var layer := y - int(tree["top"])
		if layer == -2 or layer == -1:
			if absi(dx) == LEAF_REACH and absi(dz) == LEAF_REACH:
				continue
			return BlockTable.LEAVES
		if layer == 0 or layer == 1:
			if absi(dx) > 1 or absi(dz) > 1:
				continue
			if absi(dx) == 1 and absi(dz) == 1:
				continue
			return BlockTable.LEAVES
		if layer == 2 and absi(dx) + absi(dz) <= 1:
			return BlockTable.LEAVES
	return BlockTable.AIR


## The village placements in a cell, each `{structure, x0, z0, floor_y, foundation}`.
func placements_in_cell(cell: Vector2i) -> Array[Dictionary]:
	return _structures.placements(cell)


## The village path cells in a cell.
func path_cells_in_cell(cell: Vector2i) -> Array[Vector2i]:
	return _structures.path_cells(cell)


## The block at any world position: a village structure or path first, then the terrain, then a
## tree's wood or leaves where there is one.
func block_at(x: int, y: int, z: int) -> int:
	var built := _structures.block_at(x, y, z)
	if built != Structure.LEAVE:
		return built
	var terrain := terrain_block_at(x, y, z)
	if terrain != BlockTable.AIR and terrain != BlockTable.WATER:
		return terrain
	var wood := tree_block_at(x, y, z)
	if wood != BlockTable.AIR:
		return wood
	return terrain


## Generate one chunk column from the seed alone. Writes straight into the section byte arrays and
## sets their counts afterwards, so generating a chunk stays a few milliseconds (D69).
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
			var fill_top := surface if surface >= SEA_LEVEL else SEA_LEVEL
			var section_index := 0
			var section := chunk.sections[0]
			var offset := z * Section.SIZE + x
			for y in range(Chunk.MIN_Y, fill_top + 1):
				var id := BlockTable.STONE
				if y > surface:
					id = BlockTable.WATER
				else:
					var depth := surface - y
					if depth == 0:
						id = top
					elif top == BlockTable.SAND:
						if depth <= SAND_DEPTH:
							id = BlockTable.SAND
					elif depth <= DIRT_DEPTH:
						id = BlockTable.DIRT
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
	# Trees rooted in this chunk or within leaf reach of it.
	var first_cell := Vector2i(floori(float(origin_x - LEAF_REACH) / TREE_CELL),
		floori(float(origin_z - LEAF_REACH) / TREE_CELL))
	var last_cell := Vector2i(floori(float(origin_x + Section.SIZE - 1 + LEAF_REACH) / TREE_CELL),
		floori(float(origin_z + Section.SIZE - 1 + LEAF_REACH) / TREE_CELL))
	for cell_z in range(first_cell.y, last_cell.y + 1):
		for cell_x in range(first_cell.x, last_cell.x + 1):
			var tree := tree_in_cell(Vector2i(cell_x, cell_z))
			if tree.is_empty():
				continue
			_stamp_tree(chunk, origin_x, origin_z, tree)
	_structures.stamp_chunk(chunk, chunk_position)
	return chunk


func _stamp_tree(chunk: Chunk, origin_x: int, origin_z: int, tree: Dictionary) -> void:
	var tx: int = tree["x"]
	var tz: int = tree["z"]
	var base: int = tree["base"]
	var top: int = tree["top"]
	var local_x := tx - origin_x
	var local_z := tz - origin_z
	if local_x >= 0 and local_x < Section.SIZE and local_z >= 0 and local_z < Section.SIZE:
		for y in range(base, top):
			_set_generated(chunk, local_x, y, local_z, BlockTable.WOOD, true)
	for layer in range(-2, 3):
		var y := top + layer
		if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
			continue
		for dz in range(-LEAF_REACH, LEAF_REACH + 1):
			for dx in range(-LEAF_REACH, LEAF_REACH + 1):
				var lx := local_x + dx
				var lz := local_z + dz
				if lx < 0 or lx >= Section.SIZE or lz < 0 or lz >= Section.SIZE:
					continue
				if not _leaf_in_layer(layer, dx, dz):
					continue
				_set_generated(chunk, lx, y, lz, BlockTable.LEAVES, false)


func _leaf_in_layer(layer: int, dx: int, dz: int) -> bool:
	if layer == -2 or layer == -1:
		return not (absi(dx) == LEAF_REACH and absi(dz) == LEAF_REACH)
	if layer == 0 or layer == 1:
		if absi(dx) > 1 or absi(dz) > 1:
			return false
		return not (absi(dx) == 1 and absi(dz) == 1)
	if layer == 2:
		return absi(dx) + absi(dz) <= 1
	return false


func _set_generated(chunk: Chunk, x: int, y: int, z: int, id: int, force: bool) -> void:
	var section := chunk.sections[Chunk.section_for_y(y)]
	var offset := Section.index(x, Chunk.local_y(y), z)
	var existing := section.blocks[offset]
	if existing == id:
		return
	if not force and existing != BlockTable.AIR and existing != BlockTable.LEAVES:
		return
	if existing == BlockTable.AIR:
		section.set_count(section.count() + 1)
	elif id == BlockTable.AIR:
		section.set_count(section.count() - 1)
	section.blocks[offset] = id


## A stable unsigned hash of the seed and two coordinates plus a salt.
static func hash_int(world_seed: int, x: int, z: int, salt: int) -> int:
	return TerrainGen.hash_int(world_seed, x, z, salt)


## The same hash scaled into 0..1.
static func hash01(world_seed: int, x: int, z: int, salt: int) -> float:
	return TerrainGen.hash01(world_seed, x, z, salt)

class_name RuinGen
extends TerrainGen

## S7/S8: the dark dimension's generator (D26, D107, D111). Pure data like `WorldGen` — the same
## seed makes the same ruined plain, and `block_at` answers for any position so chunk seams always
## match.
##
## The plain rolls gently around base height 48 with stone ground and dark-brick paving patches.
## A 24×24 grid of cells each hash-roll for one structure template from `StructureTable`, placed
## by `StructurePlacer`: a broken dark-brick room, a room holding a stacked machine, or a rare
## ruin carrying an unlit 4×5 portal frame. Every ruin stays inside its own cell, with a dark-brick
## foundation filled down to the terrain.

const BASE_HEIGHT := 48.0
const RELIEF_AMPLITUDE := 6.0
const RELIEF_FREQUENCY := 0.014
const GRAIN_AMPLITUDE := 1.5
const GRAIN_FREQUENCY := 0.06
const PAVING_FREQUENCY := 0.045
const PAVING_CUTOFF := 0.12
const RUIN_CELL := 24
const RUIN_CHANCE := 0.55
const MACHINE_CHANCE := 0.55
const PORTAL_RUIN_CHANCE := 0.16

var _relief := FastNoiseLite.new()
var _grain := FastNoiseLite.new()
var _paving := FastNoiseLite.new()
var _structures: StructurePlacer


## One cell's ruin: rolls a template, rotation and spot inside the cell, all kept one block inside
## the cell wall so no ruin ever crosses a cell boundary.
class RuinPlacer extends StructurePlacer:
	func _compute_placements(cell: Vector2i) -> Array[Dictionary]:
		if WorldGen.hash01(seed, cell.x, cell.y, 11) >= RuinGen.RUIN_CHANCE:
			return []
		var template_id := StructureTable.RUIN_ROOM
		if WorldGen.hash01(seed, cell.x, cell.y, 17) < RuinGen.PORTAL_RUIN_CHANCE:
			template_id = StructureTable.RUIN_PORTAL
		elif WorldGen.hash01(seed, cell.x, cell.y, 24) < RuinGen.MACHINE_CHANCE:
			template_id = StructureTable.RUIN_MACHINE
		var base := StructureTable.template(template_id)
		var rotation := WorldGen.hash_int(seed, cell.x, cell.y, 18) % 4
		var structure := base.rotated(rotation)
		var span_x := cell_size - structure.size.x - 2
		var span_z := cell_size - structure.size.z - 2
		var x0 := cell.x * cell_size + 1 + WorldGen.hash_int(seed, cell.x, cell.y, 14) % span_x
		var z0 := cell.y * cell_size + 1 + WorldGen.hash_int(seed, cell.x, cell.y, 15) % span_z
		return [make_placement(structure, x0, z0, BlockTable.DARK_BRICK)]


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
	_structures = RuinPlacer.new(self, world_seed, RUIN_CELL, 1)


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


## The ruin placements in a cell, each `{structure, x0, z0, floor_y, foundation}`.
func placements_in_cell(cell: Vector2i) -> Array[Dictionary]:
	return _structures.placements(cell)


## The block at any world position: a ruin's block where one governs, the terrain otherwise.
func block_at(x: int, y: int, z: int) -> int:
	var ruin_block := _structures.block_at(x, y, z)
	if ruin_block != Structure.LEAVE:
		return ruin_block
	return terrain_block_at(x, y, z)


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
	_structures.stamp_chunk(chunk, chunk_position)
	return chunk

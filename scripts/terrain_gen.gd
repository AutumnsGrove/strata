class_name TerrainGen
extends RefCounted

## S7: the shared shape of a dimension's generator (D6, D12, D107). Pure data: the same seed
## always makes the same blocks and `block_at` answers for any world position so chunk seams match.
## `WorldGen` builds the overworld's rolling hills; `RuinGen` builds the dark ruined plain.

var seed: int


## World y of the top solid block at world x, z.
func height_at(_x: int, _z: int) -> int:
	return Chunk.MIN_Y


## The top solid block of a column at world x, z.
func surface_block(_x: int, _z: int) -> int:
	return BlockTable.AIR


## The block at any world position: deterministic from the seed and the coordinates alone.
func block_at(_x: int, _y: int, _z: int) -> int:
	return BlockTable.AIR


## Generate one chunk column from the seed alone.
func generate_chunk(chunk_position: Vector2i) -> Chunk:
	return Chunk.new(chunk_position)


## A stable unsigned hash of the seed and two coordinates plus a salt (D6: deterministic from the
## seed alone, no global RNG).
static func hash_int(world_seed: int, x: int, z: int, salt: int) -> int:
	var h := (world_seed & 0x7fffffff) + 0x9e3779b9
	h = ((h ^ (x * 73856093)) * 19349663) & 0x7fffffff
	h = ((h ^ (z * 83492791)) * 2971215073) & 0x7fffffff
	h = ((h ^ (salt * 49979687)) * 16777619) & 0x7fffffff
	return h


## The same hash scaled into 0..1.
static func hash01(world_seed: int, x: int, z: int, salt: int) -> float:
	return float(hash_int(world_seed, x, z, salt) % 1000003) / 1000003.0

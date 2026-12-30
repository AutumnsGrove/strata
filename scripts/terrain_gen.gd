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

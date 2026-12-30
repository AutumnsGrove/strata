class_name WorldData
extends RefCounted

## S3: the world as pure data over a seed (D6). Chunks are generated on demand from `WorldGen` and
## cached by column position; blocks are addressed by world coordinates, including negative ones.
## Break/place edits live in the cached chunk, so they persist while the chunk stays loaded and are
## lost on unload until S4 saves them.

var seed: int
var gen: WorldGen
var chunks: Dictionary = {}


func _init(world_seed: int = 0) -> void:
	seed = world_seed
	gen = WorldGen.new(world_seed)


## The chunk column containing world x, z.
static func chunk_position_of(x: int, z: int) -> Vector2i:
	return Vector2i(floori(float(x) / Section.SIZE), floori(float(z) / Section.SIZE))


## World x or z inside its chunk column, 0..15.
static func local_x(value: int) -> int:
	return posmod(value, Section.SIZE)


func has_chunk(position: Vector2i) -> bool:
	return chunks.has(position)


## The cached chunk at a column, generating it from the seed the first time it is asked for.
func chunk_at(position: Vector2i) -> Chunk:
	if not chunks.has(position):
		chunks[position] = gen.generate_chunk(position)
	return chunks[position]


func get_block(x: int, y: int, z: int) -> int:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return BlockTable.AIR
	return chunk_at(chunk_position_of(x, z)).get_block(local_x(x), y, local_x(z))


func set_block(x: int, y: int, z: int, id: int) -> bool:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return false
	return chunk_at(chunk_position_of(x, z)).set_block(local_x(x), y, local_x(z), id)


func unload_chunk(position: Vector2i) -> void:
	chunks.erase(position)

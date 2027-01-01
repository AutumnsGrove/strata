class_name WorldData
extends RefCounted

## S3/S7: the world as pure data over a seed and a dimension (D6, D107). Chunks are generated on
## demand from the dimension's generator (the overworld's `WorldGen` or the dark dimension's
## `RuinGen`) and cached by column position; blocks are addressed by world coordinates, including
## negative ones. Break/place edits live in the cached chunk, so they persist while the chunk
## stays loaded and are lost on unload until S4 saves them.

var seed: int
var dimension_id: String = DimensionTable.OVERWORLD
var gen: TerrainGen
var chunks: Dictionary = {}
## Edits against the generated world (D88): chunk column → {section * 4096 + local index: block id}.
## Kept whether or not the chunk is loaded, so a save can write them and an unload does not lose
## them.
var edits: Dictionary = {}


## Emitted whenever a chunk is generated and cached (not when it is served from the cache), so the
## world can wake anything that depends on the chunk's restored edits (D105).
signal chunk_generated(position: Vector2i)


func _init(world_seed: int = 0, dimension: String = DimensionTable.OVERWORLD) -> void:
	seed = world_seed
	dimension_id = dimension if DimensionTable.has(dimension) else DimensionTable.OVERWORLD
	var record := DimensionTable.record(dimension_id)
	var gen_seed := world_seed + int(record.get("seed_salt", 0))
	if str(record.get("generator", "hills")) == "ruins":
		gen = RuinGen.new(gen_seed)
	else:
		gen = WorldGen.new(gen_seed)


## The chunk column containing world x, z.
static func chunk_position_of(x: int, z: int) -> Vector2i:
	return Vector2i(floori(float(x) / Section.SIZE), floori(float(z) / Section.SIZE))


## World x or z inside its chunk column, 0..15.
static func local_x(value: int) -> int:
	return posmod(value, Section.SIZE)


## World z inside its chunk column, 0..15 (the same wrap as x).
static func local_z(value: int) -> int:
	return posmod(value, Section.SIZE)


func has_chunk(position: Vector2i) -> bool:
	return chunks.has(position)


## The cached chunk at a column, generating it from the seed the first time it is asked for and
## replaying any recorded edits for it.
func chunk_at(position: Vector2i) -> Chunk:
	if not chunks.has(position):
		var started := Perf.begin()
		var chunk: Chunk = gen.generate_chunk(position)
		_apply_edits(chunk, position)
		Perf.end(&"gen", started)
		chunks[position] = chunk
		chunk_generated.emit(position)
	return chunks[position]


func get_block(x: int, y: int, z: int) -> int:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return BlockTable.AIR
	return chunk_at(chunk_position_of(x, z)).get_block(local_x(x), y, local_x(z))


## Change a block and record it in the edit list — or forget the edit when the block is put back to
## what the seed generates.
func set_block(x: int, y: int, z: int, id: int) -> bool:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return false
	var position := chunk_position_of(x, z)
	var lx := local_x(x)
	var lz := local_x(z)
	if not chunk_at(position).set_block(lx, y, lz, id):
		return false
	var section_index := Chunk.section_for_y(y)
	var key := section_index * Section.VOLUME + Section.index(lx, Chunk.local_y(y), lz)
	var original: int = gen.block_at(x, y, z)
	if id == original:
		_forget_edit(position, key)
	else:
		_record_edit(position, key, id)
	return true


func unload_chunk(position: Vector2i) -> void:
	chunks.erase(position)


## Replace the edit list (e.g. from a save) and drop cached chunks so they regenerate with it.
func load_edits(new_edits: Dictionary) -> void:
	edits = new_edits.duplicate(true)
	chunks.clear()


## How many blocks differ from the seed right now.
func edited_count() -> int:
	var total := 0
	for chunk_edits: Dictionary in edits.values():
		total += chunk_edits.size()
	return total


func _record_edit(position: Vector2i, key: int, id: int) -> void:
	if not edits.has(position):
		edits[position] = {}
	(edits[position] as Dictionary)[key] = id


func _forget_edit(position: Vector2i, key: int) -> void:
	if not edits.has(position):
		return
	var chunk_edits: Dictionary = edits[position]
	chunk_edits.erase(key)
	if chunk_edits.is_empty():
		edits.erase(position)


## The world position of an edit key in a chunk column (section * 4096 + local index).
static func edit_position(position: Vector2i, key: int) -> Vector3i:
	var local := key % Section.VOLUME
	var section_index := key / Section.VOLUME
	return Vector3i(
		position.x * Section.SIZE + local % Section.SIZE,
		Chunk.MIN_Y + section_index * Section.SIZE + local / (Section.SIZE * Section.SIZE),
		position.y * Section.SIZE + (local / Section.SIZE) % Section.SIZE)


func _apply_edits(chunk: Chunk, position: Vector2i) -> void:
	if not edits.has(position):
		return
	var chunk_edits: Dictionary = edits[position]
	for key: int in chunk_edits:
		var id: int = chunk_edits[key]
		var section_index := key / Section.VOLUME
		var local := key % Section.VOLUME
		var x := local % Section.SIZE
		var z := (local / Section.SIZE) % Section.SIZE
		var y := local / (Section.SIZE * Section.SIZE)
		chunk.sections[section_index].set_block(x, y, z, id)

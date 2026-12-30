extends SceneTree

## S3: the world as data over a seed (D6). Chunks are generated on demand and cached; blocks are
## addressed by world coordinates, including negative ones; break/place edits stick in the cached
## chunk; out-of-range reads are air and out-of-range writes are refused.
##
## Run: godot --headless --path . --script res://tests/world_data_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldData.new(1)
	_check("a new world has no chunks cached yet", world.chunks.is_empty())
	_check("world coordinates map to chunk columns",
		WorldData.chunk_position_of(0, 0) == Vector2i(0, 0)
		and WorldData.chunk_position_of(15, 15) == Vector2i(0, 0)
		and WorldData.chunk_position_of(16, 0) == Vector2i(1, 0)
		and WorldData.chunk_position_of(-1, -1) == Vector2i(-1, -1)
		and WorldData.chunk_position_of(-16, 0) == Vector2i(-1, 0)
		and WorldData.chunk_position_of(-17, 0) == Vector2i(-2, 0))
	_check("negative world x wraps into the chunk",
		WorldData.local_x(-1) == 15 and WorldData.local_x(-16) == 0 and WorldData.local_x(16) == 0)

	var surface := world.gen.height_at(3, 4)
	_check("a block below the world reads air without generating a chunk",
		world.get_block(3, Chunk.MIN_Y - 1, 4) == BlockTable.AIR and world.chunks.is_empty())
	_check("a block above the world reads air without generating a chunk",
		world.get_block(3, Chunk.MAX_Y + 1, 4) == BlockTable.AIR and world.chunks.is_empty())

	_check("the surface block matches the generator",
		world.get_block(3, surface, 4) == world.gen.block_at(3, surface, 4))
	_check("reading a block caches its chunk", world.chunks.has(Vector2i(0, 0)))
	_check("the cached chunk matches the generator",
		world.chunk_at(Vector2i(0, 0)).get_block(3, surface, 4) == world.gen.block_at(3, surface, 4))

	# Negative coordinates: world (-1, y, -1) is local (15, y, 15) of chunk (-1, -1).
	var west_surface := world.gen.height_at(-1, -1)
	_check("a negative world block matches the generator",
		world.get_block(-1, west_surface, -1) == world.gen.block_at(-1, west_surface, -1))
	_check("the negative block cached its chunk", world.chunks.has(Vector2i(-1, -1)))

	_check("breaking a block succeeds", world.set_block(3, surface, 4, BlockTable.AIR))
	_check("the broken block reads air", world.get_block(3, surface, 4) == BlockTable.AIR)
	_check("the broken block stays broken", world.get_block(3, surface, 4) == BlockTable.AIR)
	_check("placing a block succeeds", world.set_block(3, surface + 1, 4, BlockTable.COBBLE))
	_check("the placed block reads back", world.get_block(3, surface + 1, 4) == BlockTable.COBBLE)
	_check("placing on the seam round-trips",
		world.set_block(-1, surface + 2, -1, BlockTable.STONE)
		and world.get_block(-1, surface + 2, -1) == BlockTable.STONE)
	_check("a write below the world is refused",
		not world.set_block(3, Chunk.MIN_Y - 1, 4, BlockTable.STONE))
	_check("a write above the world is refused",
		not world.set_block(3, Chunk.MAX_Y + 1, 4, BlockTable.STONE))

	world.unload_chunk(Vector2i(0, 0))
	_check("unloading drops the cached chunk", not world.chunks.has(Vector2i(0, 0)))
	_check("an unloaded chunk regenerates from the seed",
		world.get_block(3, surface, 4) == world.gen.block_at(3, surface, 4))

	var twin := WorldData.new(1)
	var same := true
	for z in range(-16, 16, 5):
		for x in range(-16, 16, 5):
			var height := world.gen.height_at(x, z)
			if world.get_block(x, height, z) != twin.get_block(x, height, z):
				same = false
	_check("the same seed is the same world", same)

	var other := WorldData.new(12345)
	var differs := false
	for x in range(0, 32):
		if world.gen.height_at(x, 0) != other.gen.height_at(x, 0):
			differs = true
	_check("a different seed is a different world", differs)

	_finish()


func _finish() -> void:
	print("world_data_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

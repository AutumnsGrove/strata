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
	_check("an unloaded chunk regenerates with its edit still in place",
		world.get_block(3, surface, 4) == BlockTable.AIR)
	_check("an unloaded untouched block regenerates from the seed",
		world.get_block(3, surface - 1, 4) == world.gen.block_at(3, surface - 1, 4))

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

	# Edits (D88): every changed block is remembered against the generated world, survives an
	# unload, and a save/restore of the edit list rebuilds the same world.
	var edited := WorldData.new(1)
	var edit_surface := edited.gen.height_at(5, 6)
	_check("a fresh world has no edits", edited.edits.is_empty())
	edited.set_block(5, edit_surface, 6, BlockTable.AIR)
	_check("breaking a block records one edit", edited.edited_count() == 1,
		"got %d" % edited.edited_count())
	edited.set_block(5, edit_surface + 1, 6, BlockTable.COBBLE)
	_check("placing a block records a second edit", edited.edited_count() == 2,
		"got %d" % edited.edited_count())
	edited.set_block(5, edit_surface + 1, 6, BlockTable.COBBLE)
	_check("writing the same block again changes nothing", edited.edited_count() == 2)
	edited.set_block(5, edit_surface + 1, 6, BlockTable.AIR)
	_check("clearing a placed block forgets that edit", edited.edited_count() == 1,
		"got %d" % edited.edited_count())
	edited.set_block(5, edit_surface, 6, BlockTable.GRASS)
	_check("restoring the generated block forgets the edit", edited.edits.is_empty(),
		"got %d" % edited.edited_count())

	edited.set_block(-1, edit_surface, -1, BlockTable.AIR)
	edited.set_block(5, edit_surface, 6, BlockTable.AIR)
	edited.unload_chunk(Vector2i(0, 0))
	edited.unload_chunk(Vector2i(-1, -1))
	_check("unloading a chunk keeps its edits", edited.edited_count() == 2)
	_check("edits come back after the chunk regenerates",
		edited.get_block(5, edit_surface, 6) == BlockTable.AIR
		and edited.get_block(-1, edit_surface, -1) == BlockTable.AIR)

	var restored := WorldData.new(1)
	restored.load_edits(edited.edits)
	_check("a restored world has the same edits", restored.edited_count() == 2)
	_check("a restored world rebuilds the edited chunk",
		restored.get_block(5, edit_surface, 6) == BlockTable.AIR
		and restored.get_block(-1, edit_surface, -1) == BlockTable.AIR)
	_check("a restored world keeps the untouched terrain",
		restored.get_block(5, edit_surface - 1, 6) == edited.gen.block_at(5, edit_surface - 1, 6))
	var copied: Dictionary = edited.edits.duplicate(true)
	restored.load_edits({})
	_check("loading an empty edit list clears the restored originals",
		restored.edited_count() == 0 and restored.get_block(5, edit_surface, 6) != BlockTable.AIR)
	restored.load_edits(copied)
	_check("reloading the edits brings them back", restored.edited_count() == 2)
	_check("loading a write below the world records no edit",
		not restored.set_block(0, Chunk.MIN_Y - 1, 0, BlockTable.STONE)
		and restored.edited_count() == 2)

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

extends SceneTree

## S2: a chunk is a 16×16 column of 24 sections spanning world y -64 to 319 (D55, D46). World y
## maps to a section and a local y; local x and z stay 0..15; out-of-range reads are air and
## out-of-range writes are refused.
##
## Run: godot --headless --path . --script res://tests/chunk_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var chunk := Chunk.new(Vector2i(2, -3))
	_check("a chunk keeps its column position", chunk.position == Vector2i(2, -3))
	_check("a chunk has 24 sections", chunk.sections.size() == Chunk.SECTIONS,
		"got %d" % chunk.sections.size())
	_check("a new chunk is empty", chunk.is_empty())

	_check("the bottom of the world is section 0", chunk.section_for_y(Chunk.MIN_Y) == 0)
	_check("the top of section 0 is still section 0", chunk.section_for_y(-49) == 0)
	_check("the next block up starts section 1", chunk.section_for_y(-48) == 1)
	_check("the top of the world is section 23", chunk.section_for_y(Chunk.MAX_Y) == 23)
	_check("the top of section 23 is local y 15", Chunk.local_y(Chunk.MAX_Y) == 15)
	_check("the bottom of the world is local y 0", Chunk.local_y(Chunk.MIN_Y) == 0)
	_check("sea level 64 sits in section 8", chunk.section_for_y(64) == 8)
	_check("sea level 64 is local y 0", Chunk.local_y(64) == 0)

	_check("setting at the world bottom succeeds", chunk.set_block(0, Chunk.MIN_Y, 0, BlockTable.STONE))
	_check("the world bottom reads back", chunk.get_block(0, Chunk.MIN_Y, 0) == BlockTable.STONE)
	_check("setting at the world top succeeds",
		chunk.set_block(15, Chunk.MAX_Y, 15, BlockTable.GRASS))
	_check("the world top reads back",
		chunk.get_block(15, Chunk.MAX_Y, 15) == BlockTable.GRASS)
	_check("the two ends live in different sections",
		chunk.sections[0].get_block(0, 0, 0) == BlockTable.STONE
		and chunk.sections[23].get_block(15, 15, 15) == BlockTable.GRASS)

	_check("a block below the world reads air", chunk.get_block(0, Chunk.MIN_Y - 1, 0) == BlockTable.AIR)
	_check("a block above the world reads air", chunk.get_block(0, Chunk.MAX_Y + 1, 0) == BlockTable.AIR)
	_check("a write below the world is refused",
		not chunk.set_block(0, Chunk.MIN_Y - 1, 0, BlockTable.STONE))
	_check("a write above the world is refused",
		not chunk.set_block(0, Chunk.MAX_Y + 1, 0, BlockTable.STONE))
	_check("a negative x reads air", chunk.get_block(-1, 64, 0) == BlockTable.AIR)
	_check("x past the column reads air", chunk.get_block(16, 64, 0) == BlockTable.AIR)
	_check("a negative z reads air", chunk.get_block(0, 64, -1) == BlockTable.AIR)
	_check("z past the column reads air", chunk.get_block(0, 64, 16) == BlockTable.AIR)
	_check("a negative x write is refused",
		not chunk.set_block(-1, 64, 0, BlockTable.STONE))
	_check("x past the column write is refused",
		not chunk.set_block(16, 64, 0, BlockTable.STONE))
	_check("a negative z write is refused",
		not chunk.set_block(0, 64, -1, BlockTable.STONE))
	_check("z past the column write is refused",
		not chunk.set_block(0, 64, 16, BlockTable.STONE))

	var used := Chunk.new(Vector2i.ZERO)
	used.set_block(4, 64, 5, BlockTable.DIRT)
	_check("only the touched section is not empty",
		not used.sections[8].is_empty() and used.sections[7].is_empty()
		and used.sections[9].is_empty())
	_check("a chunk with one block is not empty", not used.is_empty())

	_finish()


func _finish() -> void:
	print("chunk_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

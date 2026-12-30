extends SceneTree

## S2: a section is a 16×16×16 cube of block ids — the data and mesh unit (D55). Setting and
## getting round-trip, out-of-range reads are air, out-of-range writes are refused.
##
## Run: godot --headless --path . --script res://tests/section_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var section := Section.new()
	_check("a section holds 4096 blocks", section.blocks.size() == Section.VOLUME)
	_check("a new section is empty", section.is_empty())
	_check("an empty section reads as air", section.get_block(0, 0, 0) == BlockTable.AIR)
	_check("an empty section reads air at the far corner",
		section.get_block(15, 15, 15) == BlockTable.AIR)

	_check("setting a block succeeds", section.set_block(0, 0, 0, BlockTable.STONE))
	_check("the block reads back", section.get_block(0, 0, 0) == BlockTable.STONE)
	_check("a section with a block is not empty", not section.is_empty())

	_check("setting the far corner succeeds", section.set_block(15, 15, 15, BlockTable.DIRT))
	_check("the far corner reads back", section.get_block(15, 15, 15) == BlockTable.DIRT)
	_check("the two corners do not collide", section.get_block(0, 0, 0) == BlockTable.STONE)
	_check("a middle block round-trips", section.set_block(7, 9, 3, BlockTable.GRASS)
		and section.get_block(7, 9, 3) == BlockTable.GRASS)

	_check("a negative x reads air", section.get_block(-1, 0, 0) == BlockTable.AIR)
	_check("x past the edge reads air", section.get_block(16, 0, 0) == BlockTable.AIR)
	_check("a negative y reads air", section.get_block(0, -1, 0) == BlockTable.AIR)
	_check("y past the edge reads air", section.get_block(0, 16, 0) == BlockTable.AIR)
	_check("a negative z reads air", section.get_block(0, 0, -1) == BlockTable.AIR)
	_check("z past the edge reads air", section.get_block(0, 0, 16) == BlockTable.AIR)

	_check("a negative x write is refused", not section.set_block(-1, 0, 0, BlockTable.STONE))
	_check("x past the edge write is refused", not section.set_block(16, 0, 0, BlockTable.STONE))
	_check("a negative y write is refused", not section.set_block(0, -1, 0, BlockTable.STONE))
	_check("y past the edge write is refused", not section.set_block(0, 16, 0, BlockTable.STONE))
	_check("a negative z write is refused", not section.set_block(0, 0, -1, BlockTable.STONE))
	_check("z past the edge write is refused", not section.set_block(0, 0, 16, BlockTable.STONE))

	var filled := Section.new()
	filled.fill(BlockTable.STONE)
	_check("filling puts stone everywhere", filled.get_block(0, 0, 0) == BlockTable.STONE
		and filled.get_block(15, 15, 15) == BlockTable.STONE
		and filled.get_block(8, 4, 12) == BlockTable.STONE)
	_check("filling clears the air count", not filled.is_empty())
	_check("a filled section holds 4096 blocks", filled.count() == Section.VOLUME,
		"got %d" % filled.count())

	var cleared := Section.new()
	cleared.set_block(3, 3, 3, BlockTable.DIRT)
	cleared.set_block(3, 3, 3, BlockTable.AIR)
	_check("clearing the last block empties the section", cleared.is_empty())
	_check("clearing counts down", cleared.count() == 0, "got %d" % cleared.count())

	var counting := Section.new()
	counting.set_block(0, 0, 0, BlockTable.STONE)
	counting.set_block(1, 0, 0, BlockTable.STONE)
	counting.set_block(1, 0, 0, BlockTable.DIRT)
	_check("overwriting does not double count", counting.count() == 2,
		"got %d" % counting.count())

	_check("an empty section is uniform air", Section.new().uniform_id() == BlockTable.AIR)
	_check("a filled section is uniform", filled.uniform_id() == BlockTable.STONE)
	_check("a mixed section is not uniform", counting.uniform_id() == -1)
	_check("a mixed section stays mixed", counting.uniform_id() == -1)
	filled.set_block(8, 8, 8, BlockTable.DIRT)
	_check("changing a block clears the uniform cache", filled.uniform_id() == -1)
	filled.set_block(8, 8, 8, BlockTable.STONE)
	_check("putting it back makes the section uniform again",
		filled.uniform_id() == BlockTable.STONE)
	var generated := Section.new()
	generated.set_block(0, 0, 0, BlockTable.STONE)
	generated.set_count(1)
	_check("a section with one block is not uniform", generated.uniform_id() == -1)

	_finish()


func _finish() -> void:
	print("section_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

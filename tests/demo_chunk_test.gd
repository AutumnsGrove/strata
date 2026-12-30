extends SceneTree

## S2: the one chunk you can stand on is a fixed, known column (generation is S3). A gentle hill
## around sea level 64: grass on top, three dirt under it, stone all the way to the world floor.
##
## Run: godot --headless --path . --script res://tests/demo_chunk_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("height at the origin is 66", DemoChunk.height_at(0, 0) == 66,
		"got %d" % DemoChunk.height_at(0, 0))
	_check("the hill peaks at x=4, z=0 on 68", DemoChunk.height_at(4, 0) == 68,
		"got %d" % DemoChunk.height_at(4, 0))
	_check("x=0, z=4 sits on 64", DemoChunk.height_at(0, 4) == 64,
		"got %d" % DemoChunk.height_at(0, 4))
	_check("x=8, z=8 sits on 62", DemoChunk.height_at(8, 8) == 62,
		"got %d" % DemoChunk.height_at(8, 8))
	_check("the low corner x=12, z=8 sits on 60", DemoChunk.height_at(12, 8) == 60,
		"got %d" % DemoChunk.height_at(12, 8))

	var chunk := DemoChunk.build(Vector2i(3, -2))
	_check("the demo chunk keeps its column position", chunk.position == Vector2i(3, -2))
	_check("the demo chunk is not empty", not chunk.is_empty())

	var layers_ok := true
	var floor_ok := true
	var above_ok := true
	for z in Section.SIZE:
		for x in Section.SIZE:
			var surface := DemoChunk.height_at(x, z)
			if chunk.get_block(x, surface, z) != BlockTable.GRASS:
				layers_ok = false
			for depth in range(1, 4):
				if chunk.get_block(x, surface - depth, z) != BlockTable.DIRT:
					layers_ok = false
			if chunk.get_block(x, surface - 4, z) != BlockTable.STONE:
				layers_ok = false
			if chunk.get_block(x, surface + 1, z) != BlockTable.AIR:
				above_ok = false
			if chunk.get_block(x, Chunk.MIN_Y, z) != BlockTable.STONE:
				floor_ok = false
			if chunk.get_block(x, surface - 20, z) != BlockTable.STONE:
				floor_ok = false
	_check("every column is grass over three dirt over stone", layers_ok)
	_check("the stone runs down to the world floor", floor_ok)
	_check("the air above every column is clear", above_ok)

	var highest := 0
	var lowest := 400
	for z in Section.SIZE:
		for x in Section.SIZE:
			highest = maxi(highest, DemoChunk.height_at(x, z))
			lowest = mini(lowest, DemoChunk.height_at(x, z))
	_check("the hill stays gentle around sea level", lowest >= 60 and highest <= 68,
		"%d..%d" % [lowest, highest])

	var top_section := Chunk.section_for_y(highest)
	var empty_above := true
	for index in range(top_section + 1, Chunk.SECTIONS):
		if not chunk.sections[index].is_empty():
			empty_above = false
	_check("sections above the hill are empty", empty_above)
	_check("the section holding the hill is not empty", not chunk.sections[top_section].is_empty())

	var again := DemoChunk.build(Vector2i(3, -2))
	var same := true
	for index in Chunk.SECTIONS:
		if chunk.sections[index].blocks != again.sections[index].blocks:
			same = false
	_check("the demo chunk is deterministic", same)

	_finish()


func _finish() -> void:
	print("demo_chunk_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

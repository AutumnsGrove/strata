extends SceneTree

## S3: the seeded terrain generator is pure data (D6, D66). Same seed, same world; different seeds
## differ; hills roll around sea level 64; lakes fill to sea level with sand on the shore and bed;
## dry columns are grass over three dirt over stone; trees are wood and leaves rooted on grass, and
## a tree crossing a chunk seam is stamped identically in both chunks.
##
## Run: godot --headless --path . --script res://tests/world_gen_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var first := WorldGen.new(1)
	var again := WorldGen.new(1)
	var other := WorldGen.new(12345)

	_check("the same seed gives the same height", first.height_at(7, -11) == again.height_at(7, -11))
	var differs := false
	for z in range(-16, 16):
		for x in range(-16, 16):
			if first.height_at(x, z) != other.height_at(x, z):
				differs = true
	_check("different seeds differ", differs)

	var lowest := 400
	var highest := -400
	var max_step := 0
	for z in range(-24, 24):
		for x in range(-24, 24):
			var height := first.height_at(x, z)
			lowest = mini(lowest, height)
			highest = maxi(highest, height)
			max_step = maxi(max_step, absi(height - first.height_at(x + 1, z)))
	_check("hills stay in a sane band around sea level", lowest >= 40 and highest <= 96,
		"%d..%d" % [lowest, highest])
	_check("hills roll gently", max_step <= 4, "step %d" % max_step)
	_check("the hills reach both above and below sea level",
		lowest < WorldGen.SEA_LEVEL and highest > WorldGen.SEA_LEVEL,
		"%d..%d" % [lowest, highest])

	# Find one lake column and one dry grass column and one shore column for seed 1.
	var lake := Vector2i(9999, 9999)
	var dry := Vector2i(9999, 9999)
	var shore := Vector2i(9999, 9999)
	for z in range(-24, 24):
		for x in range(-24, 24):
			var height := first.height_at(x, z)
			if height < WorldGen.SEA_LEVEL and lake.x == 9999:
				lake = Vector2i(x, z)
			if height > WorldGen.SHORE_HEIGHT and dry.x == 9999:
				dry = Vector2i(x, z)
			if height == WorldGen.SHORE_HEIGHT and shore.x == 9999:
				shore = Vector2i(x, z)
	_check("a seed has lake columns", lake.x != 9999)
	_check("a seed has dry grass columns", dry.x != 9999)

	if lake.x != 9999:
		var surface := first.height_at(lake.x, lake.y)
		_check("a lake is water up to sea level",
			first.block_at(lake.x, WorldGen.SEA_LEVEL, lake.y) == BlockTable.WATER)
		_check("a lake has water above its bed",
			first.block_at(lake.x, surface + 1, lake.y) == BlockTable.WATER)
		_check("the air above a lake is clear",
			first.block_at(lake.x, WorldGen.SEA_LEVEL + 1, lake.y) == BlockTable.AIR)
		_check("a lake bed is sand", first.block_at(lake.x, surface, lake.y) == BlockTable.SAND)
		_check("sand sits under the lake bed",
			first.block_at(lake.x, surface - 1, lake.y) == BlockTable.SAND
			and first.block_at(lake.x, surface - 3, lake.y) == BlockTable.SAND)
		_check("stone runs under the lake bed",
			first.block_at(lake.x, surface - 4, lake.y) == BlockTable.STONE
			and first.block_at(lake.x, Chunk.MIN_Y, lake.y) == BlockTable.STONE)

	if dry.x != 9999:
		var surface := first.height_at(dry.x, dry.y)
		_check("dry ground is grass", first.block_at(dry.x, surface, dry.y) == BlockTable.GRASS)
		_check("three dirt sit under the grass",
			first.block_at(dry.x, surface - 1, dry.y) == BlockTable.DIRT
			and first.block_at(dry.x, surface - 2, dry.y) == BlockTable.DIRT
			and first.block_at(dry.x, surface - 3, dry.y) == BlockTable.DIRT)
		_check("stone runs under the dirt",
			first.block_at(dry.x, surface - 4, dry.y) == BlockTable.STONE
			and first.block_at(dry.x, Chunk.MIN_Y, dry.y) == BlockTable.STONE)
		_check("dry ground has no water above it",
			first.block_at(dry.x, surface + 1, dry.y) != BlockTable.WATER)

	if shore.x != 9999:
		var shore_y := first.height_at(shore.x, shore.y)
		_check("the shore is sand", first.block_at(shore.x, shore_y, shore.y) == BlockTable.SAND)
		_check("sand sits under the shore",
			first.block_at(shore.x, shore_y - 3, shore.y) == BlockTable.SAND)
		_check("stone runs under the shore",
			first.block_at(shore.x, shore_y - 4, shore.y) == BlockTable.STONE)

	# Trees: deterministic, rooted on dry grass, wood trunk with leaves around the top.
	var trees := 0
	var rooted_ok := true
	var shape_ok := true
	for cz in range(-6, 7):
		for cx in range(-6, 7):
			var tree := first.tree_in_cell(Vector2i(cx, cz))
			if tree.is_empty():
				continue
			trees += 1
			var x: int = tree["x"]
			var z: int = tree["z"]
			var base: int = tree["base"]
			var top: int = tree["top"]
			if first.height_at(x, z) <= WorldGen.SHORE_HEIGHT or base != first.height_at(x, z) + 1:
				rooted_ok = false
			if first.block_at(x, base, z) != BlockTable.WOOD or first.block_at(x, top - 1, z) != BlockTable.WOOD:
				shape_ok = false
			if first.block_at(x, top, z) != BlockTable.LEAVES:
				shape_ok = false
			if first.block_at(x + 1, top, z) != BlockTable.LEAVES:
				shape_ok = false
			if first.block_at(x + 2, top - 1, z) != BlockTable.LEAVES:
				shape_ok = false
			if first.block_at(x, top + 2, z) != BlockTable.LEAVES:
				shape_ok = false
	_check("a seed has trees", trees > 5, "got %d" % trees)
	_check("trees are rooted on dry grass", rooted_ok)
	_check("a tree is a wood trunk with leaves around the top", shape_ok)
	var tree_again := first.tree_in_cell(Vector2i(3, 4))
	_check("a tree is the same every time", tree_again == again.tree_in_cell(Vector2i(3, 4)))

	# Generated chunks match the world lookup, including trees crossing the chunk seam.
	var chunk_a := first.generate_chunk(Vector2i(0, 0))
	var chunk_b := first.generate_chunk(Vector2i(1, 0))
	var seam_ok := true
	var checked := 0
	for y in range(40, 96):
		for z in range(0, 16, 3):
			for x in range(0, 16, 3):
				if chunk_a.get_block(x, y, z) != first.block_at(x, y, z):
					seam_ok = false
				if chunk_b.get_block(x, y, z) != first.block_at(16 + x, y, z):
					seam_ok = false
				checked += 2
	_check("generated chunks match the world lookup", seam_ok, "%d positions" % checked)

	var forest_chunk := _chunk_with_tree(first)
	_check("a tree can be found in a generated chunk", forest_chunk.x != 9999)
	if forest_chunk.x != 9999:
		var chunk := first.generate_chunk(forest_chunk)
		var wood := 0
		var leaves := 0
		for index in chunk.sections.size():
			var section := chunk.sections[index]
			for id in section.blocks:
				if id == BlockTable.WOOD:
					wood += 1
				elif id == BlockTable.LEAVES:
					leaves += 1
		_check("the generated chunk holds wood", wood > 0, "wood %d" % wood)
		_check("the generated chunk holds leaves", leaves > 0, "leaves %d" % leaves)

	var repeat := again.generate_chunk(Vector2i(2, -1))
	var once := first.generate_chunk(Vector2i(2, -1))
	var identical := true
	for index in Chunk.SECTIONS:
		if repeat.sections[index].blocks != once.sections[index].blocks:
			identical = false
	_check("a fixed seed generates identical chunks", identical)

	_check("below the world is air", first.block_at(0, Chunk.MIN_Y - 1, 0) == BlockTable.AIR)
	_check("above the world is air", first.block_at(0, Chunk.MAX_Y + 1, 0) == BlockTable.AIR)

	_finish()


func _chunk_with_tree(gen: WorldGen) -> Vector2i:
	for cz in range(-3, 4):
		for cx in range(-3, 4):
			for cell_z in range(cz * 3, cz * 3 + 4):
				for cell_x in range(cx * 3, cx * 3 + 4):
					var tree := gen.tree_in_cell(Vector2i(cell_x, cell_z))
					if tree.is_empty():
						continue
					var tx: int = tree["x"]
					var tz: int = tree["z"]
					if tx >= cx * 16 and tx < cx * 16 + 16 and tz >= cz * 16 and tz < cz * 16 + 16:
						return Vector2i(cx, cz)
	return Vector2i(9999, 9999)


func _finish() -> void:
	print("world_gen_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

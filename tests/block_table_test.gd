extends SceneTree

## S2: the block table is pure data (D6). Every classic earth block has a record naming its top,
## side and bottom tile, opaque blocks hide their neighbour's faces, solid blocks collide, and every
## tile a block names is a real 16×16 baked texture.
##
## Run: godot --headless --path . --script res://tests/block_table_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("air is zero", BlockTable.AIR == 0)
	_check("air is not opaque", not BlockTable.is_opaque(BlockTable.AIR))
	_check("air is not solid", not BlockTable.is_solid(BlockTable.AIR))
	_check("air has no tile", BlockTable.tile_for(BlockTable.AIR, BlockTable.TOP) == "")

	for id in [BlockTable.GRASS, BlockTable.DIRT, BlockTable.STONE, BlockTable.COBBLE,
			BlockTable.SAND, BlockTable.WOOD, BlockTable.LEAVES, BlockTable.WATER,
			BlockTable.DARK_BRICK, BlockTable.DARK_METAL, BlockTable.PORTAL, BlockTable.MACHINE,
			BlockTable.PLANKS, BlockTable.PATH]:
		_check("%s has a name" % BlockTable.name_of(id), BlockTable.name_of(id) != "")
		for face in BlockTable.FACE_COUNT:
			var tile := BlockTable.tile_for(id, face)
			_check("%s face %d names a tile" % [BlockTable.name_of(id), face], tile != "")
			var path := BlockTable.tile_path(tile)
			_check("%s tile %s exists" % [BlockTable.name_of(id), tile],
				ResourceLoader.exists(path))
			var texture := load(path) as Texture2D
			if texture == null:
				_check("%s tile %s is a texture" % [BlockTable.name_of(id), tile], false)
				continue
			_check("%s tile %s is 16×16" % [BlockTable.name_of(id), tile],
				texture.get_width() == 16 and texture.get_height() == 16,
				"got %d×%d" % [texture.get_width(), texture.get_height()])

	_check("grass top is grass_top", BlockTable.tile_for(BlockTable.GRASS, BlockTable.TOP) == "grass_top")
	_check("grass side is grass_side", BlockTable.tile_for(BlockTable.GRASS, BlockTable.SIDE) == "grass_side")
	_check("grass bottom is dirt", BlockTable.tile_for(BlockTable.GRASS, BlockTable.BOTTOM) == "dirt")
	_check("wood top is wood_top", BlockTable.tile_for(BlockTable.WOOD, BlockTable.TOP) == "wood_top")
	_check("wood side is wood_side", BlockTable.tile_for(BlockTable.WOOD, BlockTable.SIDE) == "wood_side")
	_check("wood bottom is wood_top", BlockTable.tile_for(BlockTable.WOOD, BlockTable.BOTTOM) == "wood_top")

	_check("grass is opaque", BlockTable.is_opaque(BlockTable.GRASS))
	_check("stone is opaque", BlockTable.is_opaque(BlockTable.STONE))
	_check("water is not opaque", not BlockTable.is_opaque(BlockTable.WATER))
	_check("leaves are not opaque", not BlockTable.is_opaque(BlockTable.LEAVES))
	_check("grass is solid", BlockTable.is_solid(BlockTable.GRASS))
	_check("water is not solid", not BlockTable.is_solid(BlockTable.WATER))
	_check("leaves are solid", BlockTable.is_solid(BlockTable.LEAVES))

	_check("an unknown id has no name", BlockTable.name_of(200) == "")
	_check("an unknown id is not opaque", not BlockTable.is_opaque(200))
	_check("an unknown id is not solid", not BlockTable.is_solid(200))
	_check("an unknown id has no tile", BlockTable.tile_for(200, BlockTable.TOP) == "")
	_check("an unknown face has no tile", BlockTable.tile_for(BlockTable.GRASS, 9) == "")

	# Water levels (D97): the source plus seven flowing ids share the water tile.
	_check("the water source is level 0", BlockTable.water_level(BlockTable.WATER) == 0)
	_check("flowing water ids map to levels 1 to 7",
		BlockTable.water_level(BlockTable.WATER_1) == 1
		and BlockTable.water_level(BlockTable.WATER_7) == 7)
	_check("a flowing level round-trips",
		BlockTable.water_id(3) == BlockTable.WATER + 3
		and BlockTable.water_level(BlockTable.water_id(5)) == 5)
	_check("a non-water id has no level", BlockTable.water_level(BlockTable.STONE) == -1)
	_check("level 8 is not a water id", BlockTable.water_id(8) == BlockTable.AIR
		and BlockTable.water_id(-1) == BlockTable.AIR)
	var flow_ok := true
	for level in range(1, 8):
		var id := BlockTable.water_id(level)
		if not BlockTable.is_water(id) or not BlockTable.is_flowing(id) or BlockTable.is_opaque(id) \
				or BlockTable.is_solid(id) or BlockTable.tile_for(id, BlockTable.TOP) != "water" \
				or BlockTable.is_placeable(id) or BlockTable.name_of(id) != "flowing water":
			flow_ok = false
	_check("every flowing level renders water and never collides or hides faces", flow_ok)
	_check("the source water is water and placeable",
		BlockTable.is_water(BlockTable.WATER) and not BlockTable.is_flowing(BlockTable.WATER)
		and BlockTable.is_placeable(BlockTable.WATER) and BlockTable.name_of(BlockTable.WATER) == "water")

	# S7's dark dimension blocks (D107).
	_check("dark brick and dark metal are opaque and solid",
		BlockTable.is_opaque(BlockTable.DARK_BRICK) and BlockTable.is_solid(BlockTable.DARK_BRICK)
		and BlockTable.is_opaque(BlockTable.DARK_METAL) and BlockTable.is_solid(BlockTable.DARK_METAL))
	_check("the machine is opaque and solid",
		BlockTable.is_opaque(BlockTable.MACHINE) and BlockTable.is_solid(BlockTable.MACHINE))
	_check("the portal block neither hides faces nor collides",
		not BlockTable.is_opaque(BlockTable.PORTAL) and not BlockTable.is_solid(BlockTable.PORTAL))
	_check("dark brick, dark metal and the machine are placeable",
		BlockTable.is_placeable(BlockTable.DARK_BRICK) and BlockTable.is_placeable(BlockTable.DARK_METAL)
		and BlockTable.is_placeable(BlockTable.MACHINE))
	_check("the portal block is not placeable from the palette",
		not BlockTable.is_placeable(BlockTable.PORTAL))
	_check("only dark brick and dark metal build frames",
		BlockTable.is_frame_block(BlockTable.DARK_BRICK) and BlockTable.is_frame_block(BlockTable.DARK_METAL)
		and not BlockTable.is_frame_block(BlockTable.MACHINE)
		and not BlockTable.is_frame_block(BlockTable.STONE))

	# S8's village blocks (D111).
	_check("planks and path are opaque and solid",
		BlockTable.is_opaque(BlockTable.PLANKS) and BlockTable.is_solid(BlockTable.PLANKS)
		and BlockTable.is_opaque(BlockTable.PATH) and BlockTable.is_solid(BlockTable.PATH))
	_check("planks and path are placeable",
		BlockTable.is_placeable(BlockTable.PLANKS) and BlockTable.is_placeable(BlockTable.PATH))
	_check("planks have their own tile",
		BlockTable.tile_for(BlockTable.PLANKS, BlockTable.TOP) == "planks"
		and BlockTable.tile_for(BlockTable.PLANKS, BlockTable.SIDE) == "planks")
	_check("path has its own tile",
		BlockTable.tile_for(BlockTable.PATH, BlockTable.TOP) == "path"
		and BlockTable.tile_for(BlockTable.PATH, BlockTable.SIDE) == "path")

	var all_tiles := BlockTable.tiles()
	_check("the tile list names the sixteen block tiles", all_tiles.size() == 16,
		"got %d" % all_tiles.size())
	var sorted_unique := true
	for index in all_tiles.size():
		if index > 0 and all_tiles[index - 1] >= all_tiles[index]:
			sorted_unique = false
	_check("the tile list is sorted and unique", sorted_unique, str(all_tiles))
	_check("the tile list holds every named tile",
		all_tiles.has("grass_top") and all_tiles.has("water") and all_tiles.has("wood_side"),
		str(all_tiles))

	_finish()


func _finish() -> void:
	print("block_table_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

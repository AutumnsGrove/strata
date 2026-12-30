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
			BlockTable.SAND, BlockTable.WOOD, BlockTable.LEAVES, BlockTable.WATER]:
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

	var all_tiles := BlockTable.tiles()
	_check("the tile list names the ten block tiles", all_tiles.size() == 10,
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

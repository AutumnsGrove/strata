extends SceneTree

## S9: the item table built over the blocks (D115, D116). Every placeable block is an item with
## the block's id, name, top tile as its icon, a stack size of 64 and the block it places; portal,
## flowing water and air are not items. The palette lists items in name order and filters by a
## case-insensitive substring.
##
## Run: godot --headless --path . --script res://tests/item_table_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("grass is an item", ItemTable.has(BlockTable.GRASS))
	_check("stone is an item", ItemTable.has(BlockTable.STONE))
	_check("air is not an item", not ItemTable.has(BlockTable.AIR))
	_check("the portal block is not an item", not ItemTable.has(BlockTable.PORTAL))
	_check("flowing water is not an item", not ItemTable.has(BlockTable.WATER_1))
	_check("an unknown id is not an item", not ItemTable.has(200))

	var grass := ItemTable.record(BlockTable.GRASS)
	_check("an item record carries its id", grass.get("id") == BlockTable.GRASS, str(grass))
	_check("an item record carries its name", grass.get("name") == "grass", str(grass))
	_check("an item record carries its icon tile", grass.get("icon") == "grass_top", str(grass))
	_check("an item record carries its stack size", grass.get("stack_size") == 64, str(grass))
	_check("an item record carries the block it places",
		grass.get("block") == BlockTable.GRASS, str(grass))
	var copy := ItemTable.record(BlockTable.GRASS)
	copy["name"] = "changed"
	_check("the record is a copy, not the table",
		ItemTable.name_of(BlockTable.GRASS) == "grass")
	_check("an unknown record is empty", ItemTable.record(200).is_empty())
	_check("the portal has no record", ItemTable.record(BlockTable.PORTAL).is_empty())

	_check("the table names planks", ItemTable.name_of(BlockTable.PLANKS) == "planks")
	_check("the table names dark metal", ItemTable.name_of(BlockTable.DARK_METAL) == "dark metal")
	_check("the table has no name for air", ItemTable.name_of(BlockTable.AIR) == "")
	_check("the table has no name for an unknown id", ItemTable.name_of(200) == "")
	_check("the icon of wood is its top tile", ItemTable.icon_of(BlockTable.WOOD) == "wood_top",
		ItemTable.icon_of(BlockTable.WOOD))
	_check("the icon of stone is stone", ItemTable.icon_of(BlockTable.STONE) == "stone")
	_check("an unknown icon is empty", ItemTable.icon_of(200) == "")
	_check("every item stacks to 64", ItemTable.stack_size(BlockTable.DIRT) == 64)
	_check("an unknown stack size is zero", ItemTable.stack_size(200) == 0)
	_check("water is an item that places water",
		ItemTable.has(BlockTable.WATER) and ItemTable.block_of(BlockTable.WATER) == BlockTable.WATER)
	_check("an unknown item places nothing", ItemTable.block_of(200) == BlockTable.AIR)
	_check("no item places nothing", ItemTable.block_of(0) == BlockTable.AIR)

	var ids := ItemTable.ids()
	_check("the table lists the thirteen placeable blocks", ids.size() == 13,
		"got %d" % ids.size())
	_check("the ids are placeable blocks only",
		not ids.has(BlockTable.AIR) and not ids.has(BlockTable.PORTAL)
		and not ids.has(BlockTable.WATER_1))
	_check("the ids are sorted", ids == sorted_ints(ids), str(ids))

	var all := ItemTable.blocks("")
	var names: Array[String] = []
	for id in all:
		names.append(ItemTable.name_of(id))
	_check("the block palette lists thirteen items in name order",
		names == ["cobble", "dark brick", "dark metal", "dirt", "grass", "leaves", "machine",
			"path", "planks", "sand", "stone", "water", "wood"], str(names))
	var stone_search := ItemTable.blocks("sto")
	_check("searching 'sto' finds stone",
		stone_search.size() == 1 and stone_search[0] == BlockTable.STONE, str(stone_search))
	_check("searching is case-insensitive",
		ItemTable.blocks("ST") == ItemTable.blocks("st"))
	_check("searching nonsense finds nothing", ItemTable.blocks("zzz").is_empty())
	_check("a blank search lists everything", ItemTable.blocks("   ").size() == 13)
	_check("the palette keeps the portal out", not ItemTable.blocks("").has(BlockTable.PORTAL))
	_check("the dark dimension blocks are in the palette",
		ItemTable.blocks("").has(BlockTable.DARK_BRICK)
		and ItemTable.blocks("").has(BlockTable.DARK_METAL)
		and ItemTable.blocks("").has(BlockTable.MACHINE))

	_finish()


func sorted_ints(values: Array[int]) -> Array[int]:
	var copy: Array[int] = values.duplicate()
	copy.sort()
	return copy


func _finish() -> void:
	print("item_table_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

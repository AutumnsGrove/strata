class_name ItemTable
extends RefCounted

## S9: items as data over the blocks (D115, D116). Every placeable block is also an item, keeping
## its block id as its item id; an item record names the item, the tile it draws as its icon (the
## block's top tile), how many fit in one stack and the block it places. Non-block items (tools,
## food) join the same table later with ids from NON_BLOCK_START up. Pure data, so tests and the
## HUD read it without a window.

const NO_ITEM := 0
## The first id non-block items will use, clear of the block id space.
const NON_BLOCK_START := 100
const STACK_SIZE := 64

static var _cache: Dictionary = {}


## Build (once) the item records from the placeable blocks.
static func _records() -> Dictionary:
	if _cache.is_empty():
		for block in range(1, 256):
			if not BlockTable.is_placeable(block):
				continue
			_cache[block] = {
				"id": block,
				"name": BlockTable.name_of(block),
				"icon": BlockTable.tile_for(block, BlockTable.TOP),
				"stack_size": STACK_SIZE,
				"block": block,
			}
	return _cache


static func has(id: int) -> bool:
	return _records().has(id)


## A copy of one item's record, or {} for an unknown id or no item.
static func record(id: int) -> Dictionary:
	if not _records().has(id):
		return {}
	return (_records()[id] as Dictionary).duplicate(true)


## Every item id, in id order.
static func ids() -> Array[int]:
	var result: Array[int] = []
	for id in _records():
		result.append(int(id))
	result.sort()
	return result


static func name_of(id: int) -> String:
	if not _records().has(id):
		return ""
	return str((_records()[id] as Dictionary)["name"])


## The tile an item draws as its icon, or "" for an unknown id.
static func icon_of(id: int) -> String:
	if not _records().has(id):
		return ""
	return str((_records()[id] as Dictionary)["icon"])


## How many of an item fit in one stack; 0 for an unknown id.
static func stack_size(id: int) -> int:
	if not _records().has(id):
		return 0
	return int((_records()[id] as Dictionary)["stack_size"])


## The block an item places, or BlockTable.AIR when the item is not a block or is unknown.
static func block_of(id: int) -> int:
	if not _records().has(id):
		return BlockTable.AIR
	return int((_records()[id] as Dictionary)["block"])


## The block-backed items in name order, filtered by a case-insensitive substring of the name.
static func blocks(query: String = "") -> Array[int]:
	var needle := query.strip_edges().to_lower()
	var result: Array[int] = []
	for id in _records():
		if block_of(int(id)) == BlockTable.AIR:
			continue
		if needle == "" or name_of(int(id)).find(needle) >= 0:
			result.append(int(id))
	result.sort_custom(func(a: int, b: int) -> bool:
		return name_of(a) < name_of(b))
	return result

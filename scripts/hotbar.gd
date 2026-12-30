class_name Hotbar
extends RefCounted

## S3: the creative hotbar as pure state (D29, D73). Nine slots, one selected; keys 1–9 select a
## slot, the mouse wheel cycles with wrap, and the palette assigns a block to a slot. The default
## slots are the eight classic earth blocks and one empty slot (air) to fill from the palette.

signal changed

const SLOTS := 9
const DEFAULT_SLOTS: Array[int] = [
	BlockTable.GRASS, BlockTable.DIRT, BlockTable.STONE, BlockTable.COBBLE, BlockTable.SAND,
	BlockTable.WOOD, BlockTable.LEAVES, BlockTable.WATER, BlockTable.AIR,
]

var slots: Array[int] = []
var selected: int = 0


func _init() -> void:
	for id in DEFAULT_SLOTS:
		slots.append(id)


## Select a slot by index; out-of-range indices are refused and leave the selection alone.
func select(index: int) -> bool:
	if index < 0 or index >= SLOTS:
		return false
	if selected == index:
		return true
	selected = index
	changed.emit()
	return true


## Move the selection by `step` slots, wrapping around the hotbar.
func cycle(step: int) -> void:
	if step == 0:
		return
	selected = posmod(selected + step, SLOTS)
	changed.emit()


## Put a real block into a slot (the current slot unless one is named).
func assign(block_id: int, slot: int = -1) -> bool:
	var target := selected if slot < 0 else slot
	if target < 0 or target >= SLOTS:
		return false
	if block_id == BlockTable.AIR or not BlockTable.has(block_id):
		return false
	slots[target] = block_id
	changed.emit()
	return true


func selected_block() -> int:
	return slots[selected]


func slot_name(slot: int) -> String:
	if slot < 0 or slot >= SLOTS:
		return ""
	var id := slots[slot]
	if id == BlockTable.AIR:
		return "empty"
	return BlockTable.name_of(id)


## The placeable blocks in name order, filtered by a case-insensitive substring of the name.
static func palette(query: String = "") -> Array[int]:
	var needle := query.strip_edges().to_lower()
	var result: Array[int] = []
	for id in range(1, 256):
		if not BlockTable.is_placeable(id):
			continue
		var block_name := BlockTable.name_of(id)
		if needle == "" or block_name.find(needle) >= 0:
			result.append(id)
	result.sort_custom(func(a: int, b: int) -> bool:
		return BlockTable.name_of(a) < BlockTable.name_of(b))
	return result

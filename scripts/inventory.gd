class_name Inventory
extends RefCounted

## S9: the stack inventory as pure state (D115, D116). Thirty-six slots — 0–8 are the hotbar,
## 9–35 the pack — and one selected hotbar slot. A filled slot is {item, count}; an empty slot is
## {}. Items stack to their table size, `add` tops up matching stacks before using empty slots and
## returns what did not fit, `consume_selected` takes from the selected stack, and `move` merges
## matching stacks or swaps slots. Creative worlds start with the classic hotbar, survival worlds
## empty; counts only bind in survival.

signal changed

const HOTBAR_SLOTS := 9
const PACK_SLOTS := 27
const SLOTS := HOTBAR_SLOTS + PACK_SLOTS
const NO_ITEM := 0
const DEFAULT_HOTBAR: Array[int] = [
	BlockTable.GRASS, BlockTable.DIRT, BlockTable.STONE, BlockTable.COBBLE, BlockTable.SAND,
	BlockTable.WOOD, BlockTable.LEAVES, BlockTable.WATER, BlockTable.AIR,
]

var slots: Array[Dictionary] = []
var selected: int = 0


func _init() -> void:
	for _index in range(SLOTS):
		slots.append({})


## The story's opening hotbar for a creative world: the eight classic earth blocks and an empty
## ninth slot, one of each.
static func creative_default() -> Inventory:
	var inventory := Inventory.new()
	for index in range(DEFAULT_HOTBAR.size()):
		var block := DEFAULT_HOTBAR[index]
		if block != BlockTable.AIR:
			inventory.slots[index] = {"item": block, "count": 1}
	return inventory


## Select a hotbar slot; out-of-range indices are refused and leave the selection alone.
func select(index: int) -> bool:
	if index < 0 or index >= HOTBAR_SLOTS:
		return false
	if selected == index:
		return true
	selected = index
	changed.emit()
	return true


## Move the selection by `step` hotbar slots, wrapping around the bar.
func cycle(step: int) -> void:
	if step == 0:
		return
	selected = posmod(selected + step, HOTBAR_SLOTS)
	changed.emit()


## Put one block item into a hotbar slot (the current slot unless one is named) — the creative
## palette's assignment. Non-block items and the air id are refused.
func assign(item: int, slot: int = -1) -> bool:
	var target := selected if slot < 0 else slot
	if target < 0 or target >= HOTBAR_SLOTS:
		return false
	if not ItemTable.has(item) or ItemTable.block_of(item) == BlockTable.AIR:
		return false
	slots[target] = {"item": item, "count": 1}
	changed.emit()
	return true


func item_at(slot: int) -> int:
	if slot < 0 or slot >= SLOTS:
		return NO_ITEM
	return int(slots[slot].get("item", NO_ITEM))


func count_at(slot: int) -> int:
	if slot < 0 or slot >= SLOTS:
		return 0
	return int(slots[slot].get("count", 0))


func selected_item() -> int:
	return item_at(selected)


func selected_count() -> int:
	return count_at(selected)


## The block the selected stack places, or BlockTable.AIR when the slot is empty or holds a
## non-block item.
func selected_block() -> int:
	return ItemTable.block_of(selected_item())


## How many of an item the inventory holds across every slot.
func total_of(item: int) -> int:
	var total := 0
	for index in range(SLOTS):
		if item_at(index) == item:
			total += count_at(index)
	return total


## Add items to the inventory, topping up matching stacks before using empty slots. Returns the
## number that did not fit (0 when everything went in); an unknown item leaves the count over.
func add(item: int, count: int = 1) -> int:
	if count <= 0 or not ItemTable.has(item):
		return count
	var cap := ItemTable.stack_size(item)
	if cap <= 0:
		return count
	var remaining := count
	for index in range(SLOTS):
		if remaining <= 0:
			break
		var slot := slots[index]
		if slot.is_empty() or int(slot.get("item", NO_ITEM)) != item:
			continue
		var room := cap - int(slot.get("count", 0))
		if room <= 0:
			continue
		var moved := mini(room, remaining)
		slot["count"] = int(slot["count"]) + moved
		remaining -= moved
	for index in range(SLOTS):
		if remaining <= 0:
			break
		if not slots[index].is_empty():
			continue
		var moved := mini(cap, remaining)
		slots[index] = {"item": item, "count": moved}
		remaining -= moved
	if remaining != count:
		changed.emit()
	return remaining


## Take from the selected stack; refused when the slot holds fewer than asked for.
func consume_selected(count: int = 1) -> bool:
	if count <= 0:
		return false
	var slot := slots[selected]
	if slot.is_empty():
		return false
	var have := int(slot.get("count", 0))
	if have < count:
		return false
	if have == count:
		slots[selected] = {}
	else:
		slot["count"] = have - count
	changed.emit()
	return true


## Move a stack between two slots: into an empty slot it moves, onto the same item it merges as far
## as the target has room (the remainder stays in the source), onto a different item they swap.
## False when nothing changed.
func move(from_slot: int, to_slot: int) -> bool:
	if from_slot < 0 or from_slot >= SLOTS or to_slot < 0 or to_slot >= SLOTS:
		return false
	if from_slot == to_slot:
		return false
	var source := slots[from_slot]
	var target := slots[to_slot]
	if source.is_empty():
		return false
	if target.is_empty():
		slots[to_slot] = source
		slots[from_slot] = {}
		changed.emit()
		return true
	var item := int(source.get("item", NO_ITEM))
	if int(target.get("item", NO_ITEM)) == item:
		var room := ItemTable.stack_size(item) - int(target.get("count", 0))
		if room <= 0:
			return false
		var moved := mini(room, int(source.get("count", 0)))
		target["count"] = int(target["count"]) + moved
		if int(source.get("count", 0)) - moved <= 0:
			slots[from_slot] = {}
		else:
			source["count"] = int(source.get("count", 0)) - moved
		changed.emit()
		return true
	slots[from_slot] = target
	slots[to_slot] = source
	changed.emit()
	return true


## The save record: the selected slot and thirty-six slots, null for an empty one.
func to_dict() -> Dictionary:
	var saved_slots: Array = []
	for index in range(SLOTS):
		var slot := slots[index]
		if slot.is_empty():
			saved_slots.append(null)
		else:
			saved_slots.append({
				"item": int(slot.get("item", NO_ITEM)),
				"count": int(slot.get("count", 0)),
			})
	return {"selected": selected, "slots": saved_slots}


## Load an inventory from a saved record. Anything broken — a non-record, a bad slot, an unknown
## item, a count of zero or less — is dropped, an over-full stack is clamped and a bad selected
## slot falls back to the first.
static func from_dict(data: Variant) -> Inventory:
	var inventory := Inventory.new()
	if not (data is Dictionary):
		return inventory
	var record: Dictionary = data
	var raw_selected: Variant = record.get("selected", 0)
	if raw_selected is int or raw_selected is float:
		var chosen := int(raw_selected)
		if chosen >= 0 and chosen < HOTBAR_SLOTS:
			inventory.selected = chosen
	var raw_slots: Variant = record.get("slots", [])
	if not (raw_slots is Array):
		return inventory
	var saved_slots: Array = raw_slots
	for index in range(mini(saved_slots.size(), SLOTS)):
		var entry: Variant = saved_slots[index]
		if not (entry is Dictionary):
			continue
		var slot: Dictionary = entry
		var raw_item: Variant = slot.get("item", NO_ITEM)
		var raw_count: Variant = slot.get("count", 0)
		if not ((raw_item is int or raw_item is float)
				and (raw_count is int or raw_count is float)):
			continue
		var item := int(raw_item)
		var count := int(raw_count)
		if count <= 0 or not ItemTable.has(item):
			continue
		var cap := ItemTable.stack_size(item)
		if cap <= 0:
			continue
		inventory.slots[index] = {"item": item, "count": mini(count, cap)}
	return inventory

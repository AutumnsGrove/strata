extends SceneTree

## S9: the stack inventory is pure state (D115, D116). Thirty-six slots — 0–8 the hotbar, 9–35
## the pack — one selected hotbar slot; items stack to their table size, add fills matching stacks
## before empty slots and reports what did not fit, consume takes from the selected slot, move
## merges or swaps, and the inventory round-trips through a saved record.
##
## Run: godot --headless --path . --script res://tests/inventory_test.gd

var _passed := 0
var _failed := 0
var _changes := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var inv := Inventory.new()
	inv.changed.connect(func() -> void: _changes += 1)

	_check("the inventory has 9 hotbar and 27 pack slots",
		Inventory.HOTBAR_SLOTS == 9 and Inventory.PACK_SLOTS == 27
		and Inventory.SLOTS == 36 and inv.slots.size() == 36, "got %d" % inv.slots.size())
	_check("a new inventory is empty", inv.total_of(BlockTable.STONE) == 0
		and inv.selected_item() == 0 and inv.selected_count() == 0)
	_check("the empty selected slot has no block", inv.selected_block() == BlockTable.AIR)
	_check("the first slot starts selected", inv.selected == 0)
	_check("nothing has emitted yet", _changes == 0, "changes %d" % _changes)

	# Selecting a hotbar slot.
	_check("selecting slot 2 succeeds", inv.select(2))
	_check("slot 2 is now selected", inv.selected == 2)
	_check("selecting emits a change", _changes == 1, "changes %d" % _changes)
	_check("selecting the same slot is quiet", inv.select(2) and _changes == 1)
	_check("selecting past the hotbar is refused", not inv.select(9) and inv.selected == 2)
	_check("selecting before the start is refused", not inv.select(-1) and inv.selected == 2)
	inv.select(8)
	inv.cycle(1)
	_check("cycling forward wraps to slot 1", inv.selected == 0, "selected %d" % inv.selected)
	inv.cycle(-1)
	_check("cycling backward wraps to the last slot", inv.selected == 8)
	inv.cycle(0)
	_check("cycling by zero is quiet", inv.selected == 8)

	# Adding stacks.
	_changes = 0
	_check("adding stone leaves nothing over", inv.add(BlockTable.STONE, 5) == 0)
	_check("the stone landed in the first empty slot",
		inv.item_at(0) == BlockTable.STONE and inv.count_at(0) == 5,
		"%d x %d" % [inv.item_at(0), inv.count_at(0)])
	_check("adding emits one change", _changes == 1, "changes %d" % _changes)
	_check("adding dirt takes the next empty slot",
		inv.add(BlockTable.DIRT, 3) == 0 and inv.item_at(1) == BlockTable.DIRT
		and inv.count_at(1) == 3)
	_check("adding to an existing stack tops it up first",
		inv.add(BlockTable.STONE, 4) == 0 and inv.count_at(0) == 9 and inv.count_at(2) == 0)
	_check("total_of counts every stack of the item", inv.total_of(BlockTable.STONE) == 9)
	_check("a full stack spills into the next slot",
		inv.add(BlockTable.STONE, 60) == 0
		and inv.count_at(0) == 64 and inv.count_at(2) == 5,
		"slot 0 %d, slot 2 %d" % [inv.count_at(0), inv.count_at(2)])
	_check("spilling emits a change", _changes == 4, "changes %d" % _changes)

	_check("an unknown item is refused and reported over", inv.add(200, 2) == 2
		and inv.total_of(200) == 0)
	_check("no item is refused", inv.add(0, 2) == 2)
	_check("a zero or negative count is refused quietly",
		inv.add(BlockTable.STONE, 0) == 0 and inv.add(BlockTable.STONE, -3) == -3
		and inv.count_at(0) == 64)

	# Consuming the selected stack.
	inv.select(0)
	_changes = 0
	_check("consuming from the selected stack succeeds", inv.consume_selected(64))
	_check("the emptied stack is gone", inv.count_at(0) == 0 and inv.item_at(0) == 0)
	_check("consuming emits a change", _changes == 1, "changes %d" % _changes)
	_check("consuming an empty slot is refused", not inv.consume_selected(1))
	inv.select(2)
	_changes = 0
	_check("consuming more than the stack holds is refused", not inv.consume_selected(10)
		and inv.count_at(2) == 5 and _changes == 0)
	_check("consuming part of a stack leaves the rest", inv.consume_selected(2)
		and inv.count_at(2) == 3)
	_check("a zero consume is refused", not inv.consume_selected(0) and inv.count_at(2) == 3)

	# Moving and merging.
	var pack := Inventory.from_dict({"slots": [
		{"item": BlockTable.STONE, "count": 20},
		{"item": BlockTable.STONE, "count": 30},
		{"item": BlockTable.DIRT, "count": 3},
	]})
	_check("a move into an empty slot moves the stack",
		pack.move(2, 9) and pack.item_at(9) == BlockTable.DIRT and pack.count_at(9) == 3
		and pack.item_at(2) == 0)
	_check("moving a stack onto a different item swaps them",
		pack.move(9, 1) and pack.item_at(1) == BlockTable.DIRT and pack.count_at(1) == 3
		and pack.item_at(9) == BlockTable.STONE and pack.count_at(9) == 30)
	_check("moving onto the same item merges when the target has room",
		pack.move(9, 0) and pack.count_at(0) == 50 and pack.item_at(9) == 0)
	var remainder := Inventory.from_dict({"slots": [
		{"item": BlockTable.STONE, "count": 50},
		{"item": BlockTable.STONE, "count": 30},
	]})
	_check("a merge that fills the target leaves the remainder behind",
		remainder.move(1, 0) and remainder.count_at(0) == 64 and remainder.count_at(1) == 16,
		"target %d source %d" % [remainder.count_at(0), remainder.count_at(1)])
	var full := Inventory.from_dict({"slots": [
		{"item": BlockTable.STONE, "count": 64},
		{"item": BlockTable.STONE, "count": 30},
	]})
	_check("moving onto a full stack of the same item is refused and changes nothing",
		not full.move(1, 0) and full.item_at(1) == BlockTable.STONE
		and full.count_at(1) == 30 and full.item_at(0) == BlockTable.STONE
		and full.count_at(0) == 64)
	_check("a move onto the same slot is refused", not full.move(0, 0))
	_check("a move outside the inventory is refused",
		not full.move(-1, 0) and not full.move(0, 36) and not full.move(0, -1))
	_check("a move between two empty slots changes nothing", not full.move(20, 21))

	# Assigning from the creative palette.
	inv.select(0)
	_changes = 0
	_check("the palette assigns to the selected slot", inv.assign(BlockTable.COBBLE))
	_check("the assigned slot holds one cobble",
		inv.item_at(0) == BlockTable.COBBLE and inv.count_at(0) == 1)
	_check("assigning emits a change", _changes == 1, "changes %d" % _changes)
	_check("assigning to an explicit hotbar slot works",
		inv.assign(BlockTable.SAND, 8) and inv.item_at(8) == BlockTable.SAND)
	_check("air cannot be assigned", not inv.assign(BlockTable.AIR))
	_check("the portal cannot be assigned", not inv.assign(BlockTable.PORTAL))
	_check("an unknown item cannot be assigned", not inv.assign(200))
	_check("a pack slot cannot be assigned by the palette", not inv.assign(BlockTable.STONE, 9))
	_check("an out-of-range slot cannot be assigned", not inv.assign(BlockTable.STONE, 36))
	_check("a refused assignment leaves the slot alone", inv.item_at(0) == BlockTable.COBBLE)

	# The creative starting hotbar.
	var creative := Inventory.creative_default()
	_check("the creative hotbar is the eight classic blocks and one empty slot",
		creative.item_at(0) == BlockTable.GRASS and creative.item_at(1) == BlockTable.DIRT
		and creative.item_at(2) == BlockTable.STONE and creative.item_at(3) == BlockTable.COBBLE
		and creative.item_at(4) == BlockTable.SAND and creative.item_at(5) == BlockTable.WOOD
		and creative.item_at(6) == BlockTable.LEAVES and creative.item_at(7) == BlockTable.WATER
		and creative.item_at(8) == 0 and creative.count_at(8) == 0)
	_check("the creative pack starts empty",
		creative.item_at(9) == 0 and creative.total_of(BlockTable.GRASS) == 1)
	_check("the creative hotbar selects grass", creative.selected_block() == BlockTable.GRASS)

	# Saved record round trip and tolerant loading.
	var saved := inv.to_dict()
	_check("a saved inventory names the selected slot", saved.get("selected") == 0, str(saved))
	_check("a saved inventory carries 36 slots",
		(saved.get("slots") as Array).size() == 36,
		"got %d" % (saved.get("slots") as Array).size())
	var restored := Inventory.from_dict(saved)
	var same := restored.selected == inv.selected
	for index in Inventory.SLOTS:
		if restored.item_at(index) != inv.item_at(index) \
				or restored.count_at(index) != inv.count_at(index):
			same = false
	_check("an inventory round-trips through its saved record", same)
	var empty_record := Inventory.new().to_dict()
	_check("an empty slot is saved as null", empty_record["slots"][0] == null,
		str(empty_record["slots"][0]))
	_check("nothing loads from a bad record",
		Inventory.from_dict(null).total_of(BlockTable.STONE) == 0
		and Inventory.from_dict("nope").selected == 0
		and Inventory.from_dict({"slots": "nope"}).slots.size() == 36)
	var messy := Inventory.from_dict({
		"selected": 99,
		"slots": [
			{"item": BlockTable.STONE, "count": 500},
			{"item": 200, "count": 3},
			{"item": BlockTable.DIRT, "count": 0},
			{"item": BlockTable.SAND, "count": -4},
			{"count": 5},
			"nope",
		],
	})
	_check("a bad selected slot falls back to the first", messy.selected == 0,
		"selected %d" % messy.selected)
	_check("an over-full stack is clamped to the stack size", messy.count_at(0) == 64,
		"got %d" % messy.count_at(0))
	_check("unknown items, zero counts and garbage slots are dropped",
		messy.item_at(1) == 0 and messy.item_at(2) == 0 and messy.item_at(3) == 0
		and messy.item_at(4) == 0 and messy.item_at(5) == 0)
	_check("missing slots stay empty",
		messy.item_at(35) == 0 and messy.slots.size() == 36)

	_finish()


func _finish() -> void:
	print("inventory_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

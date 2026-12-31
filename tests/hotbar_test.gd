extends SceneTree

## S3: the creative hotbar is pure state (D29, D73): nine slots, keys 1–9 select, wheel cycles
## with wrap, the palette assigns a block to the current slot, and the searchable palette lists
## blocks by name.
##
## Run: godot --headless --path . --script res://tests/hotbar_test.gd

var _passed := 0
var _failed := 0
var _changes := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var hotbar := Hotbar.new()
	hotbar.changed.connect(func() -> void: _changes += 1)
	_check("the hotbar has nine slots", hotbar.slots.size() == 9, "got %d" % hotbar.slots.size())
	_check("the first slot starts selected", hotbar.selected == 0)
	_check("the first slot starts on grass", hotbar.selected_block() == BlockTable.GRASS)
	_check("eight slots hold the classic earth blocks",
		hotbar.slots.count(BlockTable.AIR) == 1 and hotbar.slots.has(BlockTable.STONE)
		and hotbar.slots.has(BlockTable.WATER) and hotbar.slots.has(BlockTable.WOOD))

	_check("selecting slot 2 succeeds", hotbar.select(2))
	_check("slot 2 is stone", hotbar.selected == 2 and hotbar.selected_block() == BlockTable.STONE)
	_check("selecting a slot emits a change", _changes == 1, "changes %d" % _changes)
	_check("selecting the same slot is quiet", hotbar.select(2) and _changes == 1)
	_check("selecting past the end is refused", not hotbar.select(9) and hotbar.selected == 2)
	_check("selecting before the start is refused", not hotbar.select(-1) and hotbar.selected == 2)

	hotbar.select(8)
	hotbar.cycle(1)
	_check("cycling forward wraps to slot 1", hotbar.selected == 0, "selected %d" % hotbar.selected)
	hotbar.cycle(-1)
	_check("cycling backward wraps to the last slot", hotbar.selected == 8)
	_check("the empty slot holds air", hotbar.selected_block() == BlockTable.AIR)
	_check("cycling emits a change", _changes == 4, "changes %d" % _changes)

	hotbar.select(0)
	_check("the palette assigns to the current slot", hotbar.assign(BlockTable.COBBLE))
	_check("the current slot is now cobble", hotbar.selected_block() == BlockTable.COBBLE)
	_check("assigning emits a change", _changes == 6, "changes %d" % _changes)
	_check("assigning to an explicit slot works", hotbar.assign(BlockTable.SAND, 8))
	_check("the explicit slot holds sand", hotbar.slots[8] == BlockTable.SAND)
	_check("air cannot be assigned", not hotbar.assign(BlockTable.AIR))
	_check("an unknown block cannot be assigned", not hotbar.assign(200))
	_check("an out-of-range slot cannot be assigned", not hotbar.assign(BlockTable.STONE, 9))
	_check("a refused assignment leaves the slot alone", hotbar.selected_block() == BlockTable.COBBLE)

	var all := Hotbar.palette("")
	_check("the palette lists the thirteen placeable blocks", all.size() == 13, "got %d" % all.size())
	var names: Array[String] = []
	for id in all:
		names.append(BlockTable.name_of(id))
	_check("the palette is in name order",
		names == ["cobble", "dark brick", "dark metal", "dirt", "grass", "leaves", "machine",
			"path", "planks", "sand", "stone", "water", "wood"], str(names))
	_check("searching 'sto' finds stone",
		Hotbar.palette("sto").size() == 1 and Hotbar.palette("sto")[0] == BlockTable.STONE)
	_check("searching is case-insensitive", Hotbar.palette("ST") == Hotbar.palette("st"))
	_check("searching 'a' finds the blocks with an a",
		Hotbar.palette("a").size() >= 4, str(Hotbar.palette("a")))
	_check("searching nonsense finds nothing", Hotbar.palette("zzz").is_empty())
	_check("a blank search lists everything", Hotbar.palette("   ").size() == 13)
	_check("the portal block is kept out of the palette",
		not Hotbar.palette("").has(BlockTable.PORTAL))
	_check("the dark dimension blocks are in the palette",
		Hotbar.palette("").has(BlockTable.DARK_BRICK) and Hotbar.palette("").has(BlockTable.DARK_METAL)
		and Hotbar.palette("").has(BlockTable.MACHINE))

	_finish()


func _finish() -> void:
	print("hotbar_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

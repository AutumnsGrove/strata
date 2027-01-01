extends SceneTree

## S9 (D116, D117): the Minecraft-style survival inventory panel. A 9×3 pack grid sits above a
## gap and the 9-slot hotbar row, every slot is a beveled cell that maps back from its point,
## stack counts show only above one, block icons come from the item table's top tile, and clicks
## select a hotbar slot, swap a filled pack slot with the selected slot, or stash the selected
## stack in an empty pack slot.
##
## Run: godot --headless --path . --script res://tests/inventory_panel_test.gd

var _passed := 0
var _failed := 0
var _clicked: Array[int] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var inv := Inventory.from_dict({
		"selected": 0,
		"slots": [
			{"item": BlockTable.STONE, "count": 13},   # 0 hotbar
			{"item": BlockTable.GRASS, "count": 1},    # 1 hotbar
			null, null, null, null, null, null, null,
			{"item": BlockTable.DIRT, "count": 64},    # 9 pack
		],
	})
	var panel := InventoryPanel.new()
	panel.inventory = inv
	panel.slot_clicked.connect(func(slot: int) -> void: _clicked.append(slot))
	root.add_child(panel)
	await process_frame

	_check("the panel is a control", panel is Control)
	var size := InventoryPanel.panel_size()
	_check("the panel fits nine slots a row, three pack rows and the hotbar row",
		size == Vector2(352.0, 180.0), str(size))
	_check("the panel takes that size", panel.size == size, str(panel.size))
	_check("the panel draws icons crisp",
		panel.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)

	var bounds := Rect2(Vector2.ZERO, size)
	var all_inside := true
	var total_area := 0.0
	var seen_centres: Array[Vector2] = []
	for slot in range(Inventory.SLOTS):
		var rect := InventoryPanel.slot_rect(slot)
		if not bounds.encloses(rect) or rect.size != Vector2(36.0, 36.0):
			all_inside = false
		total_area += rect.get_area()
		for centre in seen_centres:
			if centre.distance_to(rect.get_center()) < 1.0:
				all_inside = false
		seen_centres.append(rect.get_center())
	_check("every slot is a 36-pixel square inside the panel", all_inside,
		"area %f" % total_area)
	_check("all thirty-six slots are distinct",
		seen_centres.size() == 36 and total_area == 36.0 * 36.0 * 36.0)

	# Pack rows 9–17, 18–26, 27–35 stack top to bottom; the hotbar 0–8 is the bottom row with a gap
	# above it.
	_check("pack slot 9 sits at the top-left", InventoryPanel.slot_rect(9).position == Vector2(14, 14),
		str(InventoryPanel.slot_rect(9).position))
	_check("pack slot 10 is one slot to the right",
		InventoryPanel.slot_rect(10).position == Vector2(50, 14))
	_check("pack slot 18 starts the second row",
		InventoryPanel.slot_rect(18).position == Vector2(14, 50))
	_check("pack slot 27 starts the third row",
		InventoryPanel.slot_rect(27).position == Vector2(14, 86))
	_check("hotbar slot 0 starts the bottom row",
		InventoryPanel.slot_rect(0).position == Vector2(14, 130),
		str(InventoryPanel.slot_rect(0).position))
	_check("hotbar slot 8 ends the bottom row",
		InventoryPanel.slot_rect(8).end == Vector2(338, 166),
		str(InventoryPanel.slot_rect(8).end))
	_check("a gap separates the pack from the hotbar",
		InventoryPanel.slot_rect(0).position.y - InventoryPanel.slot_rect(27).end.y == 8.0)

	# Points map back to their slots; padding and the gap map to nothing.
	var mapping_ok := true
	for slot in range(Inventory.SLOTS):
		if panel.slot_at(InventoryPanel.slot_rect(slot).get_center()) != slot:
			mapping_ok = false
	_check("every slot's centre maps back to it", mapping_ok)
	_check("a point in the padding is no slot", panel.slot_at(Vector2(3, 3)) == -1)
	_check("a point in the gap is no slot", panel.slot_at(Vector2(20, 126)) == -1)
	_check("an out-of-range slot has no rect", InventoryPanel.slot_rect(-1) == Rect2()
		and InventoryPanel.slot_rect(36) == Rect2())

	# Stacks, counts and icons.
	_check("the stone stack is on the panel", panel.item_at(0) == BlockTable.STONE
		and panel.count_at(0) == 13)
	_check("a stack above one shows its count", panel.count_text(0) == "13",
		panel.count_text(0))
	_check("a single item shows no count", panel.count_text(1) == "",
		panel.count_text(1))
	_check("an empty slot shows no count", panel.count_text(2) == "")
	_check("the full stack shows sixty-four", panel.count_text(9) == "64")
	_check("an item's icon is its top tile", panel.icon_tile(0) == "stone")
	_check("a full stack's icon is its block's", panel.icon_tile(9) == "dirt")
	_check("an empty slot has no icon", panel.icon_tile(2) == "")
	_check("the stone icon texture loads at sixteen pixels",
		panel._icon_texture("stone") != null
		and (panel._icon_texture("stone") as Texture2D).get_size() == Vector2(16, 16))
	_check("an unknown tile has no texture", panel._icon_texture("nope") == null)
	_check("the selected hotbar slot is marked", panel.is_selected_slot(0)
		and not panel.is_selected_slot(9) and not panel.is_selected_slot(1))
	inv.select(3)
	_check("the mark follows the selected slot", panel.is_selected_slot(3)
		and not panel.is_selected_slot(0))

	# Clicks through the real input route.
	_check("clicking a hotbar slot selects it", _click(panel, 1)
		and inv.selected == 1 and _clicked[-1] == 1)
	_click(panel, 0)
	_check("clicking the stone stack selects it", inv.selected == 0)
	_check("clicking a filled pack slot swaps it with the selected slot", _click(panel, 9)
		and inv.item_at(0) == BlockTable.DIRT and inv.count_at(0) == 64
		and inv.item_at(9) == BlockTable.STONE and inv.count_at(9) == 13,
		"slot 0 %d x%d, slot 9 %d x%d" % [inv.item_at(0), inv.count_at(0),
			inv.item_at(9), inv.count_at(9)])
	_check("the swap redraws the panel's counts", panel.count_text(9) == "13")
	inv.select(1)
	_check("clicking an empty pack slot stashes the selected stack there", _click(panel, 20)
		and inv.item_at(20) == BlockTable.GRASS and inv.count_at(20) == 1
		and inv.item_at(1) == Inventory.NO_ITEM)
	_check("clicking the padding does nothing", not _click_point(panel, Vector2(3, 3)))
	var selected_before := inv.selected
	_check("a right click does nothing", not _click_point(panel, InventoryPanel.slot_rect(3)
		.get_center(), MOUSE_BUTTON_RIGHT) and inv.selected == selected_before)

	# Hover follows the mouse and clears when it leaves the panel.
	_move_mouse(panel, InventoryPanel.slot_rect(9).get_center())
	_check("moving over a slot hovers it", panel.hovered == 9, "hovered %d" % panel.hovered)
	_move_mouse(panel, Vector2(3, 3))
	_check("moving off the slots clears the hover", panel.hovered == -1)
	_move_mouse(panel, InventoryPanel.slot_rect(0).get_center())
	panel.notification(Control.NOTIFICATION_MOUSE_EXIT)
	_check("leaving the panel clears the hover", panel.hovered == -1)

	# A bare panel with no inventory is harmless.
	var bare := InventoryPanel.new()
	root.add_child(bare)
	await process_frame
	_check("a bare panel shows nothing",
		bare.item_at(0) == Inventory.NO_ITEM and bare.count_text(0) == ""
		and bare.icon_tile(0) == "" and not bare.click_slot(0))
	_check("a bare panel refuses bad slots", not bare.click_slot(-1) and not bare.click_slot(36))
	inv.select(0)
	_check("out-of-range clicks are refused", not panel.click_slot(-1) and not panel.click_slot(36))
	_check("cannot select a pack slot as the hotbar", inv.selected == 0)

	panel.queue_free()
	bare.queue_free()
	await process_frame
	_finish()


func _click(panel: InventoryPanel, slot: int) -> bool:
	return _click_point(panel, InventoryPanel.slot_rect(slot).get_center())


func _click_point(panel: InventoryPanel, point: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> bool:
	var before := _clicked.size()
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = point
	panel._gui_input(event)
	return _clicked.size() > before


func _move_mouse(panel: InventoryPanel, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	panel._gui_input(event)


func _finish() -> void:
	print("inventory_panel_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

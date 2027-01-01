extends SceneTree

## S3: the HUD shows the nine-slot hotbar with the current slot marked, keys 1–9 select, the wheel
## cycles, E opens the searchable palette and choosing a block assigns it to the current slot
## (D29, D73, D75).
##
## Run: godot --headless --path . --script res://tests/hud_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	await process_frame

	_check("the hud owns a hotbar", hud.inventory != null)
	_check("the hud shows the dimension name", hud.dimension_label != null
		and hud.dimension_label.text == "Overworld",
		hud.dimension_label.text if hud.dimension_label != null else "")
	hud.set_dimension("The Dark")
	_check("the dimension label follows the active dimension", hud.dimension_label.text == "The Dark")
	_check("the open_palette action is mapped", InputMap.has_action("open_palette"))
	_check("the hotbar shows nine slots", hud.slot_labels.size() == 9,
		"got %d" % hud.slot_labels.size())
	_check("slot 1 is labelled grass", hud.slot_labels[0].text.find("grass") >= 0,
		hud.slot_labels[0].text)
	_check("slot 9 is labelled empty", hud.slot_labels[8].text.find("empty") >= 0,
		hud.slot_labels[8].text)
	_check("the first slot starts marked", bool(hud.slot_labels[0].get_meta("selected", false)))
	_check("only one slot is marked", _marked_slots(hud) == 1, "marked %d" % _marked_slots(hud))

	hud.inventory.select(2)
	_check("selecting a slot moves the mark", bool(hud.slot_labels[2].get_meta("selected", false))
		and not bool(hud.slot_labels[0].get_meta("selected", false)))
	_check("slot 3 is labelled stone", hud.slot_labels[2].text.find("stone") >= 0,
		hud.slot_labels[2].text)

	# Keys 1-9 select a slot.
	_press_key(hud, KEY_5)
	_check("pressing 5 selects the fifth slot", hud.inventory.selected == 4,
		"selected %d" % hud.inventory.selected)
	_check("the fifth slot is labelled sand", hud.slot_labels[4].text.find("sand") >= 0,
		hud.slot_labels[4].text)
	_press_key(hud, KEY_9)
	_check("pressing 9 selects the empty slot", hud.inventory.selected == 8)

	# The wheel cycles with wrap.
	_press_wheel(hud, MOUSE_BUTTON_WHEEL_DOWN)
	_check("the wheel down wraps to slot 1", hud.inventory.selected == 0,
		"selected %d" % hud.inventory.selected)
	_press_wheel(hud, MOUSE_BUTTON_WHEEL_UP)
	_check("the wheel up wraps back to the last slot", hud.inventory.selected == 8)

	# The palette opens with E, filters as you type, and assigns the chosen block.
	_check("the palette starts hidden", not hud.palette_open)
	_press_key(hud, KEY_E)
	_check("E opens the palette", hud.palette_open)
	_check("the palette is visible", hud.palette_center.visible)
	_check("the open palette lists every block", hud.palette_buttons.size() == 13,
		"got %d" % hud.palette_buttons.size())
	hud.search_field.text = "sto"
	hud._refresh_palette()
	_check("searching 'sto' narrows the palette to stone", hud.palette_buttons.size() == 1
		and hud.palette_buttons[0].text == "stone",
		"%d buttons" % hud.palette_buttons.size())
	hud.palette_buttons[0].pressed.emit()
	_check("choosing a block assigns it to the current slot",
		hud.inventory.selected_block() == BlockTable.STONE)
	_check("choosing a block closes the palette", not hud.palette_open)
	_check("the slot label follows the assignment",
		hud.slot_labels[8].text.find("stone") >= 0, hud.slot_labels[8].text)

	_press_key(hud, KEY_E)
	hud.search_field.text = "zzz"
	hud._refresh_palette()
	_check("a search with no matches shows no buttons", hud.palette_buttons.is_empty())
	hud.search_field.text = ""
	hud._refresh_palette()
	_check("clearing the search shows every block again", hud.palette_buttons.size() == 13)
	_press_key(hud, KEY_ESCAPE)
	_check("Escape closes the palette", not hud.palette_open)
	_check("the palette is hidden again", not hud.palette_center.visible)

	# While the palette is open, keys do not change the hotbar.
	hud.inventory.select(0)
	_press_key(hud, KEY_E)
	_press_key(hud, KEY_3)
	_check("number keys do nothing while the palette is open", hud.inventory.selected == 0,
		"selected %d" % hud.inventory.selected)
	hud.close_palette()

	_check("the hud shows a palette search field", hud.search_field != null)
	_check("the palette search field has a placeholder", hud.search_field.placeholder_text != "")

	hud.queue_free()
	await process_frame
	_finish()


func _press_key(hud: Hud, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	hud._unhandled_input(event)


func _press_wheel(hud: Hud, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	hud._unhandled_input(event)


func _marked_slots(hud: Hud) -> int:
	var count := 0
	for label in hud.slot_labels:
		if bool(label.get_meta("selected", false)):
			count += 1
	return count


func _finish() -> void:
	print("hud_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

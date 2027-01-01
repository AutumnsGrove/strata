class_name Hud
extends CanvasLayer

## S3/S9: the hotbar, palette and inventory on screen (D29, D73, D75, D116), over the inventory's
## slots. A bottom bar of nine slot labels with the current slot marked; keys 1–9 select and the
## mouse wheel cycles. E opens the searchable block palette in creative (assigning a block to the
## current slot) and the item-stack inventory panel in survival (pack slots swap with the selected
## hotbar slot, hotbar slots select). The mode label sits under the dimension name and survival
## hotbar labels show stack counts. Simple text on purpose — the D37 pixel-art HUD waits.

const SLOT_WIDTH := 96

var inventory: Inventory
var slot_labels: Array[Label] = []
var palette_center: CenterContainer
var palette_panel: PanelContainer
var search_field: LineEdit
var palette_list: VBoxContainer
var palette_buttons: Array[Button] = []
var palette_open := false
var inventory_center: CenterContainer
var inventory_panel: PanelContainer
var inventory_buttons: Array[Button] = []
var inventory_open := false
var dimension_label: Label
var mode_label: Label
## The active game mode (D116); creative is the default for a bare HUD in tests.
var mode: String = ModeTable.CREATIVE


func _ready() -> void:
	if inventory == null:
		inventory = Inventory.creative_default()
	inventory.changed.connect(_refresh)
	_build()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if palette_open or inventory_open:
			if key.keycode == KEY_ESCAPE:
				close_palette()
				close_inventory()
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("open_palette") or key.keycode == KEY_E:
			if mode == ModeTable.SURVIVAL:
				open_inventory()
			else:
				open_palette()
			get_viewport().set_input_as_handled()
			return
		if key.keycode >= KEY_1 and key.keycode <= KEY_9:
			inventory.select(key.keycode - KEY_1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not palette_open and not inventory_open:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			inventory.cycle(-1)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			inventory.cycle(1)


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	dimension_label = Label.new()
	dimension_label.name = "Dimension"
	dimension_label.position = Vector2(14, 10)
	dimension_label.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0))
	dimension_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	dimension_label.add_theme_constant_override("outline_size", 4)
	dimension_label.text = DimensionTable.name_of(DimensionTable.OVERWORLD)
	root.add_child(dimension_label)

	mode_label = Label.new()
	mode_label.name = "Mode"
	mode_label.position = Vector2(14, 36)
	mode_label.add_theme_color_override("font_color", Color(0.9, 0.92, 1.0))
	mode_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	mode_label.add_theme_constant_override("outline_size", 4)
	mode_label.text = ModeTable.name_of(mode)
	root.add_child(mode_label)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(column)

	var bar_panel := PanelContainer.new()
	bar_panel.name = "SlotBar"
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.0, 0.0, 0.0, 0.45)
	bar_style.content_margin_left = 8.0
	bar_style.content_margin_right = 8.0
	bar_style.content_margin_top = 4.0
	bar_style.content_margin_bottom = 4.0
	bar_panel.add_theme_stylebox_override("panel", bar_style)
	column.add_child(bar_panel)

	var bar := HBoxContainer.new()
	bar.name = "Slots"
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_panel.add_child(bar)
	for index in Inventory.HOTBAR_SLOTS:
		var label := Label.new()
		label.name = "Slot%d" % (index + 1)
		label.custom_minimum_size = Vector2(SLOT_WIDTH, 26)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bar.add_child(label)
		slot_labels.append(label)

	palette_center = CenterContainer.new()
	palette_center.name = "Palette"
	palette_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	palette_center.visible = false
	root.add_child(palette_center)

	palette_panel = PanelContainer.new()
	palette_panel.name = "PalettePanel"
	var palette_style := StyleBoxFlat.new()
	palette_style.bg_color = Color(0.08, 0.1, 0.14, 0.92)
	palette_style.content_margin_left = 12.0
	palette_style.content_margin_right = 12.0
	palette_style.content_margin_top = 10.0
	palette_style.content_margin_bottom = 10.0
	palette_panel.add_theme_stylebox_override("panel", palette_style)
	palette_center.add_child(palette_panel)

	var palette_box := VBoxContainer.new()
	palette_box.custom_minimum_size = Vector2(320.0, 320.0)
	palette_panel.add_child(palette_box)

	var title := Label.new()
	title.name = "Title"
	title.text = "Block palette — Esc to close"
	palette_box.add_child(title)

	search_field = LineEdit.new()
	search_field.name = "Search"
	search_field.placeholder_text = "Search blocks"
	search_field.text_changed.connect(func(_text: String) -> void: _refresh_palette())
	palette_box.add_child(search_field)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(300.0, 230.0)
	palette_box.add_child(scroll)

	palette_list = VBoxContainer.new()
	palette_list.name = "Blocks"
	palette_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(palette_list)

	inventory_center = CenterContainer.new()
	inventory_center.name = "Inventory"
	inventory_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	inventory_center.visible = false
	root.add_child(inventory_center)

	inventory_panel = PanelContainer.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.add_theme_stylebox_override("panel", palette_style)
	inventory_center.add_child(inventory_panel)

	var inventory_box := VBoxContainer.new()
	inventory_box.name = "InventoryBox"
	inventory_box.add_theme_constant_override("separation", 6)
	inventory_panel.add_child(inventory_box)

	var inventory_title := Label.new()
	inventory_title.name = "Title"
	inventory_title.text = "Inventory — Esc to close"
	inventory_box.add_child(inventory_title)

	var inventory_hint := Label.new()
	inventory_hint.name = "Hint"
	inventory_hint.text = "Click a pack slot to swap it with the selected hotbar slot"
	inventory_box.add_child(inventory_hint)

	var pack_grid := GridContainer.new()
	pack_grid.name = "Pack"
	pack_grid.columns = Inventory.HOTBAR_SLOTS
	inventory_box.add_child(pack_grid)

	var hotbar_grid := GridContainer.new()
	hotbar_grid.name = "Hotbar"
	hotbar_grid.columns = Inventory.HOTBAR_SLOTS
	inventory_box.add_child(hotbar_grid)

	inventory_buttons.resize(Inventory.SLOTS)
	for index in range(Inventory.PACK_SLOTS):
		var pack_slot := Inventory.HOTBAR_SLOTS + index
		inventory_buttons[pack_slot] = _make_slot_button(pack_slot, pack_grid)
	for hotbar_slot in range(Inventory.HOTBAR_SLOTS):
		inventory_buttons[hotbar_slot] = _make_slot_button(hotbar_slot, hotbar_grid)


func _refresh() -> void:
	for index in slot_labels.size():
		var label := slot_labels[index]
		var chosen := index == inventory.selected
		var text := _slot_text(index)
		label.text = "%s%d %s" % ["▸ " if chosen else "  ", index + 1, text]
		label.set_meta("selected", chosen)
		label.add_theme_color_override("font_color",
			Color(1.0, 0.95, 0.55) if chosen else Color(0.82, 0.84, 0.88))
	_refresh_inventory()


## Switch the HUD to the active mode (D116): the label names it, the hotbar shows counts in
## survival, and any open palette or inventory panel closes.
func set_mode(new_mode: String) -> void:
	mode = new_mode
	if mode_label != null:
		mode_label.text = ModeTable.name_of(mode)
	close_palette()
	close_inventory()
	_refresh()


## Show which dimension the player is in (D107).
func set_dimension(dimension_name: String) -> void:
	if dimension_label != null:
		dimension_label.text = dimension_name


func open_palette() -> void:
	palette_open = true
	palette_center.visible = true
	search_field.text = ""
	_refresh_palette()
	_release_mouse()
	search_field.grab_focus()


func close_palette() -> void:
	palette_open = false
	palette_center.visible = false
	_release_mouse()


## Open the item-stack inventory panel (survival's E, D116).
func open_inventory() -> void:
	inventory_open = true
	inventory_center.visible = true
	_refresh_inventory()
	_release_mouse()


func close_inventory() -> void:
	inventory_open = false
	inventory_center.visible = false
	_release_mouse()


func _release_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if palette_open or inventory_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh_palette() -> void:
	for button in palette_buttons:
		palette_list.remove_child(button)
		button.queue_free()
	palette_buttons.clear()
	for id in ItemTable.blocks(search_field.text):
		var button := Button.new()
		button.text = BlockTable.name_of(id)
		button.pressed.connect(func() -> void: _choose(id))
		palette_list.add_child(button)
		palette_buttons.append(button)


func _slot_text(index: int) -> String:
	var item := inventory.item_at(index)
	if item == Inventory.NO_ITEM:
		return "empty"
	var item_name := ItemTable.name_of(item)
	if mode == ModeTable.SURVIVAL:
		return "%s x%d" % [item_name, inventory.count_at(index)]
	return item_name


func _make_slot_button(slot: int, parent: GridContainer) -> Button:
	var button := Button.new()
	button.name = "Slot%d" % (slot + 1)
	button.custom_minimum_size = Vector2(76.0, 30.0)
	button.pressed.connect(func() -> void: _on_inventory_slot(slot))
	parent.add_child(button)
	return button


func _refresh_inventory() -> void:
	for slot in range(inventory_buttons.size()):
		var button := inventory_buttons[slot]
		if button == null:
			continue
		var chosen := slot < Inventory.HOTBAR_SLOTS and slot == inventory.selected
		var item := inventory.item_at(slot)
		var stack_text := "—" if item == Inventory.NO_ITEM else "%s x%d" % [
			ItemTable.name_of(item), inventory.count_at(slot)]
		button.text = "%s%d %s" % ["▸ " if chosen else "", slot + 1, stack_text]
		button.set_meta("selected", chosen)


func _on_inventory_slot(slot: int) -> void:
	if slot < Inventory.HOTBAR_SLOTS:
		inventory.select(slot)
	elif inventory.item_at(slot) == Inventory.NO_ITEM:
		inventory.move(inventory.selected, slot)
	else:
		inventory.move(slot, inventory.selected)
	_refresh_inventory()


func _choose(block_id: int) -> void:
	inventory.assign(block_id)
	close_palette()

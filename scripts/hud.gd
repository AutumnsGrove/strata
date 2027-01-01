class_name Hud
extends CanvasLayer

## S3/S9: the hotbar, palette and inventory on screen (D29, D73, D75, D116, D117), over the
## inventory's slots. A bottom bar of nine slot labels with the current slot marked; keys 1–9
## select and the mouse wheel cycles. E opens the searchable block palette in creative (assigning
## a block to the current slot) and the Minecraft-style `InventoryPanel` in survival, which hides
## the bottom bar while it is open. The mode label sits under the dimension name and survival
## hotbar labels show stack counts. The bottom bar stays text until the D37 pixel-art HUD.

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
var inventory_panel: InventoryPanel
var inventory_hint: Label
var slot_bar: PanelContainer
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

	slot_bar = PanelContainer.new()
	slot_bar.name = "SlotBar"
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.0, 0.0, 0.0, 0.45)
	bar_style.content_margin_left = 8.0
	bar_style.content_margin_right = 8.0
	bar_style.content_margin_top = 4.0
	bar_style.content_margin_bottom = 4.0
	slot_bar.add_theme_stylebox_override("panel", bar_style)
	column.add_child(slot_bar)

	var bar := HBoxContainer.new()
	bar.name = "Slots"
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_bar.add_child(bar)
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

	var inventory_column := VBoxContainer.new()
	inventory_column.name = "InventoryColumn"
	inventory_column.add_theme_constant_override("separation", 8)
	inventory_center.add_child(inventory_column)

	inventory_panel = InventoryPanel.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.inventory = inventory
	inventory_column.add_child(inventory_panel)

	inventory_hint = Label.new()
	inventory_hint.name = "Hint"
	inventory_hint.text = "Esc to close — click a pack slot to swap it with the selected hotbar slot"
	inventory_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_hint.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	inventory_hint.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	inventory_hint.add_theme_constant_override("outline_size", 4)
	inventory_column.add_child(inventory_hint)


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


## Open the Minecraft-style inventory panel (survival's E, D116, D117). The bottom hotbar bar
## hides while the panel is open, as the panel carries the hotbar row itself.
func open_inventory() -> void:
	inventory_open = true
	inventory_center.visible = true
	if slot_bar != null:
		slot_bar.visible = false
	_refresh_inventory()
	_release_mouse()


func close_inventory() -> void:
	inventory_open = false
	inventory_center.visible = false
	if slot_bar != null:
		slot_bar.visible = true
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


func _refresh_inventory() -> void:
	if inventory_panel != null:
		inventory_panel.queue_redraw()


func _choose(block_id: int) -> void:
	inventory.assign(block_id)
	close_palette()

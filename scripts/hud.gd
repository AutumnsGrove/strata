class_name Hud
extends CanvasLayer

## S3: the hotbar and palette on screen (D29, D73, D75), now over the inventory's hotbar slots
## (D116). A bottom bar of nine slot labels with the current slot marked; keys 1–9 select, the
## mouse wheel cycles, and E opens a searchable palette that assigns a block to the current slot.
## Simple text labels on purpose — the D37 pixel-art HUD waits for survival.

const SLOT_WIDTH := 96

var inventory: Inventory
var slot_labels: Array[Label] = []
var palette_center: CenterContainer
var palette_panel: PanelContainer
var search_field: LineEdit
var palette_list: VBoxContainer
var palette_buttons: Array[Button] = []
var palette_open := false
var dimension_label: Label


func _ready() -> void:
	if inventory == null:
		inventory = Inventory.creative_default()
	inventory.changed.connect(_refresh)
	_build()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if palette_open:
			if key.keycode == KEY_ESCAPE:
				close_palette()
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("open_palette") or key.keycode == KEY_E:
			open_palette()
			get_viewport().set_input_as_handled()
			return
		if key.keycode >= KEY_1 and key.keycode <= KEY_9:
			inventory.select(key.keycode - KEY_1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not palette_open:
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


func _refresh() -> void:
	for index in slot_labels.size():
		var label := slot_labels[index]
		var chosen := index == inventory.selected
		label.text = "%s%d %s" % ["▸ " if chosen else "  ", index + 1, _slot_name(index)]
		label.set_meta("selected", chosen)
		label.add_theme_color_override("font_color",
			Color(1.0, 0.95, 0.55) if chosen else Color(0.82, 0.84, 0.88))


## Show which dimension the player is in (D107).
func set_dimension(dimension_name: String) -> void:
	if dimension_label != null:
		dimension_label.text = dimension_name


func open_palette() -> void:
	palette_open = true
	palette_center.visible = true
	search_field.text = ""
	_refresh_palette()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	search_field.grab_focus()


func close_palette() -> void:
	palette_open = false
	palette_center.visible = false
	if DisplayServer.get_name() != "headless":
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


func _slot_name(index: int) -> String:
	var item := inventory.item_at(index)
	if item == Inventory.NO_ITEM:
		return "empty"
	return ItemTable.name_of(item)


func _choose(block_id: int) -> void:
	inventory.assign(block_id)
	close_palette()

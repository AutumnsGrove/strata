class_name WorldList
extends CanvasLayer

## S4: the D28 world list screen (D87, D91). Saved worlds on the left with Load and Delete, and a
## New world form on the right: name, seed (blank picks a random one), terrain style, mode and keep
## inventory. S9 (D116) turns survival on as a real choice; the cliffs & floating islands terrain
## style (D18) is still listed disabled rather than faked. Choosing or creating a world emits
## `world_chosen` with its metadata.

signal world_chosen(meta: Dictionary)

var store: WorldStore
var rows_container: VBoxContainer
var row_labels: Array[Label] = []
var load_buttons: Array[Button] = []
var delete_buttons: Array[Button] = []
var empty_label: Label
var name_field: LineEdit
var seed_field: LineEdit
var terrain_option: OptionButton
var mode_option: OptionButton
var keep_inventory_check: CheckBox
var create_button: Button
var error_label: Label


func setup(world_store: WorldStore) -> void:
	store = world_store
	if is_inside_tree():
		_refresh()


func _ready() -> void:
	_build()
	_refresh()


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.06, 0.08, 0.12, 0.88)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	root.add_child(margin)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)

	var title := Label.new()
	title.name = "Title"
	title.text = "Strata — worlds"
	title.add_theme_font_size_override("font_size", 30)
	column.add_child(title)

	var body := HBoxContainer.new()
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 32)
	column.add_child(body)

	# Left: saved worlds.
	var worlds_panel := PanelContainer.new()
	worlds_panel.name = "SavedWorlds"
	worlds_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	worlds_panel.add_theme_stylebox_override("panel", _panel_style())
	body.add_child(worlds_panel)
	var worlds_box := VBoxContainer.new()
	worlds_box.add_theme_constant_override("separation", 8)
	worlds_panel.add_child(worlds_box)
	var worlds_title := Label.new()
	worlds_title.text = "Saved worlds"
	worlds_title.add_theme_font_size_override("font_size", 20)
	worlds_box.add_child(worlds_title)
	empty_label = Label.new()
	empty_label.name = "Empty"
	empty_label.text = "No worlds yet — create one on the right."
	worlds_box.add_child(empty_label)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 320)
	worlds_box.add_child(scroll)
	rows_container = VBoxContainer.new()
	rows_container.name = "Rows"
	rows_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_container.add_theme_constant_override("separation", 6)
	scroll.add_child(rows_container)

	# Right: new world form.
	var form_panel := PanelContainer.new()
	form_panel.name = "NewWorld"
	form_panel.custom_minimum_size = Vector2(380, 0)
	form_panel.add_theme_stylebox_override("panel", _panel_style())
	body.add_child(form_panel)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 8)
	form_panel.add_child(form)
	var form_title := Label.new()
	form_title.text = "New world"
	form_title.add_theme_font_size_override("font_size", 20)
	form.add_child(form_title)

	form.add_child(_small_label("Name"))
	name_field = LineEdit.new()
	name_field.name = "Name"
	name_field.placeholder_text = "World name"
	form.add_child(name_field)

	form.add_child(_small_label("Seed"))
	seed_field = LineEdit.new()
	seed_field.name = "Seed"
	seed_field.placeholder_text = "Leave blank for a random seed"
	form.add_child(seed_field)

	form.add_child(_small_label("Terrain"))
	terrain_option = OptionButton.new()
	terrain_option.name = "Terrain"
	terrain_option.add_item("Rolling hills", 0)
	terrain_option.add_item("Cliffs & floating islands (later)", 1)
	terrain_option.set_item_disabled(1, true)
	form.add_child(terrain_option)

	form.add_child(_small_label("Mode"))
	mode_option = OptionButton.new()
	mode_option.name = "Mode"
	for id in ModeTable.ids():
		mode_option.add_item(ModeTable.name_of(id))
		mode_option.set_item_metadata(mode_option.item_count - 1, id)
	form.add_child(mode_option)

	keep_inventory_check = CheckBox.new()
	keep_inventory_check.name = "KeepInventory"
	keep_inventory_check.text = "Keep inventory on death"
	form.add_child(keep_inventory_check)

	create_button = Button.new()
	create_button.name = "Create"
	create_button.text = "Create world"
	create_button.pressed.connect(_on_create)
	form.add_child(create_button)

	error_label = Label.new()
	error_label.name = "Error"
	error_label.visible = false
	error_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
	form.add_child(error_label)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.13, 0.18, 0.94)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style


func _small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.8, 0.84, 0.9))
	return label


func _refresh() -> void:
	row_labels.clear()
	load_buttons.clear()
	delete_buttons.clear()
	if rows_container == null:
		return
	for child in rows_container.get_children():
		rows_container.remove_child(child)
		child.queue_free()
	var worlds: Array[Dictionary] = [] if store == null else store.list()
	empty_label.visible = worlds.is_empty()
	for meta in worlds:
		var id := str(meta["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var label := Label.new()
		label.text = "%s — seed %d, %s" % [meta["name"], meta["seed"],
			ModeTable.name_of(str(meta["mode"]))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var load_button := Button.new()
		load_button.text = "Load"
		load_button.pressed.connect(func() -> void: _on_load(id))
		row.add_child(load_button)
		var delete_button := Button.new()
		delete_button.text = "Delete"
		delete_button.pressed.connect(func() -> void: _on_delete(id))
		row.add_child(delete_button)
		rows_container.add_child(row)
		row_labels.append(label)
		load_buttons.append(load_button)
		delete_buttons.append(delete_button)


func _on_load(id: String) -> void:
	if store == null:
		return
	var meta := store.load_meta(id)
	if meta.is_empty():
		_show_error("That world could not be loaded.")
		return
	world_chosen.emit(meta)


func _on_delete(id: String) -> void:
	if store == null:
		return
	if not store.delete(id):
		_show_error("That world could not be deleted.")
		return
	_refresh()


func _on_create() -> void:
	if store == null:
		return
	var world_name := name_field.text.strip_edges()
	if world_name == "":
		_show_error("Give the world a name.")
		return
	var seed := 0
	var seed_text := seed_field.text.strip_edges()
	if seed_text == "":
		seed = randi()
	elif seed_text.is_valid_int():
		seed = seed_text.to_int()
	else:
		_show_error("The seed must be a whole number.")
		return
	var chosen_mode := ModeTable.CREATIVE
	if mode_option.selected >= 0:
		chosen_mode = str(mode_option.get_item_metadata(mode_option.selected))
	var meta := store.create({
		"name": world_name,
		"seed": seed,
		"terrain": "hills",
		"mode": chosen_mode,
		"keep_inventory": keep_inventory_check.button_pressed,
	})
	if meta.is_empty():
		_show_error("That world could not be created.")
		return
	error_label.visible = false
	_refresh()
	world_chosen.emit(meta)


func _show_error(message: String) -> void:
	error_label.text = message
	error_label.visible = true

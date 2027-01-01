extends SceneTree

## S4: the D28 world list screen (D91): saved worlds with Load and Delete, and a New world form
## with name, seed, terrain style, mode and keep inventory. Options that wait for later rungs are
## shown disabled rather than faked; a blank seed picks a random one; choosing a world emits
## `world_chosen` with its metadata.
##
## Run: godot --headless --path . --script res://tests/world_list_test.gd

const TEMP_DIR := "user://world_list_test.tmp"

var _passed := 0
var _failed := 0
var _chosen: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_wipe(TEMP_DIR)
	var store := WorldStore.new(TEMP_DIR)

	# Empty store: the list says so.
	var empty_list := WorldList.new()
	empty_list.setup(store)
	root.add_child(empty_list)
	await process_frame
	_check("an empty list shows the empty message", empty_list.empty_label.visible
		and empty_list.empty_label.text.find("No worlds") >= 0, empty_list.empty_label.text)
	_check("an empty list has no rows", empty_list.load_buttons.is_empty())
	empty_list.queue_free()
	await process_frame

	store.create({"name": "Harbour", "seed": 11, "terrain": "hills", "mode": "creative",
		"keep_inventory": false})
	store.create({"name": "Quarry", "seed": 22, "terrain": "hills", "mode": "creative",
		"keep_inventory": true})

	var list := WorldList.new()
	list.setup(store)
	list.world_chosen.connect(func(meta: Dictionary) -> void: _chosen.append(meta))
	root.add_child(list)
	await process_frame

	_check("the list shows every saved world", list.load_buttons.size() == 2,
		"got %d" % list.load_buttons.size())
	_check("the list hides the empty message", not list.empty_label.visible)
	_check("rows are in name order", list.row_labels[0].text.find("Harbour") >= 0
		and list.row_labels[1].text.find("Quarry") >= 0)
	_check("a row shows the seed", list.row_labels[0].text.find("11") >= 0,
		list.row_labels[0].text)
	_check("the terrain style offers rolling hills first",
		list.terrain_option.get_item_text(0) == "Rolling hills")
	_check("the cliff terrain style is shown as later",
		list.terrain_option.item_count == 2 and list.terrain_option.is_item_disabled(1))
	_check("the mode offers creative first", list.mode_option.get_item_text(0) == "Creative")
	_check("the mode offers survival as a real choice",
		list.mode_option.item_count == 2 and not list.mode_option.is_item_disabled(1)
		and list.mode_option.get_item_text(1) == "Survival")

	# Load a world.
	list.load_buttons[0].pressed.emit()
	_check("loading a row emits the world's metadata", _chosen.size() == 1
		and _chosen[0].get("id") == "harbour" and _chosen[0].get("seed") == 11, str(_chosen))

	# Create a world.
	list.name_field.text = "Fresh Start"
	list.seed_field.text = "42"
	list.create_button.pressed.emit()
	_check("creating a world emits its metadata", _chosen.size() == 2
		and _chosen[1].get("name") == "Fresh Start" and _chosen[1].get("seed") == 42, str(_chosen))
	_check("the created world uses the hills terrain", _chosen[1].get("terrain") == "hills")
	_check("the created world is creative", _chosen[1].get("mode") == "creative")
	_check("keep inventory defaults off", _chosen[1].get("keep_inventory") == false)
	_check("the created world is saved on disk", store.list().size() == 3)
	_check("the list refreshed after creating", list.load_buttons.size() == 3,
		"got %d" % list.load_buttons.size())

	# A blank seed picks a random one; keep inventory is stored when ticked.
	list.name_field.text = "Lucky"
	list.seed_field.text = ""
	list.keep_inventory_check.button_pressed = true
	list.create_button.pressed.emit()
	_check("a blank seed picks a seed", _chosen.size() == 3 and _chosen[2].get("seed") is int)
	_check("keep inventory is stored when ticked", _chosen[2].get("keep_inventory") == true)
	list.keep_inventory_check.button_pressed = false

	# S9: survival is a real mode choice (D116).
	list.mode_option.select(1)
	list.name_field.text = "Hard Times"
	list.seed_field.text = "7"
	list.create_button.pressed.emit()
	_check("survival can be chosen when creating a world", _chosen.size() == 4
		and _chosen[3].get("mode") == "survival",
		str(_chosen[3]) if _chosen.size() > 3 else "")
	var shows_survival := false
	for row_label in list.row_labels:
		if row_label.text.find("Survival") >= 0:
			shows_survival = true
	_check("a survival world is listed with its mode", shows_survival)
	list.mode_option.select(0)

	# Bad input is refused with a message and emits nothing.
	var before := _chosen.size()
	list.name_field.text = "   "
	list.seed_field.text = "5"
	list.create_button.pressed.emit()
	_check("a blank name is refused with a message", _chosen.size() == before
		and list.error_label.visible and list.error_label.text.find("name") >= 0,
		list.error_label.text)
	list.name_field.text = "Bad Seed"
	list.seed_field.text = "not a number"
	list.create_button.pressed.emit()
	_check("a non-numeric seed is refused with a message", _chosen.size() == before
		and list.error_label.text.find("seed") >= 0, list.error_label.text)
	_check("refused input creates no world", store.list().size() == 5,
		"got %d" % store.list().size())

	# Delete a world.
	var rows_before := list.load_buttons.size()
	var doomed: Dictionary = store.list()[0]
	list.delete_buttons[0].pressed.emit()
	_check("deleting a row removes the world from disk", store.list().size() == 4,
		"got %d" % store.list().size())
	_check("deleting a row removes it from the list", list.load_buttons.size() == rows_before - 1)
	_check("the deleted world is gone", store.load_meta(str(doomed["id"])).is_empty())

	list.queue_free()
	await process_frame
	_wipe(TEMP_DIR)
	_finish()


func _wipe(dir: String) -> void:
	var absolute := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	var access := DirAccess.open(absolute)
	if access == null:
		return
	for name in access.get_directories():
		_wipe(dir + "/" + name)
	for name in access.get_files():
		DirAccess.remove_absolute(absolute + "/" + name)
	DirAccess.remove_absolute(absolute)


func _finish() -> void:
	print("world_list_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

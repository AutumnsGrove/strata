extends SceneTree

## S4: one folder per world under the store root (D28, D87, D90): world.json holds the metadata and
## edits.bin the edit list. Creating, listing, loading, saving and deleting are all contained, bad
## folders are skipped rather than crashing, and ids never escape the root.
##
## Run: godot --headless --path . --script res://tests/world_store_test.gd

const TEMP_DIR := "user://world_store_test.tmp"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_wipe(TEMP_DIR)
	var store := WorldStore.new(TEMP_DIR)
	_check("an empty store lists nothing", store.list().is_empty())

	var created := store.create({
		"name": "  My World  ", "seed": 7, "terrain": "hills", "mode": "creative",
		"keep_inventory": false,
	})
	_check("creating a world succeeds", not created.is_empty())
	_check("the name is trimmed", created.get("name") == "My World", str(created))
	_check("the id is a slug of the name", created.get("id") == "my-world", str(created))
	_check("the seed is kept", created.get("seed") == 7)
	_check("the world has a folder", DirAccess.dir_exists_absolute(
		ProjectSettings.globalize_path(store.world_dir("my-world"))))
	_check("the world has a metadata file", FileAccess.file_exists(store.meta_path("my-world")))
	_check("a new world has no edits file yet", not FileAccess.file_exists(store.edits_path("my-world")))

	var second := store.create({"name": "My World", "seed": 8, "terrain": "hills",
		"mode": "creative", "keep_inventory": true})
	_check("a second world with the same name gets a new id", second.get("id") == "my-world-2",
		str(second))
	_check("keep inventory is stored", second.get("keep_inventory") == true)

	var third := store.create({"name": "!!!", "seed": 9})
	_check("a name with no letters still makes a world", third.get("id") == "world",
		str(third))
	_check("missing options fall back to defaults",
		third.get("terrain") == "hills" and third.get("mode") == "creative"
		and third.get("keep_inventory") == false, str(third))
	_check("a blank name is refused", store.create({"name": "   ", "seed": 1}).is_empty())
	_check("a non-numeric seed is refused",
		store.create({"name": "Bad Seed", "seed": "abc"}).is_empty())

	var big_seed: int = 9007199254740993   # 2^53 + 1: a JSON number would round this
	var big := store.create({"name": "Big Seed", "seed": big_seed, "terrain": "hills",
		"mode": "creative", "keep_inventory": false})
	_check("a large seed is stored exactly", big.get("seed") == big_seed, str(big))
	_check("a large seed loads back exactly", store.load_meta("big-seed").get("seed") == big_seed,
		str(store.load_meta("big-seed")))
	var meta_file := FileAccess.open(store.meta_path("big-seed"), FileAccess.READ)
	var meta_text := meta_file.get_as_text()
	meta_file.close()
	_check("the seed is written as a string", meta_text.find('"seed": "%d"' % big_seed) >= 0,
		meta_text)
	var legacy_dir := ProjectSettings.globalize_path(TEMP_DIR + "/legacy")
	DirAccess.make_dir_recursive_absolute(legacy_dir)
	var legacy_meta := FileAccess.open(legacy_dir + "/world.json", FileAccess.WRITE)
	legacy_meta.store_string('{"version": 1, "name": "Legacy", "seed": 7, "terrain": "hills", "mode": "creative", "keep_inventory": false}')
	legacy_meta.close()
	_check("a legacy numeric seed still loads", store.load_meta("legacy").get("seed") == 7,
		str(store.load_meta("legacy")))
	store.delete("legacy")

	var listed := store.list()
	_check("the store lists every world", listed.size() == 4, "got %d" % listed.size())
	var names: Array = []
	for entry in listed:
		names.append(entry.get("name"))
	_check("the list is ordered by name", names == ["!!!", "Big Seed", "My World", "My World"], str(names))
	_check("listed worlds carry their id", listed[0].has("id") and listed[0].has("seed"))

	_check("loading a world's metadata returns it", store.load_meta("my-world").get("name") == "My World")

	# S9: mode and the inventory ride in world.json (D116).
	var inv_meta := store.load_meta("my-world")
	_check("a world without a saved inventory has no inventory key",
		not inv_meta.has("inventory"), str(inv_meta))
	inv_meta["mode"] = "survival"
	inv_meta["inventory"] = {"selected": 2,
		"slots": [null, {"item": BlockTable.STONE, "count": 12}]}
	_check("saving metadata keeps the inventory", store.save_meta(inv_meta))
	var reread := store.load_meta("my-world")
	_check("the mode round-trips through world.json", reread.get("mode") == "survival", str(reread))
	var reread_inventory: Dictionary = reread.get("inventory", {})
	var reread_slots: Array = reread_inventory.get("slots", [])
	_check("the inventory round-trips through world.json",
		int(reread_inventory.get("selected", -1)) == 2 and reread_slots.size() == 2
		and reread_slots[0] == null and int((reread_slots[1] as Dictionary).get("item", 0)) == BlockTable.STONE
		and int((reread_slots[1] as Dictionary).get("count", 0)) == 12, str(reread_inventory))
	inv_meta["inventory"] = "not a record"
	_check("a non-record inventory is not written", store.save_meta(inv_meta)
		and not store.load_meta("my-world").has("inventory"))
	_check("loading a missing world returns nothing", store.load_meta("nope").is_empty())
	_check("an id with a path in it is refused", store.load_meta("../escape").is_empty())

	var edits := WorldData.new(7).edits
	var data := WorldData.new(7)
	var surface := data.gen.height_at(2, 2)
	data.set_block(2, surface, 2, BlockTable.AIR)
	data.set_block(2, surface + 1, 2, BlockTable.STONE)
	edits = data.edits
	_check("saving edits succeeds", store.save_edits("my-world", {DimensionTable.OVERWORLD: edits}))
	_check("the edits file exists", FileAccess.file_exists(store.edits_path("my-world")))
	var loaded := store.load_edits("my-world")
	_check("the edits load back", bool(loaded.get("ok", false))
		and loaded.get("dimensions") == {DimensionTable.OVERWORLD: edits},
		str(loaded.get("error", "")))
	_check("a world with no edits file loads as no edits",
		bool(store.load_edits("my-world-2").get("ok", false))
		and (store.load_edits("my-world-2").get("dimensions", {}) as Dictionary).is_empty())

	var corrupt_file := FileAccess.open(store.edits_path("my-world-2"), FileAccess.WRITE)
	corrupt_file.store_string("not a save")
	corrupt_file.close()
	var corrupt := store.load_edits("my-world-2")
	_check("a corrupt edits file is refused", not bool(corrupt.get("ok", true))
		and str(corrupt.get("error", "")) != "", str(corrupt))

	# A folder whose metadata is broken is skipped, not fatal.
	var broken_dir := ProjectSettings.globalize_path(TEMP_DIR + "/broken")
	DirAccess.make_dir_recursive_absolute(broken_dir)
	var broken_meta := FileAccess.open(broken_dir + "/world.json", FileAccess.WRITE)
	broken_meta.store_string("{oops")
	broken_meta.close()
	_check("a broken world folder is skipped by the list", store.list().size() == 4,
		"got %d" % store.list().size())
	_check("a broken world folder does not load", store.load_meta("broken").is_empty())

	_check("deleting a world succeeds", store.delete("my-world-2"))
	_check("the deleted world is gone from the list", store.list().size() == 3)
	_check("the deleted world's folder is gone", not DirAccess.dir_exists_absolute(
		ProjectSettings.globalize_path(store.world_dir("my-world-2"))))
	_check("deleting a missing world fails", not store.delete("my-world-2"))
	_check("deleting with a path in the id fails", not store.delete("../escape"))

	var moved := WorldStore.new(TEMP_DIR)
	_check("a fresh store on the same folder sees the same worlds", moved.list().size() == 3)
	_check("a fresh store reads the saved edits",
		(moved.load_edits("my-world").get("dimensions", {}) as Dictionary)
			.get(DimensionTable.OVERWORLD) == edits)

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
	print("world_store_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

class_name WorldStore
extends RefCounted

## S4/S7: worlds on disk (D28, D87, D90, D107). One folder per world under the store root — by
## default `user://worlds/` — holding `world.json` (name, seed, terrain, mode, keep inventory,
## version, and from S9 the optional inventory record, D116) and `edits.bin` (the encoded
## per-dimension edit lists, D89). Pure file work: no nodes,
## so tests point the root at a temporary folder.

const DEFAULT_DIR := "user://worlds"
const META_FILE := "world.json"
const EDITS_FILE := "edits.bin"
const META_VERSION := 1

var root: String


func _init(base: String = DEFAULT_DIR) -> void:
	root = base


func world_dir(id: String) -> String:
	return root + "/" + id


func meta_path(id: String) -> String:
	return world_dir(id) + "/" + META_FILE


func edits_path(id: String) -> String:
	return world_dir(id) + "/" + EDITS_FILE


## Every valid world folder in name order, each entry carrying its metadata plus `id`.
func list() -> Array[Dictionary]:
	var worlds: Array[Dictionary] = []
	var access := DirAccess.open(root)
	if access == null:
		return worlds
	for folder in access.get_directories():
		var meta := load_meta(folder)
		if not meta.is_empty():
			worlds.append(meta)
	worlds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["name"] != b["name"]:
			return str(a["name"]) < str(b["name"])
		return str(a["id"]) < str(b["id"]))
	return worlds


## Create a world folder from {name, seed, terrain?, mode?, keep_inventory?}. Returns the stored
## metadata with its `id`, or {} when the name or seed is not usable.
func create(meta: Dictionary) -> Dictionary:
	var name := str(meta.get("name", "")).strip_edges()
	if name == "":
		return {}
	if not meta.has("seed") or not (meta["seed"] is int):
		return {}
	var record := {
		"name": name,
		"seed": int(meta["seed"]),
		"terrain": str(meta.get("terrain", "hills")),
		"mode": str(meta.get("mode", "creative")),
		"keep_inventory": bool(meta.get("keep_inventory", false)),
	}
	if meta.get("inventory") is Dictionary:
		record["inventory"] = (meta["inventory"] as Dictionary).duplicate(true)
	var id := _unique_id(_slug(name))
	record["id"] = id
	if not _make_dir(world_dir(id)):
		return {}
	if not _write_meta(id, record):
		return {}
	return record


## Read one world's metadata, or {} when the folder or its metadata is missing or broken.
func load_meta(id: String) -> Dictionary:
	if not _valid_id(id) or not FileAccess.file_exists(meta_path(id)):
		return {}
	var file := FileAccess.open(meta_path(id), FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		return {}
	var raw: Dictionary = json.data
	if int(raw.get("version", 0)) != META_VERSION:
		return {}
	var name := str(raw.get("name", "")).strip_edges()
	if name == "":
		return {}
	var seed_value := 0
	var raw_seed: Variant = raw.get("seed")
	if raw_seed is String:
		var seed_text: String = raw_seed
		if not seed_text.is_valid_int():
			return {}
		seed_value = seed_text.to_int()
	elif raw_seed is int or raw_seed is float:
		# Older saves wrote the seed as a JSON number; keep reading them.
		seed_value = int(raw_seed)
	else:
		return {}
	var record := {
		"id": id,
		"name": name,
		"seed": seed_value,
		"terrain": str(raw.get("terrain", "hills")),
		"mode": str(raw.get("mode", "creative")),
		"keep_inventory": bool(raw.get("keep_inventory", false)),
	}
	if raw.get("inventory") is Dictionary:
		record["inventory"] = (raw["inventory"] as Dictionary).duplicate(true)
	return record


func save_meta(meta: Dictionary) -> bool:
	var id := str(meta.get("id", ""))
	if not _valid_id(id):
		return false
	return _write_meta(id, meta)


## Encode and write a world's edit lists (`{dimension id: edits}`, D107).
func save_edits(id: String, dimensions: Dictionary) -> bool:
	if not _valid_id(id) or not DirAccess.dir_exists_absolute(
			ProjectSettings.globalize_path(world_dir(id))):
		return false
	var file := FileAccess.open(edits_path(id), FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(WorldSave.encode_edits(dimensions))
	file.close()
	return true


## Read and decode a world's edit lists: {"ok": true, "dimensions": {dimension id: edits}} (a world
## with no edits file yet is empty, not an error) or {"ok": false, "error": "..."}.
func load_edits(id: String) -> Dictionary:
	if not _valid_id(id):
		return {"ok": false, "error": "bad world id", "dimensions": {}}
	if not FileAccess.file_exists(edits_path(id)):
		return {"ok": true, "dimensions": {}}
	var file := FileAccess.open(edits_path(id), FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "could not open edits file", "dimensions": {}}
	return WorldSave.decode_edits(file.get_buffer(file.get_length()))


## Delete a world folder and everything in it.
func delete(id: String) -> bool:
	if not _valid_id(id):
		return false
	var absolute := ProjectSettings.globalize_path(world_dir(id))
	if not DirAccess.dir_exists_absolute(absolute):
		return false
	for file in DirAccess.get_files_at(absolute):
		DirAccess.remove_absolute(absolute + "/" + file)
	return DirAccess.remove_absolute(absolute) == OK


func _write_meta(id: String, meta: Dictionary) -> bool:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(world_dir(id))):
		if not _make_dir(world_dir(id)):
			return false
	var file := FileAccess.open(meta_path(id), FileAccess.WRITE)
	if file == null:
		return false
	var record := {
		"version": META_VERSION,
		"name": str(meta.get("name", "")),
		# Stored as a string: JSON numbers are floats in Godot and would lose precision for seeds
		# above 2^53 (D95).
		"seed": str(int(meta.get("seed", 0))),
		"terrain": str(meta.get("terrain", "hills")),
		"mode": str(meta.get("mode", "creative")),
		"keep_inventory": bool(meta.get("keep_inventory", false)),
	}
	if meta.get("inventory") is Dictionary:
		record["inventory"] = meta["inventory"]
	file.store_string(JSON.stringify(record, "  ") + "\n")
	file.close()
	return true


func _make_dir(path: String) -> bool:
	return DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path)) == OK


func _unique_id(base: String) -> String:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(world_dir(base))):
		return base
	var suffix := 2
	while DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(world_dir("%s-%d" % [base, suffix]))):
		suffix += 1
	return "%s-%d" % [base, suffix]


## A folder-safe, lowercase, hyphenated id made from a world name.
static func _slug(name: String) -> String:
	var lower := name.strip_edges().to_lower()
	var slug := ""
	var last_dash := true
	for index in lower.length():
		var code := lower.unicode_at(index)
		var is_letter := (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		if is_letter:
			slug += lower[index]
			last_dash = false
		elif not last_dash:
			slug += "-"
			last_dash = true
	slug = slug.strip_edges()
	while slug.ends_with("-"):
		slug = slug.substr(0, slug.length() - 1)
	return "world" if slug == "" else slug


func _valid_id(id: String) -> bool:
	if id == "" or id == "." or id == "..":
		return false
	for index in id.length():
		var code := id.unicode_at(index)
		var allowed := (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or code == 45 or code == 95
		if not allowed:
			return false
	return true

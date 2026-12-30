class_name BlockTable
extends RefCounted

## S2: the block table. Block ids are bytes (0 is air); each record names the tile on the top, side
## and bottom faces and says whether the block hides its neighbour's faces (opaque) and collides
## (solid). Pure data (D6), so tests and the mesher read it without a window.

const AIR := 0
const GRASS := 1
const DIRT := 2
const STONE := 3
const COBBLE := 4
const SAND := 5
const WOOD := 6
const LEAVES := 7
const WATER := 8

const TOP := 0
const SIDE := 1
const BOTTOM := 2
const FACE_COUNT := 3

const TILE_DIR := "res://textures/baked/"

const _FACE_KEYS := ["top", "side", "bottom"]

const _RECORDS := {
	AIR: {"name": "air", "top": "", "side": "", "bottom": "", "opaque": false, "solid": false},
	GRASS: {"name": "grass", "top": "grass_top", "side": "grass_side", "bottom": "dirt",
		"opaque": true, "solid": true},
	DIRT: {"name": "dirt", "top": "dirt", "side": "dirt", "bottom": "dirt",
		"opaque": true, "solid": true},
	STONE: {"name": "stone", "top": "stone", "side": "stone", "bottom": "stone",
		"opaque": true, "solid": true},
	COBBLE: {"name": "cobble", "top": "cobble", "side": "cobble", "bottom": "cobble",
		"opaque": true, "solid": true},
	SAND: {"name": "sand", "top": "sand", "side": "sand", "bottom": "sand",
		"opaque": true, "solid": true},
	WOOD: {"name": "wood", "top": "wood_top", "side": "wood_side", "bottom": "wood_top",
		"opaque": true, "solid": true},
	LEAVES: {"name": "leaves", "top": "leaves", "side": "leaves", "bottom": "leaves",
		"opaque": false, "solid": true},
	WATER: {"name": "water", "top": "water", "side": "water", "bottom": "water",
		"opaque": false, "solid": false},
}


static func has(id: int) -> bool:
	return _RECORDS.has(id)


static func name_of(id: int) -> String:
	if not _RECORDS.has(id):
		return ""
	var record: Dictionary = _RECORDS[id]
	return str(record["name"])


static func is_opaque(id: int) -> bool:
	if not _RECORDS.has(id):
		return false
	var record: Dictionary = _RECORDS[id]
	return bool(record["opaque"])


static func is_solid(id: int) -> bool:
	if not _RECORDS.has(id):
		return false
	var record: Dictionary = _RECORDS[id]
	return bool(record["solid"])


static func tile_for(id: int, face: int) -> String:
	if not _RECORDS.has(id) or face < 0 or face >= FACE_COUNT:
		return ""
	var record: Dictionary = _RECORDS[id]
	return str(record[_FACE_KEYS[face]])


static func tile_path(tile: String) -> String:
	if tile == "":
		return ""
	return TILE_DIR + tile + ".png"


static func tiles() -> PackedStringArray:
	var seen := {}
	for id in _RECORDS:
		for face in FACE_COUNT:
			var tile := tile_for(int(id), face)
			if tile != "":
				seen[tile] = true
	var names := PackedStringArray()
	for tile in seen:
		names.append(str(tile))
	names.sort()
	return names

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
## Flowing water levels 1..7 (D97). Level 0 is the source (WATER) and 8 is falling, which is
## carried by "water above" rather than by an id.
const WATER_1 := 9
const WATER_7 := 15
## S7's dark dimension blocks (D107): the portal frame is dark brick and/or dark metal, the
## portal block is what ignition fills the frame's inside with, and the machine is ruin salvage.
const DARK_BRICK := 16
const DARK_METAL := 17
const PORTAL := 18
const MACHINE := 19
## S8's village blocks (D111): planks for house walls and roofs, path for village lanes.
const PLANKS := 20
const PATH := 21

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
	DARK_BRICK: {"name": "dark brick", "top": "dark_brick", "side": "dark_brick",
		"bottom": "dark_brick", "opaque": true, "solid": true},
	DARK_METAL: {"name": "dark metal", "top": "dark_metal", "side": "dark_metal",
		"bottom": "dark_metal", "opaque": true, "solid": true},
	PORTAL: {"name": "portal", "top": "portal", "side": "portal", "bottom": "portal",
		"opaque": false, "solid": false},
	MACHINE: {"name": "machine", "top": "machine", "side": "machine", "bottom": "machine",
		"opaque": true, "solid": true},
	PLANKS: {"name": "planks", "top": "planks", "side": "planks", "bottom": "planks",
		"opaque": true, "solid": true},
	PATH: {"name": "path", "top": "path", "side": "path", "bottom": "path",
		"opaque": true, "solid": true},
}


## Whether the id is any water: the source or one of the seven flowing levels.
static func is_water(id: int) -> bool:
	return id >= WATER and id <= WATER_7


## Whether the id is flowing water (levels 1..7) rather than a source.
static func is_flowing(id: int) -> bool:
	return id >= WATER_1 and id <= WATER_7


## The level of a water id: 0 for a source, 1..7 for flowing water, -1 for anything else.
static func water_level(id: int) -> int:
	if id == WATER:
		return 0
	if is_flowing(id):
		return id - WATER
	return -1


## The water id for a level: 0 is the source, 1..7 are the flowing levels, anything else is air.
static func water_id(level: int) -> int:
	if level == 0:
		return WATER
	if level >= 1 and level <= 7:
		return WATER + level
	return AIR


static func has(id: int) -> bool:
	return _RECORDS.has(id) or is_water(id)


## Whether a block can be picked and placed from the hand: every named block except the flowing
## water levels (only the simulation makes them) and the portal block (only igniting a frame makes
## it, D107).
static func is_placeable(id: int) -> bool:
	return has(id) and id != AIR and id != PORTAL and not is_flowing(id)


## Whether the id is one of the blocks a portal frame can be built from (D107).
static func is_frame_block(id: int) -> bool:
	return id == DARK_BRICK or id == DARK_METAL


static func name_of(id: int) -> String:
	if is_water(id):
		return "flowing water" if is_flowing(id) else "water"
	if not _RECORDS.has(id):
		return ""
	var record: Dictionary = _RECORDS[id]
	return str(record["name"])


static func is_opaque(id: int) -> bool:
	if is_water(id):
		return false
	if not _RECORDS.has(id):
		return false
	var record: Dictionary = _RECORDS[id]
	return bool(record["opaque"])


static func is_solid(id: int) -> bool:
	if is_water(id):
		return false
	if not _RECORDS.has(id):
		return false
	var record: Dictionary = _RECORDS[id]
	return bool(record["solid"])


static func tile_for(id: int, face: int) -> String:
	if is_water(id):
		return "water" if face >= 0 and face < FACE_COUNT else ""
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

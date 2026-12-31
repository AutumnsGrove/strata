class_name DimensionTable
extends RefCounted

## S7: dimensions as data (D12, D107). Each record names the generator a dimension is built from,
## the seed salt that keeps two dimensions of one world different, and the sky, ambient, fog and
## glow numbers the main scene applies when you step into it. Adding a dimension is a record here
## plus a generator — not a new engine.

const OVERWORLD := "overworld"
const DARK := "dark"

const _RECORDS := {
	OVERWORLD: {
		"index": 0,
		"name": "Overworld",
		"generator": "hills",
		"seed_salt": 0,
		"natural_light": true,
		"sky_top_color": Color(0.22, 0.45, 0.85),
		"sky_horizon_color": Color(0.68, 0.84, 0.98),
		"ground_bottom_color": Color(0.42, 0.62, 0.9),
		"ground_horizon_color": Color(0.68, 0.84, 0.98),
		"ambient_color": Color(0.72, 0.78, 0.9),
		"ambient_energy": 0.65,
		"sky_energy": 1.0,
		"fog_enabled": false,
		"fog_color": Color(0.62, 0.74, 0.9),
		"fog_density": 0.0,
		"fog_sky_affect": 0.0,
		"glow_color": Color(0.5, 0.55, 0.8),
		"glow_energy": 0.0,
	},
	DARK: {
		"index": 1,
		"name": "The Dark",
		"generator": "ruins",
		"seed_salt": 104729,
		"natural_light": false,
		"sky_top_color": Color(0.03, 0.03, 0.07),
		"sky_horizon_color": Color(0.1, 0.09, 0.16),
		"ground_bottom_color": Color(0.02, 0.02, 0.04),
		"ground_horizon_color": Color(0.08, 0.07, 0.13),
		"ambient_color": Color(0.42, 0.45, 0.62),
		"ambient_energy": 0.5,
		"sky_energy": 0.6,
		"fog_enabled": true,
		"fog_color": Color(0.09, 0.08, 0.14),
		"fog_density": 0.012,
		"fog_sky_affect": 1.0,
		"glow_color": Color(0.5, 0.55, 0.8),
		"glow_energy": 0.3,
	},
}


## Every dimension id, in index order.
static func ids() -> Array[String]:
	var result: Array[String] = []
	for id in _RECORDS:
		result.append(str(id))
	result.sort_custom(func(a: String, b: String) -> bool:
		return int(_RECORDS[a]["index"]) < int(_RECORDS[b]["index"]))
	return result


static func has(id: String) -> bool:
	return _RECORDS.has(id)


## A copy of one dimension's record, or {} for an unknown id.
static func record(id: String) -> Dictionary:
	if not _RECORDS.has(id):
		return {}
	return (_RECORDS[id] as Dictionary).duplicate(true)


static func name_of(id: String) -> String:
	if not _RECORDS.has(id):
		return ""
	return str(_RECORDS[id]["name"])


## The id at a stored dimension index, or "" when no dimension has that index.
static func id_for_index(index: int) -> String:
	for id in _RECORDS:
		if int(_RECORDS[id]["index"]) == index:
			return str(id)
	return ""


## The index a dimension's edits are tagged with in a save, or -1 for an unknown id.
static func index_of(id: String) -> int:
	if not _RECORDS.has(id):
		return -1
	return int(_RECORDS[id]["index"])


## The dimension a portal at `id` leads to: the other record in the table.
static func other(id: String) -> String:
	if id == OVERWORLD:
		return DARK
	if id == DARK:
		return OVERWORLD
	return ""

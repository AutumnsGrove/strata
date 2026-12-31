class_name StructureTable
extends RefCounted

## S8: the structure templates as data (D111). Ruins for The Dark (dark brick, dark metal, a
## machine, a rare unlit portal frame) and village buildings for the overworld (cobble, planks,
## wood, a well with water), authored as bottom-to-top text layers like the tile textures.
## `.` is explicit air, a space leaves the terrain alone, and the legend names each block char.
##
## Run: godot --headless --path . --script res://tests/structure_table_test.gd

const RUIN_ROOM := "ruin_room"
const RUIN_MACHINE := "ruin_machine"
const RUIN_PORTAL := "ruin_portal"
const HOUSE_SMALL := "house_small"
const HOUSE_LONG := "house_long"
const WELL := "well"

const RUIN_LEGEND := {"b": BlockTable.DARK_BRICK, "m": BlockTable.DARK_METAL}
const VILLAGE_LEGEND := {"c": BlockTable.COBBLE, "p": BlockTable.PLANKS, "w": BlockTable.WOOD,
	"v": BlockTable.WATER}

const _RUIN_ROOM_LAYERS := [
	# y = 0
	[
		"bbbbbbb",
		"bbbbbbb",
		"bbbbbbb",
		"bbbbbbb",
		"bbbbbbb",
		"bbbbbbb",
		"bbbbbbb",
	],
	# y = 1
	[
		"mbb.bbm",
		"b.....b",
		"b.....b",
		"b.....b",
		"b.....b",
		"b.....b",
		"mbbbbbm",
	],
	# y = 2
	[
		"m.b.b.m",
		"b.....b",
		".......",
		"b.....b",
		".......",
		"b.....b",
		"m.bbb.m",
	],
	# y = 3
	[
		"mb..bbm",
		"b.....b",
		".......",
		"b.....b",
		".......",
		"b.....b",
		"mb..bbm",
	],
	# y = 4
	[
		"m......",
		".......",
		".......",
		".......",
		".......",
		".......",
		"......m",
	],
]

const _RUIN_PORTAL_LAYERS := [
	# y = 0
	[
		"bbbbbbbbb",
		"bbbbbbbbb",
		"bbbbbbbbb",
		"bbbbbbbbb",
		"bbbbbbbbb",
		"bbbbbbbbb",
		"bbbbbbbbb",
	],
	# y = 1
	[
		"mbbb.bbbm",
		"b.......b",
		"b.......b",
		"b.mmmm..b",
		"b.......b",
		"b.......b",
		"mbbbbbbbm",
	],
	# y = 2
	[
		"b.bb.bb.b",
		"b.......b",
		"b.......b",
		"..b..b...",
		"b.......b",
		"b.......b",
		"b.bbbbb.b",
	],
	# y = 3
	[
		"bbb.bbbbb",
		"b.......b",
		"b.......b",
		"b.b..b..b",
		"b.......b",
		"b.......b",
		"bbbbb.bbb",
	],
	# y = 4
	[
		"m.......m",
		".........",
		".........",
		"..b..b...",
		".........",
		".........",
		"m.......m",
	],
	# y = 5
	[
		".........",
		".........",
		".........",
		"..mbbm...",
		".........",
		".........",
		".........",
	],
]

const _HOUSE_SMALL_LAYERS := [
	# y = 0
	[
		"         ",
		" ccccccc ",
		" ccccccc ",
		" ccccccc ",
		" ccccccc ",
		" ccccccc ",
		"         ",
	],
	# y = 1
	[
		"         ",
		" wcc.ccw ",
		" c.....c ",
		" c.....c ",
		" c.....c ",
		" wcccccw ",
		"         ",
	],
	# y = 2
	[
		"         ",
		" w.p.p.w ",
		" p.....p ",
		" ....... ",
		" p.....p ",
		" wpp.pcw ",
		"         ",
	],
	# y = 3
	[
		"         ",
		" w.ppp.w ",
		" p.....p ",
		" ....... ",
		" p.....p ",
		" wpp.pcw ",
		"         ",
	],
	# y = 4
	[
		"ppppppppp",
		"ppppppppp",
		"ppppppppp",
		"ppppppppp",
		"ppppppppp",
		"ppppppcpp",
		"ppppppppp",
	],
	# y = 5
	[
		"  ppppp  ",
		"  ppppp  ",
		"  ppppp  ",
		"  ppppp  ",
		"  ppppp  ",
		"  ppppc  ",
		"  ppppp  ",
	],
	# y = 6
	[
		"    w    ",
		"    w    ",
		"    w    ",
		"    w    ",
		"    w    ",
		"    w c  ",
		"    w    ",
	],
	# y = 7
	[
		"         ",
		"         ",
		"         ",
		"         ",
		"         ",
		"      c  ",
		"         ",
	],
]

const _HOUSE_LONG_LAYERS := [
	# y = 0
	[
		"             ",
		" ccccccccccc ",
		" ccccccccccc ",
		" ccccccccccc ",
		" ccccccccccc ",
		" ccccccccccc ",
		"             ",
	],
	# y = 1
	[
		"             ",
		" wcccc.ccccw ",
		" c.........c ",
		" c.........c ",
		" c.........c ",
		" wcccccccccw ",
		"             ",
	],
	# y = 2
	[
		"             ",
		" wp.pp.pp.pw ",
		" p.........p ",
		" ........... ",
		" p.........p ",
		" wp.ppppp.cw ",
		"             ",
	],
	# y = 3
	[
		"             ",
		" wp.ppppp.pw ",
		" p.........p ",
		" ........... ",
		" p.........p ",
		" wp.ppppp.cw ",
		"             ",
	],
	# y = 4
	[
		"ppppppppppppp",
		"ppppppppppppp",
		"ppppppppppppp",
		"ppppppppppppp",
		"ppppppppppppp",
		"ppppppppppcpp",
		"ppppppppppppp",
	],
	# y = 5
	[
		"    ppppp    ",
		"    ppppp    ",
		"    ppppp    ",
		"    ppppp    ",
		"    ppppp    ",
		"    ppppp c  ",
		"    ppppp    ",
	],
	# y = 6
	[
		"      w      ",
		"      w      ",
		"      w      ",
		"      w      ",
		"      w      ",
		"      w   c  ",
		"      w      ",
	],
	# y = 7
	[
		"             ",
		"             ",
		"             ",
		"             ",
		"             ",
		"          c  ",
		"             ",
	],
]

const _WELL_LAYERS := [
	# y = 0
	[
		"ccc",
		"ccc",
		"ccc",
	],
	# y = 1
	[
		"ccc",
		"cvc",
		"ccc",
	],
]

static var _templates: Dictionary = {}


static func ids() -> Array[String]:
	return [RUIN_ROOM, RUIN_MACHINE, RUIN_PORTAL, HOUSE_SMALL, HOUSE_LONG, WELL]


static func has(template_id: String) -> bool:
	return ids().has(template_id)


## A copy of one named template, or null for an unknown id.
static func template(template_id: String) -> Structure:
	_ensure()
	if not _templates.has(template_id):
		return null
	var found: Structure = _templates[template_id]
	var copy := Structure.new()
	copy.id = found.id
	copy.size = found.size
	copy.blocks = found.blocks.duplicate()
	return copy


static func _ensure() -> void:
	if not _templates.is_empty():
		return
	_templates[RUIN_ROOM] = Structure.from_layers(RUIN_ROOM, RUIN_LEGEND, _RUIN_ROOM_LAYERS)
	_templates[RUIN_MACHINE] = _with_machine(_templates[RUIN_ROOM],
		[Vector3i(3, 1, 3), Vector3i(3, 2, 3)])
	_templates[RUIN_PORTAL] = Structure.from_layers(RUIN_PORTAL, RUIN_LEGEND, _RUIN_PORTAL_LAYERS)
	_templates[HOUSE_SMALL] = Structure.from_layers(HOUSE_SMALL, VILLAGE_LEGEND, _HOUSE_SMALL_LAYERS)
	_templates[HOUSE_LONG] = Structure.from_layers(HOUSE_LONG, VILLAGE_LEGEND, _HOUSE_LONG_LAYERS)
	_templates[WELL] = Structure.from_layers(WELL, VILLAGE_LEGEND, _WELL_LAYERS)


static func _with_machine(base: Structure, cells: Array[Vector3i]) -> Structure:
	var variant := Structure.new()
	variant.id = RUIN_MACHINE
	variant.size = base.size
	variant.blocks = base.blocks.duplicate()
	for cell in cells:
		variant.blocks[cell] = BlockTable.MACHINE
	return variant

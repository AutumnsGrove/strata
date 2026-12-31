extends SceneTree

## S7: the dark dimension's ruined plain (D26, D107). Pure seeded data: the same seed makes the
## same plain, chunks match the one-block lookup everywhere, the ground is stone with dark-brick
## paving, broken ruins of dark brick and dark metal stand on a grid, some hold a machine, and a
## rare ruin carries an unlit 4×5 portal frame — with no water anywhere.
##
## Run: godot --headless --path . --script res://tests/ruin_gen_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gen := RuinGen.new(7)
	var other := RuinGen.new(7)
	_check("the same seed gives the same height", gen.height_at(4, 4) == other.height_at(4, 4))
	var differs := false
	for x in range(0, 40, 4):
		if RuinGen.new(7).height_at(x, 0) != RuinGen.new(8).height_at(x, 0):
			differs = true
	_check("different seeds differ", differs)

	var in_band := true
	var paved := false
	var plain := false
	for z in range(-40, 40, 3):
		for x in range(-40, 40, 3):
			var h := gen.height_at(x, z)
			if h < 32 or h > 64:
				in_band = false
			if gen.surface_block(x, z) == BlockTable.DARK_BRICK:
				paved = true
			if gen.surface_block(x, z) == BlockTable.STONE:
				plain = true
	_check("the plain stays in a sane band around its base", in_band)
	_check("the plain has dark-brick paving patches", paved)
	_check("the plain has bare stone ground", plain)
	_check("stone runs under the paving", gen.block_at(0, 0, 0) == BlockTable.STONE
		or gen.block_at(0, 0, 0) == BlockTable.DARK_BRICK)
	_check("below the world is air and above it is air",
		gen.block_at(0, Chunk.MIN_Y - 1, 0) == BlockTable.AIR
		and gen.block_at(0, Chunk.MAX_Y + 1, 0) == BlockTable.AIR)
	_check("nothing in the plain generates water",
		not _any_block(gen, BlockTable.WATER, BlockTable.WATER_1))

	# Ruins stand on the 24×24 grid as templates and stay inside their own cell.
	var ruins := 0
	var portal_ruins := 0
	var machine_ruins := 0
	var inside_cells := true
	for cz in range(-2, 3):
		for cx in range(-2, 3):
			var cell := Vector2i(cx, cz)
			for placement in gen.placements_in_cell(cell):
				ruins += 1
				var structure: Structure = placement["structure"]
				if structure.id == StructureTable.RUIN_PORTAL:
					portal_ruins += 1
				if structure.id == StructureTable.RUIN_MACHINE:
					machine_ruins += 1
				var x0: int = placement["x0"]
				var z0: int = placement["z0"]
				if x0 <= cx * RuinGen.RUIN_CELL or x0 + structure.size.x >= (cx + 1) * RuinGen.RUIN_CELL \
						or z0 <= cz * RuinGen.RUIN_CELL or z0 + structure.size.z >= (cz + 1) * RuinGen.RUIN_CELL:
					inside_cells = false
	_check("the plain has ruins", ruins > 0, "%d ruins" % ruins)
	_check("some ruins carry a portal frame", portal_ruins > 0, "%d portal ruins" % portal_ruins)
	_check("some ruins hold a machine", machine_ruins > 0, "%d machine ruins" % machine_ruins)
	_check("every ruin stays inside its own 24×24 cell", inside_cells)
	_check("the same seed has the same ruin in a cell",
		_sig(gen.placements_in_cell(Vector2i(0, 0))) == _sig(other.placements_in_cell(Vector2i(0, 0))))
	_check("a ruin is found in a generated chunk of the plain", _any_block(gen,
		BlockTable.DARK_BRICK) and _any_block(gen, BlockTable.DARK_METAL)
		and _any_block(gen, BlockTable.MACHINE))

	# A portal ruin's placed frame is a real unlit portal frame in the dark world.
	var dark := WorldData.new(7, DimensionTable.DARK)
	var dark_gen := dark.gen as RuinGen
	var dark_portal := {}
	for cz in range(-2, 3):
		for cx in range(-2, 3):
			for placement in dark_gen.placements_in_cell(Vector2i(cx, cz)):
				var structure: Structure = placement["structure"]
				if structure.id == StructureTable.RUIN_PORTAL and dark_portal.is_empty():
					dark_portal = placement
	_check("a portal ruin was placed", not dark_portal.is_empty())
	if not dark_portal.is_empty():
		var portal_structure: Structure = dark_portal["structure"]
		var x0: int = dark_portal["x0"]
		var z0: int = dark_portal["z0"]
		var floor_y: int = dark_portal["floor_y"]
		var inside := Vector3i.ZERO
		var found := false
		for lz in portal_structure.size.z:
			for lx in portal_structure.size.x:
				for ly in portal_structure.size.y:
					if portal_structure.block_at(Vector3i(lx, ly, lz)) != BlockTable.AIR:
						continue
					var frame := Portal.find_frame(dark, Vector3i(x0 + lx, floor_y + ly, z0 + lz))
					if not frame.is_empty():
						found = true
						inside = Vector3i(x0 + lx, floor_y + ly, z0 + lz)
						break
				if found:
					break
			if found:
				break
		_check("a ruin's placed frame is a valid unlit portal frame", found)
		_check("the placed frame can be lit", found and not Portal.light(dark, inside).is_empty())

	# A generated chunk matches the one-block lookup everywhere, including across a chunk seam.
	var data := WorldData.new(7, DimensionTable.DARK)
	var matches := true
	for position: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		var chunk := data.chunk_at(position)
		var origin_x := position.x * Section.SIZE
		var origin_z := position.y * Section.SIZE
		for z in Section.SIZE:
			for x in Section.SIZE:
				for y in range(Chunk.MIN_Y, Chunk.MAX_Y + 1):
					if chunk.get_block(x, y, z) != data.gen.block_at(origin_x + x, y, origin_z + z):
						matches = false
						break
				if not matches:
					break
			if not matches:
				break
	_check("generated chunks match the one-block lookup", matches)
	_check("the dark world data is deterministic",
		_chunk_bytes(WorldData.new(7, DimensionTable.DARK).chunk_at(Vector2i(0, 0)))
		== _chunk_bytes(data.chunk_at(Vector2i(0, 0))))
	_check("the dark chunk has solid ground at the origin",
		data.get_block(0, data.gen.height_at(0, 0), 0) != BlockTable.AIR)

	_finish()


func _sig(placements: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for placement in placements:
		var structure: Structure = placement["structure"]
		parts.append("%s@%d,%d,%d" % [structure.id, placement["x0"], placement["z0"],
			placement["floor_y"]])
	return "|".join(parts)


func _any_block(gen: RuinGen, wanted: int, also: int = -1) -> bool:
	for position: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
			Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(0, 2)]:
		var chunk := gen.generate_chunk(position)
		for section in chunk.sections:
			for id in section.blocks:
				if id == wanted or (also >= 0 and id == also):
					return true
	return false


func _chunk_bytes(chunk: Chunk) -> PackedByteArray:
	var bytes := PackedByteArray()
	for section in chunk.sections:
		bytes.append_array(section.blocks)
	return bytes


func _finish() -> void:
	print("ruin_gen_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

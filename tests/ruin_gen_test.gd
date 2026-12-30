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

	# Ruins stand on the 24×24 grid and stay inside their own cell.
	var ruins := 0
	var portal_ruins := 0
	var machine_ruins := 0
	var inside_cells := true
	for cz in range(-2, 3):
		for cx in range(-2, 3):
			var cell := Vector2i(cx, cz)
			var ruin := gen.ruin_in_cell(cell)
			if ruin.is_empty():
				continue
			ruins += 1
			if bool(ruin["portal"]):
				portal_ruins += 1
			if not gen._machine_at(ruin, cell).is_empty():
				machine_ruins += 1
			var x0: int = ruin["x0"]
			var z0: int = ruin["z0"]
			if x0 <= cx * RuinGen.RUIN_CELL or x0 + int(ruin["width"]) >= (cx + 1) * RuinGen.RUIN_CELL \
					or z0 <= cz * RuinGen.RUIN_CELL or z0 + int(ruin["depth"]) >= (cz + 1) * RuinGen.RUIN_CELL:
				inside_cells = false
	_check("the plain has ruins", ruins > 0, "%d ruins" % ruins)
	_check("some ruins carry a portal frame", portal_ruins > 0, "%d portal ruins" % portal_ruins)
	_check("some ruins hold a machine", machine_ruins > 0, "%d machine ruins" % machine_ruins)
	_check("every ruin stays inside its own 24×24 cell", inside_cells)
	_check("the same seed has the same ruin in a cell",
		gen.ruin_in_cell(Vector2i(0, 0)) == other.ruin_in_cell(Vector2i(0, 0)))
	_check("a ruin is found in a generated chunk of the plain", _any_block(gen,
		BlockTable.DARK_BRICK) and _any_block(gen, BlockTable.DARK_METAL)
		and _any_block(gen, BlockTable.MACHINE))

	# A portal ruin's frame is a 4×5 ring of frame blocks around a 2×3 clear opening.
	var frame_checked := false
	for cz in range(-4, 5):
		for cx in range(-4, 5):
			var cell := Vector2i(cx, cz)
			var ruin := gen.ruin_in_cell(cell)
			if ruin.is_empty() or not bool(ruin["portal"]):
				continue
			var x0: int = ruin["x0"]
			var z0: int = ruin["z0"]
			var plane_z: int = z0 + int(ruin["depth"]) / 2
			var floor_y: int = ruin["floor_y"]
			var ring_ok := true
			var opening_ok := true
			for row in RuinGen.FRAME_HEIGHT:
				for lx in RuinGen.FRAME_WIDTH:
					var id := gen.block_at(x0 + 1 + lx, floor_y + 1 + row, plane_z)
					var edge := lx == 0 or lx == RuinGen.FRAME_WIDTH - 1 \
						or row == 0 or row == RuinGen.FRAME_HEIGHT - 1
					if edge:
						if not BlockTable.is_frame_block(id):
							ring_ok = false
					elif id != BlockTable.AIR:
						opening_ok = false
			_check("a ruin's frame is a 4×5 ring of frame blocks", ring_ok)
			_check("a ruin's frame has a clear 2×3 opening", opening_ok)
			frame_checked = true
			break
		if frame_checked:
			break
	_check("a portal ruin was checked", frame_checked)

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

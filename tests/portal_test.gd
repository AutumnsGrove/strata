extends SceneTree

## S7: portal frames, ignition, putting out and arrival (D27, D107), pure over `WorldData`. A
## valid frame is a rectangular ring of dark brick and/or dark metal (min 4×5 outer, 2×3 inside)
## in one vertical plane around a clear inside; any larger rectangular size is valid. Ignition
## fills the inside with portal blocks; breaking the ring or a portal block puts it out. Arrival
## finds a lit portal near the same x/z or builds and lights one on the surface.
##
## Run: godot --headless --path . --script res://tests/portal_test.gd

const HIGH := 180

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var data := WorldData.new(1)

	# Happy: the minimum 2×3 inside (4×5 outer) in brick, metal and mixed, in both planes.
	var brick := _make_frame(data, 8, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	_check("a 4×5 brick frame is found around its inside",
		not brick.is_empty() and brick["width"] == 2 and brick["height"] == 3
		and brick["axis"] == 0, str(brick))
	if not brick.is_empty():
		_check("the frame lists its six inside cells", (brick["cells"] as Array).size() == 6)
		_check("the frame lists its fourteen ring cells", (brick["ring"] as Array).size() == 14)
		_check("the frame's origin is the inside's bottom-left",
			brick["origin"] == Vector3i(8, HIGH, 8), str(brick["origin"]))
	var metal := _make_frame(data, 40, HIGH, 8, 2, 3, BlockTable.DARK_METAL)
	_check("a dark metal frame is valid", not metal.is_empty())
	var mixed := _make_frame(data, 60, HIGH, 8, 2, 3, BlockTable.DARK_BRICK, BlockTable.DARK_METAL)
	_check("a mixed brick and metal frame is valid", not mixed.is_empty())
	var sideways := _make_frame(data, 8, HIGH, 60, 2, 3, BlockTable.DARK_BRICK, BlockTable.DARK_BRICK, 1)
	_check("a frame in the other vertical plane is valid",
		not sideways.is_empty() and sideways["axis"] == 1, str(sideways))
	var wide := _make_frame(data, 80, HIGH, 8, 4, 5, BlockTable.DARK_BRICK)
	_check("a larger 6×7 frame is valid (any size above the minimum)",
		not wide.is_empty() and wide["width"] == 4 and wide["height"] == 5,
		str(wide))
	_check("a valid frame is found from any of its inside cells",
		not Portal.find_frame(data, Vector3i(81, HIGH + 2, 8)).is_empty())

	# Bad: holes, too small, wrong blocks, not a ring, not around the clicked cell.
	var holed := _make_frame(data, 100, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	data.set_block(100, HIGH + 3, 8, BlockTable.AIR)
	_check("a hole in the top of the ring is refused",
		Portal.find_frame(data, Vector3i(100, HIGH, 8)).is_empty())
	_make_frame(data, 120, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	data.set_block(119, HIGH + 1, 8, BlockTable.AIR)
	_check("a hole in the side of the ring is refused",
		Portal.find_frame(data, Vector3i(120, HIGH, 8)).is_empty())
	_make_frame(data, 140, HIGH, 8, 1, 2, BlockTable.DARK_BRICK)
	_check("a 3×4 outer (1×2 inside) frame is too small",
		Portal.find_frame(data, Vector3i(140, HIGH, 8)).is_empty())
	_make_frame(data, 160, HIGH, 8, 2, 2, BlockTable.DARK_BRICK)
	_check("a 2×2 inside is too short",
		Portal.find_frame(data, Vector3i(160, HIGH, 8)).is_empty())
	_make_frame(data, 180, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	data.set_block(179, HIGH + 2, 8, BlockTable.STONE)
	_check("a wrong block in the ring is refused",
		Portal.find_frame(data, Vector3i(180, HIGH, 8)).is_empty())
	_make_frame(data, 200, HIGH, 8, 2, 3, BlockTable.STONE)
	_check("a ring of stone is not a portal frame",
		Portal.find_frame(data, Vector3i(200, HIGH, 8)).is_empty())
	# A bottom and sides without a top is not a frame.
	_make_frame(data, 220, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	for x in range(219, 223):
		data.set_block(x, HIGH + 3, 8, BlockTable.AIR)
	_check("an open-topped frame is refused",
		Portal.find_frame(data, Vector3i(220, HIGH, 8)).is_empty())
	_check("clicking a frame block is not inside a frame",
		Portal.find_frame(data, Vector3i(7, HIGH, 8)).is_empty())
	_check("clicking empty air away from any frame finds nothing",
		Portal.find_frame(data, Vector3i(500, HIGH, 500)).is_empty())

	# Sad: a blocked or flooded inside.
	_make_frame(data, 240, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	data.set_block(240, HIGH + 1, 8, BlockTable.STONE)
	_check("a solid block inside the frame refuses it",
		Portal.find_frame(data, Vector3i(240, HIGH, 8)).is_empty())
	_make_frame(data, 260, HIGH, 8, 2, 3, BlockTable.DARK_BRICK)
	data.set_block(260, HIGH, 8, BlockTable.WATER)
	_check("water inside the frame refuses it",
		Portal.find_frame(data, Vector3i(260, HIGH, 8)).is_empty())

	# Ignition fills the inside with portal blocks; a lit frame still reads as a frame.
	_make_frame(data, 8, HIGH + 40, 8, 2, 3, BlockTable.DARK_BRICK)
	var lit := Portal.light(data, Vector3i(8, HIGH + 40, 8))
	_check("igniting a valid frame succeeds", not lit.is_empty())
	_check("the inside is filled with portal blocks",
		data.get_block(8, HIGH + 40, 8) == BlockTable.PORTAL
		and data.get_block(9, HIGH + 42, 8) == BlockTable.PORTAL)
	_check("the ring stays dark brick", data.get_block(7, HIGH + 40, 8) == BlockTable.DARK_BRICK)
	_check("a lit frame still reads as a valid frame",
		not Portal.find_frame(data, Vector3i(8, HIGH + 40, 8)).is_empty())
	_check("igniting an invalid frame does nothing",
		Portal.light(data, Vector3i(500, HIGH, 500)).is_empty())
	_check("igniting outside any frame changes nothing",
		data.get_block(500, HIGH, 500) == BlockTable.AIR)

	# Putting out: breaking the ring, or a portal block, turns the portal cells back to air.
	data.set_block(7, HIGH + 40, 8, BlockTable.AIR)
	var changed_frame := Portal.sweep(data, Vector3i(7, HIGH + 40, 8), BlockTable.DARK_BRICK)
	_check("breaking a frame block puts the portal out", changed_frame.size() == 6,
		"%d cells" % changed_frame.size())
	_check("the portal cells are air again",
		data.get_block(8, HIGH + 40, 8) == BlockTable.AIR
		and data.get_block(9, HIGH + 42, 8) == BlockTable.AIR)

	_make_frame(data, 30, HIGH + 40, 8, 2, 3, BlockTable.DARK_BRICK)
	Portal.light(data, Vector3i(30, HIGH + 40, 8))
	data.set_block(30, HIGH + 40, 8, BlockTable.AIR)
	var changed_portal := Portal.sweep(data, Vector3i(30, HIGH + 40, 8), BlockTable.PORTAL)
	_check("breaking a portal block puts the rest of that portal out", changed_portal.size() == 5,
		"%d cells" % changed_portal.size())
	_check("the other portal cells are air",
		data.get_block(31, HIGH + 42, 8) == BlockTable.AIR)

	# A frame corner only touches the opening diagonally: breaking it still puts the portal out.
	_make_frame(data, 70, HIGH + 40, 8, 2, 3, BlockTable.DARK_BRICK, BlockTable.DARK_METAL)
	Portal.light(data, Vector3i(70, HIGH + 40, 8))
	data.set_block(69, HIGH + 39, 8, BlockTable.AIR)
	var changed_corner := Portal.sweep(data, Vector3i(69, HIGH + 39, 8), BlockTable.DARK_METAL)
	_check("breaking a frame corner puts the portal out", changed_corner.size() == 6,
		"%d cells" % changed_corner.size())
	_check("the portal cells are air after a corner break",
		data.get_block(70, HIGH + 40, 8) == BlockTable.AIR
		and data.get_block(71, HIGH + 42, 8) == BlockTable.AIR)

	_make_frame(data, 50, HIGH + 40, 8, 2, 3, BlockTable.DARK_BRICK)
	Portal.light(data, Vector3i(50, HIGH + 40, 8))
	data.set_block(53, HIGH + 40, 8, BlockTable.COBBLE)
	# Break the cobble beside the frame (not part of the ring).
	data.set_block(53, HIGH + 40, 8, BlockTable.AIR)
	var kept := Portal.sweep(data, Vector3i(53, HIGH + 40, 8), BlockTable.COBBLE)
	_check("breaking a block beside an intact portal leaves it lit",
		kept.is_empty() and data.get_block(50, HIGH + 40, 8) == BlockTable.PORTAL)

	# Arrival: find a lit portal near the same x/z, or build and light one on the surface.
	var dark := WorldData.new(1, DimensionTable.DARK)
	var first := Portal.ensure_portal(dark, 4, 4)
	_check("arrival with no portal near builds one", bool(first["built"]), str(first))
	var cell: Vector3i = first["cell"]
	_check("the built portal is a 4×5 frame with a 2×3 lit inside",
		dark.get_block(cell.x, cell.y, cell.z) == BlockTable.PORTAL
		and not Portal.find_frame(dark, cell).is_empty())
	var built_frame := Portal.find_frame(dark, cell)
	_check("the built frame is the minimum size",
		not built_frame.is_empty() and built_frame["width"] == 2 and built_frame["height"] == 3)
	var landing: Vector3 = first["landing"]
	_check("the landing is outside the portal", not Portal.touches_portal(dark, landing, 0.3, 1.8),
		str(landing))
	var fx := floori(landing.x)
	var fy := floori(landing.y)
	var fz := floori(landing.z)
	_check("the landing stands on solid ground",
		BlockTable.is_solid(dark.get_block(fx, fy - 1, fz)), str(landing))
	_check("the landing has room for the player",
		not BlockTable.is_solid(dark.get_block(fx, fy, fz))
		and not BlockTable.is_solid(dark.get_block(fx, fy + 1, fz)))
	_check("the built portal is found near the same x/z",
		not Portal.find_lit_near(dark, 4, 4).is_empty())
	var again := Portal.ensure_portal(dark, 4, 4)
	_check("arriving again finds the existing portal instead of building another",
		not bool(again["built"]) and again["cell"] == cell, str(again))
	_check("arrival at a neighbouring cell finds the same portal",
		not bool(Portal.ensure_portal(dark, 5, 4)["built"]))
	_check("the landing is standable beside the found portal",
		again["landing"] == landing, "%s vs %s" % [again["landing"], landing])

	# Standing inside a lit portal is detected; standing on the landing is not.
	var inside := Vector3(float(cell.x) + 0.5, float(cell.y), float(cell.z) + 0.5)
	_check("the player's box inside the portal overlaps it",
		Portal.touches_portal(dark, inside, 0.3, 1.8))
	_check("a point just outside the frame does not overlap a portal",
		not Portal.touches_portal(dark, Vector3(inside.x, inside.y, inside.z + 2.0), 0.3, 1.8))

	# Landing beside a hand-built frame on solid ground picks a clear side.
	var field := WorldData.new(1)
	for x in range(-4, 12):
		for z in range(-4, 12):
			field.set_block(x, 150, z, BlockTable.STONE)
	_make_frame(field, 2, 151, 2, 2, 3, BlockTable.DARK_BRICK)
	Portal.light(field, Vector3i(2, 151, 2))
	var side_landing := Portal.landing_for(field, Vector3i(2, 151, 2))
	_check("landing beside a built frame stands on its ground",
		BlockTable.is_solid(field.get_block(floori(side_landing.x), floori(side_landing.y) - 1,
			floori(side_landing.z))) and not Portal.touches_portal(field, side_landing, 0.3, 1.8),
		str(side_landing))

	# A frame boxed in on both sides still yields a standable landing.
	for x in range(-1, 7):
		for z in range(-1, 7):
			if z != 2:
				field.set_block(x, 151, z, BlockTable.STONE)
				field.set_block(x, 152, z, BlockTable.STONE)
				field.set_block(x, 153, z, BlockTable.STONE)
	var boxed := Portal.landing_for(field, Vector3i(2, 151, 2))
	var bx := floori(boxed.x)
	var by := floori(boxed.y)
	var bz := floori(boxed.z)
	_check("a boxed-in frame still gets a clear standable landing",
		BlockTable.is_solid(field.get_block(bx, by - 1, bz))
		and not BlockTable.is_solid(field.get_block(bx, by, bz))
		and not BlockTable.is_solid(field.get_block(bx, by + 1, bz)), str(boxed))

	_finish()


## Build a frame around an inside opening of width × height whose bottom-left inside cell is at
## (x0, y0, z). `axis` 0 is the XY plane (z fixed), 1 the YZ plane (x fixed).
func _make_frame(data: WorldData, x0: int, y0: int, z0: int, width: int, height: int,
		material: int, corner_material: int = -1, axis: int = 0) -> Dictionary:
	var corner := material if corner_material < 0 else corner_material
	for row in range(-1, height + 1):
		for col in range(-1, width + 1):
			var edge := row == -1 or row == height or col == -1 or col == width
			if not edge:
				continue
			var is_corner := (row == -1 or row == height) and (col == -1 or col == width)
			var block := corner if is_corner else material
			if axis == 0:
				data.set_block(x0 + col, y0 + row, z0, block)
			else:
				data.set_block(x0, y0 + row, z0 + col, block)
	return Portal.find_frame(data, Vector3i(x0, y0, z0) if axis == 0 else Vector3i(x0, y0, z0))


func _finish() -> void:
	print("portal_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

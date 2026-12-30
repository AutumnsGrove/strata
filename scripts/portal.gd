class_name Portal
extends RefCounted

## S7: portals as pure rules over `WorldData` (D27, D107). A portal is a rectangular ring of dark
## brick and/or dark metal in one vertical plane around a clear inside of at least 2×3 (a 4×5
## outer frame); ignition fills the inside with portal blocks; breaking the ring (or a portal
## block) puts the portal out; and travel helpers find or build a matching portal at the same x/z
## in the other dimension and pick a safe place to stand beside it.

const MIN_INSIDE_WIDTH := 2
const MIN_INSIDE_HEIGHT := 3
const MAX_INSIDE_WIDTH := 48
const MAX_INSIDE_HEIGHT := 48
## Travel search (D107): first look a column either side of the arrival point over the full
## world height, then widen near the destination surface.
const NEAR_RADIUS := 1
const SEARCH_RADIUS := 8
const SEARCH_VERTICAL := 24
const PORTAL_FRAME_WIDTH := 4
const PORTAL_FRAME_HEIGHT := 5

const _SIX: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]


## Whether a block can sit inside a frame's opening: only air, or the portal blocks themselves so
## a lit portal still reads as a valid frame.
static func is_interior(id: int) -> bool:
	return id == BlockTable.AIR or id == BlockTable.PORTAL


## Whether a frame's inside can be lit (air before ignition, portal once lit).
static func find_frame(data: WorldData, inside: Vector3i) -> Dictionary:
	if not is_interior(data.get_block(inside.x, inside.y, inside.z)):
		return {}
	for axis in 2:
		var frame := _find_in_plane(data, inside, axis)
		if not frame.is_empty():
			return frame
	return {}


## Light the frame around `inside`, filling its opening with portal blocks through
## `WorldData.set_block`. Returns the frame dictionary, or {} when there is no valid frame.
static func light(data: WorldData, inside: Vector3i) -> Dictionary:
	var frame := find_frame(data, inside)
	if frame.is_empty():
		return {}
	for cell: Vector3i in frame["cells"]:
		data.set_block(cell.x, cell.y, cell.z, BlockTable.PORTAL)
	return frame


## Put out any portal that `was_id` at `pos` was holding up (D107): `pos` has just been broken.
## Returns the portal cells that were turned back to air.
static func sweep(data: WorldData, pos: Vector3i, was_id: int) -> Array[Vector3i]:
	var changed: Array[Vector3i] = []
	var seeds: Array[Vector3i] = []
	if was_id == BlockTable.PORTAL:
		seeds.append(pos)
	# Look at all 26 surrounding cells, not just the six faces: a frame's corner block only
	# touches the opening diagonally (e.g. bottom-left corner to the opening's bottom-left cell).
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for dz in range(-1, 2):
				if dx == 0 and dy == 0 and dz == 0:
					continue
				var neighbour := pos + Vector3i(dx, dy, dz)
				if data.get_block(neighbour.x, neighbour.y, neighbour.z) == BlockTable.PORTAL:
					seeds.append(neighbour)
	for seed in seeds:
		var component := _portal_component(data, seed)
		if component.is_empty():
			continue
		# Breaking a portal block puts its portal out; breaking the ring does too, while a
		# broken block beside an intact frame leaves the portal alone.
		var keep := was_id != BlockTable.PORTAL and not find_frame(data, seed).is_empty()
		if keep:
			continue
		for cell in component:
			if data.get_block(cell.x, cell.y, cell.z) == BlockTable.PORTAL:
				data.set_block(cell.x, cell.y, cell.z, BlockTable.AIR)
				changed.append(cell)
	return changed


## Find a lit portal near the column (x, z), or {} when there is none: the nearest column first
## over the full world height, then a wider search around the destination surface.
static func find_lit_near(data: WorldData, x: int, z: int) -> Dictionary:
	var surface: int = data.gen.height_at(x, z)
	for radius in range(NEAR_RADIUS + 1):
		var near := _scan_portal(data, x, z, radius, Chunk.MIN_Y, Chunk.MAX_Y, surface)
		if not near.is_empty():
			return near
	for radius in range(NEAR_RADIUS + 1, SEARCH_RADIUS + 1):
		var low := maxi(Chunk.MIN_Y, surface - SEARCH_VERTICAL)
		var high := mini(Chunk.MAX_Y, surface + SEARCH_VERTICAL)
		var found := _scan_portal(data, x, z, radius, low, high, surface)
		if not found.is_empty():
			return found
	return {}


## Arrival at (x, z) in `data`'s dimension: find a lit portal near there and land beside it, or
## build a fresh 4×5 frame on the surface and land in front of it (D107). Returns
## {"cell": Vector3i, "landing": Vector3, "built": bool}.
static func ensure_portal(data: WorldData, x: int, z: int) -> Dictionary:
	var found := find_lit_near(data, x, z)
	if not found.is_empty():
		var cell: Vector3i = found["cell"]
		return {"cell": cell, "landing": landing_for(data, cell), "built": false}
	return build_portal(data, x, z)


## Build and light a 4×5 frame standing on the surface at the same z, with the opening's first
## column at x and its bottom row at the player's foot level, plus a cleared landing cell in
## front of it. Returns {"cell": Vector3i, "landing": Vector3, "built": true}.
static func build_portal(data: WorldData, x: int, z: int) -> Dictionary:
	var x0 := x
	var plane_z := z
	var ground: int = Chunk.MIN_Y
	for cx in range(x0 - 1, x0 + PORTAL_FRAME_WIDTH):
		for cz in [plane_z, plane_z + 1]:
			var height: int = data.gen.height_at(cx, cz)
			if height > ground:
				ground = height
	var y0 := ground + 1
	var ring_bottom := y0 - 1
	var ring_top := ring_bottom + PORTAL_FRAME_HEIGHT - 1
	for cx in range(x0 - 1, x0 + PORTAL_FRAME_WIDTH):
		_prep_column(data, cx, plane_z, ring_bottom, ring_top + 2)
	# The landing column in front of the frame, grounded at the same level and cleared for a player.
	_prep_column(data, x0, plane_z + 1, y0, ring_top + 2)
	for cx in range(x0 - 1, x0 + PORTAL_FRAME_WIDTH):
		data.set_block(cx, ring_bottom, plane_z, _ring_block(cx, ring_bottom, x0, ring_bottom))
		data.set_block(cx, ring_top, plane_z, _ring_block(cx, ring_top, x0, ring_bottom))
	for y in range(ring_bottom + 1, ring_top):
		data.set_block(x0 - 1, y, plane_z, BlockTable.DARK_BRICK)
		data.set_block(x0 + PORTAL_FRAME_WIDTH - 2, y, plane_z, BlockTable.DARK_BRICK)
	for cx in range(x0, x0 + PORTAL_FRAME_WIDTH - 2):
		for y in range(y0, y0 + MIN_INSIDE_HEIGHT):
			data.set_block(cx, y, plane_z, BlockTable.PORTAL)
	return {
		"cell": Vector3i(x0, y0, plane_z),
		"landing": Vector3(x0 + 0.5, float(y0), plane_z + 1.5),
		"built": true,
	}


## A safe standing position beside a lit portal: feet on solid ground outside the frame, clear
## for the player's height. Prepares the first candidate side when neither is naturally clear.
static func landing_for(data: WorldData, portal_cell: Vector3i) -> Vector3:
	var frame := find_frame(data, portal_cell)
	if frame.is_empty():
		var surface: int = data.gen.height_at(portal_cell.x, portal_cell.z)
		return Vector3(portal_cell.x + 0.5, float(surface + 1), portal_cell.z + 0.5)
	var axis: int = frame["axis"]
	var plane: int = frame["plane"]
	var origin: Vector3i = frame["origin"]
	var width: int = frame["width"]
	var y := origin.y
	var candidates: Array[Vector3i] = []
	for side in [1, -1]:
		if axis == 0:
			candidates.append(Vector3i(origin.x, y, plane + side))
			candidates.append(Vector3i(origin.x + width - 1, y, plane + side))
		else:
			candidates.append(Vector3i(plane + side, y, origin.z))
			candidates.append(Vector3i(plane + side, y, origin.z + width - 1))
	for cell in candidates:
		if _standable(data, cell):
			return _feet(cell)
	var chosen := candidates[0]
	var below := chosen + Vector3i(0, -1, 0)
	if not BlockTable.is_solid(data.get_block(below.x, below.y, below.z)):
		data.set_block(below.x, below.y, below.z, BlockTable.DARK_BRICK)
	data.set_block(chosen.x, chosen.y, chosen.z, BlockTable.AIR)
	data.set_block(chosen.x, chosen.y + 1, chosen.z, BlockTable.AIR)
	return _feet(chosen)


## Whether the player's body box at `feet` overlaps any portal block.
static func touches_portal(data: WorldData, feet: Vector3, half_width: float, height: float) -> bool:
	if height <= 0.0:
		return false
	var min_x := floori(feet.x - half_width)
	var max_x := floori(feet.x + half_width - 0.0001)
	var min_y := floori(feet.y)
	var max_y := floori(feet.y + height - 0.0001)
	var min_z := floori(feet.z - half_width)
	var max_z := floori(feet.z + half_width - 0.0001)
	for y in range(min_y, max_y + 1):
		for z in range(min_z, max_z + 1):
			for x in range(min_x, max_x + 1):
				if data.get_block(x, y, z) == BlockTable.PORTAL:
					return true
	return false


## Find the portal around `inside` in one plane: axis 0 is the XY plane (z = plane, horizontal
## x), axis 1 is the YZ plane (x = plane, horizontal z).
static func _find_in_plane(data: WorldData, inside: Vector3i, axis: int) -> Dictionary:
	var plane := inside.z if axis == 0 else inside.x
	var h0 := inside.x if axis == 0 else inside.z
	var y0 := inside.y
	var hmin := h0
	while h0 - hmin < MAX_INSIDE_WIDTH and is_interior(_at(data, axis, plane, hmin - 1, y0)):
		hmin -= 1
	if not BlockTable.is_frame_block(_at(data, axis, plane, hmin - 1, y0)):
		return {}
	var hmax := h0
	while hmax - h0 < MAX_INSIDE_WIDTH and is_interior(_at(data, axis, plane, hmax + 1, y0)):
		hmax += 1
	if not BlockTable.is_frame_block(_at(data, axis, plane, hmax + 1, y0)):
		return {}
	var width := hmax - hmin + 1
	if width < MIN_INSIDE_WIDTH:
		return {}
	var ymin := y0
	while true:
		if y0 - ymin >= MAX_INSIDE_HEIGHT:
			return {}
		var row := ymin - 1
		var all_interior := true
		for h in range(hmin, hmax + 1):
			if not is_interior(_at(data, axis, plane, h, row)):
				all_interior = false
				break
		if all_interior:
			ymin = row
			continue
		if not _row_is_frame(data, axis, plane, hmin - 1, hmax + 1, row):
			return {}
		break
	var ymax := y0
	while true:
		if ymax - y0 >= MAX_INSIDE_HEIGHT:
			return {}
		var row := ymax + 1
		var all_interior := true
		for h in range(hmin, hmax + 1):
			if not is_interior(_at(data, axis, plane, h, row)):
				all_interior = false
				break
		if all_interior:
			ymax = row
			continue
		if not _row_is_frame(data, axis, plane, hmin - 1, hmax + 1, row):
			return {}
		break
	var height := ymax - ymin + 1
	if height < MIN_INSIDE_HEIGHT:
		return {}
	if not _row_is_frame(data, axis, plane, hmin - 1, hmax + 1, ymin - 1):
		return {}
	if not _row_is_frame(data, axis, plane, hmin - 1, hmax + 1, ymax + 1):
		return {}
	for y in range(ymin - 1, ymax + 2):
		if not BlockTable.is_frame_block(_at(data, axis, plane, hmin - 1, y)):
			return {}
		if not BlockTable.is_frame_block(_at(data, axis, plane, hmax + 1, y)):
			return {}
	var cells: Array[Vector3i] = []
	var ring: Array[Vector3i] = []
	for y in range(ymin, ymax + 1):
		for h in range(hmin, hmax + 1):
			cells.append(_cell(axis, plane, h, y))
	for y in range(ymin - 1, ymax + 2):
		for h in range(hmin - 1, hmax + 2):
			if y == ymin - 1 or y == ymax + 1 or h == hmin - 1 or h == hmax + 1:
				ring.append(_cell(axis, plane, h, y))
	return {
		"axis": axis,
		"plane": plane,
		"origin": _cell(axis, plane, hmin, ymin),
		"width": width,
		"height": height,
		"cells": cells,
		"ring": ring,
	}


static func _cell(axis: int, plane: int, h: int, y: int) -> Vector3i:
	if axis == 0:
		return Vector3i(h, y, plane)
	return Vector3i(plane, y, h)


static func _at(data: WorldData, axis: int, plane: int, h: int, y: int) -> int:
	var cell := _cell(axis, plane, h, y)
	return data.get_block(cell.x, cell.y, cell.z)


static func _row_is_frame(data: WorldData, axis: int, plane: int, from_h: int, to_h: int,
		y: int) -> bool:
	for h in range(from_h, to_h + 1):
		if not BlockTable.is_frame_block(_at(data, axis, plane, h, y)):
			return false
	return true


static func _portal_component(data: WorldData, start: Vector3i) -> Array[Vector3i]:
	var cells: Array[Vector3i] = []
	if data.get_block(start.x, start.y, start.z) != BlockTable.PORTAL:
		return cells
	var seen := {start: true}
	var queue: Array[Vector3i] = [start]
	while not queue.is_empty():
		var cell: Vector3i = queue.pop_front()
		if data.get_block(cell.x, cell.y, cell.z) != BlockTable.PORTAL:
			continue
		cells.append(cell)
		for direction in _SIX:
			var neighbour := cell + direction
			if not seen.has(neighbour):
				seen[neighbour] = true
				queue.append(neighbour)
	return cells


static func _scan_portal(data: WorldData, x: int, z: int, radius: int, low: int, high: int,
		surface: int) -> Dictionary:
	var columns: Array[Vector2i] = []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if maxi(absi(dx), absi(dz)) == radius:
				columns.append(Vector2i(x + dx, z + dz))
	if radius == 0:
		columns.append(Vector2i(x, z))
	var span := high - surface
	for offset in range(0, maxi(surface - low, span) + 1):
		for y in [surface + offset, surface - offset]:
			if y < low or y > high:
				continue
			for column in columns:
				if data.get_block(column.x, y, column.y) == BlockTable.PORTAL:
					return {"cell": Vector3i(column.x, y, column.y)}
	return {}


static func _prep_column(data: WorldData, x: int, z: int, floor_y: int, clear_to: int) -> void:
	var surface: int = data.gen.height_at(x, z)
	for y in range(surface + 1, floor_y):
		if not BlockTable.is_solid(data.get_block(x, y, z)):
			data.set_block(x, y, z, BlockTable.DARK_BRICK)
	for y in range(floor_y, clear_to):
		data.set_block(x, y, z, BlockTable.AIR)


static func _ring_block(x: int, y: int, x0: int, y0: int) -> int:
	var corner := (x == x0 - 1 or x == x0 + PORTAL_FRAME_WIDTH - 2) \
		and (y == y0 or y == y0 + PORTAL_FRAME_HEIGHT - 1)
	return BlockTable.DARK_METAL if corner else BlockTable.DARK_BRICK


static func _standable(data: WorldData, cell: Vector3i) -> bool:
	var below := cell + Vector3i(0, -1, 0)
	if not BlockTable.is_solid(data.get_block(below.x, below.y, below.z)):
		return false
	if BlockTable.is_solid(data.get_block(cell.x, cell.y, cell.z)):
		return false
	if BlockTable.is_solid(data.get_block(cell.x, cell.y + 1, cell.z)):
		return false
	return true


static func _feet(cell: Vector3i) -> Vector3:
	return Vector3(cell.x + 0.5, float(cell.y), cell.z + 0.5)

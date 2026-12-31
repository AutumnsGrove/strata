class_name Structure
extends RefCounted

## S8: a structure template (D111). Pure data — a named, rotatable block template authored as
## bottom-to-top text layers like the textures, so a structure diffs as plainly as a tile.
##
## In a layer, `.` is explicit air (clears whatever is there), a space is leave-untouched (the
## terrain or a neighbour shows through), and any other character maps through the legend to a
## block id. Local y 0 is the floor level; every footprint column should have a solid block at y 0
## so a placement can ground it.

const LEAVE := -1

var id: String = ""
var size: Vector3i = Vector3i.ZERO
## Local Vector3i -> block id for every non-leave cell (explicit AIR included).
var blocks: Dictionary = {}
var _columns: Dictionary = {}


## Build a template from bottom-to-top layers of text rows. Returns null when the layers are
## ragged, empty, use an unknown char or name an unknown block in the legend.
static func from_layers(template_id: String, legend: Dictionary, layers: Array) -> Structure:
	if layers.is_empty():
		return null
	for key in legend:
		var char := str(key)
		if char.length() != 1 or char == "." or char == " ":
			return null
		if not legend[key] is int and not legend[key] is float:
			return null
		var block_id := int(legend[key])
		if block_id == BlockTable.AIR or not BlockTable.has(block_id):
			return null
	var width := -1
	var depth := -1
	for layer in layers:
		var rows: Array = layer
		if rows.is_empty():
			return null
		if depth == -1:
			depth = rows.size()
		elif rows.size() != depth:
			return null
		for row in rows:
			var line := str(row)
			if width == -1:
				width = line.length()
			elif line.length() != width:
				return null
	if width <= 0:
		return null
	var structure := Structure.new()
	structure.id = template_id
	structure.size = Vector3i(width, layers.size(), depth)
	for y in layers.size():
		var rows: Array = layers[y]
		for z in depth:
			var line := str(rows[z])
			for x in width:
				var char := line[x]
				if char == " ":
					continue
				if char == ".":
					structure.blocks[Vector3i(x, y, z)] = BlockTable.AIR
					continue
				if not legend.has(char):
					return null
				structure.blocks[Vector3i(x, y, z)] = int(legend[char])
	return structure


## The block at a local cell: a block id (AIR included for explicit clears) or LEAVE when the
## template does not touch that cell.
func block_at(local: Vector3i) -> int:
	if local.x < 0 or local.y < 0 or local.z < 0 \
			or local.x >= size.x or local.y >= size.y or local.z >= size.z:
		return LEAVE
	return int(blocks.get(local, LEAVE))


## Every x/z column of the template that touches at least one cell, as a list of Vector2i.
func footprint() -> Array[Vector2i]:
	var seen := {}
	for key in blocks:
		var cell: Vector3i = key
		seen[Vector2i(cell.x, cell.z)] = true
	var result: Array[Vector2i] = []
	for key in seen:
		var column: Vector2i = key
		result.append(column)
	result.sort()
	return result


## Whether the template touches local column x, z at any height.
func covers_column(x: int, z: int) -> bool:
	if _columns.is_empty():
		_ensure_columns()
	return _columns.has(Vector2i(x, z))


func _ensure_columns() -> void:
	_columns.clear()
	for key in blocks:
		var cell: Vector3i = key
		_columns[Vector2i(cell.x, cell.z)] = true


## Whether a footprint column has a solid block at floor level, so it needs a foundation under it.
## A column that only starts higher up (a roof eave overhanging the ground) has no footing.
func has_footing(x: int, z: int) -> bool:
	return BlockTable.is_solid(block_at(Vector3i(x, 0, z)))


## Whether every footprint column is grounded or is a clear overhang, with at least one footing.
## A hole in the floor (explicit air at y 0) is refused; a column left untouched at y 0 and used
## higher up (an eave) is allowed.
func is_grounded() -> bool:
	var footings := 0
	for column in footprint():
		var base := block_at(Vector3i(column.x, 0, column.y))
		if base == LEAVE:
			continue
		if not BlockTable.is_solid(base):
			return false
		footings += 1
	return footings > 0


## A copy rotated clockwise (viewed from above) by `turns` quarter turns about y.
func rotated(turns: int) -> Structure:
	var steps := posmod(turns, 4)
	var result := Structure.new()
	result.id = id
	result.size = size
	result.blocks = blocks.duplicate()
	result._columns = _columns.duplicate() if not _columns.is_empty() else {}
	for _step in steps:
		var next := Structure.new()
		next.id = id
		next.size = Vector3i(result.size.z, result.size.y, result.size.x)
		for key in result.blocks:
			var cell: Vector3i = key
			var turned := Vector3i(result.size.z - 1 - cell.z, cell.y, cell.x)
			next.blocks[turned] = result.blocks[key]
		result = next
	return result

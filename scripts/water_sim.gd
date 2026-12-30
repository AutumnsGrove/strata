class_name WaterSim
extends RefCounted

## S6: the water simulation (D21, D97). Pure rules over `WorldData`, stepped at a fixed tick by the
## caller; the sim itself owns no timer and no nodes, so a test can run it to rest over a hand-made
## world.
##
## Rules:
##  - A source (level 0) spreads level 1 to its horizontal air neighbours and falls into air below.
##  - A flowing cell of level L spreads level L + 1 to horizontal air neighbours while L + 1 <= 7.
##  - Water prefers falling: a cell with air below puts water there and does not spread sideways;
##    a cell in a falling column (water below) also does not spread sideways. Where it lands on
##    solid ground it spreads sideways at level 1.
##  - A cell fed from above is level 1 (a falling cell) and spreads sideways at level 1.
##  - A flowing cell takes the level of its strongest horizontal feeder; with no feeder at all it
##    dries up to air, so removing a source recedes the flow one cell per tick.
##  - Infinite source: a flowing cell with solid ground below and at least two horizontal source
##    neighbours becomes a source.
##  - The sim works from a dirty set: `mark_dirty` queues a cell and its six neighbours, and `step`
##    only visits what is queued. A quiet sim has an empty queue and costs nothing.

const MAX_LEVEL := 7
const HORIZONTAL: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]
## Every cell whose rules can read the changed block (D105, D106): a cell reads its own block and
## the blocks directly above and below it, plus — for each horizontal neighbour — that neighbour's
## block and the blocks above and below *it*. So the footprint is the cell itself, its six face
## neighbours, the horizontal/diagonal cells at its level that read a neighbour's block beneath,
## and the cells directly above and below the horizontal diagonals.
const _NEIGHBOURS: Array[Vector3i] = [
	Vector3i(0, 0, 0),
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
	Vector3i(1, 1, 0), Vector3i(-1, 1, 0), Vector3i(1, -1, 0), Vector3i(-1, -1, 0),
	Vector3i(0, 1, 1), Vector3i(0, 1, -1), Vector3i(0, -1, 1), Vector3i(0, -1, -1),
]

var data: WorldData
## Cells queued for the next `step`.
var active: Dictionary = {}


func _init(world_data: WorldData = null) -> void:
	data = world_data


## Queue a cell and its six neighbours for the next tick (call after a block change).
func mark_dirty(x: int, y: int, z: int) -> void:
	for offset in _NEIGHBOURS:
		_queue(x + offset.x, y + offset.y, z + offset.z)


func pending_count() -> int:
	return active.size()


## Run one fixed tick over the queued cells. Returns the cells whose block changed.
func step() -> Array[Vector3i]:
	var changed: Array[Vector3i] = []
	if active.is_empty():
		return changed
	var cells: Array[Vector3i] = []
	for cell: Vector3i in active:
		cells.append(cell)
	active.clear()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		if a.z != b.z:
			return a.z < b.z
		return a.x < b.x)
	for cell in cells:
		var id := data.get_block(cell.x, cell.y, cell.z)
		if BlockTable.is_water(id):
			_update_water(cell, id, changed)
	return changed


func _update_water(cell: Vector3i, id: int, changed: Array[Vector3i]) -> void:
	var x := cell.x
	var y := cell.y
	var z := cell.z
	var fed_from_above := BlockTable.is_water(data.get_block(x, y + 1, z))
	var is_source := id == BlockTable.WATER
	# Classic infinite source: flowing water between two sources on solid ground becomes a source.
	if not is_source and fed_from_above == false:
		if _source_neighbours(x, y, z) >= 2 and BlockTable.is_solid(data.get_block(x, y - 1, z)):
			_replace(cell, BlockTable.WATER, changed)
			is_source = true
			id = BlockTable.WATER
	if not is_source:
		var target := 99
		if fed_from_above:
			target = 1
		for direction in HORIZONTAL:
			var strength := _strength_at(x + direction.x, y, z + direction.y)
			if strength < target:
				target = strength
		if target > MAX_LEVEL:
			_replace(cell, BlockTable.AIR, changed)
			return
		if target != BlockTable.water_level(id):
			_replace(cell, BlockTable.water_id(target), changed)
			id = BlockTable.water_id(target)
	# Spread: falling cells and sources push at level 1, flowing cells push one level weaker.
	var push := 1 if (is_source or fed_from_above) else BlockTable.water_level(id) + 1
	if push > MAX_LEVEL:
		return
	var below := data.get_block(x, y - 1, z)
	if below == BlockTable.AIR:
		_replace(Vector3i(x, y - 1, z), BlockTable.water_id(1), changed)
		return
	if BlockTable.is_water(below):
		# Part of a falling column: it keeps falling rather than spreading sideways.
		return
	for direction in HORIZONTAL:
		var nx := x + direction.x
		var nz := z + direction.y
		if data.get_block(nx, y, nz) == BlockTable.AIR:
			_replace(Vector3i(nx, y, nz), BlockTable.water_id(push), changed)


## What this cell pushes into a horizontal neighbour: 1 for a source or a falling cell, otherwise
## the cell's level plus one; 99 when there is no water here or the cell cannot spread sideways
## because it has air or water below (D105, mirroring the spread rule in `_update_water`).
func _strength_at(x: int, y: int, z: int) -> int:
	var id := data.get_block(x, y, z)
	if not BlockTable.is_water(id):
		return 99
	var below := data.get_block(x, y - 1, z)
	if below == BlockTable.AIR or BlockTable.is_water(below):
		return 99
	if id == BlockTable.WATER:
		return 1
	if BlockTable.is_water(data.get_block(x, y + 1, z)):
		return 1
	return BlockTable.water_level(id) + 1


func _source_neighbours(x: int, y: int, z: int) -> int:
	var count := 0
	for direction in HORIZONTAL:
		if data.get_block(x + direction.x, y, z + direction.y) == BlockTable.WATER:
			count += 1
	return count


func _queue(x: int, y: int, z: int) -> void:
	if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
		return
	active[Vector3i(x, y, z)] = true


## Change a cell, record it as changed, and wake it and its neighbours for the next tick.
func _replace(cell: Vector3i, id: int, changed: Array[Vector3i]) -> void:
	if data.get_block(cell.x, cell.y, cell.z) == id:
		return
	if not data.set_block(cell.x, cell.y, cell.z, id):
		return
	changed.append(cell)
	mark_dirty(cell.x, cell.y, cell.z)

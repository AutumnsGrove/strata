class_name World
extends Node3D

## S3/S7: streams chunks around the player (D40, D66, D70, D107). `WorldData` holds the pure data
## and the generated chunks — one per dimension, each with its own `WaterSim` and edit list — and
## this node owns a `ChunkView` per chunk inside `view_distance` chunks of the player (the D40
## default is 8) and unloads what falls outside. Data is kept for every view and its four
## neighbours, so a view is only ever meshed with its seams already available and never needs
## rebuilding when a neighbour streams in. `switch_dimension` swaps the active dimension: views
## tear down, the old dimension's chunks unload, and the caller re-streams the new one around the
## player.
##
## Streaming is budgeted per frame: data generation happens one chunk per step and a view is
## built a section at a time (`ChunkView.begin_build`/`build_step`), so no single frame ever takes
## a whole chunk build (D79). `prime` loads the ground under the player synchronously so nothing
## falls through at spawn, and `flush` finishes the queue for tests and captures.

signal block_changed(x: int, y: int, z: int, id: int)

const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]
## D97: the water simulation ticks five times a second.
const WATER_TICK_SECONDS := 0.2

@export var seed: int = 0
@export var view_distance: int = 8
@export var load_budget_ms: float = 6.0
## D124: chunks this close to the player carry collision; nothing further out can be touched.
@export var collision_distance: int = 4

var dimension_id: String = DimensionTable.OVERWORLD
## One data and one water simulation per dimension id (D107); `data` and `water` point at the
## active dimension.
var datas: Dictionary = {}
var waters: Dictionary = {}
var data: WorldData
var water: WaterSim
var water_elapsed := 0.0
var views: Dictionary = {}
var pending: Array[Vector2i] = []
var center := Vector2i(999999, 999999)
var _view_set: Dictionary = {}
var _data_set: Dictionary = {}
var _building_pos := Vector2i(999999, 999999)
var _building_view: ChunkView
## Built views waiting for collision shapes, nearest first (D124).
var _solidify: Array[ChunkView] = []


func _ready() -> void:
	if data == null:
		_setup_dimensions(seed)
	if water == null and data != null:
		water = waters.get(dimension_id)


## Point the world at a seed (before or after entering the tree). Every dimension in the table
## gets its own data and water simulation; the overworld is active.
func setup(world_seed: int, distance: int = 8) -> void:
	seed = world_seed
	view_distance = distance
	_teardown_views()
	_setup_dimensions(world_seed)
	water_elapsed = 0.0


func _setup_dimensions(world_seed: int) -> void:
	if data != null and data.chunk_generated.is_connected(_on_chunk_generated):
		data.chunk_generated.disconnect(_on_chunk_generated)
	datas = {}
	waters = {}
	dimension_id = DimensionTable.OVERWORLD
	for id in DimensionTable.ids():
		var dim_data := WorldData.new(world_seed, id)
		datas[id] = dim_data
		waters[id] = WaterSim.new(dim_data)
	data = datas[dimension_id]
	water = waters[dimension_id]
	data.chunk_generated.connect(_on_chunk_generated)


func _teardown_views() -> void:
	for view in views.values():
		var node := view as Node
		if node.get_parent() == self:
			remove_child(node)
		node.queue_free()
	views.clear()
	_cancel_building()
	pending.clear()
	_solidify.clear()
	center = Vector2i(999999, 999999)
	_view_set.clear()
	_data_set.clear()


## Make another dimension active (D107): tear down the views, drop the old dimension's loaded
## chunks and point `data` and `water` at the new dimension's. The caller streams the new
## dimension around wherever the player arrives.
func switch_dimension(id: String) -> bool:
	if id == dimension_id or not datas.has(id):
		return false
	if data != null and data.chunk_generated.is_connected(_on_chunk_generated):
		data.chunk_generated.disconnect(_on_chunk_generated)
	_teardown_views()
	if water != null:
		water.active.clear()
	if data != null:
		for position: Vector2i in data.chunks.keys():
			data.unload_chunk(position)
	dimension_id = id
	data = datas[id]
	water = waters[id]
	water_elapsed = 0.0
	data.chunk_generated.connect(_on_chunk_generated)
	return true


## Every dimension's edit list, keyed by dimension id, for saving.
func all_edits() -> Dictionary:
	var result := {}
	for id in datas:
		var dim_data: WorldData = datas[id]
		if not dim_data.edits.is_empty():
			result[id] = dim_data.edits
	return result


## Replace every dimension's edit list (e.g. from a save).
func load_edits(saved: Dictionary) -> void:
	for id in datas:
		var dim_data: WorldData = datas[id]
		dim_data.load_edits(saved.get(id, {}))


## Wake the water sim around the edits of already-loaded chunks (D105, D106). Unloaded chunks wait
## until `chunk_generated` fires as they stream in, so resuming never generates the whole save.
func resume_water() -> void:
	for id in datas:
		var dim_data: WorldData = datas[id]
		var sim: WaterSim = waters[id]
		for position: Vector2i in dim_data.chunks:
			_wake_edits(sim, dim_data, position)


func _on_chunk_generated(position: Vector2i) -> void:
	_wake_edits(water, data, position)


func _wake_edits(sim: WaterSim, dim_data: WorldData, position: Vector2i) -> void:
	if sim == null or dim_data == null or not dim_data.edits.has(position):
		return
	var chunk_edits: Dictionary = dim_data.edits[position]
	for key: int in chunk_edits:
		var cell := WorldData.edit_position(position, key)
		sim.mark_dirty(cell.x, cell.y, cell.z)


## The chunk column containing a world position.
static func chunk_of(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / Section.SIZE), floori(position.z / Section.SIZE))


## Recentre the streamed world on the player and queue whatever is missing.
func update_around(position: Vector3) -> void:
	var next := chunk_of(position)
	if next == center:
		return
	center = next
	_refresh()


## Load everything within `radius` chunks of the player synchronously, for spawn and tests.
func prime(position: Vector3, radius: int = 2) -> void:
	update_around(position)
	var near: Array[Vector2i] = []
	for offset in _circle(radius):
		near.append(center + offset)
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(a) < _distance(b))
	for position_chunk in near:
		_ensure_data(position_chunk)
		if not views.has(position_chunk):
			_build_view(position_chunk)
		pending.erase(position_chunk)
		var view := view_at(position_chunk)
		while view != null and view.build_step(0):
			pass


## Finish every queued load synchronously (tests and captures; the game streams in `_process`).
func flush() -> void:
	while _step(0):
		pass


func _process(delta: float) -> void:
	if load_budget_ms <= 0.0:
		if water != null and water.pending_count() > 0 and delta > 0.0:
			_tick_water_from(delta)
		return
	if _building_view != null or not pending.is_empty() or not _solidify.is_empty():
		_stream_with_budget()
	if water != null and water.pending_count() > 0 and delta > 0.0:
		_tick_water_from(delta)


func _stream_with_budget() -> void:
	var started := Time.get_ticks_usec()
	var budget := int(load_budget_ms * 1000.0)
	var span := Perf.begin()
	while true:
		var remaining := budget - (Time.get_ticks_usec() - started)
		if remaining <= 0:
			break
		if not _step(remaining):
			break
	Perf.end(&"stream", span)


## Take one streaming step within `budget_usec`: finish a section of the view being built, start
## one ready view, or generate one missing data chunk. 0 builds exactly one unit of work.
func _step(budget_usec: int = 0) -> bool:
	# Ground you are about to stand on comes before anything new to look at.
	if not _solidify.is_empty():
		if not _solidify[0].build_step(budget_usec):
			_solidify.pop_front()
		return true
	if _building_view != null:
		if not _building_view.build_step(budget_usec):
			views[_building_pos] = _building_view
			_building_view = null
			_building_pos = Vector2i(999999, 999999)
		return true
	if pending.is_empty():
		return false
	var position_chunk := pending[0]
	if not _ensure_data(position_chunk):
		return true
	_start_view(position_chunk)
	pending.pop_front()
	return true


func _refresh() -> void:
	var started := Perf.begin()
	var radius := view_distance
	_view_set.clear()
	for offset in _circle(radius):
		_view_set[center + offset] = true
	_data_set.clear()
	for key in _view_set:
		var position_chunk: Vector2i = key
		_data_set[position_chunk] = true
		for neighbour in NEIGHBOURS:
			_data_set[position_chunk + neighbour] = true
	for position_chunk in views.keys():
		if not _view_set.has(position_chunk):
			var view: Node = views[position_chunk]
			remove_child(view)
			view.queue_free()
			views.erase(position_chunk)
	if _building_view != null and not _view_set.has(_building_pos):
		_cancel_building()
	_refresh_collision()
	for position_chunk in data.chunks.keys():
		if not _data_set.has(position_chunk):
			data.unload_chunk(position_chunk)
	pending.clear()
	for key in _view_set:
		var position_chunk: Vector2i = key
		if not views.has(position_chunk) and position_chunk != _building_pos:
			pending.append(position_chunk)
	pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := _distance(a)
		var db := _distance(b)
		if da != db:
			return da < db
		if a.x != b.x:
			return a.x < b.x
		return a.y < b.y)
	Perf.end(&"refresh", started)


## Give and take collision after a move, and queue the views that now need shapes.
func _refresh_collision() -> void:
	_solidify.clear()
	var near: Array[Vector2i] = []
	for position_chunk: Vector2i in views:
		var view: ChunkView = views[position_chunk]
		view.set_collides(_collides(position_chunk))
		if view.is_building():
			near.append(position_chunk)
	near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(a) < _distance(b))
	for position_chunk in near:
		_solidify.append(views[position_chunk])
	if _building_view != null:
		_building_view.set_collides(_collides(_building_pos))


func _collides(position_chunk: Vector2i) -> bool:
	return _distance(position_chunk) <= collision_distance * collision_distance


## The offsets inside a circle of `radius` chunks, including the centre.
func _circle(radius: int) -> Array[Vector2i]:
	var offsets: Array[Vector2i] = []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dz * dz <= radius * radius:
				offsets.append(Vector2i(dx, dz))
	return offsets


func _distance(position_chunk: Vector2i) -> int:
	var dx := position_chunk.x - center.x
	var dz := position_chunk.y - center.y
	return dx * dx + dz * dz


## Generate the chunk and its four neighbours if they are missing. True when all five exist.
func _ensure_data(position_chunk: Vector2i) -> bool:
	for candidate in [position_chunk, position_chunk + NEIGHBOURS[0],
			position_chunk + NEIGHBOURS[1], position_chunk + NEIGHBOURS[2],
			position_chunk + NEIGHBOURS[3]]:
		var chunk_position: Vector2i = candidate
		if not data.has_chunk(chunk_position):
			data.chunk_at(chunk_position)
			return data.has_chunk(position_chunk) and _data_ready(position_chunk)
	return true


func _data_ready(position_chunk: Vector2i) -> bool:
	if not data.has_chunk(position_chunk):
		return false
	for neighbour in NEIGHBOURS:
		if not data.has_chunk(position_chunk + neighbour):
			return false
	return true


func _build_view(position_chunk: Vector2i) -> void:
	var view := ChunkView.new()
	view.name = "Chunk_%d_%d" % [position_chunk.x, position_chunk.y]
	view.collides = _collides(position_chunk)
	view.show_chunk(data.chunk_at(position_chunk), data)
	add_child(view)
	views[position_chunk] = view


func _start_view(position_chunk: Vector2i) -> void:
	var view := ChunkView.new()
	view.name = "Chunk_%d_%d" % [position_chunk.x, position_chunk.y]
	view.build_on_ready = false
	view.collides = _collides(position_chunk)
	view.show_chunk(data.chunk_at(position_chunk), data)
	add_child(view)
	view.begin_build()
	_building_pos = position_chunk
	_building_view = view


func _cancel_building() -> void:
	if _building_view != null:
		remove_child(_building_view)
		_building_view.queue_free()
		_building_view = null
	_building_pos = Vector2i(999999, 999999)


func view_at(position_chunk: Vector2i) -> ChunkView:
	return views.get(position_chunk) as ChunkView


func get_block(x: int, y: int, z: int) -> int:
	return data.get_block(x, y, z)


## Change a block and rebuild the views whose seams or sections it touches (D68).
func set_block(x: int, y: int, z: int, id: int) -> bool:
	if not data.set_block(x, y, z, id):
		return false
	if water != null:
		water.mark_dirty(x, y, z)
	block_changed.emit(x, y, z, id)
	var position_chunk := WorldData.chunk_position_of(x, z)
	_rebuild_at(position_chunk)
	var local_x := WorldData.local_x(x)
	var local_z := WorldData.local_z(z)
	var dxs: Array[int] = [0]
	if local_x == 0:
		dxs.append(-1)
	elif local_x == Section.SIZE - 1:
		dxs.append(1)
	var dzs: Array[int] = [0]
	if local_z == 0:
		dzs.append(-1)
	elif local_z == Section.SIZE - 1:
		dzs.append(1)
	for dx in dxs:
		for dz in dzs:
			if dx == 0 and dz == 0:
				continue
			_rebuild_at(position_chunk + Vector2i(dx, dz))
	return true


## Advance the water simulation by `delta` seconds of fixed ticks (D97).
func _tick_water_from(delta: float) -> void:
	water_elapsed += delta
	var ticks := 0
	while water_elapsed >= WATER_TICK_SECONDS and ticks < 8:
		water_elapsed -= WATER_TICK_SECONDS
		ticks += 1
		if not tick_water():
			break


## One water tick: step the sim and rebuild the sections its changes touched. Returns true when
## something changed.
func tick_water() -> bool:
	if water == null:
		return false
	var started := Perf.begin()
	var changed := water.step()
	if changed.is_empty():
		Perf.end(&"water", started)
		return false
	var sections := {}
	for cell in changed:
		_mark_section_dirty(sections, cell)
	for key: Vector3i in sections:
		var view := view_at(Vector2i(key.x, key.y))
		if view != null:
			view.rebuild_section(key.z)
	for cell in changed:
		block_changed.emit(cell.x, cell.y, cell.z, data.get_block(cell.x, cell.y, cell.z))
	Perf.end(&"water", started)
	return true


## Queue the section holding a changed cell, plus every section whose faces or smoothed water
## corners can read it: the 3×3 around its chunk position at section seams (diagonals included,
## D105) and the sections above and below at section seams.
func _mark_section_dirty(sections: Dictionary, cell: Vector3i) -> void:
	var position_chunk := WorldData.chunk_position_of(cell.x, cell.z)
	var section_index := Chunk.section_for_y(cell.y)
	var local_x := WorldData.local_x(cell.x)
	var local_z := WorldData.local_z(cell.z)
	var local_y := Chunk.local_y(cell.y)
	var dxs: Array[int] = [0]
	if local_x == 0:
		dxs.append(-1)
	elif local_x == Section.SIZE - 1:
		dxs.append(1)
	var dzs: Array[int] = [0]
	if local_z == 0:
		dzs.append(-1)
	elif local_z == Section.SIZE - 1:
		dzs.append(1)
	var dys: Array[int] = [0]
	if local_y == 0:
		dys.append(-1)
	elif local_y == Section.SIZE - 1:
		dys.append(1)
	for dx in dxs:
		for dz in dzs:
			for dy in dys:
				var index := section_index + dy
				if index < 0 or index >= Chunk.SECTIONS:
					continue
				sections[Vector3i(position_chunk.x + dx, position_chunk.y + dz, index)] = true


func _rebuild_at(position_chunk: Vector2i) -> void:
	if position_chunk == _building_pos and _building_view != null:
		_building_view.rebuild()
		return
	var view := view_at(position_chunk)
	if view != null:
		view.rebuild()

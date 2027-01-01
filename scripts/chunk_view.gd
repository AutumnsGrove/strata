class_name ChunkView
extends Node3D

## S2/S3: renders one chunk column (D6, D55). Each section that shows something becomes a
## MeshInstance3D built by ChunkMesher, and a single StaticBody3D on the world layer carries a
## trimesh shape per section that has solid faces — collision comes from `collision_mesh`, so water
## renders but does not collide (D57, D64).
## Only views near the player carry those shapes (`collides`, D124).
##
## With a `WorldData` attached the view culls faces across its column edges against neighbouring
## chunks and skips sections buried under uniform opaque neighbours altogether (D69); without one it
## treats the space outside the column as air, which is what the S2 tests build. The view places
## itself at its column's world origin (chunk position × 16 on x and z).

const WORLD_LAYER := 1
const _SURROUNDING := [
	[Vector2i(0, 0), -1],
	[Vector2i(0, 0), 1],
	[Vector2i(1, 0), 0],
	[Vector2i(-1, 0), 0],
	[Vector2i(0, 1), 0],
	[Vector2i(0, -1), 0],
]

static var _shared_materials := {}

## D124: whether this view carries collision shapes. Set it before building, or change it later
## with `set_collides`.
var collides := true
## When true, `_ready` rebuilds a chunk that was attached via `show_chunk` (tests and one-shot
## views). Streaming sets this false and calls `begin_build` itself (D83).
var build_on_ready := true

var chunk: Chunk
var world: WorldData
var body: StaticBody3D
## How many times this view has been (re)built, for tests to observe rebuilds (D105).
var rebuilds := 0
var _queue: Array[int] = []
## Sections already meshed that still need their shapes, after `set_collides(true)`.
var _collision_queue: Array[int] = []
var _render_hidden: Array[bool] = []
var _collision_hidden: Array[bool] = []
var _building := false


func _ready() -> void:
	if build_on_ready and chunk != null:
		rebuild()


## Point the view at a chunk (or a new chunk) and rebuild what it shows.
func show_chunk(data: Chunk, world_data: WorldData = null) -> void:
	chunk = data
	world = world_data
	if is_inside_tree():
		rebuild()


## Rebuild the whole view in one go (used for block edits, tests and `prime`).
func rebuild() -> void:
	rebuilds += 1
	begin_build()
	while build_step(0):
		pass


## Prepare a rebuild and queue the sections that show something, without building any yet.
func begin_build() -> void:
	_clear()
	_queue.clear()
	_collision_queue.clear()
	_render_hidden.clear()
	_collision_hidden.clear()
	_building = false
	if chunk == null:
		return
	position = Vector3(chunk.position.x * Section.SIZE, 0.0, chunk.position.y * Section.SIZE)
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	add_child(body)
	for index in Chunk.SECTIONS:
		_render_hidden.append(false)
		_collision_hidden.append(false)
		if chunk.sections[index].is_empty():
			continue
		var render_hidden := _hidden(index, false)
		var collision_hidden := _hidden(index, true)
		if render_hidden and collision_hidden:
			continue
		_render_hidden[index] = render_hidden
		_collision_hidden[index] = collision_hidden
		_queue.append(index)
	_building = true


## Build queued sections while `budget_usec` lasts (always at least one when anything is queued;
## 0 builds exactly one). Returns true while more sections remain.
func build_step(budget_usec: int = 0) -> bool:
	if not _building:
		return false
	var started := Time.get_ticks_usec()
	while not _queue.is_empty() or not _collision_queue.is_empty():
		if not _collision_queue.is_empty():
			_build_collision(_collision_queue.pop_front())
		else:
			_build_section(_queue.pop_front())
		if budget_usec <= 0 or Time.get_ticks_usec() - started >= budget_usec:
			break
	if _queue.is_empty() and _collision_queue.is_empty():
		_building = false
		return false
	return true


func is_building() -> bool:
	return _building


## Give or take collision (D124). Taking it is immediate; giving it queues the sections already
## meshed for `build_step`, and sections still queued pick it up when they are built.
func set_collides(value: bool) -> void:
	if value == collides:
		return
	collides = value
	_collision_queue.clear()
	if body == null:
		return
	if not value:
		for node in body.get_children():
			body.remove_child(node)
			node.queue_free()
		_building = not _queue.is_empty()
		return
	for index in Chunk.SECTIONS:
		if chunk.sections[index].is_empty() or _queue.has(index) or _hidden(index, true):
			continue
		_collision_queue.append(index)
	_building = not _queue.is_empty() or not _collision_queue.is_empty()


func _build_collision(index: int) -> void:
	var offset := Vector3(0.0, float(Chunk.MIN_Y + index * Section.SIZE), 0.0)
	_add_collision(index, offset,
		ChunkMesher.collision_mesh(chunk.sections[index], _neighbour_for(index)))


func _build_section(index: int) -> void:
	var section := chunk.sections[index]
	var offset := Vector3(0.0, float(Chunk.MIN_Y + index * Section.SIZE), 0.0)
	var accessor := _neighbour_for(index)
	if _render_hidden[index]:
		if collides:
			_build_collision(index)
		return
	if _collision_hidden[index] or not collides:
		_add_render(index, offset, ChunkMesher.build(section, _materials(), accessor))
		return
	# One walk builds the render and collision meshes together (D69).
	var built := ChunkMesher.build_with_collision(section, _materials(), accessor)
	_add_render(index, offset, built["render"])
	_add_collision(index, offset, built["collision"])


func _add_render(index: int, offset: Vector3, mesh: ArrayMesh) -> void:
	if mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = "Section_%d" % index
	instance.mesh = mesh
	instance.position = offset
	add_child(instance)


## Rebuild just one section in place (used when water flows or a block changes): removes that
## section's mesh and collision, re-checks whether it is hidden, and builds it again.
func rebuild_section(index: int) -> void:
	if chunk == null or body == null or index < 0 or index >= Chunk.SECTIONS:
		rebuild()
		return
	rebuilds += 1
	_queue.erase(index)
	_collision_queue.erase(index)
	var label := "Section_%d" % index
	for node in find_children(label, "MeshInstance3D", false, false):
		remove_child(node)
		node.queue_free()
	for node in body.find_children(label, "CollisionShape3D", false, false):
		body.remove_child(node)
		node.queue_free()
	var section := chunk.sections[index]
	if section.is_empty():
		return
	var render_hidden := _hidden(index, false)
	var collision_hidden := _hidden(index, true)
	if render_hidden and collision_hidden:
		return
	_render_hidden.resize(Chunk.SECTIONS)
	_collision_hidden.resize(Chunk.SECTIONS)
	_render_hidden[index] = render_hidden
	_collision_hidden[index] = collision_hidden
	_build_section(index)


func _add_collision(index: int, offset: Vector3, solid: ArrayMesh) -> void:
	if solid.get_surface_count() == 0:
		return
	var started := Perf.begin()
	var shape := CollisionShape3D.new()
	shape.name = "Section_%d" % index
	shape.shape = solid.create_trimesh_shape()
	shape.position = offset
	body.add_child(shape)
	Perf.end(&"shape", started)


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	body = null


## The tile materials are the same for every chunk view, so they are built once per process (D69).
static func _materials() -> Dictionary:
	if not _shared_materials.is_empty():
		return _shared_materials
	for tile in BlockTable.tiles():
		var material := StandardMaterial3D.new()
		material.resource_name = tile
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 1.0
		var path := BlockTable.tile_path(tile)
		if ResourceLoader.exists(path):
			material.albedo_texture = load(path) as Texture2D
		if tile == "water":
			# Translucent water (D102): you can see the lake bed and the blocks through it.
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color = Color(1.0, 1.0, 1.0, 0.62)
		if tile == "portal":
			# S7: the portal block glows violet on its own (D107) without washing out its swirl.
			material.emission_enabled = true
			material.emission = Color(0.3, 0.12, 0.6)
			material.emission_energy_multiplier = 0.8
		_shared_materials[tile] = material
	return _shared_materials


## The neighbour lookup for one section: the section itself when the position is inside it, the
## section above or below when it crosses a section seam, the neighbouring chunk when there is a
## world to ask, and air otherwise.
func _neighbour_for(index: int) -> Callable:
	var origin_x := chunk.position.x * Section.SIZE
	var origin_z := chunk.position.y * Section.SIZE
	var origin_y := Chunk.MIN_Y + index * Section.SIZE
	return func(x: int, y: int, z: int) -> int:
		if x >= 0 and x < Section.SIZE and z >= 0 and z < Section.SIZE:
			var target := index
			if y < 0:
				target -= 1
			elif y >= Section.SIZE:
				target += 1
			if target < 0 or target >= Chunk.SECTIONS:
				return BlockTable.AIR
			return chunk.sections[target].get_block(x, posmod(y, Section.SIZE), z)
		if world == null:
			return BlockTable.AIR
		return world.get_block(origin_x + x, origin_y + y, origin_z + z)


## True when a uniform section cannot show anything because all six neighbours are uniform blocks
## that hide it: opaque for rendering, solid for collision (D69).
func _hidden(index: int, solid_only: bool) -> bool:
	var uniform := chunk.sections[index].uniform_id()
	if uniform < 0:
		return false
	if solid_only:
		if not BlockTable.is_solid(uniform):
			return false
	else:
		if not BlockTable.is_opaque(uniform):
			return false
	for entry in _SURROUNDING:
		var offset: Vector2i = entry[0]
		var neighbour := _neighbour_section(index, offset, int(entry[1]))
		if neighbour == null:
			return false
		var other := neighbour.uniform_id()
		if other < 0:
			return false
		if solid_only:
			if not BlockTable.is_solid(other):
				return false
		elif not BlockTable.is_opaque(other):
			return false
	return true


func _neighbour_section(index: int, chunk_offset: Vector2i, dy: int) -> Section:
	if chunk_offset == Vector2i.ZERO:
		var target := index + dy
		if target < 0 or target >= Chunk.SECTIONS:
			return null
		return chunk.sections[target]
	if world == null:
		return null
	var neighbour := world.chunk_at(chunk.position + chunk_offset)
	return neighbour.sections[index]

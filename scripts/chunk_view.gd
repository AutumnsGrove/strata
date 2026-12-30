class_name ChunkView
extends Node3D

## S2/S3: renders one chunk column (D6, D55). Each section that shows something becomes a
## MeshInstance3D built by ChunkMesher, and a single StaticBody3D on the world layer carries a
## trimesh shape per section that has solid faces — collision comes from `collision_mesh`, so water
## renders but does not collide (D57, D64).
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

var chunk: Chunk
var world: WorldData
var body: StaticBody3D


func _ready() -> void:
	if chunk != null:
		rebuild()


## Point the view at a chunk (or a new chunk) and rebuild what it shows.
func show_chunk(data: Chunk, world_data: WorldData = null) -> void:
	chunk = data
	world = world_data
	if is_inside_tree():
		rebuild()


func rebuild() -> void:
	_clear()
	if chunk == null:
		return
	position = Vector3(chunk.position.x * Section.SIZE, 0.0, chunk.position.y * Section.SIZE)
	var materials := _materials()
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	add_child(body)
	for index in Chunk.SECTIONS:
		var section := chunk.sections[index]
		if section.is_empty():
			continue
		var render_hidden := _hidden(index, false)
		var collision_hidden := _hidden(index, true)
		if render_hidden and collision_hidden:
			continue
		var offset := Vector3(0.0, float(Chunk.MIN_Y + index * Section.SIZE), 0.0)
		var accessor := _neighbour_for(index)
		if render_hidden:
			_add_collision(index, offset, ChunkMesher.collision_mesh(section, accessor))
			continue
		var mesh := ChunkMesher.build(section, materials, accessor)
		if mesh.get_surface_count() > 0:
			var instance := MeshInstance3D.new()
			instance.name = "Section_%d" % index
			instance.mesh = mesh
			instance.position = offset
			add_child(instance)
		if collision_hidden:
			continue
		var solid := ChunkMesher.collision_mesh(section, accessor)
		_add_collision(index, offset, solid)


func _add_collision(index: int, offset: Vector3, solid: ArrayMesh) -> void:
	if solid.get_surface_count() == 0:
		return
	var shape := CollisionShape3D.new()
	shape.name = "Section_%d" % index
	shape.shape = solid.create_trimesh_shape()
	shape.position = offset
	body.add_child(shape)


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

class_name ChunkView
extends Node3D

## S2: renders one chunk column (D6, D55). Each non-empty section becomes a MeshInstance3D built by
## ChunkMesher, and a single StaticBody3D on the world layer carries a trimesh shape per section
## that has solid blocks — collision comes from `collision_mesh`, so water renders but does not
## collide (D57, D64). The view places itself at its column's world origin (chunk position × 16).

const WORLD_LAYER := 1

var chunk: Chunk
var body: StaticBody3D
var _materials := {}


func _ready() -> void:
	if chunk != null:
		rebuild()


## Point the view at a chunk (or a new chunk) and rebuild what it shows.
func show_chunk(data: Chunk) -> void:
	chunk = data
	if is_inside_tree():
		rebuild()


func rebuild() -> void:
	_clear()
	if chunk == null:
		return
	position = Vector3(chunk.position.x * Section.SIZE, 0.0, chunk.position.y * Section.SIZE)
	_materials = _build_materials()
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	add_child(body)
	for index in Chunk.SECTIONS:
		var section := chunk.sections[index]
		if section.is_empty():
			continue
		var mesh := ChunkMesher.build(section, _materials, _neighbour_for(index))
		if mesh.get_surface_count() == 0:
			continue
		var offset := Vector3(0.0, float(Chunk.MIN_Y + index * Section.SIZE), 0.0)
		var instance := MeshInstance3D.new()
		instance.name = "Section_%d" % index
		instance.mesh = mesh
		instance.position = offset
		add_child(instance)
		var solid := ChunkMesher.collision_mesh(section, _neighbour_for(index))
		if solid.get_surface_count() == 0:
			continue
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


func _build_materials() -> Dictionary:
	var materials := {}
	for tile in BlockTable.tiles():
		var material := StandardMaterial3D.new()
		material.resource_name = tile
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 1.0
		var path := BlockTable.tile_path(tile)
		if ResourceLoader.exists(path):
			material.albedo_texture = load(path) as Texture2D
		materials[tile] = material
	return materials


## The neighbour lookup for one section: the section itself when the position is inside it, the
## section above or below when it crosses a section seam, and air past the column's x/z edges until
## S3 hands in adjacent chunks.
func _neighbour_for(index: int) -> Callable:
	return func(x: int, y: int, z: int) -> int:
		if x < 0 or x >= Section.SIZE or z < 0 or z >= Section.SIZE:
			return BlockTable.AIR
		var target := index
		if y < 0:
			target -= 1
		elif y >= Section.SIZE:
			target += 1
		if target < 0 or target >= Chunk.SECTIONS:
			return BlockTable.AIR
		return chunk.sections[target].get_block(x, posmod(y, Section.SIZE), z)

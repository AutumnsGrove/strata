class_name ChunkMesher
extends RefCounted

## S2: turns a section's blocks into faces, with hidden faces culled (D55). A face is drawn only
## when the block in front of it is not opaque. The neighbour is read from the section when it is
## inside it and asked of a callable when it is outside, so a chunk passes faces across its section
## seams and S3 can pass across chunk seams the same way.
##
## Pure data (D6): `collect` returns faces per tile name and `build` turns those into an ArrayMesh
## with one surface per tile, using BlockMesh's winding and UVs.

## Faces for each tile name, in a stable order: tile name → Array of {normal, corners}.
static func collect(section: Section, block_at: Callable = Callable()) -> Dictionary:
	var faces := {}
	for y in Section.SIZE:
		for z in Section.SIZE:
			for x in Section.SIZE:
				var id := section.get_block(x, y, z)
				if id == BlockTable.AIR:
					continue
				var origin := Vector3(x, y, z)
				for face in BlockMesh.face_quads():
					var normal: Vector3 = face["normal"]
					var nx := x + roundi(normal.x)
					var ny := y + roundi(normal.y)
					var nz := z + roundi(normal.z)
					if BlockTable.is_opaque(_neighbour(section, block_at, nx, ny, nz)):
						continue
					var tile := BlockTable.tile_for(id, face["surface"])
					if tile == "":
						continue
					if not faces.has(tile):
						faces[tile] = []
					var corners: Array = face["corners"]
					var placed: Array[Vector3] = []
					for corner: Vector3 in corners:
						placed.append(origin + corner)
					faces[tile].append({"normal": normal, "corners": placed})
	return faces


## Total faces `collect` would emit, without building the arrays.
static func face_count(section: Section, block_at: Callable = Callable()) -> int:
	var total := 0
	for tile_faces: Array in collect(section, block_at).values():
		total += tile_faces.size()
	return total


## One ArrayMesh surface per tile that has faces, carrying `materials[tile]` when supplied.
static func build(section: Section, materials: Dictionary, block_at: Callable = Callable()) -> ArrayMesh:
	var faces := collect(section, block_at)
	var mesh := ArrayMesh.new()
	var tiles: Array = faces.keys()
	tiles.sort()
	for tile in tiles:
		var material: Material = materials.get(tile)
		_add_surface(mesh, material, faces[tile])
	return mesh


static func _neighbour(section: Section, block_at: Callable, x: int, y: int, z: int) -> int:
	if Section.in_bounds(x, y, z):
		return section.get_block(x, y, z)
	if block_at.is_valid():
		return int(block_at.call(x, y, z))
	return BlockTable.AIR


static func _add_surface(mesh: ArrayMesh, material: Material, faces: Array) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for face in faces:
		var normal: Vector3 = face["normal"]
		var corners: Array = face["corners"]
		var base := vertices.size()
		for corner in 4:
			var point: Vector3 = corners[corner]
			vertices.append(point)
			normals.append(normal)
			uvs.append(BlockMesh.QUAD_UVS[corner])
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)

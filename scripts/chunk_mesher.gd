class_name ChunkMesher
extends RefCounted

## S2/S3: turns a section's blocks into faces, with hidden faces culled (D55). A render face is
## drawn only when the block in front of it is not opaque; a collision face is drawn only for a
## solid block (D57), and only when the block in front of it is not solid, so water renders but
## does not collide (D64). The neighbour is read from the section when it is inside it and asked of
## a callable when it is outside, so a chunk passes faces across its section seams and across its
## column edges to neighbouring chunks.
##
## Pure data (D6). The hot loop reads flat tables indexed by block id and writes packed arrays
## directly, and render and collision faces can be collected in one walk (D69). Public surface:
## `collect` (faces per tile name), `face_count`, `build` (one ArrayMesh surface per tile),
## `collision_mesh` (one material-less solid surface) and `build_with_collision` (both at once).

class SurfaceBuilder:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var faces := 0

	func add(normal: Vector3, corners: Array, origin: Vector3) -> void:
		var base := vertices.size()
		for corner in 4:
			var point: Vector3 = corners[corner]
			vertices.append(origin + point)
			normals.append(normal)
			uvs.append(BlockMesh.QUAD_UVS[corner])
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)
		faces += 1


static var _tables_ready := false
static var _opaque := PackedByteArray()
static var _solid := PackedByteArray()
static var _tile_index := PackedInt32Array()
static var _tile_names := PackedStringArray()
static var _top_corners: Array = []
static var _south_corners: Array = []
static var _north_corners: Array = []
static var _east_corners: Array = []
static var _west_corners: Array = []
static var _bottom_corners: Array = []


static func _ensure_tables() -> void:
	if _tables_ready:
		return
	_tile_names = BlockTable.tiles()
	var lookup := {}
	for index in _tile_names.size():
		lookup[_tile_names[index]] = index
	_opaque.resize(256)
	_solid.resize(256)
	_tile_index.resize(256 * BlockTable.FACE_COUNT)
	for id in 256:
		_opaque[id] = 1 if BlockTable.is_opaque(id) else 0
		_solid[id] = 1 if BlockTable.is_solid(id) else 0
		for face in BlockTable.FACE_COUNT:
			var tile := BlockTable.tile_for(id, face)
			_tile_index[id * BlockTable.FACE_COUNT + face] = 0 if tile == "" else int(lookup[tile]) + 1
	for face in BlockMesh.face_quads():
		var normal: Vector3 = face["normal"]
		if normal.y > 0.5:
			_top_corners = face["corners"]
		elif normal.y < -0.5:
			_bottom_corners = face["corners"]
		elif normal.z > 0.5:
			_south_corners = face["corners"]
		elif normal.z < -0.5:
			_north_corners = face["corners"]
		elif normal.x > 0.5:
			_east_corners = face["corners"]
		else:
			_west_corners = face["corners"]
	_tables_ready = true


## Render faces for each tile name: tile name → Array of {normal, corners}.
static func collect(section: Section, block_at: Callable = Callable()) -> Dictionary:
	var by_tile := {}
	var walk := _walk(section, block_at, true, false)
	var surfaces: Array = walk["render"]
	for index in surfaces.size():
		var builder: SurfaceBuilder = surfaces[index]
		if builder == null:
			continue
		var faces: Array = []
		for face in range(builder.faces):
			var corners: Array[Vector3] = []
			for corner in 4:
				corners.append(builder.vertices[face * 4 + corner])
			faces.append({"normal": builder.normals[face * 4], "corners": corners})
		by_tile[_tile_names[index]] = faces
	return by_tile


## Total render faces `collect` would emit, without building the face lists.
static func face_count(section: Section, block_at: Callable = Callable()) -> int:
	var total := 0
	for builder: SurfaceBuilder in _walk(section, block_at, true, false)["render"]:
		if builder != null:
			total += builder.faces
	return total


## One ArrayMesh surface per tile that has faces, carrying `materials[tile]` when supplied.
static func build(section: Section, materials: Dictionary, block_at: Callable = Callable()) -> ArrayMesh:
	return _render_mesh(_walk(section, block_at, true, false)["render"], materials)


## The solid geometry of a section as one material-less surface, for the chunk's collision shape.
## Non-solid blocks (water) contribute nothing and do not hide the faces of solid blocks.
static func collision_mesh(section: Section, block_at: Callable = Callable()) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var builder: SurfaceBuilder = _walk(section, block_at, false, true)["collision"]
	if builder != null:
		_add_surface(mesh, null, builder)
	return mesh


## Both meshes from one walk over the section: {"render": ArrayMesh, "collision": ArrayMesh}.
static func build_with_collision(section: Section, materials: Dictionary,
		block_at: Callable = Callable()) -> Dictionary:
	var walk := _walk(section, block_at, true, true)
	var collision := ArrayMesh.new()
	var builder: SurfaceBuilder = walk["collision"]
	if builder != null:
		_add_surface(collision, null, builder)
	return {"render": _render_mesh(walk["render"], materials), "collision": collision}


static func _render_mesh(surfaces: Array, materials: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for index in surfaces.size():
		var builder: SurfaceBuilder = surfaces[index]
		if builder == null:
			continue
		_add_surface(mesh, materials.get(_tile_names[index]), builder)
	return mesh


static func _add_surface(mesh: ArrayMesh, material: Material, builder: SurfaceBuilder) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = builder.vertices
	arrays[Mesh.ARRAY_NORMAL] = builder.normals
	arrays[Mesh.ARRAY_TEX_UV] = builder.uvs
	arrays[Mesh.ARRAY_INDEX] = builder.indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material != null:
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)


## Walk the section once. Returns {"render": Array of SurfaceBuilder or null per tile,
## "collision": SurfaceBuilder or null}. Render faces skip air and cull against opaque neighbours;
## collision faces skip non-solid blocks and cull against solid neighbours.
static func _walk(section: Section, block_at: Callable, want_render: bool,
		want_collision: bool) -> Dictionary:
	_ensure_tables()
	var render: Array = []
	render.resize(_tile_names.size())
	var collision_holder: Array = [null]
	var blocks := section.blocks
	var accessor := block_at.is_valid()
	# Only a section that is uniformly opaque (render) or uniformly solid (collision) can skip its
	# interior: a full but mixed section (stone under water) still shows interior faces (D79).
	var uniform := section.uniform_id()
	var only_boundary := false
	if uniform >= 0:
		if want_render and want_collision:
			only_boundary = BlockTable.is_opaque(uniform) and BlockTable.is_solid(uniform)
		elif want_render:
			only_boundary = BlockTable.is_opaque(uniform)
		elif want_collision:
			only_boundary = BlockTable.is_solid(uniform)
	for y in Section.SIZE:
		var y_base := y * 256
		var on_y_edge := y == 0 or y == Section.SIZE - 1
		for z in Section.SIZE:
			var z_base := y_base + z * Section.SIZE
			var on_z_edge := z == 0 or z == Section.SIZE - 1
			for x in Section.SIZE:
				var index := z_base + x
				var id := blocks[index]
				if id == 0:
					continue
				var solid_block := _solid[id] != 0
				if not solid_block and not want_render:
					continue
				var on_x_edge := x == 0 or x == Section.SIZE - 1
				if only_boundary and not (on_y_edge or on_x_edge or on_z_edge):
					continue
				var origin := Vector3(x, y, z)
				# Each face: cull for render against opaque, for collision against solid.
				var neighbour: int
				neighbour = blocks[index + 256] if y < Section.SIZE - 1 else _outside(accessor, block_at, x, 16, z)
				_face(want_render, want_collision, solid_block, id, BlockTable.TOP, Vector3.UP,
					_top_corners, origin, neighbour, render, collision_holder)
				neighbour = blocks[index - 256] if y > 0 else _outside(accessor, block_at, x, -1, z)
				_face(want_render, want_collision, solid_block, id, BlockTable.BOTTOM, Vector3.DOWN,
					_bottom_corners, origin, neighbour, render, collision_holder)
				neighbour = blocks[index + 16] if z < Section.SIZE - 1 else _outside(accessor, block_at, x, y, 16)
				_face(want_render, want_collision, solid_block, id, BlockTable.SIDE, Vector3(0, 0, 1),
					_south_corners, origin, neighbour, render, collision_holder)
				neighbour = blocks[index - 16] if z > 0 else _outside(accessor, block_at, x, y, -1)
				_face(want_render, want_collision, solid_block, id, BlockTable.SIDE, Vector3(0, 0, -1),
					_north_corners, origin, neighbour, render, collision_holder)
				neighbour = blocks[index + 1] if x < Section.SIZE - 1 else _outside(accessor, block_at, 16, y, z)
				_face(want_render, want_collision, solid_block, id, BlockTable.SIDE, Vector3(1, 0, 0),
					_east_corners, origin, neighbour, render, collision_holder)
				neighbour = blocks[index - 1] if x > 0 else _outside(accessor, block_at, -1, y, z)
				_face(want_render, want_collision, solid_block, id, BlockTable.SIDE, Vector3(-1, 0, 0),
					_west_corners, origin, neighbour, render, collision_holder)
	return {"render": render, "collision": collision_holder[0]}


static func _outside(accessor: bool, block_at: Callable, x: int, y: int, z: int) -> int:
	if not accessor:
		return 0
	return int(block_at.call(x, y, z))


static func _face(want_render: bool, want_collision: bool, solid_block: bool, id: int, face: int,
		normal: Vector3, corners: Array, origin: Vector3, neighbour: int, render: Array,
		collision_holder: Array) -> void:
	if want_render and _opaque[neighbour] == 0:
		if id == BlockTable.WATER and neighbour == BlockTable.WATER:
			return
		var tile := _tile_index[id * BlockTable.FACE_COUNT + face] - 1
		if tile >= 0:
			var builder: SurfaceBuilder = render[tile]
			if builder == null:
				builder = SurfaceBuilder.new()
				render[tile] = builder
			builder.add(normal, corners, origin)
	if want_collision and solid_block and _solid[neighbour] == 0:
		var collision: SurfaceBuilder = collision_holder[0]
		if collision == null:
			collision = SurfaceBuilder.new()
			collision_holder[0] = collision
		collision.add(normal, corners, origin)

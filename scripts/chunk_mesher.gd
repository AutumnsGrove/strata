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
		add_with_uvs(normal, corners, BlockMesh.QUAD_UVS, origin)

	func add_with_uvs(normal: Vector3, corners: Array, face_uvs: Array, origin: Vector3) -> void:
		var base := vertices.size()
		for corner in 4:
			var point: Vector3 = corners[corner]
			vertices.append(origin + point)
			normals.append(normal)
			uvs.append(face_uvs[corner])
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
				if BlockTable.is_water(id):
					if want_render:
						_walk_water(blocks, accessor, block_at, x, y, z, id, render)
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


## The rendered height of a water block: a source or a falling cell (water above) is full height,
## a flowing level L is (8 - L) / 8 (D97, D98).
static func water_height(id: int, has_water_above: bool) -> float:
	if id == BlockTable.WATER or has_water_above:
		return 1.0
	return float(8 - BlockTable.water_level(id)) / 8.0


## A block id at a position that may be outside the section (asked of the callable when it is).
static func _at(blocks: PackedByteArray, accessor: bool, block_at: Callable,
		x: int, y: int, z: int) -> int:
	if x >= 0 and x < Section.SIZE and y >= 0 and y < Section.SIZE and z >= 0 and z < Section.SIZE:
		return blocks[(y * Section.SIZE + z) * Section.SIZE + x]
	if not accessor:
		return 0
	return int(block_at.call(x, y, z))


## Water faces: a lowered top, sides that stop at the surface (or show the band above a lower
## neighbour's surface), a bottom against air, and no faces against opaque blocks or higher water.
static func _walk_water(blocks: PackedByteArray, accessor: bool, block_at: Callable,
		x: int, y: int, z: int, id: int, render: Array) -> void:
	var tile := _tile_names.find("water")
	if tile < 0:
		return
	var above := _at(blocks, accessor, block_at, x, y + 1, z)
	var has_above := BlockTable.is_water(above)
	var height := water_height(id, has_above)
	var origin := Vector3(x, y, z)
	# Top face against air when nothing is above.
	if not has_above and not BlockTable.is_opaque(above):
		var builder := _water_builder(render, tile)
		var top_corners: Array = []
		for point: Vector3 in _top_corners:
			top_corners.append(Vector3(point.x, height, point.z))
		builder.add_with_uvs(Vector3.UP, top_corners,
			[Vector2(0, 0), Vector2(1, 0), Vector2(1, height), Vector2(0, height)], origin)
	# Bottom face against air when nothing is below.
	var below := _at(blocks, accessor, block_at, x, y - 1, z)
	if not BlockTable.is_water(below) and not BlockTable.is_opaque(below):
		_water_builder(render, tile).add(Vector3.DOWN, _bottom_corners, origin)
	# Sides.
	_water_side(blocks, accessor, block_at, render, tile, Vector3(0, 0, 1), _south_corners, x, y, z, height)
	_water_side(blocks, accessor, block_at, render, tile, Vector3(0, 0, -1), _north_corners, x, y, z, height)
	_water_side(blocks, accessor, block_at, render, tile, Vector3(1, 0, 0), _east_corners, x, y, z, height)
	_water_side(blocks, accessor, block_at, render, tile, Vector3(-1, 0, 0), _west_corners, x, y, z, height)


static func _water_builder(render: Array, tile: int) -> SurfaceBuilder:
	var builder: SurfaceBuilder = render[tile]
	if builder == null:
		builder = SurfaceBuilder.new()
		render[tile] = builder
	return builder


static func _water_side(blocks: PackedByteArray, accessor: bool, block_at: Callable, render: Array,
		tile: int, normal: Vector3, corners: Array, x: int, y: int, z: int, height: float) -> void:
	var nx := x + roundi(normal.x)
	var nz := z + roundi(normal.z)
	var neighbour := _at(blocks, accessor, block_at, nx, y, nz)
	if BlockTable.is_opaque(neighbour):
		return
	var bottom := 0.0
	if BlockTable.is_water(neighbour):
		var neighbour_above := _at(blocks, accessor, block_at, nx, y + 1, nz)
		var neighbour_height := water_height(neighbour, BlockTable.is_water(neighbour_above))
		if neighbour_height >= height:
			return
		bottom = neighbour_height
	var shaped: Array = []
	for point: Vector3 in corners:
		shaped.append(Vector3(point.x, height if point.y > 0.5 else bottom, point.z))
	var v_top := 1.0 - height
	var v_bottom := 1.0 - bottom
	_water_builder(render, tile).add_with_uvs(normal, shaped,
		[Vector2(0, v_top), Vector2(1, v_top), Vector2(1, v_bottom), Vector2(0, v_bottom)],
		Vector3(x, y, z))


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

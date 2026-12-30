extends SceneTree

## S2: the section mesher emits a face only where the block in front of it is not opaque (D55).
## Known data: one block has six faces, two touching blocks ten, a filled section 1536, and a
## section walled in by opaque neighbours none. The neighbour callable is asked only outside the
## section, so a chunk can pass faces across its seams.
##
## Run: godot --headless --path . --script res://tests/chunk_mesher_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var empty := Section.new()
	_check("an empty section emits no faces", ChunkMesher.face_count(empty) == 0)
	var empty_mesh := ChunkMesher.build(empty, _materials())
	_check("an empty section builds a mesh with no surfaces", empty_mesh.get_surface_count() == 0,
		"got %d" % empty_mesh.get_surface_count())

	var single := Section.new()
	single.set_block(0, 0, 0, BlockTable.STONE)
	_check("one block emits six faces", ChunkMesher.face_count(single) == 6,
		"got %d" % ChunkMesher.face_count(single))
	var single_faces := ChunkMesher.collect(single)
	_check("one stone block has only the stone tile", single_faces.keys() == ["stone"],
		str(single_faces.keys()))

	var pair := Section.new()
	pair.set_block(4, 4, 4, BlockTable.STONE)
	pair.set_block(5, 4, 4, BlockTable.STONE)
	_check("two touching blocks emit ten faces", ChunkMesher.face_count(pair) == 10,
		"got %d" % ChunkMesher.face_count(pair))

	var cube := Section.new()
	for y in 2:
		for z in 2:
			for x in 2:
				cube.set_block(x, y, z, BlockTable.STONE)
	_check("a 2×2×2 cube emits 24 faces", ChunkMesher.face_count(cube) == 24,
		"got %d" % ChunkMesher.face_count(cube))

	var full := Section.new()
	full.fill(BlockTable.STONE)
	_check("a filled section emits 1536 faces", ChunkMesher.face_count(full) == 1536,
		"got %d" % ChunkMesher.face_count(full))

	var walled := Section.new()
	walled.fill(BlockTable.STONE)
	var all_stone := func(_x: int, _y: int, _z: int) -> int: return BlockTable.STONE
	_check("a section walled in by opaque neighbours emits no faces",
		ChunkMesher.face_count(walled, all_stone) == 0,
		"got %d" % ChunkMesher.face_count(walled, all_stone))

	var grass := Section.new()
	grass.set_block(2, 3, 4, BlockTable.GRASS)
	var grass_faces := ChunkMesher.collect(grass)
	_check("a grass block uses three tiles",
		grass_faces.has("grass_top") and grass_faces.has("grass_side") and grass_faces.has("dirt"),
		str(grass_faces.keys()))
	_check("a grass block has one top face", grass_faces.get("grass_top", []).size() == 1)
	_check("a grass block has four side faces", grass_faces.get("grass_side", []).size() == 4)
	_check("a grass block has one bottom face", grass_faces.get("dirt", []).size() == 1)

	# A neighbour outside the section is asked for, and only outside it.
	var asked: Array[Vector3i] = []
	var edge := Section.new()
	edge.set_block(0, 0, 0, BlockTable.STONE)
	var stone_on_west := func(x: int, y: int, z: int) -> int:
		asked.append(Vector3i(x, y, z))
		return BlockTable.STONE if x == -1 and y == 0 and z == 0 else BlockTable.AIR
	_check("an opaque neighbour outside the section culls the face",
		ChunkMesher.face_count(edge, stone_on_west) == 5,
		"got %d" % ChunkMesher.face_count(edge, stone_on_west))
	var only_outside := true
	for point in asked:
		if point.x >= 0 and point.x < Section.SIZE and point.y >= 0 and point.y < Section.SIZE \
				and point.z >= 0 and point.z < Section.SIZE:
			only_outside = false
	_check("the neighbour callable is asked only outside the section", only_outside and asked.size() > 0,
		"asked %s" % str(asked))

	var wet := Section.new()
	wet.set_block(0, 0, 0, BlockTable.STONE)
	var water_east := func(x: int, y: int, z: int) -> int:
		return BlockTable.WATER if x == 1 and y == 0 and z == 0 else BlockTable.AIR
	_check("a non-opaque neighbour does not cull the face",
		ChunkMesher.face_count(wet, water_east) == 6,
		"got %d" % ChunkMesher.face_count(wet, water_east))

	# Geometry: faces sit on the block, point outward and wind clockwise from outside.
	var block := Section.new()
	block.set_block(3, 4, 5, BlockTable.STONE)
	var block_faces := ChunkMesher.collect(block)["stone"] as Array
	var on_block := true
	var outward := true
	for face in block_faces:
		var normal: Vector3 = face["normal"]
		var corners: Array = face["corners"]
		var centre := Vector3.ZERO
		for corner: Vector3 in corners:
			centre += corner
			if corner.x < 3.0 or corner.x > 4.0 or corner.y < 4.0 or corner.y > 5.0 \
					or corner.z < 5.0 or corner.z > 6.0:
				on_block = false
		centre /= 4.0
		if normal.dot(centre - Vector3(3.5, 4.5, 5.5)) <= 0.0:
			outward = false
	_check("every face corner sits on the block", on_block)
	_check("every face points outward from the block", outward)

	var mesh := ChunkMesher.build(grass, _materials())
	_check("the grass block builds three surfaces", mesh.get_surface_count() == 3,
		"got %d" % mesh.get_surface_count())
	var tile_ok := true
	var uv_ok := true
	var clockwise := true
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material == null or not material.resource_name in ["grass_top", "grass_side", "dirt"]:
			tile_ok = false
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for uv in uvs:
			if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
				uv_ok = false
		for triangle in range(0, indices.size(), 3):
			var a := vertices[indices[triangle]]
			var b := vertices[indices[triangle + 1]]
			var c := vertices[indices[triangle + 2]]
			if (b - a).cross(c - a).dot(normals[indices[triangle]]) >= 0.0:
				clockwise = false
	_check("each surface carries its tile's material", tile_ok)
	_check("every chunk UV stays inside the tile", uv_ok)
	_check("every chunk triangle is clockwise from outside", clockwise)

	var bare := ChunkMesher.build(grass, {})
	_check("a mesh with no materials still has its surfaces", bare.get_surface_count() == 3,
		"got %d" % bare.get_surface_count())

	# One walk can build the render mesh and the collision mesh together (D69).
	var together := ChunkMesher.build_with_collision(grass, _materials())
	var render_alone := ChunkMesher.build(grass, _materials())
	var collision_alone := ChunkMesher.collision_mesh(grass)
	_check("the combined walk builds the same render mesh",
		_surface_faces(together["render"]) == _surface_faces(render_alone)
		and (together["render"] as ArrayMesh).get_surface_count()
		== render_alone.get_surface_count())
	_check("the combined walk builds the same collision mesh",
		_collision_faces(together["collision"]) == _collision_faces(collision_alone))
	var wet_section := Section.new()
	wet_section.set_block(0, 0, 0, BlockTable.WATER)
	var together_water := ChunkMesher.build_with_collision(wet_section, _materials())
	_check("the combined walk still builds no collision surface for water",
		_collision_faces(together_water["collision"]) == 0)
	_check("the combined walk still renders water",
		_surface_faces(together_water["render"]) == 6)

	# Collision follows the solid flag (D57): water renders but does not collide.
	var water := Section.new()
	water.set_block(2, 2, 2, BlockTable.WATER)
	_check("water still renders its faces", ChunkMesher.face_count(water) == 6,
		"got %d" % ChunkMesher.face_count(water))
	var water_collision := ChunkMesher.collision_mesh(water)
	_check("water builds no collision surface", water_collision.get_surface_count() == 0,
		"got %d" % water_collision.get_surface_count())
	_check("water has no collision faces", _collision_faces(water_collision) == 0,
		"got %d" % _collision_faces(water_collision))

	var stone_only := Section.new()
	stone_only.set_block(0, 0, 0, BlockTable.STONE)
	_check("a stone block has six collision faces", _collision_faces(
		ChunkMesher.collision_mesh(stone_only)) == 6,
		"got %d" % _collision_faces(ChunkMesher.collision_mesh(stone_only)))

	var stone_pair := Section.new()
	stone_pair.set_block(0, 0, 0, BlockTable.STONE)
	stone_pair.set_block(1, 0, 0, BlockTable.STONE)
	_check("touching stone blocks share no collision face", _collision_faces(
		ChunkMesher.collision_mesh(stone_pair)) == 10,
		"got %d" % _collision_faces(ChunkMesher.collision_mesh(stone_pair)))

	var shore := Section.new()
	shore.set_block(0, 0, 0, BlockTable.STONE)
	shore.set_block(1, 0, 0, BlockTable.WATER)
	_check("stone beside water keeps its collision face", _collision_faces(
		ChunkMesher.collision_mesh(shore)) == 6,
		"got %d" % _collision_faces(ChunkMesher.collision_mesh(shore)))

	var lake := Section.new()
	lake.set_block(0, 0, 0, BlockTable.WATER)
	lake.set_block(1, 0, 0, BlockTable.WATER)
	_check("touching water blocks share no render face", ChunkMesher.face_count(lake) == 10,
		"got %d" % ChunkMesher.face_count(lake))
	var pond := Section.new()
	for z in 2:
		for x in 2:
			pond.set_block(x, 0, z, BlockTable.WATER)
	_check("a 2×2 pond renders its top, sides and bottom only",
		ChunkMesher.face_count(pond) == 16, "got %d" % ChunkMesher.face_count(pond))

	# Water geometry (D100): lowered surface for flowing levels, full height for source/falling.
	var level3 := Section.new()
	level3.set_block(0, 0, 0, BlockTable.water_id(3))
	var level3_faces: Array = ChunkMesher.collect(level3).get("water", [])
	var top_y := _face_height(level3_faces, Vector3.UP)
	_check("a flowing level 3 surface sits at 5/8", is_equal_approx(top_y, 0.625), "top y %f" % top_y)
	var top_uv := _face_uv_max_v(level3)
	_check("a lowered top face clips its texture to the height", is_equal_approx(top_uv, 0.625),
		"max v %f" % top_uv)
	var side_y := _side_top_height(level3_faces, Vector3(0, 0, 1))
	_check("a flowing side stops at the lowered surface", is_equal_approx(side_y, 0.625),
		"side top %f" % side_y)
	var level5 := Section.new()
	level5.set_block(0, 0, 0, BlockTable.water_id(5))
	_check("level 5 is 3/8 tall",
		is_equal_approx(_face_height(ChunkMesher.collect(level5).get("water", []), Vector3.UP), 0.375))

	var falling := Section.new()
	falling.set_block(0, 1, 0, BlockTable.water_id(1))
	falling.set_block(0, 2, 0, BlockTable.WATER)
	_check("a falling column is full height: ten faces for two stacked blocks",
		ChunkMesher.face_count(falling) == 10, "got %d" % ChunkMesher.face_count(falling))
	var falling_faces: Array = ChunkMesher.collect(falling).get("water", [])
	var side_high := _side_top_height(falling_faces, Vector3(0, 0, 1))
	_check("the falling cell's side reaches a full block", is_equal_approx(side_high, 2.0),
		"side top %f" % side_high)

	# A smooth slope (D102): a full source next to level 7 pulls its shared edge down to 1/8.
	var step := Section.new()
	step.set_block(0, 0, 0, BlockTable.WATER)
	step.set_block(1, 0, 0, BlockTable.water_id(7))
	var step_faces: Array = ChunkMesher.collect(step).get("water", [])
	var high_corners := _corner_heights(step_faces, Vector3.UP)
	_check("the shared edge of the higher block slopes down to the lower level",
		_step_has_corner_at(high_corners, 1.0, 0.125), str(high_corners))
	_check("the two surfaces meet with no wall between them",
		not _has_face_at_plane(step_faces, Vector3(1, 0, 0), 1.0)
		and not _has_face_at_plane(step_faces, Vector3(-1, 0, 0), 1.0))
	var slope_faces := _find_sloped_top(step_faces)
	_check("the higher top face is a sloped quad, not a flat slab", slope_faces,
		str(high_corners))

	# Where a falling column lands in a pool, the column stays full height and its side closes the
	# gap down to the pool surface instead of leaving a hole on the landing block (D103).
	var landing := Section.new()
	landing.set_block(0, 2, 0, BlockTable.WATER)
	landing.set_block(0, 1, 0, BlockTable.water_id(1))
	landing.set_block(1, 1, 0, BlockTable.water_id(1))
	var landing_faces: Array = ChunkMesher.collect(landing).get("water", [])
	_check("a falling cell keeps its full height at the landing",
		is_equal_approx(_side_top_height(landing_faces, Vector3(-1, 0, 0)), 2.0),
		"side top %f" % _side_top_height(landing_faces, Vector3(-1, 0, 0)))
	_check("a band closes the gap between the column and the pool surface",
		_find_face(landing_faces, Vector3(1, 0, 0), 1.875, 2.0))
	_check("the pool surface next to the landing stays at level 1's height",
		_has_flat_top_at(landing_faces, 1.875))

	var walled_water := Section.new()
	walled_water.set_block(0, 0, 0, BlockTable.WATER)
	walled_water.set_block(1, 0, 0, BlockTable.STONE)
	var walled_faces: Array = ChunkMesher.collect(walled_water).get("water", [])
	_check("water against an opaque wall draws no face on that side",
		not _has_face_with_normal(walled_faces, Vector3(1, 0, 0))
		and walled_faces.size() == 5, "%d faces" % walled_faces.size())

	# A full but mixed section — stone under water, like a generated lake column — must still
	# show its interior faces (pi-review on PR #3).
	var lakebed := Section.new()
	lakebed.fill(BlockTable.STONE)
	for y in range(8, Section.SIZE):
		for z in Section.SIZE:
			for x in Section.SIZE:
				lakebed.set_block(x, y, z, BlockTable.WATER)
	_check("a stone-under-water section is full", lakebed.count() == Section.VOLUME)
	_check("a stone-under-water section is mixed", lakebed.uniform_id() == -1)
	var lake_faces := ChunkMesher.collect(lakebed)
	var stone_top := 0
	for face in lake_faces.get("stone", []):
		var normal: Vector3 = face["normal"]
		var corners: Array = face["corners"]
		var centre: Vector3 = corners[0]
		if normal == Vector3.UP and is_equal_approx(centre.y, 8.0):
			stone_top += 1
	_check("the lakebed's whole top face against water is rendered", stone_top == 256,
		"got %d" % stone_top)
	var lake_collision := ChunkMesher.collision_mesh(lakebed)
	_check("the lakebed keeps its collision faces",
		_collision_faces(lake_collision) == 1024, "got %d" % _collision_faces(lake_collision))

	var leaf := Section.new()
	leaf.set_block(0, 0, 0, BlockTable.LEAVES)
	_check("leaves collide", _collision_faces(ChunkMesher.collision_mesh(leaf)) == 6,
		"got %d" % _collision_faces(ChunkMesher.collision_mesh(leaf)))

	var walled_collision := Section.new()
	walled_collision.fill(BlockTable.STONE)
	_check("a section walled in by solid neighbours builds no collision surface",
		_collision_faces(ChunkMesher.collision_mesh(walled_collision, all_stone)) == 0,
		"got %d" % _collision_faces(ChunkMesher.collision_mesh(walled_collision, all_stone)))

	_finish()


func _top_corner_at(faces: Array, x: float, y: float) -> bool:
	for face in faces:
		if face["normal"] != Vector3.UP:
			continue
		for corner: Vector3 in face["corners"]:
			if is_equal_approx(corner.x, x) and is_equal_approx(corner.y, y):
				return true
	return false


func _has_flat_top_at(faces: Array, y: float) -> bool:
	for face in faces:
		if face["normal"] != Vector3.UP:
			continue
		var corners: Array = face["corners"]
		var flat := true
		for corner: Vector3 in corners:
			if not is_equal_approx(corner.y, y):
				flat = false
		if flat:
			return true
	return false


func _corner_heights(faces: Array, normal: Vector3) -> Array:
	var heights: Array = []
	for face in faces:
		if face["normal"] == normal:
			for corner: Vector3 in face["corners"]:
				heights.append(corner.y)
			break
	return heights


func _step_has_corner_at(heights: Array, high: float, low: float) -> bool:
	var has_high := false
	var has_low := false
	for height: float in heights:
		if is_equal_approx(height, high):
			has_high = true
		if is_equal_approx(height, low):
			has_low = true
	return has_high and has_low


func _find_sloped_top(faces: Array) -> bool:
	for face in faces:
		if face["normal"] != Vector3.UP:
			continue
		var corners: Array = face["corners"]
		var low := 1e9
		var high := -1e9
		for corner: Vector3 in corners:
			low = minf(low, corner.y)
			high = maxf(high, corner.y)
		if high - low > 0.01:
			return true
	return false


func _face_height(faces: Array, normal: Vector3) -> float:
	for face in faces:
		if face["normal"] == normal:
			var corners: Array = face["corners"]
			var sum := 0.0
			for corner: Vector3 in corners:
				sum += corner.y
			return sum / 4.0
	return -1.0


func _side_top_height(faces: Array, normal: Vector3) -> float:
	for face in faces:
		if face["normal"] == normal:
			var corners: Array = face["corners"]
			var high := -1e9
			for corner: Vector3 in corners:
				high = maxf(high, corner.y)
			return high
	return -1.0


func _find_face(faces: Array, normal: Vector3, low_y: float, high_y: float) -> bool:
	for face in faces:
		if face["normal"] != normal:
			continue
		var corners: Array = face["corners"]
		var low := 1e9
		var high := -1e9
		for corner: Vector3 in corners:
			low = minf(low, corner.y)
			high = maxf(high, corner.y)
		if is_equal_approx(low, low_y) and is_equal_approx(high, high_y):
			return true
	return false


func _has_face_at_plane(faces: Array, normal: Vector3, plane: float) -> bool:
	for face in faces:
		if face["normal"] != normal:
			continue
		var corners: Array = face["corners"]
		var sum := 0.0
		for corner: Vector3 in corners:
			sum += corner.x if absf(normal.x) > 0.5 else corner.z
		if is_equal_approx(sum / 4.0, plane):
			return true
	return false


func _has_face_with_normal(faces: Array, normal: Vector3) -> bool:
	for face in faces:
		if face["normal"] == normal:
			return true
	return false


func _face_uv_max_v(section: Section) -> float:
	var mesh := ChunkMesher.build(section, _materials())
	var best := 0.0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for index in normals.size():
			if normals[index].y > 0.99:
				best = maxf(best, uvs[index].y)
	return best


func _surface_faces(mesh: ArrayMesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 4
	return total


func _collision_faces(mesh: ArrayMesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 4
	return total


func _materials() -> Dictionary:
	var materials := {}
	for tile in BlockTable.tiles():
		var material := StandardMaterial3D.new()
		material.resource_name = tile
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		materials[tile] = material
	return materials


func _finish() -> void:
	print("chunk_mesher_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

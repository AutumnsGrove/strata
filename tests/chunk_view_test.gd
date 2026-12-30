extends SceneTree

## S2: the chunk view renders one chunk column. Only non-empty sections get a MeshInstance3D and a
## trimesh collision shape on the world layer; each section's mesh culls faces across the seam to
## the section above and below; materials are nearest-filtered 16×16 tiles.
##
## Run: godot --headless --path . --script res://tests/chunk_view_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var empty := Chunk.new(Vector2i.ZERO)
	var empty_view := ChunkView.new()
	empty_view.chunk = empty
	root.add_child(empty_view)
	await process_frame
	_check("an empty chunk builds no section meshes",
		empty_view.find_children("*", "MeshInstance3D", true, false).is_empty())
	_check("an empty chunk has no collision shapes",
		empty_view.find_children("*", "CollisionShape3D", true, false).is_empty())
	empty_view.queue_free()
	await process_frame

	var chunk := Chunk.new(Vector2i(2, -3))
	chunk.set_block(0, 64, 0, BlockTable.STONE)
	var view := ChunkView.new()
	view.chunk = chunk
	root.add_child(view)
	await process_frame

	_check("the view sits at its column's world origin",
		view.position.is_equal_approx(Vector3(32.0, 0.0, -48.0)), str(view.position))
	var meshes := view.find_children("*", "MeshInstance3D", true, false)
	_check("one non-empty section builds one mesh instance", meshes.size() == 1,
		"got %d" % meshes.size())
	if meshes.size() != 1:
		_finish()
		return
	var instance := meshes[0] as MeshInstance3D
	_check("the section mesh sits at its world height",
		instance.position.is_equal_approx(Vector3(0.0, 64.0, 0.0)), str(instance.position))
	var mesh := instance.mesh as ArrayMesh
	_check("the section mesh is an ArrayMesh", mesh != null)
	if mesh != null:
		_check("one stone block makes one stone surface", mesh.get_surface_count() == 1,
			"got %d" % mesh.get_surface_count())
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		_check("the surface carries a StandardMaterial3D", material != null)
		if material != null:
			_check("the material uses nearest filtering",
				material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST)
			var texture := material.albedo_texture
			_check("the material is bound to its tile", texture != null)
			if texture != null:
				_check("the tile is 16×16", texture.get_width() == 16 and texture.get_height() == 16,
					"got %d×%d" % [texture.get_width(), texture.get_height()])
			_check("the material is named after its tile", material.resource_name == "stone",
				material.resource_name)
	var water_material := ChunkView._materials().get("water") as StandardMaterial3D
	_check("water is translucent", water_material != null
		and water_material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
		and water_material.albedo_color.a < 1.0,
		str(water_material.albedo_color if water_material != null else null))
	var portal_material := ChunkView._materials().get("portal") as StandardMaterial3D
	_check("the portal tile glows (D107)", portal_material != null
		and portal_material.emission_enabled
		and portal_material.emission_energy_multiplier > 1.0)

	var bodies := view.find_children("*", "StaticBody3D", true, false)
	_check("the chunk has one static body", bodies.size() == 1, "got %d" % bodies.size())
	if bodies.size() == 1:
		var body := bodies[0] as StaticBody3D
		_check("the body is on the world physics layer", body.collision_layer == 1,
			"got %d" % body.collision_layer)
		_check("the body collides with nothing", body.collision_mask == 0)
		var shapes := body.find_children("*", "CollisionShape3D", true, false)
		_check("one non-empty section has one collision shape", shapes.size() == 1,
			"got %d" % shapes.size())
		if shapes.size() == 1:
			var shape := shapes[0] as CollisionShape3D
			_check("the collision shape is a trimesh",
				shape.shape is ConcavePolygonShape3D)
			_check("the collision shape sits at the section height",
				shape.position.is_equal_approx(Vector3(0.0, 64.0, 0.0)), str(shape.position))
	view.queue_free()
	await process_frame

	# Water renders but must not collide (D57: solid is false).
	var wet := Chunk.new(Vector2i.ZERO)
	wet.set_block(0, 64, 0, BlockTable.WATER)
	var wet_view := ChunkView.new()
	wet_view.chunk = wet
	root.add_child(wet_view)
	await process_frame
	_check("a water-only section still renders", _face_count(wet_view) == 6,
		"got %d" % _face_count(wet_view))
	_check("a water-only section has no collision shape",
		wet_view.find_children("*", "CollisionShape3D", true, false).is_empty())
	wet_view.queue_free()
	await process_frame

	var shore := Chunk.new(Vector2i.ZERO)
	shore.set_block(0, 64, 0, BlockTable.STONE)
	shore.set_block(1, 64, 0, BlockTable.WATER)
	var shore_view := ChunkView.new()
	shore_view.chunk = shore
	root.add_child(shore_view)
	await process_frame
	_check("stone beside water still collides",
		shore_view.find_children("*", "CollisionShape3D", true, false).size() == 1)
	shore_view.queue_free()
	await process_frame

	# Rebuilding one section in place (D101): removing a section's only block drops its mesh.
	var single := Chunk.new(Vector2i.ZERO)
	single.set_block(0, 64, 0, BlockTable.STONE)
	var single_view := ChunkView.new()
	single_view.show_chunk(single, null)
	root.add_child(single_view)
	await process_frame
	_check("the single-block section has a mesh and a shape",
		single_view.find_children("*", "MeshInstance3D", true, false).size() == 1
		and single_view.find_children("*", "CollisionShape3D", true, false).size() == 1)
	single.set_block(0, 64, 0, BlockTable.AIR)
	single_view.rebuild_section(8)
	_check("rebuilding the section drops its mesh",
		single_view.find_children("*", "MeshInstance3D", true, false).is_empty())
	_check("rebuilding the section drops its collision shape",
		single_view.find_children("*", "CollisionShape3D", true, false).is_empty())
	single.set_block(1, 64, 0, BlockTable.WATER)
	single_view.rebuild_section(8)
	_check("rebuilding the section picks up new water",
		single_view.find_children("*", "MeshInstance3D", true, false).size() == 1
		and single_view.find_children("*", "CollisionShape3D", true, false).is_empty())
	single_view.queue_free()
	await process_frame

	# Two blocks either side of the section 8/9 seam: 12 faces minus the two facing each other.
	var seam := Chunk.new(Vector2i.ZERO)
	seam.set_block(0, 79, 0, BlockTable.STONE)
	seam.set_block(0, 80, 0, BlockTable.STONE)
	var seam_view := ChunkView.new()
	seam_view.chunk = seam
	root.add_child(seam_view)
	await process_frame
	var seam_faces := _face_count(seam_view)
	_check("faces are culled across the section seam", seam_faces == 10, "got %d" % seam_faces)
	seam_view.queue_free()
	await process_frame

	# Rebuilding with a different chunk replaces what was there.
	var demo := DemoChunk.build(Vector2i.ZERO)
	var demo_view := ChunkView.new()
	demo_view.chunk = demo
	root.add_child(demo_view)
	await process_frame
	var before := demo_view.find_children("*", "MeshInstance3D", true, false).size()
	_check("the demo chunk renders its non-empty sections", before == 9, "got %d" % before)
	# D64: the measured face count of the demo chunk through the view's own seam accessor.
	_check("the demo chunk renders 9,056 faces", _face_count(demo_view) == 9056,
		"got %d" % _face_count(demo_view))
	var demo_shapes := demo_view.find_children("*", "CollisionShape3D", true, false).size()
	_check("the demo chunk has one collision shape per rendered section", demo_shapes == before,
		"%d shapes, %d sections" % [demo_shapes, before])
	_check("the demo chunk casts shadows",
		(demo_view.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).cast_shadow
		!= GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	demo_view.show_chunk(Chunk.new(Vector2i.ZERO))
	await process_frame
	_check("rebuilding clears the old section meshes",
		demo_view.find_children("*", "MeshInstance3D", true, false).is_empty())

	# An incremental build does one section per step and ends with the same result (D79).
	demo_view.show_chunk(DemoChunk.build(Vector2i.ZERO))
	demo_view.begin_build()
	_check("an incremental build reports itself building", demo_view.is_building())
	demo_view.build_step(0)
	var after_one := demo_view.find_children("*", "MeshInstance3D", true, false).size()
	_check("one step builds one section", after_one == 1 and demo_view.is_building(),
		"after one step: %d meshes, building %s" % [after_one, demo_view.is_building()])
	while demo_view.build_step(0):
		pass
	_check("the incremental build ends with every section",
		demo_view.find_children("*", "MeshInstance3D", true, false).size() == 9)
	_check("the incremental build finishes", not demo_view.is_building())
	demo_view.queue_free()
	await process_frame

	# With a world attached, faces are culled across the column seam against the neighbour chunk.
	var seam_world := WorldData.new(1)
	var left := Chunk.new(Vector2i(0, 0))
	left.set_block(15, 200, 0, BlockTable.STONE)
	var right := Chunk.new(Vector2i(1, 0))
	right.set_block(0, 200, 0, BlockTable.STONE)
	seam_world.chunks[Vector2i(0, 0)] = left
	seam_world.chunks[Vector2i(1, 0)] = right
	var left_view := ChunkView.new()
	left_view.show_chunk(left, seam_world)
	root.add_child(left_view)
	await process_frame
	_check("the view culls faces against the neighbour chunk", _face_count(left_view) == 5,
		"got %d" % _face_count(left_view))
	_check("a solid neighbour still collides",
		left_view.find_children("*", "CollisionShape3D", true, false).size() == 1)
	left_view.queue_free()
	await process_frame

	# A uniform section buried under uniform opaque neighbours renders nothing at all.
	var buried_world := WorldData.new(1)
	var buried := buried_world.chunk_at(Vector2i(0, 0))
	var buried_view := ChunkView.new()
	buried_view.show_chunk(buried, buried_world)
	root.add_child(buried_view)
	await process_frame
	var rendered := buried_view.find_children("*", "MeshInstance3D", true, false)
	_check("buried uniform sections are skipped", rendered.size() < 9,
		"rendered %d sections" % rendered.size())
	var skipped := true
	for node in rendered:
		if (node as Node).name == "Section_2":
			skipped = false
	_check("section 2 underground renders no mesh", skipped)
	_check("the skipped section has no collision shape either",
		buried_view.find_children("Body/Section_2", "CollisionShape3D", false, false).is_empty())
	buried_view.queue_free()
	await process_frame

	_finish()


func _face_count(view: ChunkView) -> int:
	var total := 0
	for node in view.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += vertices.size() / 4
	return total


func _finish() -> void:
	print("chunk_view_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

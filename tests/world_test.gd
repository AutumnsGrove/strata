extends SceneTree

## S3: the world streams chunks around the player (D66, D70). Views exist within view_distance
## chunks, data covers every view plus its four neighbours, a move unloads what falls out and
## queues what is new, and a block change rebuilds the chunk and any neighbour whose seam it
## touches.
##
## Run: godot --headless --path . --script res://tests/world_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("a world position maps to its chunk column",
		World.chunk_of(Vector3(0.5, 70.0, 0.5)) == Vector2i(0, 0)
		and World.chunk_of(Vector3(16.0, 70.0, -1.0)) == Vector2i(1, -1)
		and World.chunk_of(Vector3(-0.1, 70.0, 8.0)) == Vector2i(-1, 0))

	var world := World.new()
	world.setup(1, 2)
	world.load_budget_ms = 0.0
	root.add_child(world)
	await process_frame
	_check("a world starts with no views or data", world.views.is_empty() and world.data.chunks.is_empty())

	var spawn := Vector3(8.0, 70.0, 8.0)
	world.update_around(spawn)
	_check("recentring queues the view ring", world.center == Vector2i(0, 0) and world.pending.size() == 13,
		"pending %d" % world.pending.size())
	_check("recentring alone builds nothing yet", world.views.is_empty())

	world.prime(spawn, 1)
	_check("priming loads the ground under the player", world.views.has(Vector2i(0, 0)))
	var spawn_view := world.view_at(Vector2i(0, 0))
	_check("the spawn chunk view is in the tree", spawn_view != null and spawn_view.is_inside_tree())
	_check("the spawn chunk has collision",
		spawn_view != null and not spawn_view.find_children("*", "CollisionShape3D", true, false).is_empty())

	world.flush()
	_check("the full ring is streamed in", world.views.size() == 13, "got %d" % world.views.size())
	_check("no work is left pending", world.pending.is_empty())
	var neighbours_present := true
	for position_chunk in world.views.keys():
		for neighbour in World.NEIGHBOURS:
			if not world.data.has_chunk(position_chunk + neighbour):
				neighbours_present = false
	_check("every view has its four neighbour chunks as data", neighbours_present)
	_check("data keeps a ring beyond the views", world.data.chunks.size() > world.views.size(),
		"data %d, views %d" % [world.data.chunks.size(), world.views.size()])
	var all_render := true
	for view in world.views.values():
		if (view as ChunkView).find_children("*", "MeshInstance3D", true, false).is_empty():
			all_render = false
	_check("every streamed view renders something", all_render)

	# Seam culling: the view with a world draws fewer faces than the same chunk without one.
	var chunk := world.data.chunk_at(Vector2i(0, 0))
	var with_world := _face_count(spawn_view)
	var alone := ChunkView.new()
	alone.show_chunk(chunk, null)
	root.add_child(alone)
	await process_frame
	var without_world := _face_count(alone)
	_check("seam faces are culled against neighbouring chunks", with_world < without_world,
		"with world %d, alone %d" % [with_world, without_world])
	alone.queue_free()
	await process_frame

	# A move recentres: old views unload immediately, new ones stream in.
	world.update_around(Vector3(3.0 * 16.0 + 8.0, 70.0, 8.0))
	_check("moving recentres the world", world.center == Vector2i(3, 0))
	_check("moving unloads views that fell out of range", not world.views.has(Vector2i(0, 0)))
	_check("moving drops data beyond the neighbour ring",
		not world.data.has_chunk(Vector2i(-2, 0)) and not world.data.has_chunk(Vector2i(0, -2)))
	_check("moving queues the new ring", not world.pending.is_empty())
	world.flush()
	_check("the new ring is streamed in", world.views.size() == 13, "got %d" % world.views.size())
	_check("the new ring keeps its neighbour data",
		world.data.chunks.size() > world.views.size())
	_check("the spawn chunk stayed unloaded", not world.views.has(Vector2i(0, 0)))

	# One streaming step does one item of work.
	world.update_around(Vector3(8.0 * 16.0 + 8.0, 70.0, 8.0))
	var before_views := world.views.size()
	var before_data := world.data.chunks.size()
	_check("a step reports work done", world._step())
	_check("one step does one item of work",
		world.views.size() + world.data.chunks.size() > before_views + before_data
		and world.views.size() <= before_views + 1)
	world.flush()

	# A block placed on a chunk seam rebuilds both chunks and culls the shared face.
	var seam_x := 8 * 16 - 1
	var seam_z := 8
	var left_view := world.view_at(Vector2i(7, 0))
	var right_view := world.view_at(Vector2i(8, 0))
	_check("both seam chunks are loaded", left_view != null and right_view != null)
	if left_view != null and right_view != null:
		var before := _face_count(left_view) + _face_count(right_view)
		_check("placing a block on the seam succeeds", world.set_block(seam_x, 200, seam_z, BlockTable.STONE))
		_check("the block reads back", world.get_block(seam_x, 200, seam_z) == BlockTable.STONE)
		_check("placing the neighbour block succeeds",
			world.set_block(seam_x + 1, 200, seam_z, BlockTable.STONE))
		var added := _face_count(left_view) + _face_count(right_view) - before
		_check("two blocks across a seam add ten faces, not twelve", added == 10, "added %d" % added)
		world.set_block(seam_x, 200, seam_z, BlockTable.AIR)
		world.set_block(seam_x + 1, 200, seam_z, BlockTable.AIR)
		_check("breaking both blocks restores the face count",
			_face_count(left_view) + _face_count(right_view) == before)
	_check("a write below the world is refused",
		not world.set_block(0, Chunk.MIN_Y - 1, 0, BlockTable.STONE))

	# A view is built a section at a time, so no single step takes a whole chunk (D79).
	world.update_around(Vector3(10.0 * 16.0 + 8.0, 70.0, 8.0))
	var guard := 0
	while world._building_view == null and guard < 128:
		world._step(0)
		guard += 1
	_check("a view starts building before it is registered", world._building_view != null)
	if world._building_view != null:
		var target := world._building_pos
		_check("the building view is not in the views map yet", not world.views.has(target))
		var build_steps := 0
		while world._building_view != null and build_steps < 64:
			world._step(0)
			build_steps += 1
		_check("a view takes more than one step to build", build_steps >= 2,
			"steps %d" % build_steps)
		_check("the finished view is registered", world.views.has(target))
	world.flush()

	# pi-review on PR #3: streaming must not build a view synchronously on add_child, must not
	# re-queue the view being built after a recentre, and must not miss edits to it (D83).
	var base := Vector2i(12, 0)
	world.update_around(Vector3(base.x * 16.0 + 8.0, 70.0, base.y * 16.0 + 8.0))
	guard = 0
	while world._building_view == null and guard < 128:
		world._step(0)
		guard += 1
	_check("a streamed view starts with no sections built",
		world._building_view != null
		and world._building_view.find_children("*", "MeshInstance3D", true, false).is_empty())
	if world._building_view != null:
		var in_flight := world._building_pos
		var recentre := in_flight - Vector2i(1, 0)
		world.update_around(Vector3(recentre.x * 16.0 + 8.0, 70.0, recentre.y * 16.0 + 8.0))
		_check("the view being built survives a nearby recentre",
			world._building_view != null and world._building_pos == in_flight)
		_check("the view being built is not re-queued", not world.pending.has(in_flight))
		world.flush()
		_check("no duplicate view is left behind after the build",
			_count_views(world) == world.views.size() and world.views.size() == 13,
			"%d children, %d views" % [_count_views(world), world.views.size()])

	# An edit to a chunk whose view is still building reaches the finished view.
	var next_centre := world.center + Vector2i(3, 0)
	world.update_around(Vector3(next_centre.x * 16.0 + 8.0, 70.0, next_centre.y * 16.0 + 8.0))
	guard = 0
	while world._building_view == null and guard < 128:
		world._step(0)
		guard += 1
	if world._building_view != null:
		var building := world._building_pos
		var edit_x := building.x * 16 + 8
		var edit_z := building.y * 16 + 8
		_check("placing a block into the building chunk succeeds",
			world.set_block(edit_x, 200, edit_z, BlockTable.STONE))
		world.flush()
		var built := world.view_at(building)
		_check("the edited chunk finished its view", built != null)
		if built != null:
			var reference := ChunkView.new()
			reference.show_chunk(world.data.chunk_at(building), world.data)
			root.add_child(reference)
			await process_frame
			_check("the finished view includes the edit made while it built",
				_face_count(built) == _face_count(reference),
				"built %d, reference %d" % [_face_count(built), _face_count(reference)])
			reference.queue_free()
			await process_frame
	else:
		_check("a view was building for the edit test", false)
		world.flush()

	# Water flow (D97–D101): a source on a small stone shelf spreads with the sim tick, spills
	# into a catch basin, the chunk view rebuilds its section, and flowing water is saved as edits.
	var base_x := world.center.x * 16 + 8
	var base_z := world.center.y * 16 + 8
	var shelf_y := 200
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			world.data.set_block(base_x + dx, shelf_y, base_z + dz, BlockTable.STONE)
	for dz in range(-10, 11):
		for dx in range(-10, 12):
			world.data.set_block(base_x + dx, shelf_y - 5, base_z + dz, BlockTable.STONE)
	var rebuild_view := world.view_at(world.center)
	if rebuild_view != null:
		rebuild_view.rebuild()
	_check("placing a water source marks the sim dirty",
		world.set_block(base_x, shelf_y + 1, base_z, BlockTable.WATER)
		and world.water.pending_count() > 0)
	world.water_elapsed = 0.0
	world._process(0.05)
	_check("a short frame does not tick the water yet",
		world.get_block(base_x + 1, shelf_y + 1, base_z) == BlockTable.AIR,
		"at %d" % world.get_block(base_x + 1, shelf_y + 1, base_z))
	world._process(0.2)
	_check("a full tick makes the water spread",
		world.get_block(base_x + 1, shelf_y + 1, base_z) == BlockTable.water_id(1),
		"at %d" % world.get_block(base_x + 1, shelf_y + 1, base_z))
	var water_guard := 0
	while world.water.pending_count() > 0 and water_guard < 80:
		world.tick_water()
		water_guard += 1
	_check("the source spreads level 1 next to it",
		world.get_block(base_x + 1, shelf_y + 1, base_z) == BlockTable.water_id(1),
		"got %d" % world.get_block(base_x + 1, shelf_y + 1, base_z))
	_check("water spills off the shelf edge and falls",
		world.get_block(base_x + 2, shelf_y + 1, base_z) == BlockTable.water_id(2)
		and world.get_block(base_x + 2, shelf_y - 2, base_z) == BlockTable.water_id(1),
		"%d, %d" % [world.get_block(base_x + 2, shelf_y + 1, base_z),
			world.get_block(base_x + 2, shelf_y - 2, base_z)])
	_check("water spreads again where it lands in the basin",
		world.get_block(base_x + 5, shelf_y - 4, base_z) == BlockTable.water_id(3)
		and world.get_block(base_x + 9, shelf_y - 4, base_z) == BlockTable.water_id(7)
		and world.get_block(base_x + 10, shelf_y - 4, base_z) == BlockTable.AIR,
		"%d, %d, %d" % [world.get_block(base_x + 5, shelf_y - 4, base_z),
			world.get_block(base_x + 9, shelf_y - 4, base_z),
			world.get_block(base_x + 10, shelf_y - 4, base_z)])
	var water_view := world.view_at(world.center)
	var water_mesh := false
	if water_view != null:
		for node in water_view.find_children("*", "MeshInstance3D", true, false):
			var mesh := (node as MeshInstance3D).mesh as ArrayMesh
			if mesh == null:
				continue
			for surface in mesh.get_surface_count():
				var material := mesh.surface_get_material(surface) as StandardMaterial3D
				if material != null and material.resource_name == "water":
					water_mesh = true
	_check("the chunk view shows the flowing water", water_mesh)
	_check("flowing water is recorded as edits", world.data.edited_count() > 9,
		"edits %d" % world.data.edited_count())
	_check("the sim goes quiet after the flow settles", world.water.pending_count() == 0,
		"pending %d after %d ticks" % [world.water.pending_count(), water_guard])
	_check("ticking a quiet sim does nothing", not world.tick_water())

	# D105 (pi-review): smoothed water corners read the diagonal chunk at a corner, so a change
	# at a chunk corner rebuilds the diagonal view too.
	var diag := {}
	world._mark_section_dirty(diag, Vector3i(world.center.x * 16 + 15, 64, world.center.y * 16 + 15))
	_check("a chunk-corner change marks the diagonal chunk sections",
		diag.has(Vector3i(world.center.x + 1, world.center.y + 1, Chunk.section_for_y(64)))
		and diag.has(Vector3i(world.center.x + 1, world.center.y, Chunk.section_for_y(64)))
		and diag.has(Vector3i(world.center.x, world.center.y + 1, Chunk.section_for_y(64))),
		str(diag.keys()))
	var diagonal_view := world.view_at(world.center + Vector2i(1, 1))
	_check("the diagonal chunk view is loaded", diagonal_view != null)
	if diagonal_view != null:
		var before_rebuilds := diagonal_view.rebuilds
		world.set_block(world.center.x * 16 + 15, 200, world.center.y * 16 + 15, BlockTable.STONE)
		_check("a block at a chunk corner rebuilds the diagonal chunk view",
			diagonal_view.rebuilds > before_rebuilds,
			"before %d after %d" % [before_rebuilds, diagonal_view.rebuilds])

	# D105 (pi-review): water saved mid-flow resumes after the edits are restored, and wakes again
	# when a chunk with edits is regenerated.
	var source_world := World.new()
	source_world.setup(1, 2)
	source_world.load_budget_ms = 0.0
	root.add_child(source_world)
	await process_frame
	var shelf_x := 8
	var shelf_z := 8
	var edited := WorldData.new(1)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			edited.set_block(shelf_x + dx, 200, shelf_z + dz, BlockTable.STONE)
	# A walled catch floor three blocks below so the test flow settles.
	for dz in range(-8, 9):
		for dx in range(-8, 9):
			edited.set_block(shelf_x + dx, 197, shelf_z + dz, BlockTable.STONE)
	edited.set_block(shelf_x, 201, shelf_z, BlockTable.WATER)
	source_world.data.load_edits(edited.edits)
	source_world.resume_water()
	_check("resuming edits with no chunks loaded generates nothing",
		source_world.water.pending_count() == 0 and source_world.data.chunks.is_empty())
	source_world.update_around(Vector3(shelf_x + 0.5, 70.0, shelf_z + 0.5))
	source_world.flush()
	_check("streaming in a chunk with edits wakes the water sim",
		source_world.water.pending_count() > 0)
	var resume_guard := 0
	while source_world.water.pending_count() > 0 and resume_guard < 120:
		source_world.tick_water()
		resume_guard += 1
	_check("a restored source flows after loading",
		source_world.get_block(shelf_x + 1, 201, shelf_z) == BlockTable.water_id(1),
		"got %d" % source_world.get_block(shelf_x + 1, 201, shelf_z))
	source_world.water.active.clear()
	source_world.resume_water()
	_check("resuming wakes edits in already-loaded chunks", source_world.water.pending_count() > 0)
	source_world.water.active.clear()
	source_world.data.unload_chunk(source_world.center)
	source_world.data.chunk_at(source_world.center)
	_check("regenerating a chunk with edits wakes the sim again",
		source_world.water.pending_count() > 0)
	source_world.queue_free()
	await process_frame

	# S7: each dimension has its own data, water and edits, and switching tears the views down.
	var dim_world := World.new()
	dim_world.setup(1, 2)
	dim_world.load_budget_ms = 0.0
	root.add_child(dim_world)
	await process_frame
	_check("a world holds both dimensions' data",
		dim_world.datas.has(DimensionTable.OVERWORLD) and dim_world.datas.has(DimensionTable.DARK),
		str(dim_world.datas.keys()))
	_check("the active dimension starts as the overworld",
		dim_world.dimension_id == DimensionTable.OVERWORLD
		and dim_world.data == dim_world.datas[DimensionTable.OVERWORLD])
	_check("each dimension has its own generator",
		dim_world.datas[DimensionTable.OVERWORLD].gen is WorldGen
		and dim_world.datas[DimensionTable.DARK].gen is RuinGen)
	_check("each dimension has its own water simulation",
		dim_world.water == dim_world.waters[DimensionTable.OVERWORLD]
		and dim_world.waters[DimensionTable.DARK] != dim_world.water)
	dim_world.prime(Vector3(8.0, 70.0, 8.0), 1)
	dim_world.flush()
	_check("the overworld streams its views", not dim_world.views.is_empty())
	dim_world.set_block(2, 200, 2, BlockTable.COBBLE)
	_check("an overworld edit lands in the overworld's edit list",
		not dim_world.datas[DimensionTable.OVERWORLD].edits.is_empty()
		and dim_world.datas[DimensionTable.DARK].edits.is_empty())

	_check("switching to the dark dimension succeeds",
		dim_world.switch_dimension(DimensionTable.DARK))
	_check("switching tears down the old views", dim_world.views.is_empty()
		and dim_world.pending.is_empty(), "%d views" % dim_world.views.size())
	_check("switching resets the streaming centre",
		dim_world.center == Vector2i(999999, 999999))
	_check("switching drops the old dimension's loaded chunks",
		dim_world.datas[DimensionTable.OVERWORLD].chunks.is_empty())
	_check("the active data and water are the dark dimension's",
		dim_world.data == dim_world.datas[DimensionTable.DARK]
		and dim_world.water == dim_world.waters[DimensionTable.DARK])
	_check("switching to the same dimension is refused",
		not dim_world.switch_dimension(DimensionTable.DARK))
	_check("switching to an unknown dimension is refused",
		not dim_world.switch_dimension("moon")
		and dim_world.dimension_id == DimensionTable.DARK)

	var dark_height: int = dim_world.data.gen.height_at(4, 4)
	var dark_spot := Vector3(4.5, float(dark_height + 1), 4.5)
	dim_world.prime(dark_spot, 1)
	dim_world.flush()
	_check("the dark dimension streams its own views", not dim_world.views.is_empty())
	var dark_renders := true
	for view in dim_world.views.values():
		if (view as ChunkView).find_children("*", "MeshInstance3D", true, false).is_empty():
			dark_renders = false
	_check("the dark views render ruins instead of empty chunks", dark_renders)
	_check("the dark ground is the ruined plain",
		dim_world.data.gen.surface_block(4, 4) == dim_world.get_block(4, dark_height, 4)
		and (dim_world.get_block(4, dark_height, 4) == BlockTable.STONE
			or dim_world.get_block(4, dark_height, 4) == BlockTable.DARK_BRICK))
	dim_world.set_block(4, 220, 4, BlockTable.DARK_METAL)
	_check("a dark edit lands in the dark edit list only",
		not dim_world.datas[DimensionTable.DARK].edits.is_empty()
		and dim_world.datas[DimensionTable.DARK].edited_count() == 1)
	var both_edits := dim_world.all_edits()
	_check("all_edits carries both dimensions",
		both_edits.has(DimensionTable.OVERWORLD) and both_edits.has(DimensionTable.DARK),
		str(both_edits.keys()))

	_check("switching back to the overworld succeeds",
		dim_world.switch_dimension(DimensionTable.OVERWORLD))
	_check("the dark dimension's chunks unloaded on the way out",
		dim_world.datas[DimensionTable.DARK].chunks.is_empty())
	dim_world.prime(Vector3(8.0, 70.0, 8.0), 1)
	dim_world.flush()
	_check("the overworld edit survived the round trip",
		dim_world.get_block(2, 200, 2) == BlockTable.COBBLE)
	_check("the dark edit did not leak into the overworld",
		dim_world.get_block(4, 220, 4) == BlockTable.AIR)

	# Saved per-dimension edits load back into their own dimensions.
	var overworld_edits: Dictionary = dim_world.datas[DimensionTable.OVERWORLD].edits.duplicate(true)
	var dark_edits: Dictionary = dim_world.datas[DimensionTable.DARK].edits.duplicate(true)
	var reloaded := World.new()
	reloaded.setup(1, 2)
	reloaded.load_budget_ms = 0.0
	root.add_child(reloaded)
	await process_frame
	reloaded.load_edits({DimensionTable.OVERWORLD: overworld_edits, DimensionTable.DARK: dark_edits})
	_check("loading saved edits fills the overworld",
		reloaded.datas[DimensionTable.OVERWORLD].get_block(2, 200, 2) == BlockTable.COBBLE)
	_check("loading saved edits fills the dark dimension",
		reloaded.datas[DimensionTable.DARK].get_block(4, 220, 4) == BlockTable.DARK_METAL)
	_check("the empty dimension is left empty",
		World.new().all_edits().is_empty())
	dim_world.queue_free()
	reloaded.queue_free()
	await process_frame

	world.queue_free()
	await process_frame
	_finish()


func _count_views(world: World) -> int:
	var count := 0
	for child in world.get_children():
		if child is ChunkView:
			count += 1
	return count


func _face_count(view: ChunkView) -> int:
	var total := 0
	for node in view.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 4
	return total


func _finish() -> void:
	print("world_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

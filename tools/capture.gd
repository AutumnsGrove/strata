extends SceneTree

## Drives S8 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
##
## Run: godot --path . --script res://tools/capture.gd
## Bounded: it quits after the last capture, and never leaves a window open. It uses its own
## throwaway worlds folder and settings file so the real user:// data is never touched.

const OUT_DIR := "res://screenshots"
const WINDOW_SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 6
const EYE_HEIGHT := 1.6
const VIEW_DISTANCE := 4
const CAPTURE_WORLDS := "user://capture_worlds"
const CAPTURE_SETTINGS := "user://capture_settings.tmp"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_wipe(CAPTURE_WORLDS)
	_remove(CAPTURE_SETTINGS)
	var main := load("res://scenes/main.tscn").instantiate() as Node3D
	main.set("settings_path", CAPTURE_SETTINGS)
	main.set("world_store_path", CAPTURE_WORLDS)
	root.add_child(main)
	root.size = WINDOW_SIZE
	await _settle()
	await _settle()

	# Create the world through the list, the same way a player would.
	var world_list := main.get_node("WorldList") as WorldList
	world_list.name_field.text = "Village Walk"
	world_list.seed_field.text = "7"
	world_list.create_button.pressed.emit()
	await _settle()
	await _settle()
	await _warmup()
	var player := main.get_node("Player") as Player
	var world := main.get_node("World") as World
	var hud := main.get_node("Hud") as Hud
	var interaction := main.get_node("Interaction") as WorldInteraction
	# A shorter view distance keeps the capture bounded on both dimensions.
	world.view_distance = VIEW_DISTANCE
	world.center = Vector2i(999999, 999999)
	world.update_around(player.global_position)
	world.flush()

	# 1. The two new village tiles on a board in daylight: planks, path, with cobble and wood.
	# Clear any tree out of the board and its camera spot first.
	for z in range(0, 11):
		for x in range(-6, 4):
			for y in range(world.data.gen.height_at(x, z) + 1,
					world.data.gen.height_at(x, z) + 14):
				var id := world.data.get_block(x, y, z)
				if id == BlockTable.WOOD or id == BlockTable.LEAVES:
					world.data.set_block(x, y, z, BlockTable.AIR)
	var board_base := _max_height(world, -4, 1, 2, 8) + 1
	var tiles := [BlockTable.PLANKS, BlockTable.PATH, BlockTable.COBBLE, BlockTable.WOOD]
	for index in tiles.size():
		world.data.set_block(-3 + index, board_base, 4, int(tiles[index]))
	_rebuild_chunks(world, -5, 2, 1, 7)
	_teleport(player, world, Vector3(-1.5, float(board_base) + 0.5, 8.5),
		Vector3(-1.5, float(board_base) + 0.5, 4.0))
	await _settle()
	await _capture("s8-tiles.png")

	# 2. A village: houses around the path lane, with its well at the far end.
	var gen := world.data.gen as WorldGen
	var village := _find_village(gen, Vector2i(0, 0))
	if not village.is_empty():
		var placements: Array[Dictionary] = village["placements"]
		var lane: Array[Vector2i] = village["lane"]
		var lane_start: Vector2i = lane[0]
		var lane_end: Vector2i = lane[lane.size() - 1]
		var along_x := lane_start.x == lane_end.x
		var lane_floor := _max_height(world, mini(lane_start.x, lane_end.x),
			maxi(lane_start.x, lane_end.x), mini(lane_start.y, lane_end.y),
			maxi(lane_start.y, lane_end.y))
		var house_a := _first_house(placements)
		var well := _first_of(placements, StructureTable.WELL)
		print("capture: village at %s lane %s..%s houses=%d" % [str(village["cell"]),
			str(lane_start), str(lane_end), placements.size()])
		# Lane-level shot looking down the path between the houses.
		if along_x:
			_teleport(player, world, Vector3(float(lane_start.x) - 3.0, float(lane_floor) + 1.0,
				float(lane_start.y) + 0.5),
				Vector3(float(lane_end.x) + 4.0, float(lane_floor) + 2.5, float(lane_end.y) + 0.5))
		else:
			_teleport(player, world, Vector3(float(lane_start.x) + 0.5, float(lane_floor) + 1.0,
				float(lane_start.y) - 3.0),
				Vector3(float(lane_end.x) + 0.5, float(lane_floor) + 2.5, float(lane_end.y) + 4.0))
		await _settle()
		await _capture("s8-village-lane.png")

		# Elevated overview of the whole village: houses, path and well.
		var mid_x := float(lane_start.x + lane_end.x) * 0.5
		var mid_z := float(lane_start.y + lane_end.y) * 0.5
		if along_x:
			_teleport(player, world, Vector3(mid_x, float(lane_floor) + 19.0, mid_z - 11.0),
				Vector3(mid_x, float(lane_floor) + 1.0, mid_z + 1.0))
		else:
			_teleport(player, world, Vector3(mid_x - 11.0, float(lane_floor) + 19.0, mid_z),
				Vector3(mid_x + 1.0, float(lane_floor) + 1.0, mid_z))
		await _settle()
		await _capture("s8-village-overview.png")

		# A house front from the lane: cobble base, plank walls, stepped plank roof.
		if not house_a.is_empty():
			var house: Structure = house_a["structure"]
			var hx0: int = house_a["x0"]
			var hz0: int = house_a["z0"]
			var hy: int = house_a["floor_y"]
			var cx := float(hx0) + float(house.size.x) * 0.5
			var cz := float(hz0) + float(house.size.z) * 0.5
			var lane_x := float(lane_start.x)
			var lane_zf := float(lane_start.y)
			if along_x:
				var cam_z := lane_zf - 5.5 if cz > lane_zf else lane_zf + 6.5
				var cam_y := float(gen.height_at(int(cx), int(cam_z))) + 1.0
				_teleport(player, world, Vector3(cx, cam_y, cam_z),
					Vector3(cx, float(hy) + 1.8, cz))
			else:
				var cam_x := lane_x - 5.5 if cx > lane_x else lane_x + 6.5
				var cam_y2 := float(gen.height_at(int(cam_x), int(cz))) + 1.0
				_teleport(player, world, Vector3(cam_x, cam_y2, cz),
					Vector3(cx, float(hy) + 1.8, cz))
			await _settle()
			await _capture("s8-house.png")

		# The well at the end of the lane.
		if not well.is_empty():
			var well_structure: Structure = well["structure"]
			var wx := float(well["x0"]) + float(well_structure.size.x) * 0.5
			var wz := float(well["z0"]) + float(well_structure.size.z) * 0.5
			var wy: int = well["floor_y"]
			_teleport(player, world, Vector3(wx + 5.0, float(wy) + 1.3, wz - 5.0),
				Vector3(wx, float(wy) + 1.6, wz))
			await _settle()
			await _capture("s8-well.png")

	# 3. A portal back near spawn, step through, and see the converted ruins of The Dark.
	var portal_ground := _max_height(world, -1, 2, -4, -1)
	var portal_y0 := portal_ground + 1
	_build_unlit_frame(world, 0, portal_y0, -4, portal_ground)
	_rebuild_chunks(world, -4, 5, -8, 1)
	hud.hotbar.assign(BlockTable.DARK_BRICK, 7)
	hud.hotbar.select(7)
	var portal_view_y := maxf(float(portal_y0) + 0.6,
		float(_max_height(world, -1, 2, -3, 3)) + 1.2)
	_fly_to(player, Vector3(0.5, float(portal_y0), -2.5))
	_aim_at(player, Vector3(0.5, float(portal_y0) + 0.05, -3.6))
	world.update_around(player.global_position)
	world.flush()
	await process_frame
	interaction.place_selected()
	player.position = Vector3(0.5, float(portal_y0), -3.5)
	player.velocity = Vector3.ZERO
	await _settle()
	await _settle()
	print("capture: after stepping through: dimension=%s position=%s"
		% [world.dimension_id, str(player.position)])
	var landing_y := floori(player.position.y)
	_fly_to(player, Vector3(0.5, maxf(float(landing_y) + 0.6,
		float(_max_height(world, -1, 2, -3, 3)) + 1.2), 2.5))
	_aim_at(player, Vector3(0.5, float(landing_y) + 1.5, -3.5))
	await _settle()
	await _capture("s8-dark-arrival.png")

	var ruin_gen := world.data.gen as RuinGen
	var portal_ruin := _find_ruin(ruin_gen, Vector2i(0, -1), StructureTable.RUIN_PORTAL)
	if not portal_ruin.is_empty():
		var placement: Dictionary = portal_ruin["placement"]
		var structure: Structure = placement["structure"]
		var x0: int = placement["x0"]
		var z0: int = placement["z0"]
		var floor_y: int = placement["floor_y"]
		var cx := float(x0) + float(structure.size.x) * 0.5
		var cz := float(z0) + float(structure.size.z) * 0.5
		print("capture: portal ruin at cell %s origin (%d, %d) floor %d"
			% [str(portal_ruin["cell"]), x0, z0, floor_y])
		_teleport(player, world, Vector3(cx, float(floor_y) + 5.0,
			cz - float(structure.size.z) * 0.5 - 5.0),
			Vector3(cx, float(floor_y) + 2.0, cz))
		await _settle()
		await _capture("s8-dark-ruins.png")
		var frame_centre := _frame_centre(world, placement)
		if frame_centre != Vector3.ZERO:
			var cam_x := float(x0) + 1.5 if frame_centre.x > cx else float(x0) + float(structure.size.x) - 1.5
			var cam_z := float(z0) + 1.5 if frame_centre.z > cz else float(z0) + float(structure.size.z) - 1.5
			_teleport(player, world, Vector3(cam_x, float(floor_y) + 1.0, cam_z),
				frame_centre + Vector3(0.0, 0.5, 0.0))
		else:
			_teleport(player, world, Vector3(float(x0) + 1.5, float(floor_y) + 1.0,
				float(z0) + 1.5), Vector3(cx, float(floor_y) + 2.5, cz))
		await _settle()
		await _capture("s8-dark-room.png")

	var machine_ruin := _find_ruin(ruin_gen, Vector2i(0, -1), StructureTable.RUIN_MACHINE)
	if not machine_ruin.is_empty():
		var m_placement: Dictionary = machine_ruin["placement"]
		var m_structure: Structure = m_placement["structure"]
		var mx0: int = m_placement["x0"]
		var mz0: int = m_placement["z0"]
		var mfloor: int = m_placement["floor_y"]
		var mcx := float(mx0) + float(m_structure.size.x) * 0.5
		var mcz := float(mz0) + float(m_structure.size.z) * 0.5
		_teleport(player, world, Vector3(float(mx0) + 1.5, float(mfloor) + 1.0,
			float(mz0) + 1.5), Vector3(mcx, float(mfloor) + 1.4, mcz))
		await _settle()
		await _capture("s8-dark-machine.png")

	main.queue_free()
	await process_frame
	_wipe(CAPTURE_WORLDS)
	_remove(CAPTURE_SETTINGS)
	quit(0)


## Build an unlit 4×5 frame standing on the ground in the plane z = plane_z, inside columns x0 and
## x0 + 1, inside bottom row y0 (the player's foot level), with dark metal corners.
func _build_unlit_frame(world: World, x0: int, y0: int, plane_z: int, ground: int) -> void:
	for cx in range(x0 - 1, x0 + 3):
		var surface: int = world.data.gen.height_at(cx, plane_z)
		for y in range(surface + 1, y0):
			world.data.set_block(cx, y, plane_z, BlockTable.DARK_BRICK)
	for y in range(y0 - 1, y0 + 4):
		for cx in range(x0 - 1, x0 + 3):
			var edge := cx == x0 - 1 or cx == x0 + 2 or y == y0 - 1 or y == y0 + 3
			if not edge:
				world.data.set_block(cx, y, plane_z, BlockTable.AIR)
				continue
			var corner := (cx == x0 - 1 or cx == x0 + 2) and (y == y0 - 1 or y == y0 + 3)
			world.data.set_block(cx, y, plane_z,
				BlockTable.DARK_METAL if corner else BlockTable.DARK_BRICK)
	# Landing column in front of the frame and clear space for the camera/player.
	var landing_z := plane_z + 1
	var landing_surface: int = world.data.gen.height_at(x0, landing_z)
	for y in range(landing_surface + 1, y0):
		world.data.set_block(x0, y, landing_z, BlockTable.DARK_BRICK)
	for y in range(y0, y0 + 4):
		world.data.set_block(x0, y, landing_z, BlockTable.AIR)
	# Keep the ground under the landing solid.
	if ground >= 0:
		world.data.set_block(x0, y0 - 1, landing_z, BlockTable.DARK_BRICK)


## The highest terrain column in a world-space rectangle.
func _max_height(world: World, x0: int, x1: int, z0: int, z1: int) -> int:
	var high: int = Chunk.MIN_Y
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var height: int = world.data.gen.height_at(x, z)
			if height > high:
				high = height
	return high


## The village nearest a cell: its placements and path lane.
func _find_village(gen: WorldGen, around: Vector2i) -> Dictionary:
	for radius in range(1, 8):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius:
					continue
				var cell := around + Vector2i(dx, dz)
				var placements := gen.placements_in_cell(cell)
				var lane := gen.path_cells_in_cell(cell)
				if placements.size() >= 2 and lane.size() >= 8:
					return {"cell": cell, "placements": placements, "lane": lane}
	return {}


func _first_house(placements: Array[Dictionary]) -> Dictionary:
	for placement in placements:
		var structure: Structure = placement["structure"]
		if structure.id == StructureTable.HOUSE_SMALL or structure.id == StructureTable.HOUSE_LONG:
			return placement
	return {}


func _first_of(placements: Array[Dictionary], template_id: String) -> Dictionary:
	for placement in placements:
		var structure: Structure = placement["structure"]
		if structure.id == template_id:
			return placement
	return {}


## The centre of the unlit frame a portal ruin carries, found by asking Portal on the ruin's air
## cells, or Vector3.ZERO when none is found.
func _frame_centre(world: World, placement: Dictionary) -> Vector3:
	var structure: Structure = placement["structure"]
	var x0: int = placement["x0"]
	var z0: int = placement["z0"]
	var floor_y: int = placement["floor_y"]
	for lz in structure.size.z:
		for lx in structure.size.x:
			for ly in structure.size.y:
				if structure.block_at(Vector3i(lx, ly, lz)) != BlockTable.AIR:
					continue
				var frame := Portal.find_frame(world.data, Vector3i(x0 + lx, floor_y + ly, z0 + lz))
				if frame.is_empty():
					continue
				var origin: Vector3i = frame["origin"]
				var width: int = frame["width"]
				var height: int = frame["height"]
				if int(frame["axis"]) == 0:
					return Vector3(float(origin.x) + float(width - 1) * 0.5,
						float(origin.y) + float(height - 1) * 0.5, float(frame["plane"]) + 0.5)
				return Vector3(float(frame["plane"]) + 0.5,
					float(origin.y) + float(height - 1) * 0.5,
					float(origin.z) + float(width - 1) * 0.5)
	return Vector3.ZERO


## The nearest ruin placement of a template kind around a cell.
func _find_ruin(gen: RuinGen, around: Vector2i, template_id: String) -> Dictionary:
	for radius in range(1, 14):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius:
					continue
				var cell := around + Vector2i(dx, dz)
				for placement in gen.placements_in_cell(cell):
					var structure: Structure = placement["structure"]
					if structure.id == template_id:
						return {"cell": cell, "placement": placement}
	return {}


## Rebuild every chunk view that covers a world-space rectangle.
func _rebuild_chunks(world: World, x0: int, x1: int, z0: int, z1: int) -> void:
	for cz in range(floori(float(z0) / 16.0), floori(float(z1) / 16.0) + 1):
		for cx in range(floori(float(x0) / 16.0), floori(float(x1) / 16.0) + 1):
			var view := world.view_at(Vector2i(cx, cz))
			if view != null:
				view.rebuild()


func _teleport(player: Player, world: World, position: Vector3, target: Vector3) -> void:
	_fly_to(player, position)
	_aim_at(player, target)
	world.update_around(player.global_position)
	world.flush()


func _fly_to(player: Player, position: Vector3) -> void:
	if not player.flying:
		player.toggle_fly()
	player.position = position
	player.velocity = Vector3.ZERO


func _aim_at(player: Player, target: Vector3) -> void:
	var eye := player.global_position + Vector3(0.0, EYE_HEIGHT, 0.0)
	var direction := (target - eye).normalized()
	player.yaw = atan2(-direction.x, -direction.z)
	player.pitch = asin(direction.y)
	player.look(Vector2.ZERO)


func _warmup() -> void:
	var started := Time.get_ticks_usec()
	var frames := 60
	for frame in frames:
		await process_frame
	var seconds := float(Time.get_ticks_usec() - started) / 1000000.0
	print("capture: warmup %d frames in %.2f s (%.1f fps)" % [frames, seconds, frames / seconds])


func _settle() -> void:
	for frame in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw


func _capture(filename: String) -> void:
	var image := root.get_texture().get_image()
	var path = ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var error := image.save_png(path)
	print("capture: %s %s error=%d" % [filename, image.get_size(), error])


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _wipe(dir: String) -> void:
	var absolute := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	var access := DirAccess.open(absolute)
	if access == null:
		return
	for name in access.get_directories():
		_wipe(dir + "/" + name)
	for name in access.get_files():
		DirAccess.remove_absolute(absolute + "/" + name)
	DirAccess.remove_absolute(absolute)

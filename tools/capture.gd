extends SceneTree

## Drives S8 and the S9 inventory slice (items, mode switch, pause screen) windowed and captures
## 1:1 PNGs into screenshots/ (gitignored).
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

	# S9 (D116): the world list now offers survival as a real mode, before creating the world.
	var world_list := main.get_node("WorldList") as WorldList
	world_list.name_field.text = "Village Walk"
	world_list.seed_field.text = "7"
	world_list.mode_option.select(1)
	await _settle()
	await _capture("s9-world-list.png")
	world_list.mode_option.select(0)
	# Create the world through the list, the same way a player would.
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

	# S9 (D116): creative at spawn, then survival with stacks, a real break and the inventory panel.
	await _settle()
	await _capture("s9-creative.png")
	main.toggle_mode()
	hud.inventory.add(BlockTable.GRASS, 11)
	hud.inventory.add(BlockTable.COBBLE, 6)
	hud.inventory.add(BlockTable.PLANKS, 34)
	hud.inventory.add(BlockTable.PATH, 20)
	hud.inventory.add(BlockTable.MACHINE, 3)
	hud.inventory.add(BlockTable.SAND, 40)
	player.pitch = -1.05
	player.look(Vector2.ZERO)
	await _settle()
	var survival_target := interaction.target()
	var broken_id := BlockTable.AIR
	var broken_cell := Vector3i.ZERO
	if not survival_target.is_empty():
		broken_cell = survival_target["block"]
		broken_id = world.get_block(broken_cell.x, broken_cell.y, broken_cell.z)
	if interaction.break_targeted():
		print("capture: survival broke %s (%s)" % [str(broken_cell), BlockTable.name_of(broken_id)])
	hud.inventory.select(1)
	await _settle()
	await _capture("s9-survival.png")
	if broken_id != BlockTable.AIR:
		var dropped_slot := -1
		for index in Inventory.SLOTS:
			if hud.inventory.item_at(index) == broken_id:
				dropped_slot = index
				break
		if dropped_slot >= 0:
			if dropped_slot < Inventory.HOTBAR_SLOTS:
				hud.inventory.select(dropped_slot)
			else:
				hud.inventory.move(dropped_slot, hud.inventory.selected)
			var before_count := hud.inventory.selected_count()
			var placed := interaction.place_selected()
			print("capture: survival placed %s back=%s count %d -> %d"
				% [BlockTable.name_of(broken_id), str(placed), before_count,
					hud.inventory.selected_count()])
	hud.inventory.select(0)
	hud.open_inventory()
	await _settle()
	await _capture("s9-inventory.png")
	hud.close_inventory()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	main._unhandled_input(esc)
	await _settle()
	await _capture("s9-pause.png")
	main.pause_menu.resume_button.pressed.emit()
	main.toggle_mode()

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

	# 2. A village: houses around the crossroads lanes, with its open well in the plaza.
	var gen := world.data.gen as WorldGen
	var village := _find_village(gen, Vector2i(0, 0))
	if not village.is_empty():
		var placements: Array[Dictionary] = village["placements"]
		var lane: Array[Vector2i] = village["lane"]
		var lane_info := _main_lane(lane)
		var along_x: bool = lane_info["along_x"]
		var lane_floor := _max_height(world, mini(lane_info["min_x"], lane_info["max_x"]),
			maxi(lane_info["min_x"], lane_info["max_x"]), mini(lane_info["min_z"], lane_info["max_z"]),
			maxi(lane_info["min_z"], lane_info["max_z"]))
		var house_a := _first_house(placements)
		var well := _first_of(placements, StructureTable.WELL)
		print("capture: village at %s lane %s along_x=%s placements=%d"
			% [str(village["cell"]), str(lane_info), str(along_x), placements.size()])
		var start_x := float(lane_info["min_x"])
		var end_x := float(lane_info["max_x"])
		var start_z := float(lane_info["min_z"])
		var end_z := float(lane_info["max_z"])
		# Eye-level shot looking down the main lane through the crossroads.
		if along_x:
			var lane_mid_z := float(lane_info["row"]) + 1.0
			_teleport(player, world, Vector3(start_x - 9.0, float(lane_floor) + 2.0, lane_mid_z),
				Vector3(end_x + 2.0, float(lane_floor) + 1.5, lane_mid_z))
		else:
			var lane_mid_x := float(lane_info["col"]) + 1.0
			_teleport(player, world, Vector3(lane_mid_x, float(lane_floor) + 2.0, start_z - 9.0),
				Vector3(lane_mid_x, float(lane_floor) + 1.5, end_z + 2.0))
		await _settle()
		await _capture("s8-village-lane.png")

		# Elevated overview of the whole crossroads village: lanes, plaza, well and houses.
		var mid_x := (start_x + end_x) * 0.5
		var mid_z := (start_z + end_z) * 0.5
		if along_x:
			_teleport(player, world, Vector3(mid_x, float(lane_floor) + 24.0, mid_z - 19.0),
				Vector3(mid_x, float(lane_floor) + 1.0, mid_z))
		else:
			_teleport(player, world, Vector3(mid_x - 19.0, float(lane_floor) + 24.0, mid_z),
				Vector3(mid_x, float(lane_floor) + 1.0, mid_z))
		await _settle()
		await _capture("s8-village-overview.png")

		# A house front from across the lane: gable roof, eaves, windows, doorway, chimney.
		if not house_a.is_empty():
			var house: Structure = house_a["structure"]
			var hx0: int = house_a["x0"]
			var hz0: int = house_a["z0"]
			var hy: int = house_a["floor_y"]
			var cx := float(hx0) + float(house.size.x) * 0.5
			var cz := float(hz0) + float(house.size.z) * 0.5
			if along_x:
				var lane_z := float(lane_info["row"]) + 1.0
				var cam_x := cx - 5.0 if cx > mid_x else cx + 5.0
				_teleport(player, world, Vector3(cam_x, float(hy) + 8.5, lane_z),
					Vector3(cx, float(hy) + 2.5, cz))
			else:
				var lane_x := float(lane_info["col"]) + 1.0
				var cam_z := cz - 5.0 if cz > mid_z else cz + 5.0
				_teleport(player, world, Vector3(lane_x, float(hy) + 8.5, cam_z),
					Vector3(cx, float(hy) + 2.5, cz))
			await _settle()
			await _capture("s8-house.png")

		# The open well in its little path plaza.
		if not well.is_empty():
			var well_structure: Structure = well["structure"]
			var wx := float(well["x0"]) + float(well_structure.size.x) * 0.5
			var wz := float(well["z0"]) + float(well_structure.size.z) * 0.5
			var wy: int = well["floor_y"]
			_teleport(player, world, Vector3(wx + 3.5, float(wy) + 3.5, wz - 3.5),
				Vector3(wx, float(wy) + 1.0, wz))
			await _settle()
			await _capture("s8-well.png")

	# 2b. Below the water line: the teal fog and tint, and looking up at the surface.
	var deep := _deep_water(world)
	if not deep.is_empty():
		var dx: int = deep["x"]
		var dz: int = deep["z"]
		var sea := WorldGen.SEA_LEVEL
		_fly_to(player, Vector3(float(dx) + 0.5, float(sea) - 1.5, float(dz) + 0.5))
		_aim_at(player, Vector3(float(dx) + 6.5, float(sea) - 2.0, float(dz) + 0.5))
		world.update_around(player.global_position)
		world.flush()
		await _settle()
		await _capture("s8-underwater.png")
		_fly_to(player, Vector3(0.5, float(gen.height_at(0, 0) + 1) + 0.5, 0.5))

	# 3. A portal back near spawn, step through, and see the converted ruins of The Dark.
	var portal_ground := _max_height(world, -1, 2, -4, -1)
	var portal_y0 := portal_ground + 1
	_build_unlit_frame(world, 0, portal_y0, -4, portal_ground)
	_rebuild_chunks(world, -4, 5, -8, 1)
	hud.inventory.assign(BlockTable.DARK_BRICK, 7)
	hud.inventory.select(7)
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


## The long main lane of a village: its bounding range, direction and the z row (x lane) or x
## column (z lane) that carries the most path cells.
func _main_lane(lane: Array[Vector2i]) -> Dictionary:
	var min_x: int = lane[0].x
	var max_x: int = lane[0].x
	var min_z: int = lane[0].y
	var max_z: int = lane[0].y
	var rows := {}
	var cols := {}
	for point in lane:
		min_x = mini(min_x, point.x)
		max_x = maxi(max_x, point.x)
		min_z = mini(min_z, point.y)
		max_z = maxi(max_z, point.y)
		rows[point.y] = int(rows.get(point.y, 0)) + 1
		cols[point.x] = int(cols.get(point.x, 0)) + 1
	var along_x := max_x - min_x > max_z - min_z
	var best_row := min_z
	var best_count := -1
	for key in rows:
		if int(rows[key]) > best_count:
			best_count = int(rows[key])
			best_row = int(key)
	var best_col := min_x
	best_count = -1
	for key in cols:
		if int(cols[key]) > best_count:
			best_count = int(cols[key])
			best_col = int(key)
	return {"min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z,
		"along_x": along_x, "row": best_row, "col": best_col}


## The deepest lake column near the origin for the underwater shots.
func _deep_water(world: World) -> Dictionary:
	var best := {}
	var sea := WorldGen.SEA_LEVEL
	for z in range(-100, 101, 2):
		for x in range(-100, 101, 2):
			var ground: int = world.data.gen.height_at(x, z)
			if ground > sea - 4:
				continue
			if not BlockTable.is_water(world.data.gen.block_at(x, sea, z)):
				continue
			if best.is_empty() or ground < int(best["ground"]):
				best = {"x": x, "z": z, "ground": ground}
	return best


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

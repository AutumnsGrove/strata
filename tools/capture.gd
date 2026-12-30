extends SceneTree

## Drives S7 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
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
	world_list.name_field.text = "Ruin Walk"
	world_list.seed_field.text = "2"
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

	# 1. The four new tiles on a board in daylight: dark brick, dark metal, portal, machine.
	var board_base := _max_height(world, -4, 1, 2, 8) + 1
	var tiles := [BlockTable.DARK_BRICK, BlockTable.DARK_METAL, BlockTable.PORTAL,
		BlockTable.MACHINE]
	for index in tiles.size():
		world.data.set_block(-3 + index, board_base, 4, int(tiles[index]))
	_rebuild_chunks(world, -5, 2, 1, 7)
	_teleport(player, world, Vector3(-1.5, float(board_base) + 0.5, 8.5),
		Vector3(-1.5, float(board_base) + 0.5, 4.0))
	await _settle()
	await _capture("s7-tiles.png")

	# 2. A 4x5 portal frame built by hand near spawn, dark brick with dark metal corners.
	var portal_ground := _max_height(world, -1, 2, -4, -1)
	var portal_y0 := portal_ground + 1
	_build_unlit_frame(world, 0, portal_y0, -4, portal_ground)
	_rebuild_chunks(world, -4, 5, -8, 1)
	hud.hotbar.assign(BlockTable.DARK_BRICK, 7)
	hud.hotbar.select(7)
	var portal_view_y := maxf(float(portal_y0) + 0.6,
		float(_max_height(world, -1, 2, -3, 3)) + 1.2)
	var portal_view := Vector3(0.5, portal_view_y, 2.5)
	var portal_target := Vector3(0.5, float(portal_y0) + 1.5, -3.5)
	_teleport(player, world, portal_view, portal_target)
	await _settle()
	await _capture("s7-portal-unlit.png")

	# 3. Ignite it the way a player does: step up to the frame and right-click inside holding
	#    dark brick, then step back for the lit shot.
	_fly_to(player, Vector3(0.5, float(portal_y0), -2.5))
	_aim_at(player, Vector3(0.5, float(portal_y0) + 0.05, -3.6))
	await process_frame
	var lit := interaction.place_selected()
	print("capture: ignite through interaction = %s" % str(lit))
	_fly_to(player, portal_view)
	_aim_at(player, portal_target)
	await _settle()
	await _capture("s7-portal-lit.png")

	# 4. Step into the portal: arrive at the same x/z in the dark dimension.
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
	await _capture("s7-dark-arrival.png")

	# 5. A ruin of the dark plain: broken brick and metal walls with a portal frame and a machine.
	var ruin_choice: Dictionary = _find_ruin(world.data.gen as RuinGen, Vector2i(0, -1))
	var ruin: Dictionary = ruin_choice["ruin"]
	var cell: Vector2i = ruin_choice["cell"]
	var x0: int = ruin["x0"]
	var z0: int = ruin["z0"]
	var width: int = ruin["width"]
	var depth: int = ruin["depth"]
	var floor_y: int = ruin["floor_y"]
	var height: int = ruin["height"]
	print("capture: ruin at cell %s origin (%d, %d) %dx%d h%d portal=%s"
		% [str(cell), x0, z0, width, depth, height, str(ruin["portal"])])
	var centre_x := float(x0) + float(width) * 0.5
	var centre_z := float(z0) + float(depth) * 0.5
	_teleport(player, world, Vector3(centre_x, float(floor_y) + 4.5, centre_z + float(depth) * 0.5 + 4.5),
		Vector3(centre_x, float(floor_y) + 2.0, centre_z))
	await _settle()
	await _capture("s7-dark-ruins.png")

	# 6. Inside the ruin: its unlit portal frame and the machine block.
	var frame_target := Vector3(centre_x, float(floor_y) + 3.0, float(z0 + depth / 2) + 0.5)
	var machine: Dictionary = (world.data.gen as RuinGen)._machine_at(ruin, cell)
	var target := frame_target
	if not machine.is_empty():
		var machine_centre := Vector3(float(machine["x"]) + 0.5, float(floor_y) + 1.5,
			float(machine["z"]) + 0.5)
		target = (frame_target + machine_centre) * 0.5
	_teleport(player, world, Vector3(float(x0) + 1.5, float(floor_y) + 1.0,
		float(z0 + 1) + 0.5), target)
	await _settle()
	await _capture("s7-dark-room.png")

	if not machine.is_empty():
		var machine_centre2 := Vector3(float(machine["x"]) + 0.5, float(floor_y) + 1.0,
			float(machine["z"]) + 0.5)
		_teleport(player, world, Vector3(float(x0) + float(width) - 1.5, float(floor_y) + 1.0,
			float(z0) + 1.5), machine_centre2)
		await _settle()
		await _capture("s7-dark-machine.png")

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


## Find a ruin near a cell that has both a portal frame and a machine, preferring a large one.
func _find_ruin(gen: RuinGen, around: Vector2i) -> Dictionary:
	for radius in range(4, 12):
		var best := {}
		var best_score := -1
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius and radius > 4:
					continue
				var cell := around + Vector2i(dx, dz)
				var ruin := gen.ruin_in_cell(cell)
				if ruin.is_empty() or not bool(ruin["portal"]):
					continue
				var machine: Dictionary = gen._machine_at(ruin, cell)
				var score := int(ruin["width"]) * int(ruin["depth"])
				if not machine.is_empty():
					score += 1000
				score -= absi(dx) * 10 + absi(dz) * 10
				if score > best_score:
					best_score = score
					best = {"cell": cell, "ruin": ruin}
		if not best.is_empty():
			return best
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

extends SceneTree

## Drives S6 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
##
## Run: godot --path . --script res://tools/capture.gd
## Bounded: it quits after the last capture, and never leaves a window open. It uses its own
## throwaway worlds folder and settings file so the real user:// data is never touched.

const OUT_DIR := "res://screenshots"
const WINDOW_SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 6
const EYE_HEIGHT := 1.6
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
	world_list.name_field.text = "Water Works"
	world_list.seed_field.text = "2"
	world_list.create_button.pressed.emit()
	await _settle()
	await _settle()
	await _warmup()
	var player := main.get_node("Player") as Player
	var world := main.get_node("World") as World
	var hud := main.get_node("Hud") as Hud
	var gen := world.data.gen

	# 1. A waterfall built in the sky: a cobble gutter pours into a walled basin below.
	_build_gutter(world, 0, 104, 0)
	_build_basin(world, 2, 96, -7, 14, 14)
	_rebuild_chunks(world, -4, 20, -12, 12)
	world.set_block(0, 105, 0, BlockTable.WATER)
	_flow(world)
	hud.hotbar.select(7)
	_teleport(player, world, Vector3(14.5, 103.5, 10.5), Vector3(4.0, 100.0, 0.0))
	_aim_at(player, Vector3(4.0, 100.0, 0.0))
	await _settle()
	await _capture("s6-waterfall.png")

	# 2. A channel in the sky that shows the seven flowing levels side by side.
	_build_channel(world, -18, 104, -12, 12)
	_rebuild_chunks(world, -24, -4, -18, -6)
	world.set_block(-18, 105, -12, BlockTable.WATER)
	_flow(world)
	_teleport(player, world, Vector3(-12.0, 110.0, -8.0), Vector3(-12.0, 105.5, -12.0))
	_aim_at(player, Vector3(-12.0, 105.5, -12.0))
	await _settle()
	await _capture("s6-levels.png")

	# 3. First person inside the basin at the foot of the waterfall, water in hand.
	hud.hotbar.select(7)
	_teleport(player, world, Vector3(10.5, 98.6, 5.5), Vector3(4.0, 100.5, 0.0))
	_aim_at(player, Vector3(4.0, 100.5, 0.0))
	await _settle()
	await _capture("s6-flow.png")

	main.queue_free()
	await process_frame
	_wipe(CAPTURE_WORLDS)
	_remove(CAPTURE_SETTINGS)
	quit(0)


## A 1-wide cobble gutter along x (x0..x0+3) at y with side and back walls, open at the far end.
func _build_gutter(world: World, x0: int, y: int, z0: int) -> void:
	for dx in range(0, 4):
		world.data.set_block(x0 + dx, y, z0, BlockTable.COBBLE)
		world.data.set_block(x0 + dx, y + 1, z0 - 1, BlockTable.COBBLE)
		world.data.set_block(x0 + dx, y + 1, z0 + 1, BlockTable.COBBLE)
	world.data.set_block(x0 - 1, y + 1, z0, BlockTable.COBBLE)


## A walled cobble basin: floor at y from (x0, z0) for width × depth with a rim wall at y+1.
func _build_basin(world: World, x0: int, y: int, z0: int, width: int, depth: int) -> void:
	for dz in range(-1, depth + 1):
		for dx in range(-1, width + 1):
			var rim := dx == -1 or dx == width or dz == -1 or dz == depth
			world.data.set_block(x0 + dx, y, z0 + dz, BlockTable.COBBLE)
			if rim:
				world.data.set_block(x0 + dx, y + 1, z0 + dz, BlockTable.COBBLE)


## A 1-wide cobble channel along x (x0..x0+length-1) at y with side walls and both end walls.
func _build_channel(world: World, x0: int, y: int, z: int, length: int) -> void:
	for dx in range(0, length):
		world.data.set_block(x0 + dx, y, z, BlockTable.COBBLE)
		world.data.set_block(x0 + dx, y + 1, z - 1, BlockTable.COBBLE)
		world.data.set_block(x0 + dx, y + 1, z + 1, BlockTable.COBBLE)
	world.data.set_block(x0 - 1, y + 1, z, BlockTable.COBBLE)
	world.data.set_block(x0 + length, y + 1, z, BlockTable.COBBLE)


## Rebuild every chunk view that covers a world-space rectangle.
func _rebuild_chunks(world: World, x0: int, x1: int, z0: int, z1: int) -> void:
	for cz in range(floori(float(z0) / 16.0), floori(float(z1) / 16.0) + 1):
		for cx in range(floori(float(x0) / 16.0), floori(float(x1) / 16.0) + 1):
			var view := world.view_at(Vector2i(cx, cz))
			if view != null:
				view.rebuild()


func _flow(world: World) -> void:
	var guard := 0
	while world.water.pending_count() > 0 and guard < 200:
		world.tick_water()
		guard += 1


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

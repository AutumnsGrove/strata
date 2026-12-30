extends SceneTree

## Drives S3 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
##
## Run: godot --path . --script res://tools/capture.gd
## Bounded: it quits after the last capture, and never leaves a window open.

const OUT_DIR := "res://screenshots"
const WINDOW_SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 6
const EYE_HEIGHT := 1.6
const NIGHT_TIME := 810.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var main := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(main)
	root.size = WINDOW_SIZE
	var player := main.get_node("Player") as Player
	var day_night := main.get_node("DayNight") as DayNight
	var world := main.get_node("World") as World
	var hud := main.get_node("Hud") as Hud
	await _settle()
	await _warmup()

	# Spawn: first person on the grass at the origin, facing the lake to the south-west.
	player.pitch = -0.12
	player.look(Vector2.ZERO)
	world.flush()
	await _settle()
	await _capture("s3-spawn.png")

	# Vista: flying above the terrain looking out over hills, lakes and trees.
	_teleport(player, world, Vector3(-10.0, 96.0, -10.0), Vector3(48.0, 60.0, 48.0))
	await _settle()
	await _capture("s3-vista.png")

	# Lake: the nearest lake shore, looking across the water.
	var shore := _find_lake_shore(world.data.gen)
	if shore.x != 9999:
		var lake_height := world.data.gen.height_at(shore.x, shore.y)
		_teleport(player, world, Vector3(shore.x + 0.5, float(lake_height + 3), shore.y + 0.5),
			Vector3(shore.x + 6.0, float(WorldGen.SEA_LEVEL), shore.y + 6.0))
		await _settle()
		await _capture("s3-lake.png")

	# Tree: a tree near spawn, seen from the ground.
	var tree := _find_tree(world.data.gen)
	if not tree.is_empty():
		var tx: int = tree["x"]
		var tz: int = tree["z"]
		var base: int = tree["base"]
		var top: int = tree["top"]
		_teleport(player, world, Vector3(tx + 4.5, float(base + 1), tz + 4.5),
			Vector3(tx + 0.5, float((base + top) * 0.5 + 0.5), tz + 0.5))
		await _settle()
		await _capture("s3-tree.png")

	# Edit: break a few blocks and place a small cobble and wood stack beside spawn.
	var spawn_height := world.data.gen.height_at(0, 0)
	_teleport(player, world, Vector3(0.5, float(spawn_height + 1), 0.5), Vector3(5.0, 69.0, 5.0))
	var ground := world.data.gen.height_at(4, 4)
	world.set_block(4, ground, 4, BlockTable.AIR)
	world.set_block(5, ground, 4, BlockTable.COBBLE)
	world.set_block(5, ground + 1, 4, BlockTable.COBBLE)
	world.set_block(6, ground, 4, BlockTable.WOOD)
	world.set_block(6, ground + 1, 4, BlockTable.WOOD)
	world.set_block(6, ground + 2, 4, BlockTable.WOOD)
	world.set_block(7, ground, 4, BlockTable.SAND)
	hud.hotbar.select(3)
	world.flush()
	await _settle()
	await _capture("s3-edit.png")

	# Palette: E open, searching for stone.
	hud.open_palette()
	hud.search_field.text = "sto"
	hud._refresh_palette()
	await _settle()
	await _capture("s3-palette.png")
	hud.close_palette()
	await _settle()

	# Held item: first person with cobble in hand, the mini block in the lower-right corner.
	_fly_to(player, Vector3(0.5, float(spawn_height + 1), 0.5))
	_aim_at(player, Vector3(-14.0, 66.0, 14.0))
	hud.hotbar.select(3)
	world.update_around(player.global_position)
	world.flush()
	await _settle()
	await _capture("s3-held.png")

	# Night over the same spawn view.
	_teleport(player, world, Vector3(0.5, float(spawn_height + 2), 0.5), Vector3(14.0, 66.0, 14.0))
	day_night.time = NIGHT_TIME
	day_night.apply()
	await _settle()
	await _capture("s3-night.png")

	main.queue_free()
	await process_frame
	quit(0)


func _find_lake_shore(gen: WorldGen) -> Vector2i:
	for radius in range(8, 48):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius:
					continue
				var x := dx
				var z := dz
				if gen.height_at(x, z) < WorldGen.SEA_LEVEL:
					continue
				if gen.height_at(x, z) > WorldGen.SEA_LEVEL + 2:
					continue
				for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if gen.height_at(x + step.x, z + step.y) < WorldGen.SEA_LEVEL - 1:
						return Vector2i(x, z)
	return Vector2i(9999, 9999)


func _find_tree(gen: WorldGen) -> Dictionary:
	for cz in range(-2, 3):
		for cx in range(-2, 3):
			var tree := gen.tree_in_cell(Vector2i(cx, cz))
			if not tree.is_empty():
				return tree
	return {}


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
	# The first frames include the chunk build and shader compilation, so measure fps after them.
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
	var path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var error := image.save_png(path)
	print("capture: %s %s error=%d" % [filename, image.get_size(), error])

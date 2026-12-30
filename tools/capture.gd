extends SceneTree

## Drives S2 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
##
## Run: godot --path . --script res://tools/capture.gd
## Bounded: it quits after the last capture, and never leaves a window open.

const OUT_DIR := "res://screenshots"
const WINDOW_SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 6
const EYE_HEIGHT := 1.6
const NIGHT_TIME := 810.0
const NEW_TILES := ["stone", "cobble", "sand", "wood_side", "leaves", "water"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var main := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(main)
	root.size = WINDOW_SIZE
	var player := main.get_node("Player") as Player
	var day_night := main.get_node("DayNight") as DayNight
	await _settle()
	await _warmup()

	# First person at spawn, looking across the hill.
	player.look(Vector2.ZERO)
	_aim_at(player, Vector3(6.5, 67.0, 8.5))
	await _settle()
	await _capture("s2-spawn.png")

	# Third person behind the player standing on the grass.
	player.toggle_view()
	player.yaw = 0.6
	player.pitch = -0.25
	player.look(Vector2.ZERO)
	await _settle()
	await _capture("s2-third-person.png")

	# From outside the column, looking at its layered side wall.
	player.toggle_view()
	_fly_to(player, Vector3(-14.0, 78.0, -12.0))
	_aim_at(player, Vector3(4.0, 62.0, 4.0))
	await _settle()
	await _capture("s2-edge.png")

	# A capture-only board of the six new tiles floating in the sky.
	var board := _tile_board()
	main.add_child(board)
	_fly_to(player, Vector3(6.0, 72.5, 1.0))
	_aim_at(player, Vector3(6.0, 72.0, 8.0))
	await _settle()
	await _capture("s2-tiles.png")
	board.queue_free()
	await process_frame

	# The hill at midnight under moon and night ambient.
	_fly_to(player, Vector3(0.5, 68.0, 0.5))
	_aim_at(player, Vector3(6.5, 67.0, 8.5))
	day_night.time = NIGHT_TIME
	day_night.apply()
	await _settle()
	await _capture("s2-night.png")

	main.queue_free()
	await process_frame
	quit(0)


func _tile_board() -> Node3D:
	var board := Node3D.new()
	board.name = "TileBoard"
	var index := 0
	for tile: String in NEW_TILES:
		var material := StandardMaterial3D.new()
		material.albedo_texture = load(BlockTable.tile_path(tile)) as Texture2D
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 1.0
		var block := MeshInstance3D.new()
		block.name = tile
		block.mesh = BlockMesh.build(material, material, material)
		block.position = Vector3(float(index) * 2.0, 72.0, 8.0)
		board.add_child(block)
		index += 1
	return board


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
	print("capture: %s %s error=%d fps=%.0f" % [filename, image.get_size(), error,
		Engine.get_frames_per_second()])

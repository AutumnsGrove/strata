extends SceneTree

## Drives S1 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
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
	await _settle()

	# First person, flying beside the block, looking down at its textures.
	_fly_to(player, Vector3(-2.0, 1.3, -2.6))
	_aim_at(player, Vector3.ZERO)
	await _settle()
	await _capture("s1-first-person.png")

	# Third person, standing on the block at spawn.
	player.toggle_fly()
	player.position = Vector3(0.0, 0.52, 0.0)
	player.velocity = Vector3.ZERO
	player.yaw = -2.085
	player.pitch = -0.2
	player.look(Vector2.ZERO)
	player.toggle_view()
	await _settle()
	await _capture("s1-third-person.png")

	# Low first-person view with the sun over the block.
	player.toggle_view()
	_fly_to(player, Vector3(-1.8, -1.6, -2.2))
	_aim_at(player, Vector3(0.0, 0.8, 0.0))
	await _settle()
	await _capture("s1-sun.png")

	# Night, moonlit north face, dark blue sky.
	_fly_to(player, Vector3(-2.0, 1.3, -2.6))
	_aim_at(player, Vector3.ZERO)
	day_night.time = NIGHT_TIME
	day_night.apply()
	await _settle()
	await _capture("s1-night.png")

	main.queue_free()
	await process_frame
	quit(0)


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


func _settle() -> void:
	for frame in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw


func _capture(filename: String) -> void:
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var error := image.save_png(path)
	print("capture: %s %s error=%d" % [filename, image.get_size(), error])

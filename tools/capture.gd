extends SceneTree

## Drives S4 windowed and captures 1:1 PNGs into screenshots/ (gitignored).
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

	# The world list at launch: empty list, new world form filled in with seed 2.
	var world_list := main.get_node("WorldList") as WorldList
	world_list.name_field.text = "Strata Demo"
	world_list.seed_field.text = "2"
	await _settle()
	await _capture("s4-new-world.png")

	# Create it: the world starts at spawn facing the lake.
	world_list.create_button.pressed.emit()
	await _settle()
	await _settle()
	await _warmup()
	var player := main.get_node("Player") as Player
	var world := main.get_node("World") as World
	var hud := main.get_node("Hud") as Hud
	player.pitch = -0.12
	player.look(Vector2.ZERO)
	world.update_around(player.global_position)
	world.flush()
	await _settle()
	await _capture("s4-spawn.png")

	# Edit the world: a cobble-and-wood stack and a hole broken into the hillside.
	var spawn_height := world.data.gen.height_at(0, 0)
	var ground := world.data.gen.height_at(4, 4)
	world.set_block(4, ground, 4, BlockTable.AIR)
	world.set_block(5, ground, 4, BlockTable.COBBLE)
	world.set_block(5, ground + 1, 4, BlockTable.COBBLE)
	world.set_block(6, ground, 4, BlockTable.WOOD)
	world.set_block(6, ground + 1, 4, BlockTable.WOOD)
	world.set_block(7, ground, 4, BlockTable.SAND)
	hud.hotbar.select(3)
	_fly_to(player, Vector3(0.5, float(spawn_height + 1), 0.5))
	_aim_at(player, Vector3(5.5, float(ground), 4.5))
	world.update_around(player.global_position)
	world.flush()
	await _settle()
	await _capture("s4-edits.png")

	# Save, then back to the world list and create a second world so the list has two rows.
	main.save_world()
	main.show_world_list()
	await _settle()
	var list_again := main.get_node("WorldList") as WorldList
	list_again.name_field.text = "Quarry"
	list_again.seed_field.text = "7"
	list_again.create_button.pressed.emit()
	await _settle()
	await _settle()
	main.show_world_list()
	await _settle()
	await _settle()
	var list_shot := main.get_node("WorldList") as WorldList
	await _capture("s4-world-list.png")

	# Load the edited world back from the list: the edits are still there.
	for index in list_shot.load_buttons.size():
		if list_shot.row_labels[index].text.find("Strata Demo") >= 0:
			list_shot.load_buttons[index].pressed.emit()
			break
	await _settle()
	await _settle()
	player = main.get_node("Player") as Player
	var reloaded := main.get_node("World") as World
	print("capture: reloaded %d edits" % reloaded.data.edited_count())
	_fly_to(player, Vector3(0.5, float(spawn_height + 1), 0.5))
	_aim_at(player, Vector3(5.5, float(ground), 4.5))
	reloaded.update_around(player.global_position)
	reloaded.flush()
	await _settle()
	await _capture("s4-reloaded.png")

	main.queue_free()
	await process_frame
	_wipe(CAPTURE_WORLDS)
	_remove(CAPTURE_SETTINGS)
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
	var path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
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

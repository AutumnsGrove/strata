extends SceneTree

## S8/D112: being underwater has a feel. The player swims in the real world through its wired water
## probe, and when the camera dips below the water surface the environment fogs blue-green, the
## ambient light cools and the screen tints; surfacing restores the dimension's own atmosphere.
##
## Run: godot --headless --path . --script res://tests/underwater_test.gd

const SCENE := "res://scenes/main.tscn"
const TEMP_SETTINGS := "user://underwater_test_settings.tmp"
const TEMP_WORLDS := "user://underwater_test_worlds.tmp"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_remove(TEMP_SETTINGS)
	_wipe(TEMP_WORLDS)
	var main := load(SCENE).instantiate() as Node3D
	main.set("settings_path", TEMP_SETTINGS)
	main.set("world_store_path", TEMP_WORLDS)
	root.add_child(main)
	await process_frame
	await process_frame

	var world_list := main.get_node("WorldList") as WorldList
	world_list.name_field.text = "Lake Test"
	world_list.seed_field.text = "2"
	world_list.create_button.pressed.emit()
	await process_frame
	await process_frame
	await physics_frame

	var world := main.get_node_or_null("World") as World
	var player := main.get_node_or_null("Player") as Player
	var env_node := main.get_node_or_null("Environment") as WorldEnvironment
	var tint := main.get_node_or_null("Underwater/Tint") as ColorRect
	_check("the scene has a world, a player, an environment and an underwater tint",
		world != null and player != null and env_node != null and tint != null)
	if world == null or player == null or env_node == null or tint == null:
		_finish()
		return
	var environment := env_node.environment
	var overworld := DimensionTable.record(DimensionTable.OVERWORLD)
	_check("the player's water probe is wired to the world", player.water_probe.is_valid())
	_check("not underwater at spawn", not main.underwater and not tint.visible)
	_check("the overworld starts with no fog", not environment.fog_enabled)

	# Find a deep lake column: at least 3 water blocks above its bed.
	var wet := Vector3i.ZERO
	var found := false
	var sea := WorldGen.SEA_LEVEL
	for z in range(-100, 101):
		for x in range(-100, 101):
			if found or world.data.gen.height_at(x, z) > sea - 3:
				continue
			if BlockTable.is_water(world.get_block(x, sea, z)):
				wet = Vector3i(x, sea, z)
				found = true
	_check("a deep lake column was found", found, str(wet))
	if not found:
		_finish()
		return
	# Put the player's feet well under the water surface so the camera sits in a water block.
	player.position = Vector3(float(wet.x) + 0.5, float(wet.y) - 1.9, float(wet.z) + 0.5)
	player.velocity = Vector3.ZERO
	player.force_update_transform()
	player.look(Vector2.ZERO)
	await physics_frame
	_check("the player swims in the real lake", player.swimming,
		"at %s swimming %s" % [player.position, str(player.swimming)])
	main._update_underwater()
	_check("dipping the camera underwater sets the underwater state", main.underwater)
	_check("underwater turns the fog on in a cool blue-green",
		environment.fog_enabled
		and environment.fog_light_color.is_equal_approx(main.UNDERWATER_FOG_COLOR)
		and is_equal_approx(environment.fog_density, main.UNDERWATER_FOG_DENSITY),
		"fog %s density %f" % [environment.fog_light_color, environment.fog_density])
	_check("underwater cools the ambient light",
		environment.ambient_light_color.is_equal_approx(main.UNDERWATER_AMBIENT))
	_check("underwater shows the screen tint", tint.visible)
	_check("underwater fog affects the sky fully", is_equal_approx(environment.fog_sky_affect, 1.0))

	# Surfacing restores the overworld's atmosphere and hides the tint.
	player.position = Vector3(0.5, float(world.data.gen.height_at(0, 0) + 1), 0.5)
	player.velocity = Vector3.ZERO
	player.force_update_transform()
	player.look(Vector2.ZERO)
	await physics_frame
	main._update_underwater()
	_check("surfacing leaves the underwater state", not main.underwater)
	_check("surfacing turns the overworld fog back off", not environment.fog_enabled)
	_check("surfacing restores the overworld ambient colour",
		environment.ambient_light_color.is_equal_approx(overworld["ambient_color"]))
	_check("surfacing hides the screen tint", not tint.visible)
	_check("surfacing restores the dimension's fog sky affect",
		is_equal_approx(environment.fog_sky_affect, float(overworld["fog_sky_affect"])),
		"got %f" % environment.fog_sky_affect)

	main.queue_free()
	await process_frame
	_remove(TEMP_SETTINGS)
	_wipe(TEMP_WORLDS)
	_finish()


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


func _finish() -> void:
	print("underwater_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

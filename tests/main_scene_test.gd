extends SceneTree

## S3: the main scene streams the seeded world in a lit sky with a moving sun, a wired day/night
## driver, and a first-person player standing on the surface at the origin (D47, D70, D71).
##
## Run: godot --headless --path . --script res://tests/main_scene_test.gd

const SCENE := "res://scenes/main.tscn"
const TEMP_SETTINGS := "user://main_scene_test_settings.tmp"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	_check("the main scene loads", packed != null)
	if packed == null:
		_finish()
		return
	_remove(TEMP_SETTINGS)
	var main := packed.instantiate() as Node3D
	main.set("settings_path", TEMP_SETTINGS)
	root.add_child(main)
	await process_frame
	await physics_frame
	await physics_frame

	var world := main.get_node_or_null("Environment") as WorldEnvironment
	_check("the scene has a WorldEnvironment", world != null)
	if world != null and world.environment != null:
		_check("the sky is the background", world.environment.background_mode == Environment.BG_SKY)
		_check("the environment has a sky", world.environment.sky != null)

	var sun := main.get_node_or_null("Sun") as DirectionalLight3D
	var moon := main.get_node_or_null("Moon") as DirectionalLight3D
	_check("the scene has a sun and a moon", sun != null and moon != null)
	if sun != null:
		_check("the sun casts shadows", sun.shadow_enabled)
		_check("the sun is up at the starting morning", sun.light_energy > 0.5,
			"energy %f" % sun.light_energy)
	if moon != null:
		_check("the moon is off at the starting morning", is_zero_approx(moon.light_energy))

	var driver := main.get_node_or_null("DayNight") as DayNight
	_check("the scene has a DayNight driver", driver != null)
	if driver != null:
		_check("the driver is wired to the sun", driver.sun == sun)
		_check("the driver is wired to the moon", driver.moon == moon)
		_check("the driver is wired to the environment", driver.world_environment == world)
		_check("the driver advances on its own in the game", driver.auto_advance)
		_check("the clock starts in the morning",
			driver.time >= driver.start_time - 0.01 and driver.time < driver.start_time + 5.0,
			"time %f" % driver.time)

	var stream_world := main.get_node_or_null("World") as World
	_check("the scene has a world", stream_world != null)
	if stream_world != null:
		_check("the world uses the default seed", stream_world.seed == 2, "seed %d" % stream_world.seed)
		_check("the world streamed the chunks around spawn", stream_world.views.size() >= 9,
			"got %d views" % stream_world.views.size())
		var spawn_view := stream_world.view_at(Vector2i.ZERO)
		_check("the spawn chunk is streamed in", spawn_view != null)
		if spawn_view != null:
			_check("the spawn chunk sits at the origin",
				spawn_view.position.is_equal_approx(Vector3.ZERO))
			_check("the spawn chunk renders its sections",
				not spawn_view.find_children("*", "MeshInstance3D", true, false).is_empty())
			var body := spawn_view.get_node_or_null("Body") as StaticBody3D
			_check("the spawn chunk has collision", body != null and body.collision_layer == 1)
			if body != null:
				_check("the spawn chunk collision covers its rendered sections",
					not body.find_children("*", "CollisionShape3D", true, false).is_empty())
		_check("the spawn column is dry land",
			not stream_world.data.gen.is_lake(0, 0)
			and stream_world.data.gen.surface_block(0, 0) == BlockTable.GRASS)

	var player := main.get_node_or_null("Player") as Player
	_check("the scene has a player", player != null)
	if player != null:
		_check("the player starts first person", not player.third_person)
		_check("the player starts on foot", not player.flying)
		var spawn_y := float(stream_world.data.gen.height_at(0, 0) + 1) if stream_world != null else 0.0
		_check("the player spawns on the surface at the origin",
			absf(player.position.x - 0.5) < 0.01 and absf(player.position.z - 0.5) < 0.01
			and absf(player.position.y - spawn_y) < 0.05,
			"at %s" % player.position)
		_check("the player is standing on the world", player.is_on_floor(),
			"y %f" % player.position.y)
		var camera := player.get_node_or_null("CameraPivot/SpringArm/Camera") as Camera3D
		_check("the player camera is current", camera != null and camera.current)

	# Saving the window geometry on close round-trips through the injected settings path.
	main.call("save_window_settings")
	var saved := WindowSettings.load_from(TEMP_SETTINGS)
	var window := main.get_window()
	_check("saving window settings writes the current size",
		saved["size"] == Vector2i(maxi(window.size.x, WindowSettings.MIN_SIZE.x),
			maxi(window.size.y, WindowSettings.MIN_SIZE.y)),
		"saved %s, window %s" % [saved["size"], window.size])
	_check("saving window settings records a position", saved["has_position"])
	_remove(TEMP_SETTINGS)

	main.queue_free()
	await process_frame
	_finish()


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _finish() -> void:
	print("main_scene_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

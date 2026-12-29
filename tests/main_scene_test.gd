extends SceneTree

## S1: the main scene puts one grass block in a lit sky with a moving sun, a wired day/night
## driver, a first-person player standing on the block, and the current camera.
##
## Run: godot --headless --path . --script res://tests/main_scene_test.gd

const SCENE := "res://scenes/main.tscn"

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
	var main := packed.instantiate() as Node3D
	root.add_child(main)
	await process_frame
	await physics_frame
	await physics_frame

	var world := main.get_node_or_null("World") as WorldEnvironment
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

	var block := main.get_node_or_null("GrassBlock") as MeshInstance3D
	_check("the scene has one grass block", block != null)
	if block != null:
		_check("the block sits at the origin", block.position.is_equal_approx(Vector3.ZERO))
		_check("the block has collision", block.get_node_or_null("Body") is StaticBody3D)

	var player := main.get_node_or_null("Player") as Player
	_check("the scene has a player", player != null)
	if player != null:
		_check("the player starts first person", not player.third_person)
		_check("the player starts on foot", not player.flying)
		_check("the player spawns on top of the block",
			absf(player.position.x) < 0.01 and absf(player.position.z) < 0.01
			and absf(player.position.y - 0.5) < 0.05,
			"at %s" % player.position)
		_check("the player is standing on the block", player.is_on_floor(),
			"y %f" % player.position.y)
		var camera := player.get_node_or_null("CameraPivot/SpringArm/Camera") as Camera3D
		_check("the player camera is current", camera != null and camera.current)

	main.queue_free()
	await process_frame
	_finish()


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

extends SceneTree

## S1: first person on foot by default, V toggles third person behind the body, F toggles
## creative fly, mouse look clamps pitch, and movement follows the yaw.
##
## Run: godot --headless --path . --script res://tests/player_test.gd

const SCENE := "res://scenes/player.tscn"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "jump",
			"descend", "toggle_fly", "toggle_view"]:
		_check("input action %s is mapped" % action, InputMap.has_action(action))

	var packed := load(SCENE) as PackedScene
	_check("the player scene loads", packed != null)
	if packed == null:
		_finish()
		return

	var player := packed.instantiate() as Player
	_check("the player is a CharacterBody3D", player != null)
	if player == null:
		_finish()
		return

	root.add_child(player)
	await physics_frame
	await physics_frame

	_check("the player moves on the player physics layer", player.collision_layer == 2,
		"got layer %d" % player.collision_layer)
	_check("the player collides with the world layer only", player.collision_mask == 1,
		"got mask %d" % player.collision_mask)
	var collision := player.get_node_or_null("Collision") as CollisionShape3D
	_check("the player has a collision capsule", collision != null and collision.shape is CapsuleShape3D)
	var body := player.get_node_or_null("Body") as PlayerBody
	_check("the player instanced the box body", body != null)

	# First person is the opening view.
	_check("the player starts first person", not player.third_person)
	_check("the body is hidden in first person", body != null and not body.visible)
	var spring := player.get_node_or_null("CameraPivot/SpringArm") as SpringArm3D
	var camera := player.get_node_or_null("CameraPivot/SpringArm/Camera") as Camera3D
	_check("the player has a spring arm and camera", spring != null and camera != null)
	if spring != null and camera != null:
		_check("the camera is current", camera.current)
		_check("first person retracts the spring arm", is_zero_approx(spring.spring_length))
		_check("first person camera sits at the eye",
			camera.global_position.distance_to(Vector3(0.0, 1.6, 0.0)) < 0.1,
			"at %s" % camera.global_position)

	# V toggles a third-person camera behind the body.
	player.toggle_view()
	await physics_frame
	await physics_frame
	_check("toggle_view enters third person", player.third_person)
	_check("third person shows the body", body != null and body.visible)
	if spring != null and camera != null:
		_check("third person extends the spring arm",
			is_equal_approx(spring.spring_length, player.third_person_distance))
		_check("third person camera sits behind the player", camera.global_position.z > 3.0,
			"at %s" % camera.global_position)
	player.toggle_view()
	_check("toggle_view returns to first person", not player.third_person)

	# The same toggles arrive as input events.
	var view_event := InputEventAction.new()
	view_event.action = "toggle_view"
	view_event.pressed = true
	player._unhandled_input(view_event)
	_check("the toggle_view event turns third person on", player.third_person)
	player._unhandled_input(view_event)
	_check("the toggle_view event turns third person off", not player.third_person)

	_check("the player starts on foot", not player.flying)
	var fly_event := InputEventAction.new()
	fly_event.action = "toggle_fly"
	fly_event.pressed = true
	player._unhandled_input(fly_event)
	_check("the toggle_fly event turns flying on", player.flying)
	player._unhandled_input(fly_event)
	_check("the toggle_fly event turns flying off", not player.flying)

	# S9: survival forbids flying (D116).
	player.toggle_fly()
	_check("flying is on before it is forbidden", player.flying)
	player.set_can_fly(false)
	_check("forbidding flying while flying turns it off", not player.flying)
	player._unhandled_input(fly_event)
	_check("the toggle_fly event is ignored while flying is forbidden", not player.flying)
	player.toggle_fly()
	_check("toggle_fly is ignored while flying is forbidden", not player.flying)
	player.set_can_fly(true)
	player.toggle_fly()
	_check("flying works again once it is allowed", player.flying)
	player.toggle_fly()

	# Mouse look bumps yaw and clamps pitch.
	player.yaw = 0.0
	player.pitch = 0.0
	player.look(Vector2(100.0, 0.0))
	_check("looking right turns the yaw negative", player.yaw < 0.0, "yaw %f" % player.yaw)
	player.look(Vector2(0.0, -100000.0))
	_check("pitch clamps at the top", is_equal_approx(player.pitch, player.pitch_limit),
		"pitch %f" % player.pitch)
	player.look(Vector2(0.0, 100000.0))
	_check("pitch clamps at the bottom", is_equal_approx(player.pitch, -player.pitch_limit),
		"pitch %f" % player.pitch)

	# S9/D122: mouse look reads the raw screen delta, so the canvas stretch never changes sensitivity.
	player.yaw = 0.0
	player.pitch = 0.0
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, 0.0)
	motion.screen_relative = Vector2(150.0, 0.0)
	player.look_motion(motion)
	_check("mouse look uses the raw screen delta, not the scaled relative delta",
		is_equal_approx(player.yaw, -150.0 * player.mouse_sensitivity),
		"yaw %f" % player.yaw)
	player.look_motion(InputEventMouseMotion.new())
	_check("an empty mouse motion leaves the view alone", is_equal_approx(player.yaw,
		-150.0 * player.mouse_sensitivity))

	# Movement follows yaw.
	player.yaw = 0.0
	_check("forward at yaw 0 is -Z",
		player.movement_direction(Vector2(0.0, -1.0)).is_equal_approx(Vector3(0, 0, -1)))
	_check("strafe right at yaw 0 is +X",
		player.movement_direction(Vector2(1.0, 0.0)).is_equal_approx(Vector3(1, 0, 0)))
	player.yaw = PI * 0.5
	var turned := player.movement_direction(Vector2(0.0, -1.0))
	_check("forward at yaw 90 degrees turns toward -X",
		turned.is_equal_approx(Vector3(-1, 0, 0)), "got %s" % turned)

	player.queue_free()
	await physics_frame

	# Flying ignores gravity and moves on input.
	var flyer := packed.instantiate() as Player
	flyer.position = Vector3(0.0, 10.0, 0.0)
	root.add_child(flyer)
	await physics_frame
	flyer.toggle_fly()
	Input.action_press("move_forward")
	Input.action_press("jump")
	for frame in 10:
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("jump")
	_check("flying moves forward", flyer.position.z < -0.1, "z %f" % flyer.position.z)
	_check("flying climbs with jump", flyer.position.y > 10.1, "y %f" % flyer.position.y)
	flyer.queue_free()
	await physics_frame

	# On foot the player lands on a floor and can jump.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = floor_box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var walker := packed.instantiate() as Player
	walker.position = Vector3(0.0, 0.1, 0.0)
	root.add_child(walker)
	for frame in 10:
		await physics_frame
	_check("a walking player settles on the floor", walker.is_on_floor(),
		"y %f" % walker.position.y)
	_check("the floor catches the player near y=0", absf(walker.position.y) < 0.1,
		"y %f" % walker.position.y)
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	_check("jumping gives upward velocity", walker.velocity.y > 0.0, "vy %f" % walker.velocity.y)

	# S9/D118: a jump clears a one-block step, as Minecraft's does.
	var apex := walker.jump_velocity * walker.jump_velocity / (2.0 * walker.gravity)
	_check("a jump reaches above a one-block step", apex > 1.05, "apex %f" % apex)
	var step_body := StaticBody3D.new()
	var step_shape := CollisionShape3D.new()
	var step_box := BoxShape3D.new()
	step_box.size = Vector3(2.0, 1.0, 4.0)
	step_shape.shape = step_box
	step_body.add_child(step_shape)
	step_body.position = Vector3(2.5, 0.5, 0.0)
	root.add_child(step_body)
	await physics_frame
	for frame in 30:
		await physics_frame
	walker.position = Vector3(0.4, 0.05, 0.0)
	walker.velocity = Vector3.ZERO
	walker.yaw = 0.0
	for frame in 5:
		await physics_frame
	Input.action_press("move_right")
	Input.action_press("jump")
	var stepped := false
	for frame in 90:
		await physics_frame
		if walker.is_on_floor() and walker.position.y >= 0.9 and walker.position.x > 1.4:
			stepped = true
			break
	Input.action_release("move_right")
	Input.action_release("jump")
	_check("a jump carries the player onto a one-block step", stepped,
		"at %s floor %s" % [str(walker.position), str(walker.is_on_floor())])
	step_body.queue_free()
	walker.queue_free()
	floor_body.queue_free()
	await physics_frame

	# Deep water: the player swims instead of free-falling, sinks slowly with no input, rises
	# with jump, and leaves the water at the surface.
	var deep := func(x: int, y: int, z: int) -> int:
		if absi(x) <= 10 and absi(z) <= 10 and y < 0 and y > -30:
			return BlockTable.WATER
		return BlockTable.AIR
	var swimmer := packed.instantiate() as Player
	swimmer.position = Vector3(0.0, -5.0, 0.0)
	swimmer.water_probe = deep
	root.add_child(swimmer)
	for frame in 4:
		await physics_frame
	_check("in deep water the player is swimming", swimmer.swimming and not swimmer.wading,
		"swimming %s wading %s" % [str(swimmer.swimming), str(swimmer.wading)])
	_check("swimming does not free-fall",
		swimmer.velocity.y > -swimmer.sink_speed - 0.5,
		"vy %f" % swimmer.velocity.y)
	_check("swim speed is slower than walk speed", swimmer.swim_speed < swimmer.walk_speed)
	Input.action_press("move_forward")
	await physics_frame
	var swim_horizontal := Vector2(swimmer.velocity.x, swimmer.velocity.z).length()
	Input.action_release("move_forward")
	_check("swimming moves horizontally at swim speed",
		is_equal_approx(swim_horizontal, swimmer.swim_speed),
		"horizontal %f" % swim_horizontal)
	_check("with no input the swimmer sinks slowly",
		swimmer.velocity.y <= 0.0 and swimmer.velocity.y < -0.1,
		"vy %f" % swimmer.velocity.y)
	var sink_start := swimmer.position.y
	for frame in 20:
		await physics_frame
	_check("the swimmer drifts down gently",
		swimmer.position.y < sink_start and swimmer.position.y > sink_start - 2.0,
		"y %f" % swimmer.position.y)
	Input.action_press("jump")
	for frame in 30:
		await physics_frame
	_check("holding jump swims upward", swimmer.velocity.y > 0.0,
		"vy %f" % swimmer.velocity.y)
	_check("the swimmer rises", swimmer.position.y > sink_start + 0.5,
		"y %f" % swimmer.position.y)
	Input.action_release("jump")
	for frame in 20:
		await physics_frame
	_check("releasing jump sinks slowly again",
		swimmer.velocity.y <= 0.0 and swimmer.velocity.y > -2.0,
		"vy %f" % swimmer.velocity.y)
	swimmer.position = Vector3(0.0, -1.0, 0.0)
	swimmer.velocity = Vector3.ZERO
	Input.action_press("jump")
	var surfaced := false
	for frame in 120:
		await physics_frame
		if not swimmer.swimming and swimmer.position.y >= -0.1:
			surfaced = true
			break
	Input.action_release("jump")
	_check("swimming to the surface leaves the water", surfaced,
		"y %f swimming %s" % [swimmer.position.y, str(swimmer.swimming)])
	swimmer.queue_free()
	await physics_frame

	# Shallow water is wading, not swimming: the player still walks, slower, on the floor.
	var shallow := func(x: int, y: int, z: int) -> int:
		if absi(x) <= 10 and absi(z) <= 10 and y == 0:
			return BlockTable.WATER
		return BlockTable.AIR
	var wade_floor := StaticBody3D.new()
	var wade_shape := CollisionShape3D.new()
	var wade_box := BoxShape3D.new()
	wade_box.size = Vector3(30.0, 1.0, 30.0)
	wade_shape.shape = wade_box
	wade_floor.position = Vector3(0.0, -0.5, 0.0)
	wade_floor.add_child(wade_shape)
	root.add_child(wade_floor)
	var wader := packed.instantiate() as Player
	wader.position = Vector3(0.0, 0.1, 0.0)
	wader.water_probe = shallow
	root.add_child(wader)
	for frame in 10:
		await physics_frame
	_check("shallow water is wading, not swimming", wader.wading and not wader.swimming,
		"swimming %s wading %s" % [str(wader.swimming), str(wader.wading)])
	var wade_start := wader.position.z
	Input.action_press("move_forward")
	for frame in 20:
		await physics_frame
	Input.action_release("move_forward")
	var wade_distance := absf(wader.position.z - wade_start)
	var full_distance := wader.walk_speed * 20.0 / 60.0
	_check("wading moves slower than walking",
		wade_distance > 0.1 and wade_distance < full_distance * 0.85,
		"wade %f walk %f" % [wade_distance, full_distance])
	_check("the wader stays on the floor", wader.is_on_floor(), "y %f" % wader.position.y)
	wader.queue_free()
	wade_floor.queue_free()
	await physics_frame
	_finish()


func _finish() -> void:
	print("player_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

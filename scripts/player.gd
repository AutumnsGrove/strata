class_name Player
extends CharacterBody3D

## S1: the player controller — first person on foot by default, V toggles a third-person camera
## behind the box body, F toggles creative fly, mouse look clamps pitch, and movement follows yaw.
## Input is read through the InputMap actions in project.godot; the numbers below are the rules
## the scene can tune because they are exports.

@export var walk_speed: float = 5.0
@export var fly_speed: float = 10.0
## S9/D118: a jump clears a one-block step (apex ≈ 1.28 blocks), as Minecraft's does; at 5.5 the
## apex was 0.84 blocks and a single block was impossible to jump onto.
@export var jump_velocity: float = 6.8
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0025
@export var pitch_limit: float = 1.55
@export var third_person_distance: float = 4.0
## S8/D112 water feel: a swimming player moves slower than walking, rises with jump, dives with
## descend and only sinks gently with no input; shallow water slows walking without swimming.
@export var swim_speed: float = 3.2
@export var swim_up_speed: float = 3.5
@export var swim_down_speed: float = 3.5
@export var sink_speed: float = 1.2
@export var water_drag: float = 18.0
@export var wade_speed_factor: float = 0.6

@onready var body: PlayerBody = $Body
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm
@onready var camera: Camera3D = $CameraPivot/SpringArm/Camera

var yaw: float = 0.0
var pitch: float = 0.0
var third_person: bool = false
var flying: bool = false
## False in survival, where flying is not allowed (D116).
var can_fly: bool = true
## Called with (x, y, z) to read the active dimension's block id; left invalid outside a world.
var water_probe: Callable = Callable()
var swimming: bool = false
var wading: bool = false


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_view_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_motion(event as InputEventMouseMotion)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("toggle_view"):
		toggle_view()
	elif event.is_action_pressed("toggle_fly"):
		toggle_fly()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := movement_direction(input)
	var feet_water := _in_water(position + Vector3(0.0, 0.1, 0.0))
	var body_water := _in_water(position + Vector3(0.0, 1.2, 0.0))
	swimming = not flying and feet_water and (body_water or not is_on_floor())
	wading = not flying and feet_water and not swimming
	if flying:
		var vertical := 0.0
		if Input.is_action_pressed("jump"):
			vertical += 1.0
		if Input.is_action_pressed("descend"):
			vertical -= 1.0
		velocity = direction * fly_speed + Vector3.UP * vertical * fly_speed
	else:
		var speed := walk_speed
		if swimming:
			speed = swim_speed
		elif wading:
			speed = walk_speed * wade_speed_factor
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		if swimming:
			var target := -sink_speed
			if Input.is_action_pressed("jump"):
				target = swim_up_speed
			elif Input.is_action_pressed("descend"):
				target = -swim_down_speed
			velocity.y = move_toward(velocity.y, target, water_drag * delta)
		elif not is_on_floor():
			velocity.y -= gravity * delta
		elif Input.is_action_pressed("jump"):
			velocity.y = jump_velocity
	move_and_slide()


## Whether the water probe says the position is inside a water block.
func _in_water(at: Vector3) -> bool:
	if not water_probe.is_valid():
		return false
	var id: int = water_probe.call(floori(at.x), floori(at.y), floori(at.z))
	return BlockTable.is_water(id)


## Turn the view by a mouse-motion event: its raw screen delta, not the stretch-scaled `relative`
## (D120, D122), so mouse-look sensitivity stays the same at every window size.
func look_motion(event: InputEventMouseMotion) -> void:
	look(event.screen_relative)


## Turn the view by a mouse delta in pixels. Yaw wraps; pitch clamps inside pitch_limit.
func look(relative: Vector2) -> void:
	yaw = wrapf(yaw - relative.x * mouse_sensitivity, -PI, PI)
	pitch = clampf(pitch - relative.y * mouse_sensitivity, -pitch_limit, pitch_limit)
	rotation.y = yaw
	camera_pivot.rotation.x = pitch


## Turn a move input (x right, y back, as from Input.get_vector) into a world direction on the yaw.
func movement_direction(input: Vector2) -> Vector3:
	var local := Vector3(input.x, 0.0, input.y)
	if local.length_squared() > 1.0:
		local = local.normalized()
	return local.rotated(Vector3.UP, yaw)


func toggle_view() -> void:
	third_person = not third_person
	_apply_view_mode()


func toggle_fly() -> void:
	if not can_fly:
		return
	flying = not flying
	if flying:
		velocity.y = 0.0


## Allow or forbid flying (D116): forbidding it turns a flying player back on foot.
func set_can_fly(value: bool) -> void:
	can_fly = value
	if not can_fly:
		flying = false


func _apply_view_mode() -> void:
	if body != null:
		body.visible = third_person
	if spring_arm != null:
		spring_arm.spring_length = third_person_distance if third_person else 0.0

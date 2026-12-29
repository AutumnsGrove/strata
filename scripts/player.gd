class_name Player
extends CharacterBody3D

## S1: the player controller — first person on foot by default, V toggles a third-person camera
## behind the box body, F toggles creative fly, mouse look clamps pitch, and movement follows yaw.
## Input is read through the InputMap actions in project.godot; the numbers below are the rules
## the scene can tune because they are exports.

@export var walk_speed: float = 5.0
@export var fly_speed: float = 10.0
@export var jump_velocity: float = 5.5
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0025
@export var pitch_limit: float = 1.55
@export var third_person_distance: float = 4.0

@onready var body: PlayerBody = $Body
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm
@onready var camera: Camera3D = $CameraPivot/SpringArm/Camera

var yaw: float = 0.0
var pitch: float = 0.0
var third_person: bool = false
var flying: bool = false


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_view_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("toggle_view"):
		toggle_view()
	elif event.is_action_pressed("toggle_fly"):
		toggle_fly()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := movement_direction(input)
	if flying:
		var vertical := 0.0
		if Input.is_action_pressed("jump"):
			vertical += 1.0
		if Input.is_action_pressed("descend"):
			vertical -= 1.0
		velocity = direction * fly_speed + Vector3.UP * vertical * fly_speed
	else:
		velocity.x = direction.x * walk_speed
		velocity.z = direction.z * walk_speed
		if not is_on_floor():
			velocity.y -= gravity * delta
		elif Input.is_action_pressed("jump"):
			velocity.y = jump_velocity
	move_and_slide()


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
	flying = not flying
	if flying:
		velocity.y = 0.0


func _apply_view_mode() -> void:
	if body != null:
		body.visible = third_person
	if spring_arm != null:
		spring_arm.spring_length = third_person_distance if third_person else 0.0

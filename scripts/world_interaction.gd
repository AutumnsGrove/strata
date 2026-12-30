class_name WorldInteraction
extends Node

## S3: break and place blocks by raycast (D72, D74). The camera aims, `VoxelRaycast` finds the
## target, left click breaks it and right click puts the hotbar's selected block into the empty
## cell in front of the hit face. A block is never placed inside the player's own space, and the
## empty hotbar slot (air) places nothing.

const BODY_HALF_WIDTH := 0.3
const BODY_HEIGHT := 1.8

@export var reach: float = 6.0

var world: World
var camera: Camera3D
var hotbar: Hotbar
## The player node whose space is kept clear when placing (optional).
var body: Node3D


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if not button.pressed or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		break_targeted()
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		place_selected()


## What the camera is aiming at: {} or the VoxelRaycast hit {block, normal, previous, distance}.
func target() -> Dictionary:
	if world == null or camera == null or not camera.is_inside_tree():
		return {}
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	return VoxelRaycast.cast(origin, direction, reach, Callable(world, "get_block"))


## Break the targeted block. False when nothing is targeted or the write is refused.
func break_targeted() -> bool:
	var hit := target()
	if hit.is_empty():
		return false
	var block: Vector3i = hit["block"]
	return world.set_block(block.x, block.y, block.z, BlockTable.AIR)


## Put `block_id` into the empty cell in front of the targeted face.
func place_targeted(block_id: int) -> bool:
	if block_id == BlockTable.AIR:
		return false
	var hit := target()
	if hit.is_empty():
		return false
	var normal: Vector3i = hit["normal"]
	if normal == Vector3i.ZERO:
		return false
	var cell: Vector3i = hit["previous"]
	if _blocked_by_body(cell):
		return false
	return world.set_block(cell.x, cell.y, cell.z, block_id)


## Place whatever the hotbar has selected.
func place_selected() -> bool:
	if hotbar == null:
		return false
	return place_targeted(hotbar.selected_block())


func _blocked_by_body(cell: Vector3i) -> bool:
	if body == null or not body.is_inside_tree():
		return false
	var cell_box := AABB(Vector3(cell), Vector3.ONE)
	var feet := body.global_position
	var body_box := AABB(feet + Vector3(-BODY_HALF_WIDTH, 0.0, -BODY_HALF_WIDTH),
		Vector3(BODY_HALF_WIDTH * 2.0, BODY_HEIGHT, BODY_HALF_WIDTH * 2.0))
	return cell_box.intersects(body_box)

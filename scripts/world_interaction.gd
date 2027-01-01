class_name WorldInteraction
extends Node

## S3/S7/S9: break and place blocks by raycast (D72, D74), and ignite portal frames (D107). The
## camera aims, `VoxelRaycast` finds the target, left click breaks it and right click puts the
## selected hotbar block into the empty cell in front of the hit face. Right-clicking inside a
## valid portal frame while holding dark brick or dark metal ignites it instead of placing the
## block. Breaking a frame block (or a portal block) puts that portal out. A block is never placed
## inside the player's own space, and the empty hotbar slot (air) places nothing. In survival
## (D116) breaking adds the block's item to the inventory and placing spends one from the selected
## stack; igniting a frame spends nothing.

const BODY_HALF_WIDTH := 0.3
const BODY_HEIGHT := 1.8

@export var reach: float = 6.0

var world: World
var camera: Camera3D
var inventory: Inventory
## The active game mode (D116); creative places without spending and drops nothing on breaking.
var mode: String = ModeTable.CREATIVE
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


## Break the targeted block. False when nothing is targeted or the write is refused. A broken
## frame or portal block puts its portal out (D107).
func break_targeted() -> bool:
	var hit := target()
	if hit.is_empty():
		return false
	var block: Vector3i = hit["block"]
	var was_id := world.get_block(block.x, block.y, block.z)
	if not world.set_block(block.x, block.y, block.z, BlockTable.AIR):
		return false
	for cell in Portal.sweep(world.data, block, was_id):
		world.set_block(cell.x, cell.y, cell.z, BlockTable.AIR)
	if mode == ModeTable.SURVIVAL and inventory != null and ItemTable.has(was_id):
		inventory.add(was_id, 1)
	return true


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
	var was_id := world.get_block(cell.x, cell.y, cell.z)
	if not world.set_block(cell.x, cell.y, cell.z, block_id):
		return false
	if was_id == BlockTable.PORTAL:
		# Filling a portal block with something puts the rest of that portal out.
		for portal_cell in Portal.sweep(world.data, cell, BlockTable.PORTAL):
			world.set_block(portal_cell.x, portal_cell.y, portal_cell.z, BlockTable.AIR)
	return true


## Place whatever the hotbar slot has selected — or ignite the portal frame being aimed into, when
## holding a frame block (D107).
func place_selected() -> bool:
	if inventory == null:
		return false
	var block_id := inventory.selected_block()
	if ignite_with(block_id):
		return true
	if mode == ModeTable.SURVIVAL:
		if block_id == BlockTable.AIR or inventory.selected_count() <= 0:
			return false
		if not place_targeted(block_id):
			return false
		inventory.consume_selected(1)
		return true
	return place_targeted(block_id)


## Ignite the frame whose inside is the cell in front of the targeted face, if `block_id` is a
## frame block and the frame is valid. Returns true when a portal was lit.
func ignite_with(block_id: int) -> bool:
	if not BlockTable.is_frame_block(block_id) or world == null:
		return false
	var hit := target()
	if hit.is_empty():
		return false
	var normal: Vector3i = hit["normal"]
	if normal == Vector3i.ZERO:
		return false
	var inside: Vector3i = hit["previous"]
	var frame := Portal.find_frame(world.data, inside)
	if frame.is_empty():
		return false
	for cell: Vector3i in frame["cells"]:
		world.set_block(cell.x, cell.y, cell.z, BlockTable.PORTAL)
	return true


func _blocked_by_body(cell: Vector3i) -> bool:
	if body == null or not body.is_inside_tree():
		return false
	var cell_box := AABB(Vector3(cell), Vector3.ONE)
	var feet := body.global_position
	var body_box := AABB(feet + Vector3(-BODY_HALF_WIDTH, 0.0, -BODY_HALF_WIDTH),
		Vector3(BODY_HALF_WIDTH * 2.0, BODY_HEIGHT, BODY_HALF_WIDTH * 2.0))
	return cell_box.intersects(body_box)

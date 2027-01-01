class_name HeldItem
extends Node3D

## S3: the first-person held-item preview (D78, D80). A miniature 3D block of the selected hotbar
## item sits in the lower-right of the view — a real BlockMesh using the same nearest-filtered tile
## materials as the world (ChunkView shares them). It follows selection and palette changes through
## the inventory's `changed` signal, hides for an empty slot or non-block item, and hides in
## third person.

const POSITION := Vector3(0.78, -0.58, -1.1)
const ROTATION := Vector3(0.32, -1.05, 0.0)
const SCALE := 0.31

var camera: Camera3D
var inventory: Inventory
var player: Player
var mesh_instance: MeshInstance3D


func _ready() -> void:
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Block"
	mesh_instance.position = POSITION
	mesh_instance.rotation = ROTATION
	mesh_instance.scale = Vector3.ONE * SCALE
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	if inventory != null:
		inventory.changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	_update_visibility()


## Rebuild the miniature block for the hotbar's selected item.
func refresh() -> void:
	if mesh_instance == null:
		return
	if inventory == null:
		mesh_instance.mesh = null
		_update_visibility()
		return
	var id := inventory.selected_block()
	if id == BlockTable.AIR:
		mesh_instance.mesh = null
		_update_visibility()
		return
	var materials := ChunkView._materials()
	mesh_instance.mesh = BlockMesh.build(
		materials[BlockTable.tile_for(id, BlockTable.TOP)],
		materials[BlockTable.tile_for(id, BlockTable.SIDE)],
		materials[BlockTable.tile_for(id, BlockTable.BOTTOM)])
	_update_visibility()


func _update_visibility() -> void:
	if mesh_instance == null:
		return
	var third_person := player != null and player.third_person
	mesh_instance.visible = not third_person and mesh_instance.mesh != null

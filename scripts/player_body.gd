class_name PlayerBody
extends Node3D

## D35: the player is boxes — head, torso, two arms and two legs — with nearest-filtered tiles
## from the same text-grid pipeline as blocks. The scene supplies the textures; the proportions
## below are the rules. Feet sit at y=0, so the body lines up with the player's origin.

const HEAD_SIZE := Vector3(0.45, 0.45, 0.45)
const TORSO_SIZE := Vector3(0.45, 0.65, 0.25)
const ARM_SIZE := Vector3(0.18, 0.62, 0.22)
const LEG_SIZE := Vector3(0.2, 0.7, 0.22)

const LEG_CENTER_Y := 0.35
const LEG_X := 0.11
const TORSO_CENTER_Y := 1.025
const ARM_CENTER_Y := 1.04
const ARM_X := 0.315
const HEAD_CENTER_Y := 1.575

const ROUGHNESS := 1.0

@export var skin_texture: Texture2D
@export var shirt_texture: Texture2D
@export var pants_texture: Texture2D


func _ready() -> void:
	build()


func build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var skin := _material(skin_texture)
	var shirt := _material(shirt_texture)
	var pants := _material(pants_texture)
	_add_part("Head", HEAD_SIZE, Vector3(0.0, HEAD_CENTER_Y, 0.0), skin)
	_add_part("Torso", TORSO_SIZE, Vector3(0.0, TORSO_CENTER_Y, 0.0), shirt)
	_add_part("ArmLeft", ARM_SIZE, Vector3(-ARM_X, ARM_CENTER_Y, 0.0), shirt)
	_add_part("ArmRight", ARM_SIZE, Vector3(ARM_X, ARM_CENTER_Y, 0.0), shirt)
	_add_part("LegLeft", LEG_SIZE, Vector3(-LEG_X, LEG_CENTER_Y, 0.0), pants)
	_add_part("LegRight", LEG_SIZE, Vector3(LEG_X, LEG_CENTER_Y, 0.0), pants)


func _material(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = ROUGHNESS
	return material


func _add_part(part_name: String, size: Vector3, position: Vector3, material: StandardMaterial3D) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = box
	part.position = position
	add_child(part)

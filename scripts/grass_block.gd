extends MeshInstance3D

## S1: the first textured block. The scene supplies the three face textures; the script owns the
## cube mesh (BlockMesh) and the crisp nearest-filtered pixel materials (D7).

@export var top_texture: Texture2D
@export var side_texture: Texture2D
@export var bottom_texture: Texture2D
@export var roughness: float = 1.0


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	mesh = BlockMesh.build(
		_material(top_texture),
		_material(side_texture),
		_material(bottom_texture),
	)


func _material(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = roughness
	return material

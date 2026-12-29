extends SceneTree

## S1: the grass block scene supplies its three face textures; the block builds a crisp,
## nearest-filtered mesh with a 16×16 tile on each face.
##
## Run: godot --headless --path . --script res://tests/grass_block_test.gd

const SCENE := "res://scenes/grass_block.tscn"
const EXPECTED := {
	BlockMesh.TOP: "res://textures/baked/grass_top.png",
	BlockMesh.SIDE: "res://textures/baked/grass_side.png",
	BlockMesh.BOTTOM: "res://textures/baked/dirt.png",
}

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	_check("the grass block scene loads", packed != null)
	if packed == null:
		_finish()
		return

	var block := packed.instantiate() as MeshInstance3D
	_check("the grass block is a MeshInstance3D", block != null)
	if block == null:
		_finish()
		return

	root.add_child(block)
	await process_frame

	var mesh := block.mesh as ArrayMesh
	_check("the block built an ArrayMesh", mesh != null)
	if mesh == null:
		_finish()
		return
	_check("the block has three surfaces", mesh.get_surface_count() == BlockMesh.SURFACE_COUNT,
		"got %d" % mesh.get_surface_count())

	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		var label: String = str(EXPECTED[surface]).get_file()
		_check("surface %d has a StandardMaterial3D" % surface, material != null)
		if material == null:
			continue
		_check("%s uses nearest filtering" % label,
			material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST)
		var texture := material.albedo_texture
		_check("%s is bound" % label, texture != null)
		if texture == null:
			continue
		_check("%s is 16×16" % label, texture.get_width() == 16 and texture.get_height() == 16,
			"got %d×%d" % [texture.get_width(), texture.get_height()])
		_check("%s is the expected tile" % label, texture.resource_path == EXPECTED[surface],
			"got %s" % texture.resource_path)

	_check("the block casts shadows", block.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	var body := block.get_node_or_null("Body") as StaticBody3D
	_check("the block has a static body", body != null)
	if body != null:
		_check("the body is on the world physics layer", body.collision_layer == 1,
			"got layer %d" % body.collision_layer)
		var collision := body.get_node_or_null("Collision") as CollisionShape3D
		var shape := collision.shape as BoxShape3D if collision != null else null
		_check("the body has a unit box shape", shape != null and shape.size == Vector3.ONE,
			"got %s" % (str(shape.size) if shape != null else "no shape"))

	# Sad route: a block with no textures still builds without crashing, with empty materials.
	var bare := (load("res://scripts/grass_block.gd") as GDScript).new() as MeshInstance3D
	root.add_child(bare)
	await process_frame
	var bare_mesh := bare.mesh as ArrayMesh
	_check("a block with no textures still builds a mesh", bare_mesh != null)
	if bare_mesh != null:
		var bare_material := bare_mesh.surface_get_material(BlockMesh.TOP) as StandardMaterial3D
		_check("a missing texture leaves an empty albedo", bare_material != null and bare_material.albedo_texture == null)
	bare.queue_free()
	block.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("grass_block_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

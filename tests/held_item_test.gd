extends SceneTree

## S3: the first-person held-item preview (D78, D80). A small 3D block of the selected hotbar item
## sits in the lower-right of the view, follows selection and palette changes, hides for the empty
## slot and hides in third person.
##
## Run: godot --headless --path . --script res://tests/held_item_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	var inventory := Inventory.creative_default()
	var held := HeldItem.new()
	held.inventory = inventory
	camera.add_child(held)
	await process_frame
	await process_frame

	var instance := held.mesh_instance
	_check("the held item has a mesh instance", instance != null)
	if instance == null:
		_finish()
		return
	_check("the held item shows a block", instance.mesh is ArrayMesh)
	_check("the held item is visible", instance.visible)
	_check("the held item sits lower right in front of the camera",
		instance.position.x > 0.0 and instance.position.y < 0.0 and instance.position.z < 0.0,
		str(instance.position))
	_check("the held item is small", instance.scale.x > 0.05 and instance.scale.x < 0.5,
		str(instance.scale))
	_check("the held item casts no shadow",
		instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_check("the held item starts on the grass block",
		_surface_names(instance) == ["grass_top", "grass_side", "dirt"],
		str(_surface_names(instance)))

	inventory.select(3)
	_check("selecting cobble swaps the held block",
		_surface_names(instance) == ["cobble", "cobble", "cobble"], str(_surface_names(instance)))
	_check("the held block uses nearest filtering", _all_nearest(instance))
	_check("the held item is still visible", instance.visible)

	inventory.select(2)
	inventory.assign(BlockTable.WOOD)
	_check("assigning wood swaps the held block",
		_surface_names(instance) == ["wood_top", "wood_side", "wood_top"],
		str(_surface_names(instance)))

	inventory.select(8)
	_check("the empty slot shows nothing", instance.mesh == null and not instance.visible)
	inventory.select(0)
	_check("leaving the empty slot brings the block back",
		instance.mesh != null and instance.visible)

	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	root.add_child(player)
	await process_frame
	held.player = player
	await process_frame
	_check("the held item shows in first person", instance.visible)
	player.third_person = true
	await process_frame
	_check("the held item hides in third person", not instance.visible)
	player.third_person = false
	await process_frame
	_check("the held item comes back in first person", instance.visible)

	var bare := HeldItem.new()
	root.add_child(bare)
	await process_frame
	_check("a held item with no inventory shows nothing",
		bare.mesh_instance != null and bare.mesh_instance.mesh == null)

	camera.queue_free()
	player.queue_free()
	bare.queue_free()
	await process_frame
	_finish()


func _surface_names(instance: MeshInstance3D) -> Array:
	var names: Array = []
	var mesh := instance.mesh as ArrayMesh
	if mesh == null:
		return names
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		names.append(material.resource_name if material != null else "")
	return names


func _all_nearest(instance: MeshInstance3D) -> bool:
	var mesh := instance.mesh as ArrayMesh
	if mesh == null:
		return false
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if material == null or material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
			return false
	return true


func _finish() -> void:
	print("held_item_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

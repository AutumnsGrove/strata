extends SceneTree

## S1: the player body is boxes — head, torso, arms, legs — with nearest-filtered textures
## from the same text-grid pipeline as blocks (D35).
##
## Run: godot --headless --path . --script res://tests/player_body_test.gd

const SCENE := "res://scenes/player_body.tscn"
const PARTS := {
	"Head": "res://textures/baked/player_skin.png",
	"Torso": "res://textures/baked/player_shirt.png",
	"ArmLeft": "res://textures/baked/player_shirt.png",
	"ArmRight": "res://textures/baked/player_shirt.png",
	"LegLeft": "res://textures/baked/player_pants.png",
	"LegRight": "res://textures/baked/player_pants.png",
}

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	_check("the player body scene loads", packed != null)
	if packed == null:
		_finish()
		return
	var body := packed.instantiate() as Node3D
	_check("the body is a Node3D", body != null)
	if body == null:
		_finish()
		return

	root.add_child(body)
	await process_frame

	_check("the body has six box parts", body.get_child_count() == PARTS.size(),
		"got %d" % body.get_child_count())
	var min_y := INF
	var max_y := -INF
	for part_name in PARTS:
		var part := body.get_node_or_null(part_name) as MeshInstance3D
		_check("%s exists as a MeshInstance3D" % part_name, part != null)
		if part == null:
			continue
		var box := part.mesh as BoxMesh
		_check("%s is a BoxMesh" % part_name, box != null)
		if box != null:
			var height := part.position.y
			min_y = minf(min_y, height - box.size.y * 0.5)
			max_y = maxf(max_y, height + box.size.y * 0.5)
		var material := part.get_surface_override_material(0) as StandardMaterial3D
		if material == null:
			material = part.material_override as StandardMaterial3D
		if material == null and box != null:
			material = box.material as StandardMaterial3D
		_check("%s has a StandardMaterial3D" % part_name, material != null)
		if material == null:
			continue
		_check("%s uses nearest filtering" % part_name,
			material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST)
		var texture := material.albedo_texture
		_check("%s is bound to its tile" % part_name,
			texture != null and texture.resource_path == PARTS[part_name],
			"got %s" % (texture.resource_path if texture != null else "null"))

	_check("the body stands on its feet", is_equal_approx(min_y, 0.0), "min y %f" % min_y)
	_check("the body is about 1.8 units tall", is_equal_approx(max_y, 1.8), "max y %f" % max_y)

	# Sad route: missing textures still build the six boxes without crashing.
	var bare := PlayerBody.new()
	bare.skin_texture = null
	root.add_child(bare)
	await process_frame
	_check("a body with no textures still has six parts", bare.get_child_count() == PARTS.size(),
		"got %d" % bare.get_child_count())

	bare.queue_free()
	body.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("player_body_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

extends SceneTree

## S1: the block cube is pure data. It has three surfaces (top, side, bottom), every face points
## outward, its triangles are clockwise from outside, and its UVs cover the tile upright.
##
## Run: godot --headless --path . --script res://tests/block_mesh_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var top_mat := NamedMaterial.make("top")
	var side_mat := NamedMaterial.make("side")
	var bottom_mat := NamedMaterial.make("bottom")
	var mesh: ArrayMesh = BlockMesh.build(top_mat, side_mat, bottom_mat)

	_check("block mesh is an ArrayMesh", mesh != null)
	if mesh == null:
		_finish()
		return

	_check("three surfaces: top, side, bottom", mesh.get_surface_count() == BlockMesh.SURFACE_COUNT,
		"got %d" % mesh.get_surface_count())
	_check("top surface carries the top material", mesh.surface_get_material(BlockMesh.TOP) == top_mat)
	_check("side surface carries the side material", mesh.surface_get_material(BlockMesh.SIDE) == side_mat)
	_check("bottom surface carries the bottom material", mesh.surface_get_material(BlockMesh.BOTTOM) == bottom_mat)

	var aabb := mesh.get_aabb()
	# Mesh bounds are 32-bit floats, so allow a hair of slack around the unit cube.
	var size_ok := aabb.size.distance_to(Vector3.ONE) < 0.001
	var centred := aabb.get_center().length() < 0.001
	_check("unit cube centred on the origin", size_ok and centred,
		"size %s center %s" % [aabb.size, aabb.get_center()])

	var expected_counts := {
		BlockMesh.TOP: 1,
		BlockMesh.SIDE: 4,
		BlockMesh.BOTTOM: 1,
	}
	var all_outward := true
	var all_clockwise := true
	var all_uvs := true
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var faces: int = vertices.size() / 4
		if faces != expected_counts[surface]:
			_check("surface %d has %d faces" % [surface, expected_counts[surface]], false,
				"got %d" % faces)
		for face in faces:
			var offset := face * 4
			var centre := Vector3.ZERO
			for corner in 4:
				centre += vertices[offset + corner]
			centre /= 4.0
			var normal := normals[offset]
			if normal.dot(centre) <= 0.0:
				all_outward = false
			for corner in 4:
				if normals[offset + corner] != normal:
					all_outward = false
				var uv := uvs[offset + corner]
				if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
					all_uvs = false
		for triangle in range(0, indices.size(), 3):
			var a := vertices[indices[triangle]]
			var b := vertices[indices[triangle + 1]]
			var c := vertices[indices[triangle + 2]]
			var winding := (b - a).cross(c - a)
			var normal := normals[indices[triangle]]
			if winding.dot(normal) >= 0.0:
				all_clockwise = false

	_check("every face points outward from the centre", all_outward)
	_check("every triangle is clockwise from outside", all_clockwise)
	_check("every UV stays inside the tile", all_uvs)

	# The side quads are upright: top edge has v=0 and bottom edge has v=1.
	var side_arrays := mesh.surface_get_arrays(BlockMesh.SIDE)
	var side_vertices: PackedVector3Array = side_arrays[Mesh.ARRAY_VERTEX]
	var side_uvs: PackedVector2Array = side_arrays[Mesh.ARRAY_TEX_UV]
	var upright := true
	for face in 4:
		var offset := face * 4
		for corner in 4:
			var high := side_vertices[offset + corner].y > 0.0
			if high and not is_zero_approx(side_uvs[offset + corner].y):
				upright = false
			if not high and not is_equal_approx(side_uvs[offset + corner].y, 1.0):
				upright = false
	_check("side quads are upright (top row v=0, bottom row v=1)", upright)

	_finish()


class NamedMaterial:
	static func make(label: String) -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.resource_name = label
		return material


func _finish() -> void:
	print("block_mesh_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

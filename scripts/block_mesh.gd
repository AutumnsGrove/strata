class_name BlockMesh
extends RefCounted

## Builds a unit cube as an ArrayMesh with three surfaces: top, sides and bottom.
##
## Pure data: no node or tree dependency, so a headless test can build and inspect it.
## The cube is centred on the origin (-0.5..0.5), faces point outward, triangles are clockwise
## from outside (Godot's front-face winding), and every side quad is upright with v=0 at the top.

const HALF := 0.5

const TOP := 0
const SIDE := 1
const BOTTOM := 2
const SURFACE_COUNT := 3

const _QUAD_UVS := [
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
]


static func build(top: Material, side: Material, bottom: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_add_surface(mesh, top, [_top_face()])
	_add_surface(mesh, side, [_south_face(), _north_face(), _east_face(), _west_face()])
	_add_surface(mesh, bottom, [_bottom_face()])
	return mesh


static func _add_surface(mesh: ArrayMesh, material: Material, faces: Array) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for face in faces:
		var normal: Vector3 = face["normal"]
		var corners: Array[Vector3] = face["corners"]
		var base := vertices.size()
		for corner in 4:
			vertices.append(corners[corner])
			normals.append(normal)
			uvs.append(_QUAD_UVS[corner])
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 2)
		indices.append(base)
		indices.append(base + 2)
		indices.append(base + 3)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


static func _face(normal: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Dictionary:
	var corners: Array[Vector3] = [a, b, c, d]
	return {"normal": normal, "corners": corners}


static func _top_face() -> Dictionary:
	var h := HALF
	return _face(Vector3.UP, Vector3(-h, h, -h), Vector3(h, h, -h), Vector3(h, h, h), Vector3(-h, h, h))


static func _bottom_face() -> Dictionary:
	var h := HALF
	return _face(Vector3.DOWN, Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, -h, -h), Vector3(-h, -h, -h))


static func _south_face() -> Dictionary:
	var h := HALF
	return _face(Vector3(0, 0, 1), Vector3(-h, h, h), Vector3(h, h, h), Vector3(h, -h, h), Vector3(-h, -h, h))


static func _north_face() -> Dictionary:
	var h := HALF
	return _face(Vector3(0, 0, -1), Vector3(h, h, -h), Vector3(-h, h, -h), Vector3(-h, -h, -h), Vector3(h, -h, -h))


static func _east_face() -> Dictionary:
	var h := HALF
	return _face(Vector3(1, 0, 0), Vector3(h, h, h), Vector3(h, h, -h), Vector3(h, -h, -h), Vector3(h, -h, h))


static func _west_face() -> Dictionary:
	var h := HALF
	return _face(Vector3(-1, 0, 0), Vector3(-h, h, -h), Vector3(-h, h, h), Vector3(-h, -h, h), Vector3(-h, -h, -h))

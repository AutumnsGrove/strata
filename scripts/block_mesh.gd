class_name BlockMesh
extends RefCounted

## Builds a unit cube as an ArrayMesh with three surfaces: top, sides and bottom.
##
## Pure data: no node or tree dependency, so a headless test can build and inspect it.
## The cube is centred on the origin (-0.5..0.5), faces point outward, triangles are clockwise
## from outside (Godot's front-face winding), and every side quad is upright with v=0 at the top.
##
## The six faces are also exposed in 0..1 block space (`face_quads`), so the chunk mesher draws
## faces with the same winding and UVs instead of keeping a second copy (D55).

const HALF := 0.5

const TOP := 0
const SIDE := 1
const BOTTOM := 2
const SURFACE_COUNT := 3

const QUAD_UVS := [
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
]

## One entry per face of a unit cube sitting in the corner of 0..1 space: normal, which surface it
## belongs to, and its four corners clockwise from outside (matching QUAD_UVS order).
const _FACE_QUADS := [
	{"normal": Vector3.UP, "surface": TOP,
		"corners": [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1)]},
	{"normal": Vector3(0, 0, 1), "surface": SIDE,
		"corners": [Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1), Vector3(0, 0, 1)]},
	{"normal": Vector3(0, 0, -1), "surface": SIDE,
		"corners": [Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 0), Vector3(1, 0, 0)]},
	{"normal": Vector3(1, 0, 0), "surface": SIDE,
		"corners": [Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]},
	{"normal": Vector3(-1, 0, 0), "surface": SIDE,
		"corners": [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1), Vector3(0, 0, 0)]},
	{"normal": Vector3.DOWN, "surface": BOTTOM,
		"corners": [Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, 0)]},
]


static func face_quads() -> Array:
	return _FACE_QUADS


static func build(top: Material, side: Material, bottom: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var by_surface: Array = [[], [], []]
	for face in _FACE_QUADS:
		by_surface[face["surface"]].append(face)
	_add_surface(mesh, top, by_surface[TOP])
	_add_surface(mesh, side, by_surface[SIDE])
	_add_surface(mesh, bottom, by_surface[BOTTOM])
	return mesh


static func _add_surface(mesh: ArrayMesh, material: Material, faces: Array) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var centre := Vector3(HALF, HALF, HALF)
	for face in faces:
		var normal: Vector3 = face["normal"]
		var corners: Array = face["corners"]
		var base := vertices.size()
		for corner in 4:
			var point: Vector3 = corners[corner]
			vertices.append(point - centre)
			normals.append(normal)
			uvs.append(QUAD_UVS[corner])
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

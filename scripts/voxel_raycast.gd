class_name VoxelRaycast
extends RefCounted

## S3: walk a ray through the voxel grid and report the first solid block it hits (D72). Pure
## math over a block lookup — the classic Amanatides & Woo grid traversal, so no physics bodies
## are involved and a headless test can aim it anywhere.
##
## `cast` returns {} for a miss, or:
##   "block"    the solid voxel that was hit (Vector3i)
##   "normal"   the face it was entered through, pointing back at the ray (Vector3i.ZERO when the
##              ray starts inside a block)
##   "previous" the empty voxel in front of that face, where a placed block goes (block + normal)
##   "distance" distance along the ray to the hit face (0.0 when starting inside a block)


static func cast(origin: Vector3, direction: Vector3, max_distance: float,
		block_at: Callable) -> Dictionary:
	if direction.length_squared() == 0.0 or max_distance < 0.0:
		return {}
	var ray := direction.normalized()
	var voxel := Vector3i(floori(origin.x), floori(origin.y), floori(origin.z))
	var step := Vector3i(signi(int(signf(ray.x))), signi(int(signf(ray.y))), signi(int(signf(ray.z))))
	if _solid(block_at, voxel):
		return {"block": voxel, "normal": Vector3i.ZERO, "previous": voxel, "distance": 0.0}
	var delta := Vector3(
		_infinity_if_zero(absf(ray.x)), _infinity_if_zero(absf(ray.y)), _infinity_if_zero(absf(ray.z)))
	var next := Vector3(
		_first_boundary(origin.x, ray.x, voxel.x, step.x),
		_first_boundary(origin.y, ray.y, voxel.y, step.y),
		_first_boundary(origin.z, ray.z, voxel.z, step.z))
	var distance := 0.0
	while distance <= max_distance:
		var normal := Vector3i.ZERO
		if next.x <= next.y and next.x <= next.z:
			distance = next.x
			voxel.x += step.x
			next.x += delta.x
			normal = Vector3i(-step.x, 0, 0)
		elif next.y <= next.z:
			distance = next.y
			voxel.y += step.y
			next.y += delta.y
			normal = Vector3i(0, -step.y, 0)
		else:
			distance = next.z
			voxel.z += step.z
			next.z += delta.z
			normal = Vector3i(0, 0, -step.z)
		if distance > max_distance:
			return {}
		if _solid(block_at, voxel):
			return {"block": voxel, "normal": normal, "previous": voxel + normal, "distance": distance}
	return {}


static func _solid(block_at: Callable, voxel: Vector3i) -> bool:
	var id := int(block_at.call(voxel.x, voxel.y, voxel.z))
	return BlockTable.is_solid(id)


static func _infinity_if_zero(component: float) -> float:
	return INF if component == 0.0 else 1.0 / component


## Distance along the ray to the first grid plane on one axis, or INF when the ray is parallel.
static func _first_boundary(origin: float, direction: float, voxel: int, step: int) -> float:
	if step == 0:
		return INF
	if step > 0:
		return (float(voxel + 1) - origin) / direction
	return (origin - float(voxel)) / -direction

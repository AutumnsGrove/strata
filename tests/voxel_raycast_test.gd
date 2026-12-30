extends SceneTree

## S3: the voxel raycast walks the grid cell by cell and reports the first solid block it hits,
## with the face it entered through and the empty cell in front of that face (D72).
##
## Run: godot --headless --path . --script res://tests/voxel_raycast_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var empty := func(_x: int, _y: int, _z: int) -> int: return BlockTable.AIR
	_check("a ray into empty space hits nothing",
		VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, 1), 6.0, empty).is_empty())

	var wall := func(x: int, y: int, z: int) -> int:
		return BlockTable.STONE if z == 2 and y == 0 and x >= -2 and x <= 2 else BlockTable.AIR
	var hit := VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, 1), 6.0, wall)
	_check("a ray along +z hits the block in front", hit.get("block") == Vector3i(0, 0, 2), str(hit))
	_check("the hit face points back at the ray", hit.get("normal") == Vector3i(0, 0, -1), str(hit))
	_check("the previous cell is the empty one before the face",
		hit.get("previous") == Vector3i(0, 0, 1), str(hit))
	_check("the distance is measured along the ray", is_equal_approx(float(hit.get("distance", -1.0)), 1.5),
		"got %s" % str(hit.get("distance")))

	var behind := VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, -1), 6.0, wall)
	_check("a ray away from the wall hits nothing", behind.is_empty())

	var floor_lookup := func(x: int, y: int, z: int) -> int:
		return BlockTable.GRASS if y == 0 and x == 3 and z == 3 else BlockTable.AIR
	var down := VoxelRaycast.cast(Vector3(3.5, 5.5, 3.5), Vector3(0, -1, 0), 10.0, floor_lookup)
	_check("a ray straight down hits the floor", down.get("block") == Vector3i(3, 0, 3), str(down))
	_check("the floor face points up", down.get("normal") == Vector3i(0, 1, 0), str(down))
	_check("the cell above the floor is where a block would go",
		down.get("previous") == Vector3i(3, 1, 3), str(down))

	var far := VoxelRaycast.cast(Vector3(0.5, 5.5, 3.5), Vector3(0, -1, 0), 2.0, floor_lookup)
	_check("a block past the reach is not hit", far.is_empty())

	var out_of_reach := func(x: int, y: int, z: int) -> int:
		return BlockTable.STONE if x == 10 and y == 0 and z == 0 else BlockTable.AIR
	_check("a wall ten blocks away is out of reach",
		VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(1, 0, 0), 6.0, out_of_reach).is_empty())

	var inside := func(x: int, y: int, z: int) -> int:
		return BlockTable.STONE if x == 0 and y == 0 and z == 0 else BlockTable.AIR
	var stuck := VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, 1), 6.0, inside)
	_check("a ray starting inside a block hits that block",
		stuck.get("block") == Vector3i(0, 0, 0), str(stuck))
	_check("a ray starting inside a block has no entry face",
		stuck.get("normal") == Vector3i.ZERO and is_zero_approx(float(stuck.get("distance", -1.0))),
		str(stuck))

	# A 45-degree ray toward a wall at x=3 hits the wall's -x face.
	var east_wall := func(x: int, y: int, z: int) -> int:
		return BlockTable.STONE if x == 3 and y == 0 else BlockTable.AIR
	var diagonal := VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(1, 0, 1).normalized(), 10.0, east_wall)
	_check("a diagonal ray hits the wall it reaches", diagonal.get("block", Vector3i(0, 0, 0)).x == 3,
		str(diagonal))
	_check("a diagonal ray enters the wall's west face",
		diagonal.get("normal") == Vector3i(-1, 0, 0), str(diagonal))
	_check("the previous cell of a diagonal hit is empty",
		east_wall.call(diagonal.get("previous", Vector3i.ZERO).x,
			diagonal.get("previous", Vector3i.ZERO).y,
			diagonal.get("previous", Vector3i.ZERO).z) == BlockTable.AIR)

	# Negative coordinates: from x=-0.5 the voxel is -1.
	var west_lookup := func(x: int, y: int, z: int) -> int:
		return BlockTable.STONE if x == -3 and y == 0 and z == 0 else BlockTable.AIR
	var west := VoxelRaycast.cast(Vector3(-0.5, 0.5, 0.5), Vector3(-1, 0, 0), 6.0, west_lookup)
	_check("a ray into negative coordinates hits the right voxel",
		west.get("block") == Vector3i(-3, 0, 0), str(west))
	_check("the negative hit's previous cell is on the near side",
		west.get("previous") == Vector3i(-2, 0, 0), str(west))

	var water_lookup := func(x: int, y: int, z: int) -> int:
		return BlockTable.WATER if x == 0 and y == 0 and z == 2 else BlockTable.AIR
	_check("a ray passes through water to what is behind it",
		VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, 1), 6.0, water_lookup).is_empty())
	var leaves_lookup := func(x: int, y: int, z: int) -> int:
		return BlockTable.LEAVES if x == 0 and y == 0 and z == 2 else BlockTable.AIR
	_check("a ray stops at leaves",
		VoxelRaycast.cast(Vector3(0.5, 0.5, 0.5), Vector3(0, 0, 1), 6.0, leaves_lookup).get("block")
		== Vector3i(0, 0, 2))

	_finish()


func _finish() -> void:
	print("voxel_raycast_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

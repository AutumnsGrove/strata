extends SceneTree

## D124: only chunks within `collision_distance` of the player carry collision shapes. Moving
## gives it to the chunks that come near and takes it from the ones left behind.

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := World.new()
	world.setup(1, 4)
	world.load_budget_ms = 0.0
	world.collision_distance = 2
	root.add_child(world)
	await process_frame
	world.update_around(Vector3(8.0, 70.0, 8.0))
	world.flush()
	_check("the chunk underfoot has collision", _shapes(world, Vector2i(0, 0)) > 0)
	_check("the edge of the collision ring has it", _shapes(world, Vector2i(2, 0)) > 0)
	_check("a chunk beyond it has none", _shapes(world, Vector2i(3, 0)) == 0)
	_check("that chunk still renders", not world.view_at(Vector2i(3, 0)).find_children(
		"*", "MeshInstance3D", false, false).is_empty())
	var expected := _shapes(world, Vector2i(0, 0))

	world.update_around(Vector3(3.0 * 16.0 + 8.0, 70.0, 8.0))
	world.flush()
	_check("a chunk that came near gains collision", _shapes(world, Vector2i(3, 0)) > 0)
	_check("a chunk left behind loses it", _shapes(world, Vector2i(0, 0)) == 0)

	world.update_around(Vector3(8.0, 70.0, 8.0))
	world.flush()
	_check("returning restores the same shapes, not doubles",
		_shapes(world, Vector2i(0, 0)) == expected,
		"got %d, want %d" % [_shapes(world, Vector2i(0, 0)), expected])

	# An edit far from the player rebuilds the mesh and stays without collision.
	var surface: int = world.data.gen.height_at(3 * 16 + 8, 8)
	world.set_block(3 * 16 + 8, surface + 1, 8, BlockTable.STONE)
	_check("editing a far chunk adds no collision", _shapes(world, Vector2i(3, 0)) == 0)

	# Priming must leave solid ground at once, even for a view that already exists.
	world.prime(Vector3(3.0 * 16.0 + 8.0, 70.0, 8.0), 1)
	_check("priming gives existing views collision immediately", _shapes(world, Vector2i(3, 0)) > 0)

	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _shapes(world: World, position: Vector2i) -> int:
	var view := world.view_at(position)
	if view == null:
		return 0
	return view.find_children("*", "CollisionShape3D", true, false).size()


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("ok   " + label)
	else:
		failed += 1
		print("FAIL %s %s" % [label, detail])

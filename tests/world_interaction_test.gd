extends SceneTree

## S3: break and place by raycast (D72, D74). The camera aims at a block, left click breaks it,
## right click puts the selected block into the empty cell in front of the hit face, and a block
## is never placed where the player is standing.
##
## Run: godot --headless --path . --script res://tests/world_interaction_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := World.new()
	world.setup(1, 2)
	world.load_budget_ms = 0.0
	root.add_child(world)
	await process_frame
	var spawn := Vector3(8.0, 70.0, 8.0)
	world.prime(spawn, 1)
	world.flush()

	var camera := Camera3D.new()
	root.add_child(camera)
	var surface := world.data.gen.height_at(8, 8)
	camera.position = Vector3(8.5, float(surface + 4), 8.5)
	camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	await process_frame

	var inventory := Inventory.creative_default()
	var interaction := WorldInteraction.new()
	interaction.world = world
	interaction.camera = camera
	interaction.inventory = inventory
	root.add_child(interaction)
	await process_frame

	var hit := interaction.target()
	_check("aiming straight down targets the surface block",
		hit.get("block") == Vector3i(8, surface, 8), str(hit))
	_check("the targeted face points up", hit.get("normal") == Vector3i(0, 1, 0), str(hit))
	_check("the empty cell above is where a block would go",
		hit.get("previous") == Vector3i(8, surface + 1, 8), str(hit))

	_check("breaking the targeted block succeeds", interaction.break_targeted())
	_check("the broken block is gone", world.get_block(8, surface, 8) == BlockTable.AIR)
	var under := interaction.target()
	_check("the next target is the block underneath",
		under.get("block") == Vector3i(8, surface - 1, 8), str(under))

	_check("placing the selected block succeeds", interaction.place_selected())
	_check("the placed block is grass", world.get_block(8, surface, 8) == BlockTable.GRASS)
	inventory.select(3)
	_check("the third slot is cobble", inventory.selected_block() == BlockTable.COBBLE)
	interaction.break_targeted()
	_check("placing puts the newly selected block",
		interaction.place_selected() and world.get_block(8, surface, 8) == BlockTable.COBBLE)

	# The player's own space cannot be built into.
	var body := Node3D.new()
	root.add_child(body)
	body.position = Vector3(8.5, float(surface), 8.5)
	interaction.body = body
	interaction.break_targeted()
	_check("placing into the player's cell is refused", not interaction.place_selected())
	_check("the player's cell stays air", world.get_block(8, surface, 8) == BlockTable.AIR)
	body.position = Vector3(30.5, float(surface), 30.5)
	_check("placing works once the player has moved away",
		interaction.place_selected() and world.get_block(8, surface, 8) == BlockTable.COBBLE)

	# The empty slot places nothing.
	interaction.break_targeted()
	inventory.select(8)
	_check("the empty slot holds air", inventory.selected_block() == BlockTable.AIR)
	_check("the empty slot places nothing", not interaction.place_selected())
	_check("the cell stays air", world.get_block(8, surface, 8) == BlockTable.AIR)

	# S7: right-clicking inside a valid frame holding a frame block ignites it instead of placing
	# a block (D107), and breaking the ring or filling a portal puts the portal out.
	var frame_x := 12
	var frame_y := 90
	var frame_z := 12
	for row in range(-1, 4):
		for col in range(-1, 3):
			var edge := row == -1 or row == 3 or col == -1 or col == 2
			if edge:
				world.set_block(frame_x + col, frame_y + row, frame_z, BlockTable.DARK_BRICK)
	inventory.assign(BlockTable.DARK_BRICK, 0)
	inventory.select(0)
	camera.position = Vector3(13.5, 94.5, 15.5)
	camera.look_at(Vector3(13.5, 90.5, 12.5), Vector3.UP)
	await process_frame
	var inside_target := interaction.target()
	_check("aiming into the frame through its opening targets its bottom ring",
		inside_target.get("block") == Vector3i(13, 89, 12)
		and inside_target.get("previous") == Vector3i(13, 90, 12), str(inside_target))
	_check("right-clicking inside holding dark brick ignites the frame",
		interaction.place_selected())
	var lit_ok := true
	for y in range(90, 93):
		for x in range(12, 14):
			if world.get_block(x, y, frame_z) != BlockTable.PORTAL:
				lit_ok = false
	_check("the frame's opening fills with portal blocks", lit_ok)
	_check("no brick was placed inside the opening",
		world.get_block(13, 90, frame_z) == BlockTable.PORTAL)
	_check("right-clicking a lit frame with dark brick keeps it lit and places nothing",
		interaction.place_selected() and world.get_block(13, 90, frame_z) == BlockTable.PORTAL
		and world.get_block(13, 94, frame_z) == BlockTable.AIR)
	inventory.assign(BlockTable.STONE, 0)
	_check("placing a solid block into a lit portal succeeds", interaction.place_selected())
	_check("the placed stone replaced the portal block",
		world.get_block(13, 90, frame_z) == BlockTable.STONE)
	_check("the rest of that portal went out",
		world.get_block(12, 91, frame_z) == BlockTable.AIR
		and world.get_block(13, 92, frame_z) == BlockTable.AIR)

	# Light the frame again, then break a ring block: the portal goes out.
	world.set_block(13, 90, frame_z, BlockTable.AIR)
	inventory.assign(BlockTable.DARK_BRICK, 0)
	inventory.select(0)
	camera.position = Vector3(13.5, 94.5, 15.5)
	camera.look_at(Vector3(13.5, 90.5, 12.5), Vector3.UP)
	await process_frame
	_check("the frame can be lit again", interaction.place_selected()
		and world.get_block(13, 90, frame_z) == BlockTable.PORTAL)
	camera.position = Vector3(13.5, 97.5, 12.5)
	camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	await process_frame
	var ring_hit := interaction.target()
	_check("aiming down at the ring targets a frame block",
		ring_hit.get("block") == Vector3i(13, 93, 12), str(ring_hit))
	_check("breaking the ring block succeeds", interaction.break_targeted())
	_check("breaking a frame block puts the lit portal out",
		world.get_block(13, 90, frame_z) == BlockTable.AIR
		and world.get_block(12, 91, frame_z) == BlockTable.AIR)

	# Out of reach: nothing to break or place.
	inventory.select(0)
	camera.position = Vector3(8.5, float(surface + 20), 8.5)
	_check("a block out of reach is not targeted", interaction.target().is_empty())
	_check("breaking nothing does nothing", not interaction.break_targeted())
	_check("placing with nothing targeted does nothing", not interaction.place_selected())

	# Aiming from inside a block has no face to place against.
	camera.position = Vector3(8.5, 10.5, 8.5)
	camera.rotation = Vector3.ZERO
	var inside := interaction.target()
	_check("a camera inside a block targets it with no face", inside.get("normal") == Vector3i.ZERO,
		str(inside))
	_check("nothing is placed against a zero face", not interaction.place_selected())

	var no_camera := WorldInteraction.new()
	no_camera.world = world
	root.add_child(no_camera)
	await process_frame
	_check("an interaction with no camera targets nothing", no_camera.target().is_empty())
	var bare := WorldInteraction.new()
	_check("an interaction with no world targets nothing", bare.target().is_empty())
	bare.free()

	interaction.queue_free()
	no_camera.queue_free()
	body.queue_free()
	camera.queue_free()
	world.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("world_interaction_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

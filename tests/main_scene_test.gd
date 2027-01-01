extends SceneTree

## S4: the main scene opens on the world list, starts a world created there, streams it in a lit
## sky with the moving sun and a wired day/night driver, stands the player on the surface at the
## origin (D47), wires the HUD, held item and break/place, and saves the world's edits on the
## autosave timer so a reload brings them back (D87, D92).
##
## Run: godot --headless --path . --script res://tests/main_scene_test.gd

const SCENE := "res://scenes/main.tscn"
const TEMP_SETTINGS := "user://main_scene_test_settings.tmp"
const TEMP_WORLDS := "user://main_scene_test_worlds.tmp"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load(SCENE) as PackedScene
	_check("the main scene loads", packed != null)
	if packed == null:
		_finish()
		return
	_remove(TEMP_SETTINGS)
	_wipe(TEMP_WORLDS)
	var main := packed.instantiate() as Node3D
	main.set("settings_path", TEMP_SETTINGS)
	main.set("world_store_path", TEMP_WORLDS)
	root.add_child(main)
	await process_frame
	await process_frame

	var env := main.get_node_or_null("Environment") as WorldEnvironment
	_check("the scene has a WorldEnvironment", env != null)
	if env != null and env.environment != null:
		_check("the sky is the background", env.environment.background_mode == Environment.BG_SKY)
		_check("the environment has a sky", env.environment.sky != null)

	var sun := main.get_node_or_null("Sun") as DirectionalLight3D
	var moon := main.get_node_or_null("Moon") as DirectionalLight3D
	_check("the scene has a sun and a moon", sun != null and moon != null)
	if sun != null:
		_check("the sun casts shadows", sun.shadow_enabled)
		_check("the sun is up at the starting morning", sun.light_energy > 0.5,
			"energy %f" % sun.light_energy)
	if moon != null:
		_check("the moon is off at the starting morning", is_zero_approx(moon.light_energy))

	var driver := main.get_node_or_null("DayNight") as DayNight
	_check("the scene has a DayNight driver", driver != null)
	if driver != null:
		_check("the driver is wired to the sun", driver.sun == sun)
		_check("the driver is wired to the moon", driver.moon == moon)
		_check("the driver is wired to the environment", driver.world_environment == env)
		_check("the driver advances on its own in the game", driver.auto_advance)
		_check("the clock starts in the morning",
			driver.time >= driver.start_time - 0.01 and driver.time < driver.start_time + 5.0,
			"time %f" % driver.time)

	# The game opens on the world list, with no world running yet.
	_check("the scene opens on the world list", main.world_list != null and main.world == null)
	_check("no world is active yet", main.meta.is_empty())
	var world_list := main.get_node_or_null("WorldList") as WorldList
	_check("the world list is in the tree", world_list != null)
	if world_list != null:
		_check("an empty store shows the empty message", world_list.empty_label.visible)
		world_list.name_field.text = "Test World"
		world_list.seed_field.text = "2"
		world_list.create_button.pressed.emit()   # creates and chooses the world
		await process_frame
		await process_frame
		await physics_frame
		await physics_frame

	_check("choosing a world starts it", main.world != null and not main.meta.is_empty())
	_check("the started world is the created one", main.meta.get("id") == "test-world",
		str(main.meta))
	var stream_world := main.get_node_or_null("World") as World
	_check("the scene has a world", stream_world != null and stream_world == main.world)
	if stream_world == null:
		_finish()
		return
	_check("the world uses the chosen seed", stream_world.seed == 2, "seed %d" % stream_world.seed)
	_check("the world streamed the chunks around spawn", stream_world.views.size() >= 9,
		"got %d views" % stream_world.views.size())
	var spawn_view := stream_world.view_at(Vector2i.ZERO)
	_check("the spawn chunk is streamed in", spawn_view != null)
	if spawn_view != null:
		_check("the spawn chunk sits at the origin",
			spawn_view.position.is_equal_approx(Vector3.ZERO))
		_check("the spawn chunk renders its sections",
			not spawn_view.find_children("*", "MeshInstance3D", true, false).is_empty())
		var body := spawn_view.get_node_or_null("Body") as StaticBody3D
		_check("the spawn chunk has collision", body != null and body.collision_layer == 1)
	_check("the spawn column is dry land",
		not stream_world.data.gen.is_lake(0, 0)
		and stream_world.data.gen.surface_block(0, 0) == BlockTable.GRASS)
	_check("the world list is gone once a world runs", main.get_node_or_null("WorldList") == null)

	var player := main.get_node_or_null("Player") as Player
	_check("the scene has a player", player != null)
	if player != null:
		_check("the player starts first person", not player.third_person)
		_check("the player starts on foot", not player.flying)
		var spawn_y := float(stream_world.data.gen.height_at(0, 0) + 1)
		_check("the player spawns on the surface at the origin",
			absf(player.position.x - 0.5) < 0.01 and absf(player.position.z - 0.5) < 0.01
			and absf(player.position.y - spawn_y) < 0.05,
			"at %s" % player.position)
		_check("the player is standing on the world", player.is_on_floor(),
			"y %f" % player.position.y)
		_check("the player spawns facing the lake", is_equal_approx(player.yaw, main.SPAWN_YAW),
			"yaw %f" % player.yaw)
		var camera := player.get_node_or_null("CameraPivot/SpringArm/Camera") as Camera3D
		_check("the player camera is current", camera != null and camera.current)

	# The HUD and the break/place interaction are wired to the world and the player.
	var hud := main.get_node_or_null("Hud") as Hud
	_check("the scene has a HUD", hud != null)
	var interaction := main.get_node_or_null("Interaction") as WorldInteraction
	_check("the scene has a break/place interaction", interaction != null)
	if hud != null and interaction != null and player != null:
		_check("the HUD shows nine slots", hud.slot_labels.size() == 9)
		_check("the interaction is wired to the world", interaction.world == stream_world)
		_check("the interaction aims through the player camera", interaction.camera == player.camera)
		_check("the interaction keeps the player's space clear", interaction.body == player)
		_check("the interaction places the hotbar slot's block", interaction.inventory == hud.inventory)
		player.pitch = -player.pitch_limit
		player.look(Vector2.ZERO)
		var surface := stream_world.data.gen.height_at(0, 0)
		var aimed := interaction.target()
		_check("looking down targets the ground under the player",
			aimed.get("block") == Vector3i(0, surface, 0), str(aimed))
		_check("breaking the ground succeeds", interaction.break_targeted())
		_check("the ground block is gone", stream_world.get_block(0, surface, 0) == BlockTable.AIR)
		var below := interaction.target()
		_check("the next target is the block under the hole",
			below.get("block") == Vector3i(0, surface - 1, 0), str(below))
		_check("placing fills the hole back in", interaction.place_selected())
		_check("the placed block is the selected grass",
			stream_world.get_block(0, surface, 0) == BlockTable.GRASS)

	# S9: the mode starts from the world's metadata and switches live (D116).
	_check("the world starts in creative", main.mode == ModeTable.CREATIVE, main.mode)
	_check("the hud names the mode", hud != null and hud.mode_label != null
		and hud.mode_label.text == "Creative")
	_check("the player may fly in creative", player.can_fly)
	_check("an unknown mode is refused", not main.set_mode("adventure")
		and main.mode == ModeTable.CREATIVE)
	_check("the toggle_mode action is mapped", InputMap.has_action("toggle_mode"))
	_check("switching to the current mode changes nothing", not main.set_mode(ModeTable.CREATIVE))
	player.toggle_fly()
	_check("the player can be flying before the switch", player.flying)
	_check("toggling the mode enters survival", main.toggle_mode()
		and main.mode == ModeTable.SURVIVAL, main.mode)
	_check("the world's metadata follows the mode", main.meta.get("mode") == "survival",
		str(main.meta.get("mode")))
	_check("the mode is saved into world.json at once",
		main.store.load_meta("test-world").get("mode") == "survival",
		str(main.store.load_meta("test-world").get("mode")))
	_check("the hud follows the mode", hud != null and hud.mode_label != null
		and hud.mode_label.text == "Survival")
	_check("the interaction follows the mode", interaction != null
		and interaction.mode == ModeTable.SURVIVAL)
	_check("flying is turned off in survival", not player.can_fly and not player.flying)
	_check("toggling back returns to creative", main.toggle_mode()
		and main.mode == ModeTable.CREATIVE and player.can_fly
		and interaction.mode == ModeTable.CREATIVE)
	var mode_event := InputEventAction.new()
	mode_event.action = "toggle_mode"
	mode_event.pressed = true
	main._unhandled_input(mode_event)
	_check("the toggle_mode event switches the mode", main.mode == ModeTable.SURVIVAL)
	main.toggle_mode()

	# S9 (D118): Escape opens the pause screen, pauses the tree, and Back to Game or Escape again
	# resumes.
	_check("the world has a hidden pause menu",
		main.pause_menu != null and not main.pause_menu.is_open)
	var esc_event := InputEventAction.new()
	esc_event.action = "ui_cancel"
	esc_event.pressed = true
	main._unhandled_input(esc_event)
	_check("Escape opens the pause menu", main.pause_menu.is_open
		and main.pause_menu.visible and main.get_tree().paused,
		"open %s paused %s" % [str(main.pause_menu.is_open), str(main.get_tree().paused)])
	_check("opening the pause menu again is refused", not main.open_pause())
	main.pause_menu._unhandled_input(esc_event)
	_check("Escape again closes the pause menu and unpauses",
		not main.pause_menu.is_open and not main.get_tree().paused)
	main._unhandled_input(esc_event)
	main.pause_menu.resume_button.pressed.emit()
	_check("Back to Game closes the pause menu and unpauses",
		not main.pause_menu.is_open and not main.get_tree().paused)

	# The held-item preview hangs off the player camera and follows the hotbar.
	var held := player.get_node_or_null("CameraPivot/SpringArm/Camera/HeldItem") as HeldItem
	_check("the scene has a held-item preview", held != null)
	if held != null and hud != null:
		_check("the held item is wired to the inventory", held.inventory == hud.inventory)
		_check("the held item starts on the grass block",
			held.mesh_instance != null and held.mesh_instance.mesh != null
			and held.mesh_instance.visible)
		hud.inventory.select(3)
		_check("the held item follows the selection",
			held.mesh_instance != null and held.mesh_instance.mesh != null)
		player.toggle_view()
		await process_frame
		await process_frame
		_check("the held item hides in third person",
			held.mesh_instance != null and not held.mesh_instance.visible)
		player.toggle_view()
		await process_frame
		await process_frame
		_check("the held item returns in first person",
			held.mesh_instance != null and held.mesh_instance.visible)
		hud.inventory.select(0)

	# Edits mark the world dirty; the autosave writes them to the world's folder.
	var surface := stream_world.data.gen.height_at(0, 0)
	main.save_world()
	_check("saving the world clears the dirty flag", not main.dirty)
	stream_world.set_block(2, surface + 1, 2, BlockTable.COBBLE)
	var hole_x := 5
	var hole_surface := stream_world.data.gen.height_at(hole_x, 5)
	stream_world.set_block(hole_x, hole_surface, 5, BlockTable.AIR)
	_check("an edit marks the world dirty", main.dirty)
	_check("the autosave timer has not fired yet", main.autosave_elapsed < main.AUTOSAVE_SECONDS)
	main._process(main.AUTOSAVE_SECONDS)
	_check("the autosave clears the dirty flag", not main.dirty)
	var saved: Dictionary = main.store.load_edits("test-world")
	_check("the autosave wrote the edits", bool(saved.get("ok", false))
		and not (saved.get("dimensions", {}) as Dictionary).is_empty(), str(saved))
	_check("the world's metadata is on disk", not main.store.load_meta("test-world").is_empty())

	# Reloading the world from its folder brings the edits and the inventory back (D116).
	main.inventory.add(BlockTable.MACHINE, 2)
	_check("saving the world with a new stack succeeds", main.save_world())
	var saved_meta: Dictionary = main.store.load_meta("test-world")
	main.start_world(saved_meta)
	await process_frame
	await process_frame
	_check("reloading starts a fresh world", main.world != null and main.world != stream_world)
	_check("the inventory survives a reload", main.inventory != null
		and main.inventory.total_of(BlockTable.MACHINE) == 2,
		"machine %d" % (main.inventory.total_of(BlockTable.MACHINE) if main.inventory != null else -1))
	if main.world != null:
		_check("the broken ground is still broken",
			main.world.get_block(hole_x, hole_surface, 5) == BlockTable.AIR)
		_check("the placed cobble is still there",
			main.world.get_block(2, surface + 1, 2) == BlockTable.COBBLE)

		# S7: a lit portal carries the player to the dark dimension at the same x/z and back,
		# with the dark atmosphere applied and both dimensions' edits saved (D107).
		var portal_world: World = main.world
		var built := Portal.build_portal(portal_world.data, 4, 4)
		_check("a portal can be built in the overworld", bool(built.get("built", false)),
			str(built))
		var portal_cell: Vector3i = built["cell"]
		player.position = Vector3(float(portal_cell.x) + 0.5, float(portal_cell.y),
			float(portal_cell.z) + 0.5)
		main.portal_armed = true
		main._process(0.0)
		_check("stepping into the portal moves the player to the dark dimension",
			portal_world.dimension_id == DimensionTable.DARK, portal_world.dimension_id)
		_check("the dark dimension's data is active",
			portal_world.data.dimension_id == DimensionTable.DARK
			and portal_world.data.gen is RuinGen)
		var live_hud: Hud = main.hud
		_check("the HUD names the dark dimension",
			live_hud != null and live_hud.dimension_label != null
			and live_hud.dimension_label.text == "The Dark",
			live_hud.dimension_label.text if live_hud != null and live_hud.dimension_label != null else "")
		_check("the sun and moon are off in the dark dimension",
			sun != null and not sun.visible and is_zero_approx(sun.light_energy)
			and moon != null and not moon.visible and is_zero_approx(moon.light_energy))
		var glow := main.get_node_or_null("DarkGlow") as DirectionalLight3D
		_check("the dark dimension is lit by its dim fixed glow",
			glow != null and glow.visible and is_zero_approx(glow.light_energy
				- float(DimensionTable.record(DimensionTable.DARK)["glow_energy"])))
		_check("the day/night clock is suspended in the dark dimension",
			driver != null and driver.override_lighting)
		if env != null and env.environment != null:
			_check("the dark dimension's ambient and fog are applied",
				is_equal_approx(env.environment.ambient_light_energy,
					float(DimensionTable.record(DimensionTable.DARK)["ambient_energy"]))
				and env.environment.fog_enabled)
		_check("the player landed clear of the arrival portal",
			not Portal.touches_portal(portal_world.data, player.position, 0.3, 1.8),
			str(player.position))
		_check("the arrival portal stands at the same x/z in the dark dimension",
			not Portal.find_lit_near(portal_world.data, portal_cell.x, portal_cell.z).is_empty())
		_check("the dark world streamed around the landing",
			not portal_world.views.is_empty()
			and portal_world.center == World.chunk_of(player.position))
		_check("the arrival portal's edits mark the world dirty", main.dirty)
		main.save_world()
		var both_saved: Dictionary = main.store.load_edits("test-world")
		var saved_dims: Dictionary = both_saved.get("dimensions", {})
		_check("the save writes both dimensions' edits",
			bool(both_saved.get("ok", false))
			and saved_dims.has(DimensionTable.OVERWORLD)
			and saved_dims.has(DimensionTable.DARK), str(saved_dims.keys()))

		# Water edits already in the destination dimension must wake on arrival (pi-review fix):
		# put a water source near the return portal while the overworld is inactive.
		var ow_data: WorldData = portal_world.datas[DimensionTable.OVERWORLD]
		var source := Vector3i(-1, 0, -1)
		var ow_ground := 0
		for oz in range(0, 14):
			for ox in range(0, 14):
				var high: int = ow_data.gen.height_at(ox, oz)
				if high != ow_data.gen.height_at(ox + 1, oz):
					continue
				if ow_data.gen.block_at(ox, high + 1, oz) != BlockTable.AIR:
					continue
				if ow_data.gen.block_at(ox + 1, high + 1, oz) != BlockTable.AIR:
					continue
				source = Vector3i(ox, high + 1, oz)
				ow_ground = high
				break
			if source.x >= 0:
				break
		_check("found flat dry ground for the waiting water", source.x >= 0, str(source))
		ow_data.set_block(source.x, source.y, source.z, BlockTable.WATER)

		# The dark portal sends the player back to the overworld near the first portal.
		var dark_portal := Portal.find_lit_near(portal_world.data, portal_cell.x, portal_cell.z)
		var dark_cell: Vector3i = dark_portal["cell"]
		player.position = Vector3(float(dark_cell.x) + 0.5, float(dark_cell.y),
			float(dark_cell.z) + 0.5)
		main.portal_armed = true
		main._process(0.0)
		_check("stepping into the dark portal returns to the overworld",
			portal_world.dimension_id == DimensionTable.OVERWORLD, portal_world.dimension_id)
		_check("the sun comes back in the overworld",
			sun != null and sun.visible and driver != null and not driver.override_lighting)
		_check("the HUD names the overworld again",
			live_hud != null and live_hud.dimension_label != null
			and live_hud.dimension_label.text == "Overworld")
		_check("the return landing is clear of portals",
			not Portal.touches_portal(portal_world.data, player.position, 0.3, 1.8),
			str(player.position))
		_check("returning lands near the original x/z",
			absf(player.position.x - (float(portal_cell.x) + 0.5)) < 2.0
			and absf(player.position.z - (float(portal_cell.z) + 0.5)) < 2.0,
			str(player.position))
		var overworld_sim: WaterSim = portal_world.waters[DimensionTable.OVERWORLD]
		_check("arrival wakes water edits already in the destination",
			overworld_sim.pending_count() > 0, "pending %d" % overworld_sim.pending_count())
		var spread_guard := 0
		while overworld_sim.pending_count() > 0 and spread_guard < 20:
			portal_world.tick_water()
			spread_guard += 1
		_check("the waiting water spreads after arrival",
			portal_world.get_block(source.x + 1, source.y, source.z) == BlockTable.water_id(1),
			"got %d" % portal_world.get_block(source.x + 1, source.y, source.z))

	# Returning to the list saves unsaved edits first (D95).
	if main.world != null:
		var edit_y: int = main.world.data.gen.height_at(6, 6)
		main.world.set_block(6, edit_y, 6, BlockTable.AIR)
		_check("an edit in the reloaded world marks it dirty", main.dirty)
		main._unhandled_input(esc_event)
		_check("Escape opens the pause menu over the reloaded world", main.pause_menu != null
			and main.pause_menu.is_open and main.get_tree().paused)
		main.pause_menu.return_button.pressed.emit()
		await process_frame
		_check("Save and Return to World List leaves the world and unpauses",
			main.world == null and main.world_list != null and not main.get_tree().paused)
		_check("returning to the list saves the edits", not main.dirty)
		var after_return: Dictionary = main.store.load_edits("test-world")
		var restored := WorldData.new(2)
		restored.load_edits((after_return.get("dimensions", {}) as Dictionary)
			.get(DimensionTable.OVERWORLD, {}))
		_check("the edit made before returning is on disk",
			restored.get_block(6, edit_y, 6) == BlockTable.AIR)
	else:
		main.show_world_list()
		await process_frame
	_check("the world list shows the saved world", main.world_list != null
		and main.world_list.load_buttons.size() == 1,
		"rows %d" % (main.world_list.load_buttons.size() if main.world_list != null else -1))
	if main.world_list != null and main.world_list.row_labels.size() == 1:
		_check("the saved row shows the name and seed",
			main.world_list.row_labels[0].text.find("Test World") >= 0
			and main.world_list.row_labels[0].text.find("2") >= 0,
			main.world_list.row_labels[0].text)

	# S9: a survival world starts empty and on foot (D116).
	if main.world_list != null and main.world_list.row_labels.size() == 1:
		var survival_meta: Dictionary = main.store.create({"name": "Survival Test", "seed": 2,
			"terrain": "hills", "mode": "survival", "keep_inventory": false})
		main.start_world(survival_meta)
		await process_frame
		await process_frame
		_check("a survival world starts in survival", main.mode == ModeTable.SURVIVAL)
		_check("a survival world starts with an empty inventory",
			main.inventory != null and main.inventory.selected_item() == 0
			and main.inventory.total_of(BlockTable.GRASS) == 0)
		var survival_player := main.get_node_or_null("Player") as Player
		_check("a survival player cannot fly",
			survival_player != null and not survival_player.can_fly)
		_check("a survival hud names the mode", main.hud != null and main.hud.mode_label != null
			and main.hud.mode_label.text == "Survival")
		_check("a survival hud is wired to the inventory",
			main.hud != null and main.hud.inventory == main.inventory)
		main.inventory.add(BlockTable.DIRT, 4)
		_check("saving the survival world succeeds", main.save_world())
		var survival_saved: Dictionary = main.store.load_meta("survival-test")
		main.start_world(survival_saved)
		await process_frame
		_check("a survival world reloads in survival", main.mode == ModeTable.SURVIVAL,
			main.mode)
		_check("a survival inventory survives a reload", main.inventory != null
			and main.inventory.total_of(BlockTable.DIRT) == 4)
		_check("a reloaded survival player still cannot fly",
			(main.get_node_or_null("Player") as Player).can_fly == false)
		main.show_world_list()
		await process_frame
		main.store.delete("survival-test")

	# Saving the window geometry on close round-trips through the injected settings path.
	main.call("save_window_settings")
	var settings := WindowSettings.load_from(TEMP_SETTINGS)
	var window := main.get_window()
	_check("saving window settings writes the current size",
		settings["size"] == Vector2i(maxi(window.size.x, WindowSettings.MIN_SIZE.x),
			maxi(window.size.y, WindowSettings.MIN_SIZE.y)),
		"saved %s, window %s" % [settings["size"], window.size])
	_check("saving window settings records a position", settings["has_position"])
	_remove(TEMP_SETTINGS)

	main.queue_free()
	await process_frame
	_wipe(TEMP_WORLDS)
	_finish()


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _wipe(dir: String) -> void:
	var absolute := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	var access := DirAccess.open(absolute)
	if access == null:
		return
	for name in access.get_directories():
		_wipe(dir + "/" + name)
	for name in access.get_files():
		DirAccess.remove_absolute(absolute + "/" + name)
	DirAccess.remove_absolute(absolute)


func _finish() -> void:
	print("main_scene_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

extends Node3D

## Strata's root. S4/S7: restores the window's remembered size and position (D43), opens on the
## world list (D28, D87, D91), and when a world is chosen streams it around the player (D70),
## spawns the player on the surface at the origin (D47), wires the hotbar HUD, the held-item
## preview and break/place interaction (D74, D75, D80), persists the world's edits on an autosave
## timer and on quit (D92), and runs the two dimensions (D107): the active dimension's atmosphere
## is applied from its record, and standing in a lit portal carries the player to the other
## dimension at the same x/z, finding or building a portal there. S9 (D116) starts the world in
## the mode its metadata names, with the matching starting inventory, and M switches between
## creative and survival in the running world. Escape opens the pause screen (D118): Back to
## Game, Save and Return to World List, or Quit to Desktop.

const PRIME_RADIUS := 2
## D47 puts the player at the origin; seed 2's lake is to the south-west, so spawn faces it.
const SPAWN_YAW := 3.0 * PI / 4.0
const AUTOSAVE_SECONDS := 30.0
## The player's collision box for portal overlap: same capsule width and height as the body.
const BODY_HALF_WIDTH := 0.3
const BODY_HEIGHT := 1.8
## Chunks loaded synchronously around an arrival point before streaming takes over.
const ARRIVAL_PRIME_RADIUS := 1
## S8/D112 underwater look: cool blue-green fog, tinted ambient and a screen tint while the camera
## sits below a water surface.
const UNDERWATER_FOG_COLOR := Color(0.06, 0.27, 0.34)
const UNDERWATER_FOG_DENSITY := 0.12
const UNDERWATER_AMBIENT := Color(0.32, 0.52, 0.58)

## Injected so a test can write somewhere harmless instead of the real user://settings and worlds.
@export var settings_path: String = WindowSettings.DEFAULT_PATH
@export var world_store_path: String = WorldStore.DEFAULT_DIR

var booted := false
var store: WorldStore
## The active world's metadata (with its `id`), or {} while the world list is showing.
var meta: Dictionary = {}
## The active world's game mode (D116): creative or survival.
var mode: String = ModeTable.CREATIVE
## The active world's item stacks, hotbar slots 0–8 and pack 9–35.
var inventory: Inventory
var world: World
var hud: Hud
var interaction: WorldInteraction
var held: HeldItem
var world_list: WorldList
var pause_menu: PauseMenu
var dirty := false
var autosave_elapsed := 0.0
## True once the player has been clear of any portal block, so stepping through fires once and
## the arrival never bounces straight back (D107).
var portal_armed := true
## True while the camera is inside a water block in the active dimension (D112).
var underwater := false


func _ready() -> void:
	booted = true
	var window := get_window()
	if window != null:
		WindowSettings.apply_to_window(window, settings_path)
	store = WorldStore.new(world_store_path)
	show_world_list()


## Close any running world and show the D28 world list. Unsaved edits are saved first (D95).
func show_world_list() -> void:
	if world != null and dirty:
		save_world()
	_close_world()
	world_list = WorldList.new()
	world_list.name = "WorldList"
	world_list.setup(store)
	world_list.world_chosen.connect(_on_world_chosen)
	add_child(world_list)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_world_chosen(chosen: Dictionary) -> void:
	start_world(chosen)


## Load a world's metadata and its saved edits and start playing it.
func start_world(chosen: Dictionary) -> void:
	_close_world()
	meta = chosen
	mode = ModeTable.CREATIVE
	var chosen_mode := str(meta.get("mode", ModeTable.CREATIVE))
	if ModeTable.has(chosen_mode):
		mode = chosen_mode
	meta["mode"] = mode
	if meta.has("inventory"):
		inventory = Inventory.from_dict(meta.get("inventory"))
	elif mode == ModeTable.CREATIVE:
		inventory = Inventory.creative_default()
	else:
		inventory = Inventory.new()
	inventory.changed.connect(_on_inventory_changed)
	world = World.new()
	world.name = "World"
	world.setup(int(meta.get("seed", 0)))
	add_child(world)
	var loaded := store.load_edits(str(meta.get("id", "")))
	if bool(loaded.get("ok", false)):
		world.load_edits(loaded.get("dimensions", {}))
		world.resume_water()
	else:
		push_warning("strata: %s" % str(loaded.get("error", "saved edits could not be loaded")))
	world.block_changed.connect(_on_block_changed)
	var player := get_node_or_null("Player") as Player
	underwater = false
	if player != null:
		player.position = spawn_position()
		player.velocity = Vector3.ZERO
		player.yaw = SPAWN_YAW
		player.look(Vector2.ZERO)
		player.water_probe = _water_block_at
		player.set_can_fly(mode == ModeTable.CREATIVE)
		world.prime(player.position, PRIME_RADIUS)
	else:
		world.prime(Vector3.ZERO, PRIME_RADIUS)
	hud = Hud.new()
	hud.name = "Hud"
	hud.inventory = inventory
	hud.mode = mode
	add_child(hud)
	interaction = WorldInteraction.new()
	interaction.name = "Interaction"
	interaction.world = world
	interaction.inventory = hud.inventory
	interaction.mode = mode
	if player != null:
		interaction.camera = player.camera
		interaction.body = player
	add_child(interaction)
	held = HeldItem.new()
	held.name = "HeldItem"
	held.inventory = hud.inventory
	held.player = player
	if player != null:
		held.camera = player.camera
		player.camera.add_child(held)
	else:
		add_child(held)
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_on_pause_resume)
	pause_menu.return_to_list_requested.connect(_on_pause_return)
	pause_menu.quit_requested.connect(_on_pause_quit)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	portal_armed = true
	apply_dimension()


## D47: the surface at the origin, whatever the seed puts there (the overworld's generator).
func spawn_position() -> Vector3:
	var height: int = world.data.gen.height_at(0, 0)
	return Vector3(0.5, float(height + 1), 0.5)


## Write the active world's edits to its folder. Returns false when there is nothing to save.
func save_world() -> bool:
	if world == null or meta.is_empty():
		return false
	var id := str(meta.get("id", ""))
	if id == "":
		return false
	meta["mode"] = mode
	if inventory != null:
		meta["inventory"] = inventory.to_dict()
	if not store.save_edits(id, world.all_edits()):
		return false
	if not store.save_meta(meta):
		return false
	dirty = false
	autosave_elapsed = 0.0
	return true


func _close_world() -> void:
	if pause_menu != null:
		pause_menu.close()
		pause_menu.queue_free()
		pause_menu = null
	get_tree().paused = false
	if world_list != null:
		world_list.queue_free()
		world_list = null
	if held != null:
		held.queue_free()
		held = null
	if interaction != null:
		interaction.queue_free()
		interaction = null
	if hud != null:
		hud.queue_free()
		hud = null
	var player := get_node_or_null("Player") as Player
	if player != null:
		player.water_probe = Callable()
		player.swimming = false
		player.wading = false
	if world != null:
		world.queue_free()
		world = null
	underwater = false
	var tint := get_node_or_null("Underwater/Tint") as ColorRect
	if tint != null:
		tint.visible = false
	meta = {}
	inventory = null
	dirty = false
	autosave_elapsed = 0.0
	portal_armed = true


func _on_block_changed(_x: int, _y: int, _z: int, _id: int) -> void:
	dirty = true


func _on_inventory_changed() -> void:
	dirty = true


func _process(delta: float) -> void:
	if world == null:
		return
	var player := get_node_or_null("Player") as Node3D
	if player != null:
		world.update_around(player.global_position)
		_check_portal(player)
		_update_underwater()
	if dirty:
		autosave_elapsed += delta
		if autosave_elapsed >= AUTOSAVE_SECONDS:
			save_world()


func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if event.is_action_pressed("ui_cancel"):
		if open_pause():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("toggle_mode"):
		if toggle_mode():
			get_viewport().set_input_as_handled()


## Switch the running world's mode (D116). Refused when no world is running, the mode is unknown
## or it is already the active one. Survival turns flying off; the interaction and HUD follow.
func set_mode(new_mode: String) -> bool:
	if world == null or not ModeTable.has(new_mode) or mode == new_mode:
		return false
	mode = new_mode
	meta["mode"] = mode
	var player := get_node_or_null("Player") as Player
	if player != null:
		player.set_can_fly(mode == ModeTable.CREATIVE)
	if interaction != null:
		interaction.mode = mode
	if hud != null:
		hud.set_mode(mode)
	if inventory != null:
		meta["inventory"] = inventory.to_dict()
	store.save_meta(meta)
	return true


## Flip creative <-> survival (M in the running world).
func toggle_mode() -> bool:
	return set_mode(ModeTable.other(mode))


## Open the pause screen (Escape in a running world, D118). Refused with no world running or when
## the menu is already open.
func open_pause() -> bool:
	if world == null or pause_menu == null or pause_menu.is_open:
		return false
	pause_menu.open()
	return true


func _on_pause_resume() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_pause_return() -> void:
	show_world_list()


func _on_pause_quit() -> void:
	save_window_settings()
	save_world()
	get_tree().quit()


## Step through a lit portal the player is standing in (D107): arrive at the same x/z in the other
## dimension, beside a lit portal if one is already near there or in front of a newly built one.
## The portal only fires again once the player has stepped clear of every portal block.
func _check_portal(player: Node3D) -> void:
	if not Portal.touches_portal(world.data, player.global_position, BODY_HALF_WIDTH, BODY_HEIGHT):
		portal_armed = true
		return
	if not portal_armed:
		return
	teleport(player)


## Carry the player through a portal to the other dimension. Returns true when the move happened.
func teleport(player: Node3D) -> bool:
	if world == null or player == null:
		return false
	var target := DimensionTable.other(world.dimension_id)
	if target == "" or not world.datas.has(target):
		return false
	var target_data: WorldData = world.datas[target]
	var arrival := Portal.ensure_portal(target_data, floori(player.global_position.x),
		floori(player.global_position.z))
	if not world.switch_dimension(target):
		return false
	var landing: Vector3 = arrival["landing"]
	player.position = landing
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	world.update_around(landing)
	world.prime(landing, ARRIVAL_PRIME_RADIUS)
	# Arrival generation may have happened before the dimension became active (find_lit_near,
	# build_portal), so those chunks never fired `chunk_generated`: wake their edits' water now.
	world.resume_water()
	dirty = true
	portal_armed = false
	underwater = _camera_underwater()
	apply_dimension()
	return true


## Apply the active dimension's atmosphere from its record (D107): sky and ambient colours, fog,
## and whether the sun, moon and fixed dark glow light the world. In a dimension without natural
## light the day/night clock keeps ticking but the lights stay suspended until you return.
func apply_dimension() -> void:
	if world == null:
		return
	var record := DimensionTable.record(world.dimension_id)
	if record.is_empty():
		return
	var natural := bool(record["natural_light"])
	var env_node := get_node_or_null("Environment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var environment := env_node.environment
		if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
			var sky := environment.sky.sky_material as ProceduralSkyMaterial
			sky.sky_top_color = record["sky_top_color"]
			sky.sky_horizon_color = record["sky_horizon_color"]
			sky.ground_bottom_color = record["ground_bottom_color"]
			sky.ground_horizon_color = record["ground_horizon_color"]
		environment.ambient_light_color = record["ambient_color"]
		environment.ambient_light_energy = float(record["ambient_energy"])
		environment.background_energy_multiplier = float(record["sky_energy"])
		environment.fog_enabled = bool(record["fog_enabled"])
		environment.fog_sky_affect = float(record.get("fog_sky_affect", 0.0))
		if bool(record["fog_enabled"]):
			environment.fog_light_color = record["fog_color"]
			environment.fog_density = float(record["fog_density"])
	var day_night := get_node_or_null("DayNight") as DayNight
	if day_night != null:
		day_night.override_lighting = not natural
		if natural:
			day_night.apply()
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.visible = natural
		if not natural:
			sun.light_energy = 0.0
	var moon := get_node_or_null("Moon") as DirectionalLight3D
	if moon != null:
		moon.visible = natural
		if not natural:
			moon.light_energy = 0.0
	var glow := get_node_or_null("DarkGlow") as DirectionalLight3D
	if glow != null:
		glow.visible = not natural
		glow.light_energy = float(record["glow_energy"])
		glow.light_color = record["glow_color"]
	if hud != null:
		hud.set_dimension(DimensionTable.name_of(world.dimension_id))
	_apply_underwater_look()


## The active dimension's block at world x, y, z, for the player's water probe (D112).
func _water_block_at(x: int, y: int, z: int) -> int:
	if world == null or world.data == null:
		return BlockTable.AIR
	return world.data.get_block(x, y, z)


## Whether the active camera sits inside a water block of the active dimension.
func _camera_underwater() -> bool:
	if world == null or world.data == null:
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var at := camera.global_position
	return BlockTable.is_water(world.data.get_block(floori(at.x), floori(at.y), floori(at.z)))


## Re-check the underwater state and re-apply the atmosphere when it flips.
func _update_underwater() -> void:
	var under := _camera_underwater()
	if under == underwater:
		return
	underwater = under
	apply_dimension()


## Overlay the underwater look on top of the active dimension's atmosphere (or leave it alone
## when dry): fog replaces the sky and far view, the ambient light cools, and the screen tints.
func _apply_underwater_look() -> void:
	if underwater:
		var env_node := get_node_or_null("Environment") as WorldEnvironment
		if env_node != null and env_node.environment != null:
			var environment := env_node.environment
			environment.fog_enabled = true
			environment.fog_light_color = UNDERWATER_FOG_COLOR
			environment.fog_density = UNDERWATER_FOG_DENSITY
			environment.fog_sky_affect = 1.0
			environment.ambient_light_color = UNDERWATER_AMBIENT
	var tint := get_node_or_null("Underwater/Tint") as ColorRect
	if tint != null:
		tint.visible = underwater


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_window_settings()
		save_world()
		get_tree().quit()


func save_window_settings() -> void:
	var window := get_window()
	if window != null:
		WindowSettings.save_to(settings_path, window.size, window.position)

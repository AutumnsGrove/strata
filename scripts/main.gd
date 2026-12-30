extends Node3D

## Strata's root. S4: restores the window's remembered size and position (D43), opens on the world
## list (D28, D87, D91), and when a world is chosen streams it around the player (D70), spawns the
## player on the surface at the origin (D47), wires the hotbar HUD, the held-item preview and
## break/place interaction (D74, D75, D80), and persists the world's edits on an autosave timer and
## on quit (D92).

const PRIME_RADIUS := 2
## D47 puts the player at the origin; seed 2's lake is to the south-west, so spawn faces it.
const SPAWN_YAW := 3.0 * PI / 4.0
const AUTOSAVE_SECONDS := 30.0

## Injected so a test can write somewhere harmless instead of the real user://settings and worlds.
@export var settings_path: String = WindowSettings.DEFAULT_PATH
@export var world_store_path: String = WorldStore.DEFAULT_DIR

var booted := false
var store: WorldStore
## The active world's metadata (with its `id`), or {} while the world list is showing.
var meta: Dictionary = {}
var world: World
var hud: Hud
var interaction: WorldInteraction
var held: HeldItem
var world_list: WorldList
var dirty := false
var autosave_elapsed := 0.0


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
	world = World.new()
	world.name = "World"
	world.setup(int(meta.get("seed", 0)))
	add_child(world)
	var loaded := store.load_edits(str(meta.get("id", "")))
	if bool(loaded.get("ok", false)):
		var saved_dims: Dictionary = loaded.get("dimensions", {})
		world.data.load_edits(saved_dims.get(DimensionTable.OVERWORLD, {}))
		world.resume_water()
	else:
		push_warning("strata: %s" % str(loaded.get("error", "saved edits could not be loaded")))
	world.block_changed.connect(_on_block_changed)
	var player := get_node_or_null("Player") as Player
	if player != null:
		player.position = spawn_position()
		player.velocity = Vector3.ZERO
		player.yaw = SPAWN_YAW
		player.look(Vector2.ZERO)
		world.prime(player.position, PRIME_RADIUS)
	else:
		world.prime(Vector3.ZERO, PRIME_RADIUS)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	interaction = WorldInteraction.new()
	interaction.name = "Interaction"
	interaction.world = world
	interaction.hotbar = hud.hotbar
	if player != null:
		interaction.camera = player.camera
		interaction.body = player
	add_child(interaction)
	held = HeldItem.new()
	held.name = "HeldItem"
	held.hotbar = hud.hotbar
	held.player = player
	if player != null:
		held.camera = player.camera
		player.camera.add_child(held)
	else:
		add_child(held)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## D47: the surface at the origin, whatever the seed puts there.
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
	if not store.save_edits(id, {DimensionTable.OVERWORLD: world.data.edits}):
		return false
	dirty = false
	autosave_elapsed = 0.0
	return true


func _close_world() -> void:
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
	if world != null:
		world.queue_free()
		world = null
	meta = {}
	dirty = false
	autosave_elapsed = 0.0


func _on_block_changed(_x: int, _y: int, _z: int, _id: int) -> void:
	dirty = true


func _process(delta: float) -> void:
	if world == null:
		return
	var player := get_node_or_null("Player") as Node3D
	if player != null:
		world.update_around(player.global_position)
	if dirty:
		autosave_elapsed += delta
		if autosave_elapsed >= AUTOSAVE_SECONDS:
			save_world()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_window_settings()
		save_world()
		get_tree().quit()


func save_window_settings() -> void:
	var window := get_window()
	if window != null:
		WindowSettings.save_to(settings_path, window.size, window.position)

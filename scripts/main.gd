extends Node3D

## Strata's root. S3: restores the window's remembered size and position (D43), streams the seeded
## world around the player (D66, D70), spawns the player on the surface at the origin (D47), wires
## the hotbar HUD, the held-item preview and break/place interaction (D74, D75, D80) and saves the
## window geometry on close.

const PRIME_RADIUS := 2
## D47 puts the player at the origin; seed 2's lake is to the south-west, so spawn faces it.
const SPAWN_YAW := 3.0 * PI / 4.0

## Injected so a test can write somewhere harmless instead of the real user://settings.
@export var settings_path: String = WindowSettings.DEFAULT_PATH
## The world's seed; 2 gives a dry spawn on grass with hills and lakes in view (D71).
@export var world_seed: int = 2

var booted := false
var world: World
var hud: Hud
var interaction: WorldInteraction
var held: HeldItem


func _ready() -> void:
	booted = true
	var window := get_window()
	if window != null:
		WindowSettings.apply_to_window(window, settings_path)
	build_world()


## Build the streaming world, stand the player on the surface at the origin, and load the ground
## around them before the first physics frame.
func build_world() -> void:
	world = World.new()
	world.name = "World"
	world.setup(world_seed)
	add_child(world)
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


## D47: the surface at the origin, whatever the seed puts there.
func spawn_position() -> Vector3:
	var height := world.data.gen.height_at(0, 0)
	return Vector3(0.5, float(height + 1), 0.5)


func _process(_delta: float) -> void:
	if world == null:
		return
	var player := get_node_or_null("Player") as Node3D
	if player != null:
		world.update_around(player.global_position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_window_settings()
		get_tree().quit()


func save_window_settings() -> void:
	var window := get_window()
	if window != null:
		WindowSettings.save_to(settings_path, window.size, window.position)

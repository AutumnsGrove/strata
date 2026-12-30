extends Node3D

## Strata's root. S2: restores the window's remembered size and position (D43), builds the demo
## chunk the player stands on (D59, D60), spawns the player on its surface at the origin, and saves
## the window geometry on close.

## Injected so a test can write somewhere harmless instead of the real user://settings.
@export var settings_path: String = WindowSettings.DEFAULT_PATH

var booted := false
var chunk_view: ChunkView


func _ready() -> void:
	booted = true
	var window := get_window()
	if window != null:
		WindowSettings.apply_to_window(window, settings_path)
	build_world()


## Build the S2 demo chunk and stand the player on its surface at the column origin.
func build_world() -> void:
	chunk_view = ChunkView.new()
	chunk_view.name = "Chunk"
	chunk_view.chunk = DemoChunk.build()
	add_child(chunk_view)
	var player := get_node_or_null("Player") as Player
	if player != null:
		player.position = Vector3(0.5, float(DemoChunk.height_at(0, 0) + 1), 0.5)
		player.velocity = Vector3.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_window_settings()
		get_tree().quit()


func save_window_settings() -> void:
	var window := get_window()
	if window != null:
		WindowSettings.save_to(settings_path, window.size, window.position)

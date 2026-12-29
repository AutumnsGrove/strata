extends Node3D

## Strata's root. S1: restores the window's remembered size and position (D43), shows the grass
## block in a lit sky with the moving sun, and saves the window geometry on close.

## Injected so a test can write somewhere harmless instead of the real user://settings.
@export var settings_path: String = WindowSettings.DEFAULT_PATH

var booted := false


func _ready() -> void:
	booted = true
	var window := get_window()
	if window != null:
		WindowSettings.apply_to_window(window, settings_path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_window_settings()
		get_tree().quit()


func save_window_settings() -> void:
	var window := get_window()
	if window != null:
		WindowSettings.save_to(settings_path, window.size, window.position)

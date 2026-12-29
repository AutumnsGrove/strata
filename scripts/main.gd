extends Node3D

## Strata's root. S1: restores the window's remembered size and position (D43), shows the grass
## block in a lit sky with the moving sun, and saves the window geometry on close.

const WINDOW_SETTINGS_PATH := "user://settings"

var booted := false


func _ready() -> void:
	booted = true
	var window := get_window()
	if window != null:
		WindowSettings.apply_to_window(window, WINDOW_SETTINGS_PATH)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		var window := get_window()
		if window != null:
			WindowSettings.save_to(WINDOW_SETTINGS_PATH, window.size, window.position)
		get_tree().quit()

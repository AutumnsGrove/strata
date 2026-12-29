extends SceneTree

## S1: the window remembers its size and position in user://settings (D43). Missing, corrupt or
## wrong-typed settings fall back to 1280×720 with no saved position, and tiny sizes are clamped.
##
## Run: godot --headless --path . --script res://tests/window_settings_test.gd

const TEMP_PATH := "user://window_settings_test.tmp"
const BROKEN_DIR_PATH := "user://window_settings_test_missing_dir/settings"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_remove(TEMP_PATH)

	# Missing settings: first run defaults.
	var missing := WindowSettings.load_from(TEMP_PATH)
	_check("missing settings open at 1280×720",
		missing["size"] == Vector2i(1280, 720), "got %s" % str(missing["size"]))
	_check("missing settings have no position", not missing["has_position"])

	# Happy route: save and load round-trip.
	var save_error := WindowSettings.save_to(TEMP_PATH, Vector2i(1440, 900), Vector2i(120, 80))
	_check("saving settings succeeds", save_error == OK, "error %d" % save_error)
	var loaded := WindowSettings.load_from(TEMP_PATH)
	_check("saved size comes back", loaded["size"] == Vector2i(1440, 900))
	_check("saved position comes back", loaded["has_position"] and loaded["position"] == Vector2i(120, 80))

	# A negative position is valid on a monitor left of the main one.
	WindowSettings.save_to(TEMP_PATH, Vector2i(1280, 720), Vector2i(-1600, 40))
	var left_monitor := WindowSettings.load_from(TEMP_PATH)
	_check("a negative monitor position is kept",
		left_monitor["position"] == Vector2i(-1600, 40))

	# Bad route: a file that is not settings at all.
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	file.store_string("this is not a config file {{{")
	file.close()
	var corrupt := WindowSettings.load_from(TEMP_PATH)
	_check("a corrupt settings file falls back to defaults",
		corrupt["size"] == Vector2i(1280, 720) and not corrupt["has_position"])

	# Sad route: right file, wrong value types.
	var wrong_types := ConfigFile.new()
	wrong_types.set_value("window", "size", "huge")
	wrong_types.set_value("window", "position", 12)
	wrong_types.save(TEMP_PATH)
	var wrong := WindowSettings.load_from(TEMP_PATH)
	_check("wrong-typed size falls back to default", wrong["size"] == Vector2i(1280, 720))
	_check("wrong-typed position is ignored", not wrong["has_position"])

	# Sad route: a window saved too small is clamped back to the minimum.
	WindowSettings.save_to(TEMP_PATH, Vector2i(100, 50), Vector2i.ZERO)
	var tiny := WindowSettings.load_from(TEMP_PATH)
	_check("a too-small size clamps to the minimum",
		tiny["size"] == WindowSettings.MIN_SIZE, "got %s" % str(tiny["size"]))

	# Bad route: an unwritable path reports the error rather than pretending.
	var bad := WindowSettings.save_to(BROKEN_DIR_PATH, Vector2i(1280, 720), Vector2i.ZERO)
	_check("saving into a missing directory fails loudly", bad != OK)

	# Applying settings to a window uses the saved size and position.
	var window := Window.new()
	WindowSettings.save_to(TEMP_PATH, Vector2i(1360, 800), Vector2i(50, 60))
	WindowSettings.apply_to_window(window, TEMP_PATH)
	_check("apply sets the window size", window.size == Vector2i(1360, 800),
		"got %s" % str(window.size))
	_check("apply sets the window position", window.position == Vector2i(50, 60),
		"got %s" % str(window.position))
	window.free()

	_remove(TEMP_PATH)
	_finish()


func _remove(path: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(absolute)


func _finish() -> void:
	print("window_settings_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

class_name WindowSettings
extends RefCounted

## D43: the window remembers its size and position in user://settings. First run opens 1280×720
## with no saved position (the caller centres it). Text on disk is a ConfigFile, so a hand edit or
## a corrupt file is readable; bad values fall back to the defaults instead of crashing the boot.

const DEFAULT_PATH := "user://settings"
const DEFAULT_SIZE := Vector2i(1280, 720)
const MIN_SIZE := Vector2i(640, 360)

const SECTION := "window"
const SIZE_KEY := "size"
const POSITION_KEY := "position"


static func defaults() -> Dictionary:
	return {"size": DEFAULT_SIZE, "position": Vector2i.ZERO, "has_position": false}


static func load_from(path: String = DEFAULT_PATH) -> Dictionary:
	var result := defaults()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return result
	if file.has_section_key(SECTION, SIZE_KEY):
		var saved_size: Variant = file.get_value(SECTION, SIZE_KEY)
		if saved_size is Vector2i:
			result["size"] = Vector2i(
				maxi(saved_size.x, MIN_SIZE.x),
				maxi(saved_size.y, MIN_SIZE.y),
			)
	if file.has_section_key(SECTION, POSITION_KEY):
		var saved_position: Variant = file.get_value(SECTION, POSITION_KEY)
		if saved_position is Vector2i:
			result["position"] = saved_position
			result["has_position"] = true
	return result


static func save_to(path: String, size: Vector2i, position: Vector2i) -> Error:
	var file := ConfigFile.new()
	file.set_value(SECTION, SIZE_KEY, size)
	file.set_value(SECTION, POSITION_KEY, position)
	return file.save(path)


## Restore the saved size and position onto a window, or centre a first-run window.
static func apply_to_window(window: Window, path: String = DEFAULT_PATH) -> Dictionary:
	var state := load_from(path)
	window.size = state["size"]
	if state["has_position"]:
		window.position = state["position"]
	else:
		window.move_to_center()
	return state

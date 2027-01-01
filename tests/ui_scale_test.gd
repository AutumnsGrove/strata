extends SceneTree

## S9 (D120): the UI scales with the window. The project uses Godot's canvas_items stretch at the
## 1280×720 design size with aspect expand, so the world still renders at the window's native
## resolution while every CanvasLayer UI — HUD, inventory panel, pause menu, world list — scales
## with the window and gains extra room on wider screens instead of shrinking into a corner.
##
## Run: godot --headless --path . --script res://tests/ui_scale_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("the stretch mode is canvas_items",
		str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items",
		str(ProjectSettings.get_setting("display/window/stretch/mode")))
	_check("the stretch aspect is expand",
		str(ProjectSettings.get_setting("display/window/stretch/aspect")) == "expand",
		str(ProjectSettings.get_setting("display/window/stretch/aspect")))
	_check("the design size stays 1280×720",
		int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1280
		and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 720)
	_check("the window stays resizable",
		bool(ProjectSettings.get_setting("display/window/size/resizable")))
	_check("the root window scales canvas items",
		root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"mode %d" % root.content_scale_mode)
	_check("the root window expands on wider screens",
		root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND,
		"aspect %d" % root.content_scale_aspect)
	_check("the root window's design size is 1280×720",
		root.content_scale_size == Vector2i(1280, 720), str(root.content_scale_size))

	# Every UI canvas layer inherits the stretch, so the HUD and inventory panel are laid out in the
	# 1280×720 design space and scale as one piece.
	var hud := Hud.new()
	root.add_child(hud)
	await process_frame
	_check("the HUD is built in design pixels",
		hud.inventory_panel.size == InventoryPanel.panel_size()
		and InventoryPanel.panel_size().x < 1280.0 and InventoryPanel.panel_size().y < 720.0,
		str(hud.inventory_panel.size))
	_check("the inventory panel fits inside the design viewport",
		float(root.content_scale_size.x) >= InventoryPanel.panel_size().x
		and float(root.content_scale_size.y) >= InventoryPanel.panel_size().y,
		str(root.content_scale_size))
	hud.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("ui_scale_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

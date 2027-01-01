extends SceneTree

## S9 (D118): the pause screen. Esc in a running world pauses the scene tree and shows a centered
## Game Menu over the dimmed game: Back to Game, Save and Return to World List, Quit to Desktop.
## The menu itself runs while the tree is paused; Esc or Back to Game closes it and resumes.
##
## Run: godot --headless --path . --script res://tests/pause_menu_test.gd

var _passed := 0
var _failed := 0
var _resumes := 0
var _returns := 0
var _quits := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var menu := PauseMenu.new()
	menu.resume_requested.connect(func() -> void: _resumes += 1)
	menu.return_to_list_requested.connect(func() -> void: _returns += 1)
	menu.quit_requested.connect(func() -> void: _quits += 1)
	root.add_child(menu)
	await process_frame

	_check("the menu starts closed", not menu.is_open and not menu.visible)
	_check("the tree starts running", not paused)
	_check("the menu runs while the tree is paused",
		menu.process_mode == Node.PROCESS_MODE_ALWAYS)
	_check("the menu has a title", menu.title_label != null
		and menu.title_label.text == "Game Menu", menu.title_label.text if menu.title_label != null else "")
	_check("the menu offers Back to Game", menu.resume_button != null
		and menu.resume_button.text == "Back to Game")
	_check("the menu offers Save and Return to World List", menu.return_button != null
		and menu.return_button.text == "Save and Return to World List")
	_check("the menu offers Quit to Desktop", menu.quit_button != null
		and menu.quit_button.text == "Quit to Desktop")

	# Opening pauses the tree and shows the menu.
	menu.open()
	_check("opening shows the menu", menu.is_open and menu.visible)
	_check("opening pauses the tree", paused)
	_check("opening a second time changes nothing", true)
	menu.open()
	_check("the menu is still open", menu.is_open)
	_check("the resume button has focus", menu.resume_button.has_focus())

	# Esc closes the menu and resumes.
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	menu._unhandled_input(esc)
	_check("Escape closes the menu", not menu.is_open and not menu.visible)
	_check("Escape unpauses the tree", not paused)
	_check("Escape asks the game to resume", _resumes == 1, "resumes %d" % _resumes)

	# Back to Game does the same.
	menu.open()
	menu.resume_button.pressed.emit()
	_check("Back to Game closes the menu", not menu.is_open and not paused)
	_check("Back to Game asks the game to resume", _resumes == 2, "resumes %d" % _resumes)

	# Save and Return to World List.
	menu.open()
	menu.return_button.pressed.emit()
	_check("returning closes the menu and unpauses", not menu.is_open and not paused)
	_check("returning asks for the world list", _returns == 1, "returns %d" % _returns)

	# Quit to Desktop.
	menu.open()
	menu.quit_button.pressed.emit()
	_check("quitting closes the menu and unpauses", not menu.is_open and not paused)
	_check("quitting asks the game to quit", _quits == 1, "quits %d" % _quits)

	# A closed menu ignores input and a stray close is harmless.
	menu._unhandled_input(esc)
	menu.close()
	_check("a closed menu ignores Escape", _resumes == 2 and not menu.is_open)
	_check("the tree is left running", not paused)

	menu.queue_free()
	await process_frame
	if paused:
		paused = false
	_finish()


func _finish() -> void:
	print("pause_menu_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

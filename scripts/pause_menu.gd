class_name PauseMenu
extends CanvasLayer

## S9 (D118): the pause screen. Escape in a running world pauses the scene tree and shows a
## Minecraft-flavoured Game Menu over the dimmed game: Back to Game (or Escape again), Save and
## Return to World List, and Quit to Desktop. The menu keeps running while the tree is paused,
## so Escape and its buttons still reach it.

signal resume_requested
signal return_to_list_requested
signal quit_requested

const TITLE := "Game Menu"

var is_open := false
var title_label: Label
var resume_button: Button
var return_button: Button
var quit_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build()
	visible = false


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.0, 0.0, 0.0, 0.55)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column := VBoxContainer.new()
	column.name = "Menu"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	title_label = Label.new()
	title_label.name = "Title"
	title_label.text = TITLE
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 32)
	title_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	title_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	title_label.add_theme_constant_override("outline_size", 6)
	column.add_child(title_label)

	resume_button = _make_button("Back to Game", _on_resume)
	return_button = _make_button("Save and Return to World List", _on_return)
	quit_button = _make_button("Quit to Desktop", _on_quit)
	column.add_child(resume_button)
	column.add_child(return_button)
	column.add_child(quit_button)


func _make_button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.name = text.replace(" ", "")
	button.text = text
	button.custom_minimum_size = Vector2(360.0, 44.0)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.9, 0.9, 0.9))
	button.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	button.add_theme_constant_override("outline_size", 4)
	button.add_theme_stylebox_override("normal", _button_style(Color("8b8b8b"), Color("d8d8d8")))
	button.add_theme_stylebox_override("hover", _button_style(Color("a3a3a3"), Color("ffffff")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("6f6f6f"), Color("b0b0b0")))
	button.add_theme_stylebox_override("focus", _button_style(Color("9a9a9a"), Color("ffffff")))
	button.pressed.connect(handler)
	return button


func _button_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = edge
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	return style


## Pause the tree and show the menu.
func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_button.grab_focus()


## Unpause the tree and hide the menu.
func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		close()
		resume_requested.emit()
		get_viewport().set_input_as_handled()


func _on_resume() -> void:
	close()
	resume_requested.emit()


func _on_return() -> void:
	close()
	return_to_list_requested.emit()


func _on_quit() -> void:
	close()
	quit_requested.emit()

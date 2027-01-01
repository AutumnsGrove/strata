class_name InventoryPanel
extends Control

## S9 (D116, D117): the survival inventory panel drawn the classic Minecraft way. A beveled
## light-grey panel holds three rows of nine pack slots and, below a gap, the nine-slot hotbar row.
## Each slot is an inset dark-grey square with the item's 16×16 block icon at 2× in its top-left
## and the stack count in its bottom-right corner when the stack holds more than one. The selected
## hotbar slot is framed, the hovered slot lifts and names itself in a dark tooltip, a click on a
## hotbar slot selects it and a click on a pack slot swaps it with the selected hotbar slot. No
## crafting grid or player preview yet — those arrive with their own slices.

signal slot_clicked(slot: int)

const COLUMNS := Inventory.HOTBAR_SLOTS
const PACK_ROWS := 3
## Pixel scale of the panel: one Minecraft GUI pixel is SCALE screen pixels.
const SCALE := 2
const SLOT_PITCH := 18 * SCALE
const SLOT_INSET := 2
const ICON_SIZE := 16 * SCALE
const PANEL_PADDING := 7 * SCALE
const ROW_GAP := 4 * SCALE
const BEVEL := 2

const PANEL_COLOR := Color("c6c6c6")
const PANEL_LIGHT := Color("ffffff")
const PANEL_SHADOW := Color("555555")
const PANEL_OUTLINE := Color("000000")
const SLOT_COLOR := Color("8b8b8b")
const SLOT_HOVER := Color("a8a8a8")
const SLOT_SELECTED := Color("bdbdbd")
const SLOT_DARK := Color("373737")
const SLOT_LIGHT := Color("ffffff")
const SELECTED_FRAME := Color("ffffff")
const COUNT_COLOR := Color("ffffff")
const COUNT_SHADOW := Color("3f3f3f")
const TOOLTIP_BG := Color(0.06, 0.0, 0.08, 0.94)
const TOOLTIP_BORDER := Color(0.17, 0.0, 0.33)
const TOOLTIP_TEXT := Color("ffffff")
const COUNT_FONT_SIZE := 18
const TOOLTIP_FONT_SIZE := 16
const HOVER_NONE := -1

var inventory: Inventory
var hovered: int = HOVER_NONE
var _icons: Dictionary = {}


func _init() -> void:
	custom_minimum_size = panel_size()
	size = panel_size()
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	if inventory != null:
		inventory.changed.connect(_on_inventory_changed)


## The panel's size in screen pixels: nine slot columns across, three pack rows, a gap, one
## hotbar row and the beveled border padding around them.
static func panel_size() -> Vector2:
	return Vector2(
		float(PANEL_PADDING * 2 + COLUMNS * SLOT_PITCH),
		float(PANEL_PADDING * 2 + (PACK_ROWS + 1) * SLOT_PITCH + ROW_GAP))


## Where a slot sits in the panel: pack slots 9–35 in the top three rows, hotbar slots 0–8 in the
## bottom row below the gap.
static func slot_rect(slot: int) -> Rect2:
	if slot < 0 or slot >= Inventory.SLOTS:
		return Rect2()
	var row := 0
	var column := slot
	if slot < Inventory.HOTBAR_SLOTS:
		row = PACK_ROWS
	else:
		var pack := slot - Inventory.HOTBAR_SLOTS
		row = pack / COLUMNS
		column = pack % COLUMNS
	var x := float(PANEL_PADDING + column * SLOT_PITCH)
	var y := float(PANEL_PADDING + row * SLOT_PITCH + (ROW_GAP if row >= PACK_ROWS else 0))
	return Rect2(x, y, float(SLOT_PITCH), float(SLOT_PITCH))


## The slot under a point in panel coordinates, or HOVER_NONE for the padding and the gap.
func slot_at(point: Vector2) -> int:
	for slot in range(Inventory.SLOTS):
		if slot_rect(slot).has_point(point):
			return slot
	return HOVER_NONE


func item_at(slot: int) -> int:
	if inventory == null:
		return Inventory.NO_ITEM
	return inventory.item_at(slot)


func count_at(slot: int) -> int:
	if inventory == null:
		return 0
	return inventory.count_at(slot)


func is_selected_slot(slot: int) -> bool:
	if inventory == null or slot < 0 or slot >= Inventory.HOTBAR_SLOTS:
		return false
	return inventory.selected == slot


## The stack count drawn on a slot: blank for an empty slot or a single item, like Minecraft.
func count_text(slot: int) -> String:
	if item_at(slot) == Inventory.NO_ITEM or count_at(slot) <= 1:
		return ""
	return str(count_at(slot))


## The icon tile a slot draws, or "" when the slot is empty.
func icon_tile(slot: int) -> String:
	var item := item_at(slot)
	if item == Inventory.NO_ITEM:
		return ""
	return ItemTable.icon_of(item)


## Handle a click on a slot: a hotbar slot selects, a filled pack slot swaps with the selected
## hotbar slot, an empty pack slot takes the selected stack into the pack.
func click_slot(slot: int) -> bool:
	if inventory == null or slot < 0 or slot >= Inventory.SLOTS:
		return false
	if slot < Inventory.HOTBAR_SLOTS:
		inventory.select(slot)
	elif inventory.item_at(slot) == Inventory.NO_ITEM:
		inventory.move(inventory.selected, slot)
	else:
		inventory.move(slot, inventory.selected)
	slot_clicked.emit(slot)
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var slot := slot_at((event as InputEventMouseMotion).position)
		if slot != hovered:
			hovered = slot
			queue_redraw()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			var slot := slot_at(button.position)
			if slot != HOVER_NONE:
				click_slot(slot)
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and hovered != HOVER_NONE:
		hovered = HOVER_NONE
		queue_redraw()


func _on_inventory_changed() -> void:
	queue_redraw()


func _draw() -> void:
	_draw_panel()
	for slot in range(Inventory.SLOTS):
		_draw_slot(slot)
	_draw_tooltip()


func _draw_panel() -> void:
	var bounds := panel_size()
	draw_rect(Rect2(Vector2.ZERO, bounds), PANEL_OUTLINE)
	var inner := Rect2(1.0, 1.0, bounds.x - 2.0, bounds.y - 2.0)
	draw_rect(inner, PANEL_COLOR)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, float(BEVEL))), PANEL_LIGHT)
	draw_rect(Rect2(inner.position, Vector2(float(BEVEL), inner.size.y)), PANEL_LIGHT)
	draw_rect(Rect2(inner.position.x, inner.end.y - float(BEVEL), inner.size.x, float(BEVEL)),
		PANEL_SHADOW)
	draw_rect(Rect2(inner.end.x - float(BEVEL), inner.position.y, float(BEVEL), inner.size.y),
		PANEL_SHADOW)


func _draw_slot(slot: int) -> void:
	var rect := slot_rect(slot)
	var selected := is_selected_slot(slot)
	var fill := SLOT_COLOR
	if selected:
		fill = SLOT_SELECTED
	elif slot == hovered:
		fill = SLOT_HOVER
	draw_rect(rect, fill)
	# Inset bevel: dark along the top and left, light along the bottom and right.
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, float(BEVEL))), SLOT_DARK)
	draw_rect(Rect2(rect.position, Vector2(float(BEVEL), rect.size.y)), SLOT_DARK)
	draw_rect(Rect2(rect.position.x, rect.end.y - float(BEVEL), rect.size.x, float(BEVEL)),
		SLOT_LIGHT)
	draw_rect(Rect2(rect.end.x - float(BEVEL), rect.position.y, float(BEVEL), rect.size.y),
		SLOT_LIGHT)
	if selected:
		draw_rect(rect.grow(1.0), SELECTED_FRAME, false, float(BEVEL))
	var tile := icon_tile(slot)
	if tile != "":
		var texture := _icon_texture(tile)
		if texture != null:
			var icon_position := rect.position + Vector2(float(SLOT_INSET), float(SLOT_INSET))
			draw_texture_rect(texture, Rect2(icon_position, Vector2(ICON_SIZE, ICON_SIZE)), false)
	var text := count_text(slot)
	if text != "":
		var font := get_theme_default_font()
		var width := rect.size.x - float(SLOT_INSET * 2)
		var origin := Vector2(rect.position.x + float(SLOT_INSET), rect.end.y - float(SLOT_INSET))
		var shadow := origin + Vector2(2.0, 2.0)
		draw_string(font, shadow, text, HORIZONTAL_ALIGNMENT_RIGHT, width, COUNT_FONT_SIZE,
			COUNT_SHADOW)
		draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_RIGHT, width, COUNT_FONT_SIZE,
			COUNT_COLOR)


func _draw_tooltip() -> void:
	if hovered == HOVER_NONE:
		return
	var item := item_at(hovered)
	if item == Inventory.NO_ITEM:
		return
	var label := ItemTable.name_of(item)
	if label == "":
		return
	var font := get_theme_default_font()
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TOOLTIP_FONT_SIZE)
	var padding := Vector2(8.0, 5.0)
	var ascent := font.get_ascent(TOOLTIP_FONT_SIZE)
	var descent := font.get_descent(TOOLTIP_FONT_SIZE)
	var box_size := Vector2(text_size.x + padding.x * 2.0, ascent + descent + padding.y * 2.0)
	var rect := slot_rect(hovered)
	var position := Vector2(rect.end.x + 6.0, rect.position.y - 2.0)
	if position.x + box_size.x > panel_size().x:
		position.x = rect.position.x - box_size.x - 6.0
	position.x = clampf(position.x, 2.0, panel_size().x - box_size.x - 2.0)
	position.y = clampf(position.y, 2.0, panel_size().y - box_size.y - 2.0)
	var box := Rect2(position, box_size)
	draw_rect(box.grow(2.0), TOOLTIP_BORDER)
	draw_rect(box, TOOLTIP_BG)
	draw_string(font, position + Vector2(padding.x, padding.y + ascent), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, TOOLTIP_FONT_SIZE, TOOLTIP_TEXT)


func _icon_texture(tile: String) -> Texture2D:
	if _icons.has(tile):
		return _icons[tile]
	var path := BlockTable.tile_path(tile)
	var texture: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	_icons[tile] = texture
	return texture

class_name Chunk
extends RefCounted

## S2: a chunk is a 16×16 column of 24 sections spanning world y -64 to 319 (D55, D46). Its blocks
## are addressed by local x/z (0..15) and world y; the column's own position is in chunk units.
## Pure data (D6): no node, no tree, no generation.

const SECTIONS := 24
const MIN_Y := -64
const MAX_Y := MIN_Y + SECTIONS * Section.SIZE - 1

var position: Vector2i
var sections: Array[Section] = []


func _init(chunk_position: Vector2i = Vector2i.ZERO) -> void:
	position = chunk_position
	for _index in SECTIONS:
		sections.append(Section.new())


static func section_for_y(y: int) -> int:
	return floori(float(y - MIN_Y) / float(Section.SIZE))


static func local_y(y: int) -> int:
	return posmod(y - MIN_Y, Section.SIZE)


func get_block(x: int, y: int, z: int) -> int:
	if x < 0 or x >= Section.SIZE or z < 0 or z >= Section.SIZE:
		return BlockTable.AIR
	if y < MIN_Y or y > MAX_Y:
		return BlockTable.AIR
	return sections[section_for_y(y)].get_block(x, local_y(y), z)


func set_block(x: int, y: int, z: int, id: int) -> bool:
	if x < 0 or x >= Section.SIZE or z < 0 or z >= Section.SIZE:
		return false
	if y < MIN_Y or y > MAX_Y:
		return false
	return sections[section_for_y(y)].set_block(x, local_y(y), z, id)


func is_empty() -> bool:
	for section in sections:
		if not section.is_empty():
			return false
	return true

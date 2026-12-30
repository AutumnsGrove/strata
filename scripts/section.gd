class_name Section
extends RefCounted

## S2: one 16×16×16 section of a chunk column (D55). It holds 4096 block ids and nothing else —
## pure data (D6), the unit the mesher reads and a test can build by hand.

const SIZE := 16
const VOLUME := SIZE * SIZE * SIZE

var blocks := PackedByteArray()
var _count := 0


func _init() -> void:
	blocks.resize(VOLUME)
	blocks.fill(BlockTable.AIR)


static func index(x: int, y: int, z: int) -> int:
	return (y * SIZE + z) * SIZE + x


static func in_bounds(x: int, y: int, z: int) -> bool:
	return x >= 0 and x < SIZE and y >= 0 and y < SIZE and z >= 0 and z < SIZE


func get_block(x: int, y: int, z: int) -> int:
	if not in_bounds(x, y, z):
		return BlockTable.AIR
	return blocks[index(x, y, z)]


func set_block(x: int, y: int, z: int, id: int) -> bool:
	if not in_bounds(x, y, z) or id < 0 or id > 255:
		return false
	var at := index(x, y, z)
	var was := blocks[at]
	if was == id:
		return true
	if was == BlockTable.AIR:
		_count += 1
	if id == BlockTable.AIR:
		_count -= 1
	blocks[at] = id
	return true


func fill(id: int) -> void:
	if id < 0 or id > 255:
		return
	blocks.fill(id)
	_count = 0 if id == BlockTable.AIR else VOLUME


func is_empty() -> bool:
	return _count == 0


func count() -> int:
	return _count

class_name WorldSave
extends RefCounted

## S4: the world's edit list as bytes (D87, D89). A save is the seed plus every block the player
## changed; this class encodes and decodes those edits. Pure data with no file access — the folder
## layout lives in `WorldStore`.
##
## Layout (little-endian): magic "STRA" (4 bytes), version (u16), edit count (u32), then per edit
## world x (i32), y (i32), z (i32), block id (u8) — 13 bytes each. Edits are written in a stable
## order so the same edits always produce the same bytes.

const MAGIC := "STRA"
const VERSION := 1
const HEADER_SIZE := 10
const EDIT_SIZE := 13


## Encode an edit list (`WorldData.edits`: chunk column → {section * 4096 + local index: id}).
static func encode_edits(edits: Dictionary) -> PackedByteArray:
	var records: Array[Array] = []
	for position: Vector2i in edits:
		var chunk_edits: Dictionary = edits[position]
		for key: int in chunk_edits:
			records.append([position.x, position.y, key, int(chunk_edits[key])])
	records.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return a[2] < b[2])
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u16(VERSION)
	buffer.put_u32(records.size())
	for record in records:
		var position := Vector2i(record[0], record[1])
		var key: int = record[2]
		var local := key % Section.VOLUME
		var section_index := key / Section.VOLUME
		var x := position.x * Section.SIZE + local % Section.SIZE
		var z := position.y * Section.SIZE + (local / Section.SIZE) % Section.SIZE
		var y := Chunk.MIN_Y + section_index * Section.SIZE + local / (Section.SIZE * Section.SIZE)
		buffer.put_32(x)
		buffer.put_32(y)
		buffer.put_32(z)
		buffer.put_u8(int(record[3]))
	return buffer.data_array


## Decode bytes back to an edit list. Returns {"ok": true, "edits": {...}} or
## {"ok": false, "error": "..."} — never a half-loaded save.
static func decode_edits(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < HEADER_SIZE:
		return {"ok": false, "error": "save is shorter than the header", "edits": {}}
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = bytes
	var magic := buffer.get_data(4)[1] as PackedByteArray
	if magic.get_string_from_ascii() != MAGIC:
		return {"ok": false, "error": "save magic does not match", "edits": {}}
	var version := buffer.get_u16()
	if version != VERSION:
		return {"ok": false, "error": "save version %d is not supported" % version, "edits": {}}
	var count := buffer.get_u32()
	var expected := HEADER_SIZE + int(count) * EDIT_SIZE
	if bytes.size() != expected:
		return {"ok": false,
			"error": "save holds %d bytes but %d edits need %d" % [bytes.size(), count, expected],
			"edits": {}}
	var edits := {}
	for _index in count:
		var x := buffer.get_32()
		var y := buffer.get_32()
		var z := buffer.get_32()
		var id := buffer.get_u8()
		if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
			return {"ok": false, "error": "edit at y %d is outside the world" % y, "edits": {}}
		if id != BlockTable.AIR and not BlockTable.has(id):
			return {"ok": false, "error": "unknown block id %d in save" % id, "edits": {}}
		var position := WorldData.chunk_position_of(x, z)
		var key := Chunk.section_for_y(y) * Section.VOLUME \
			+ Section.index(WorldData.local_x(x), Chunk.local_y(y), WorldData.local_x(z))
		if not edits.has(position):
			edits[position] = {}
		(edits[position] as Dictionary)[key] = id
	return {"ok": true, "edits": edits}

class_name WorldSave
extends RefCounted

## S4/S7: the world's edit lists as bytes (D87, D89, D107). A save is the seed plus every block the
## player changed; this class encodes and decodes those edits. Pure data with no file access — the
## folder layout lives in `WorldStore`.
##
## Version 2 layout (little-endian): magic "STRA" (4 bytes), version (u16 = 2), edit count (u32),
## then per edit dimension index (u8), world x (i32), y (i32), z (i32), block id (u8) — 14 bytes
## each. Edits are written in a stable order (dimension index, chunk x, chunk z, cell key) so the
## same edits always produce the same bytes. Version 1 files (one overworld edit list, 13 bytes
## per edit) are still read and load as overworld edits; they are written back as version 2.

const MAGIC := "STRA"
const VERSION := 2
const VERSION_1 := 1
const HEADER_SIZE := 10
const EDIT_SIZE := 14
const EDIT_SIZE_V1 := 13


## Encode edit lists (`{dimension id: edits}`, each edits as `WorldData.edits`: chunk column →
## {section * 4096 + local index: id}). Empty dimensions are left out.
static func encode_edits(dimensions: Dictionary) -> PackedByteArray:
	var records: Array[Array] = []
	for dimension: String in dimensions:
		var index := DimensionTable.index_of(dimension)
		if index < 0:
			continue
		var edits: Dictionary = dimensions[dimension]
		for position: Vector2i in edits:
			var chunk_edits: Dictionary = edits[position]
			for key: int in chunk_edits:
				records.append([index, position.x, position.y, key, int(chunk_edits[key])])
	records.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		if a[2] != b[2]:
			return a[2] < b[2]
		return a[3] < b[3])
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u16(VERSION)
	buffer.put_u32(records.size())
	for record in records:
		var position := Vector2i(record[1], record[2])
		var key: int = record[3]
		var local := key % Section.VOLUME
		var section_index := key / Section.VOLUME
		var x := position.x * Section.SIZE + local % Section.SIZE
		var z := position.y * Section.SIZE + (local / Section.SIZE) % Section.SIZE
		var y := Chunk.MIN_Y + section_index * Section.SIZE + local / (Section.SIZE * Section.SIZE)
		buffer.put_u8(int(record[0]))
		buffer.put_32(x)
		buffer.put_32(y)
		buffer.put_32(z)
		buffer.put_u8(int(record[4]))
	return buffer.data_array


## Decode bytes back to edit lists. Returns {"ok": true, "dimensions": {dimension id: edits}} or
## {"ok": false, "error": "...", "dimensions": {}} — never a half-loaded save. Version 1 files
## come back as overworld edits only.
static func decode_edits(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < HEADER_SIZE:
		return {"ok": false, "error": "save is shorter than the header", "dimensions": {}}
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.data_array = bytes
	var magic := buffer.get_data(4)[1] as PackedByteArray
	if magic.get_string_from_ascii() != MAGIC:
		return {"ok": false, "error": "save magic does not match", "dimensions": {}}
	var version := buffer.get_u16()
	if version != VERSION and version != VERSION_1:
		return {"ok": false, "error": "save version %d is not supported" % version, "dimensions": {}}
	var count := buffer.get_u32()
	var edit_size := EDIT_SIZE_V1 if version == VERSION_1 else EDIT_SIZE
	var expected := HEADER_SIZE + int(count) * edit_size
	if bytes.size() != expected:
		return {"ok": false,
			"error": "save holds %d bytes but %d edits need %d" % [bytes.size(), count, expected],
			"dimensions": {}}
	var dimensions := {}
	for _index in count:
		var dimension := DimensionTable.OVERWORLD
		if version != VERSION_1:
			var index := buffer.get_u8()
			dimension = DimensionTable.id_for_index(index)
			if dimension == "":
				return {"ok": false, "error": "unknown dimension index %d in save" % index,
					"dimensions": {}}
		var x := buffer.get_32()
		var y := buffer.get_32()
		var z := buffer.get_32()
		var id := buffer.get_u8()
		if y < Chunk.MIN_Y or y > Chunk.MAX_Y:
			return {"ok": false, "error": "edit at y %d is outside the world" % y, "dimensions": {}}
		if id != BlockTable.AIR and not BlockTable.has(id):
			return {"ok": false, "error": "unknown block id %d in save" % id, "dimensions": {}}
		var position := WorldData.chunk_position_of(x, z)
		var key := Chunk.section_for_y(y) * Section.VOLUME \
			+ Section.index(WorldData.local_x(x), Chunk.local_y(y), WorldData.local_z(z))
		if not dimensions.has(dimension):
			dimensions[dimension] = {}
		var edits: Dictionary = dimensions[dimension]
		if not edits.has(position):
			edits[position] = {}
		(edits[position] as Dictionary)[key] = id
	return {"ok": true, "dimensions": dimensions}

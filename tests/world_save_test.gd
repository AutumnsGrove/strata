extends SceneTree

## S4/S7: a world's edits encode to bytes and decode back to the same edits (D87, D89, D107). The
## format is versioned and strict: bad magic, a wrong version, a truncated or padded body, a count
## mismatch, an unknown dimension index and an unknown block id are all refused with a reason
## rather than half-loaded. Version 1 files (overworld edits only) still load as overworld edits;
## edits written in version 2 keep the dimension they belong to.
##
## Run: godot --headless --path . --script res://tests/world_save_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var empty := WorldSave.encode_edits({})
	var empty_result := WorldSave.decode_edits(empty)
	_check("empty edits encode and decode", bool(empty_result.get("ok", false))
		and (empty_result.get("dimensions", {}) as Dictionary).is_empty(), str(empty_result))
	_check("an empty edit list is just the header", empty.size() == WorldSave.HEADER_SIZE,
		"got %d bytes" % empty.size())

	var world := WorldData.new(1)
	var surface := world.gen.height_at(4, 4)
	world.set_block(4, surface, 4, BlockTable.AIR)
	world.set_block(4, surface + 1, 4, BlockTable.COBBLE)
	world.set_block(-1, 200, -1, BlockTable.WOOD)
	world.set_block(20, Chunk.MAX_Y, -3, BlockTable.WATER)
	var dark := WorldData.new(1, DimensionTable.DARK)
	var dark_surface := dark.gen.height_at(2, 2)
	dark.set_block(2, dark_surface + 1, 2, BlockTable.PORTAL)
	dark.set_block(2, dark_surface, 2, BlockTable.MACHINE)
	var dimensions := {
		DimensionTable.OVERWORLD: world.edits,
		DimensionTable.DARK: dark.edits,
	}
	var bytes := WorldSave.encode_edits(dimensions)
	_check("six edits across two dimensions take header plus six records",
		bytes.size() == WorldSave.HEADER_SIZE + 6 * WorldSave.EDIT_SIZE,
		"got %d bytes" % bytes.size())
	var decoded := WorldSave.decode_edits(bytes)
	_check("the bytes decode back", bool(decoded.get("ok", false)), str(decoded.get("error", "")))
	var back: Dictionary = decoded.get("dimensions", {})
	_check("the decoded edits equal the originals", back == dimensions,
		str(back.keys()))
	_check("the encoding is deterministic", WorldSave.encode_edits(back) == bytes)
	_check("the two dimensions' edits stay apart",
		back.get(DimensionTable.DARK) == dark.edits
		and back.get(DimensionTable.OVERWORLD) == world.edits
		and back.get(DimensionTable.DARK) != back.get(DimensionTable.OVERWORLD))

	var restored := WorldData.new(1)
	restored.load_edits(back.get(DimensionTable.OVERWORLD, {}))
	_check("the decoded edits rebuild the same world",
		restored.get_block(4, surface, 4) == BlockTable.AIR
		and restored.get_block(4, surface + 1, 4) == BlockTable.COBBLE
		and restored.get_block(-1, 200, -1) == BlockTable.WOOD
		and restored.get_block(20, Chunk.MAX_Y, -3) == BlockTable.WATER)
	var restored_dark := WorldData.new(1, DimensionTable.DARK)
	restored_dark.load_edits(back.get(DimensionTable.DARK, {}))
	_check("the dark dimension's edits rebuild the same blocks",
		restored_dark.get_block(2, dark_surface + 1, 2) == BlockTable.PORTAL
		and restored_dark.get_block(2, dark_surface, 2) == BlockTable.MACHINE)
	_check("the dark edits do not leak into the overworld",
		WorldData.new(1).get_block(2, dark_surface + 1, 2) != BlockTable.PORTAL)

	# Version 1 files (one overworld edit list, 13 bytes per edit) still load (D107).
	var v1 := StreamPeerBuffer.new()
	v1.big_endian = false
	v1.put_data(WorldSave.MAGIC.to_ascii_buffer())
	v1.put_u16(WorldSave.VERSION_1)
	v1.put_u32(2)
	v1.put_32(0)
	v1.put_32(64)
	v1.put_32(0)
	v1.put_u8(BlockTable.COBBLE)
	v1.put_32(1)
	v1.put_32(65)
	v1.put_32(1)
	v1.put_u8(BlockTable.AIR)
	var v1_result := WorldSave.decode_edits(v1.data_array)
	_check("a version 1 save still loads", bool(v1_result.get("ok", false)),
		str(v1_result))
	if bool(v1_result.get("ok", false)):
		var v1_dims: Dictionary = v1_result.get("dimensions", {})
		_check("version 1 edits land in the overworld",
			v1_dims.keys() == [DimensionTable.OVERWORLD], str(v1_dims.keys()))
		var v1_edits: Dictionary = v1_dims.get(DimensionTable.OVERWORLD, {})
		var v1_world := WorldData.new(1)
		v1_world.load_edits(v1_edits)
		_check("version 1 edits restore the blocks",
			v1_world.get_block(0, 64, 0) == BlockTable.COBBLE
			and v1_world.get_block(1, 65, 1) == BlockTable.AIR)

	var bad_magic := bytes.duplicate()
	bad_magic[0] = 0x58
	var magic_result := WorldSave.decode_edits(bad_magic)
	_check("bad magic is refused", not bool(magic_result.get("ok", true))
		and str(magic_result.get("error", "")).find("magic") >= 0, str(magic_result))

	var bad_version := bytes.duplicate()
	bad_version[4] = 9
	var version_result := WorldSave.decode_edits(bad_version)
	_check("a wrong version is refused", not bool(version_result.get("ok", true))
		and str(version_result.get("error", "")).find("version") >= 0, str(version_result))

	var truncated := bytes.slice(0, bytes.size() - 3)
	var truncated_result := WorldSave.decode_edits(truncated)
	_check("a truncated body is refused", not bool(truncated_result.get("ok", true)),
		str(truncated_result))

	var padded := bytes.duplicate()
	padded.append(0)
	var padded_result := WorldSave.decode_edits(padded)
	_check("trailing bytes are refused", not bool(padded_result.get("ok", true)),
		str(padded_result))

	var short_header := bytes.slice(0, 5)
	_check("a short header is refused", not bool(WorldSave.decode_edits(short_header).get("ok", true)))
	_check("empty bytes are refused", not bool(WorldSave.decode_edits(PackedByteArray()).get("ok", true)))

	# Hand-build records with an unknown block id and an unknown dimension index.
	var bogus := StreamPeerBuffer.new()
	bogus.big_endian = false
	bogus.put_data(WorldSave.MAGIC.to_ascii_buffer())
	bogus.put_u16(WorldSave.VERSION)
	bogus.put_u32(1)
	bogus.put_u8(0)
	bogus.put_32(0)
	bogus.put_32(64)
	bogus.put_32(0)
	bogus.put_u8(200)
	var bogus_result := WorldSave.decode_edits(bogus.data_array)
	_check("an unknown block id is refused", not bool(bogus_result.get("ok", true))
		and str(bogus_result.get("error", "")).find("block") >= 0, str(bogus_result))

	var bogus_dim := StreamPeerBuffer.new()
	bogus_dim.big_endian = false
	bogus_dim.put_data(WorldSave.MAGIC.to_ascii_buffer())
	bogus_dim.put_u16(WorldSave.VERSION)
	bogus_dim.put_u32(1)
	bogus_dim.put_u8(9)
	bogus_dim.put_32(0)
	bogus_dim.put_32(64)
	bogus_dim.put_32(0)
	bogus_dim.put_u8(BlockTable.STONE)
	var dim_result := WorldSave.decode_edits(bogus_dim.data_array)
	_check("an unknown dimension index is refused", not bool(dim_result.get("ok", true))
		and str(dim_result.get("error", "")).find("dimension") >= 0, str(dim_result))

	# A count that does not match the body.
	var wrong_count := StreamPeerBuffer.new()
	wrong_count.big_endian = false
	wrong_count.put_data(WorldSave.MAGIC.to_ascii_buffer())
	wrong_count.put_u16(WorldSave.VERSION)
	wrong_count.put_u32(2)
	wrong_count.put_u8(0)
	wrong_count.put_32(0)
	wrong_count.put_32(64)
	wrong_count.put_32(0)
	wrong_count.put_u8(BlockTable.STONE)
	var count_result := WorldSave.decode_edits(wrong_count.data_array)
	_check("a count that disagrees with the body is refused",
		not bool(count_result.get("ok", true)), str(count_result))

	# An edit below the world floor is refused rather than stored.
	var under_world := StreamPeerBuffer.new()
	under_world.big_endian = false
	under_world.put_data(WorldSave.MAGIC.to_ascii_buffer())
	under_world.put_u16(WorldSave.VERSION)
	under_world.put_u32(1)
	under_world.put_u8(0)
	under_world.put_32(0)
	under_world.put_32(Chunk.MIN_Y - 1)
	under_world.put_32(0)
	under_world.put_u8(BlockTable.STONE)
	var under_result := WorldSave.decode_edits(under_world.data_array)
	_check("an edit below the world floor is refused", not bool(under_result.get("ok", true)),
		str(under_result))

	_finish()


func _finish() -> void:
	print("world_save_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

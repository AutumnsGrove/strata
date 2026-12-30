extends SceneTree

## S4: a world's edits encode to bytes and decode back to the same edits (D87, D89). The format is
## versioned and strict: bad magic, a wrong version, a truncated or padded body, a count mismatch
## and an unknown block id are all refused with a reason rather than half-loaded.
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
		and (empty_result.get("edits", {}) as Dictionary).is_empty(), str(empty_result))
	_check("an empty edit list is just the header", empty.size() == WorldSave.HEADER_SIZE,
		"got %d bytes" % empty.size())

	var world := WorldData.new(1)
	var surface := world.gen.height_at(4, 4)
	world.set_block(4, surface, 4, BlockTable.AIR)
	world.set_block(4, surface + 1, 4, BlockTable.COBBLE)
	world.set_block(-1, 200, -1, BlockTable.WOOD)
	world.set_block(20, Chunk.MAX_Y, -3, BlockTable.WATER)
	var bytes := WorldSave.encode_edits(world.edits)
	_check("four edits take header plus four records",
		bytes.size() == WorldSave.HEADER_SIZE + 4 * WorldSave.EDIT_SIZE,
		"got %d bytes" % bytes.size())
	var decoded := WorldSave.decode_edits(bytes)
	_check("the bytes decode back", bool(decoded.get("ok", false)), str(decoded.get("error", "")))
	var back: Dictionary = decoded.get("edits", {})
	_check("the decoded edits equal the originals", back == world.edits)
	_check("the encoding is deterministic",
		WorldSave.encode_edits(back) == bytes)

	var restored := WorldData.new(1)
	restored.load_edits(back)
	_check("the decoded edits rebuild the same world",
		restored.get_block(4, surface, 4) == BlockTable.AIR
		and restored.get_block(4, surface + 1, 4) == BlockTable.COBBLE
		and restored.get_block(-1, 200, -1) == BlockTable.WOOD
		and restored.get_block(20, Chunk.MAX_Y, -3) == BlockTable.WATER)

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

	# Hand-build a record with an unknown block id.
	var bogus := StreamPeerBuffer.new()
	bogus.big_endian = false
	bogus.put_data(WorldSave.MAGIC.to_ascii_buffer())
	bogus.put_u16(WorldSave.VERSION)
	bogus.put_u32(1)
	bogus.put_32(0)
	bogus.put_32(64)
	bogus.put_32(0)
	bogus.put_u8(200)
	var bogus_result := WorldSave.decode_edits(bogus.data_array)
	_check("an unknown block id is refused", not bool(bogus_result.get("ok", true))
		and str(bogus_result.get("error", "")).find("block") >= 0, str(bogus_result))

	# A count that does not match the body.
	var wrong_count := StreamPeerBuffer.new()
	wrong_count.big_endian = false
	wrong_count.put_data(WorldSave.MAGIC.to_ascii_buffer())
	wrong_count.put_u16(WorldSave.VERSION)
	wrong_count.put_u32(2)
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

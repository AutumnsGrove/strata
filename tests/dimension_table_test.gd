extends SceneTree

## S7: the dimension table is pure data (D12, D107): the overworld and the dark dimension, each
## naming its generator, seed salt and sky/light numbers; the dark dimension has no natural light
## and portals lead to the other record.
##
## Run: godot --headless --path . --script res://tests/dimension_table_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ids := DimensionTable.ids()
	_check("there are two dimensions", ids.size() == 2, str(ids))
	_check("the overworld comes first", ids[0] == DimensionTable.OVERWORLD, str(ids))
	_check("the dark dimension is second", ids[1] == DimensionTable.DARK, str(ids))
	_check("every dimension has an index", DimensionTable.index_of(DimensionTable.OVERWORLD) == 0
		and DimensionTable.index_of(DimensionTable.DARK) == 1)
	_check("an index maps back to its id",
		DimensionTable.id_for_index(0) == DimensionTable.OVERWORLD
		and DimensionTable.id_for_index(1) == DimensionTable.DARK)
	_check("an unknown index has no id", DimensionTable.id_for_index(9) == "")

	var overworld := DimensionTable.record(DimensionTable.OVERWORLD)
	var dark := DimensionTable.record(DimensionTable.DARK)
	_check("both records carry the atmosphere fields",
		overworld.has("generator") and overworld.has("natural_light") and overworld.has("sky_top_color")
		and overworld.has("ambient_color") and overworld.has("ambient_energy")
		and overworld.has("fog_enabled") and overworld.has("fog_sky_affect")
		and overworld.has("glow_energy")
		and dark.has("generator") and dark.has("natural_light") and dark.has("sky_top_color")
		and dark.has("ambient_color") and dark.has("ambient_energy")
		and dark.has("fog_enabled") and dark.has("fog_sky_affect")
		and dark.has("glow_energy"))
	_check("the dark dimension fogs its sky while the overworld leaves it alone",
		is_equal_approx(float(dark["fog_sky_affect"]), 1.0)
		and is_zero_approx(float(overworld["fog_sky_affect"])))
	_check("the overworld uses the hills generator with no seed salt",
		overworld["generator"] == "hills" and int(overworld["seed_salt"]) == 0)
	_check("the overworld has natural light",
		bool(overworld["natural_light"]) and float(overworld["glow_energy"]) == 0.0)
	_check("the dark dimension uses the ruins generator with its own seed salt",
		dark["generator"] == "ruins" and int(dark["seed_salt"]) != 0)
	_check("the dark dimension has no natural light",
		not bool(dark["natural_light"]), str(dark))
	_check("the dark dimension has a dim sky and glow (D26)",
		dark["sky_top_color"].r < 0.2 and dark["sky_horizon_color"].r < 0.2
		and float(dark["ambient_energy"]) < float(overworld["ambient_energy"])
		and float(dark["glow_energy"]) > 0.0 and bool(dark["fog_enabled"]))
	_check("the dimension records have names",
		DimensionTable.name_of(DimensionTable.OVERWORLD) == "Overworld"
		and DimensionTable.name_of(DimensionTable.DARK) == "The Dark")
	_check("an unknown dimension has no record", DimensionTable.record("moon").is_empty()
		and DimensionTable.name_of("moon") == "" and DimensionTable.index_of("moon") == -1
		and not DimensionTable.has("moon"))

	_check("a portal leads to the other dimension",
		DimensionTable.other(DimensionTable.OVERWORLD) == DimensionTable.DARK
		and DimensionTable.other(DimensionTable.DARK) == DimensionTable.OVERWORLD
		and DimensionTable.other("moon") == "")

	# Records are copies: mutating what a caller gets does not change the table.
	var copy := DimensionTable.record(DimensionTable.DARK)
	copy["ambient_energy"] = 99.0
	_check("records are copies", float(DimensionTable.record(DimensionTable.DARK)["ambient_energy"]) != 99.0)

	# WorldData picks its generator from the record.
	var plain := WorldData.new(1)
	_check("the overworld world data uses WorldGen",
		plain.dimension_id == DimensionTable.OVERWORLD and plain.gen is WorldGen)
	var dark_data := WorldData.new(1, DimensionTable.DARK)
	_check("the dark world data uses RuinGen",
		dark_data.dimension_id == DimensionTable.DARK and dark_data.gen is RuinGen)
	_check("an unknown dimension falls back to the overworld",
		WorldData.new(1, "moon").dimension_id == DimensionTable.OVERWORLD)
	_check("the same seed makes the same dark terrain",
		WorldData.new(1, DimensionTable.DARK).gen.height_at(4, 4)
		== dark_data.gen.height_at(4, 4))
	_check("the dark dimension has its own terrain, not the overworld's",
		RuinGen.new(1).height_at(4, 4) != WorldGen.new(1).height_at(4, 4))

	_finish()


func _finish() -> void:
	print("dimension_table_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

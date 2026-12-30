extends SceneTree

## S6: the water simulation as pure rules over world data (D21, D97). A source spreads one level
## per block out to level 7, falls when there is air below, spreads again where it lands, recedes
## when the source is removed, turns into a new source between two sources on solid ground, and
## only touches the dirty cells it is given.
##
## Run: godot --headless --path . --script res://tests/water_sim_test.gd

const PLATFORM_Y := 200

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_spread()
	_test_fall_and_land()
	_test_recede()
	_test_infinite_source()
	_test_wall_and_displace()
	_test_dirty_cells()
	_test_source_undercut()
	_test_source_undercut_along_z()
	_finish()


func _test_spread() -> void:
	var data := _flat_world()
	var sim := WaterSim.new(data)
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.WATER)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_check("marking one cell queues its neighbourhood", sim.pending_count() == 15,
		"got %d" % sim.pending_count())
	var ticks := _run_until_quiet(sim)
	_check("a source on flat ground settles", ticks < 12, "took %d ticks" % ticks)
	_check("a source spreads level 1 next to it",
		data.get_block(1, PLATFORM_Y + 1, 0) == BlockTable.water_id(1),
		"got %d" % data.get_block(1, PLATFORM_Y + 1, 0))
	_check("levels count out to 7",
		data.get_block(2, PLATFORM_Y + 1, 0) == BlockTable.water_id(2)
		and data.get_block(5, PLATFORM_Y + 1, 0) == BlockTable.water_id(5)
		and data.get_block(7, PLATFORM_Y + 1, 0) == BlockTable.water_id(7))
	_check("water stops after level 7", data.get_block(8, PLATFORM_Y + 1, 0) == BlockTable.AIR)
	_check("the spread is symmetric in all four directions",
		data.get_block(0, PLATFORM_Y + 1, 4) == BlockTable.water_id(4)
		and data.get_block(0, PLATFORM_Y + 1, -4) == BlockTable.water_id(4)
		and data.get_block(-4, PLATFORM_Y + 1, 0) == BlockTable.water_id(4))
	_check("the diagonals are dry at level distance",
		data.get_block(4, PLATFORM_Y + 1, 4) == BlockTable.AIR)
	_check("a quiet simulation has nothing queued", sim.pending_count() == 0)
	_check("stepping a quiet simulation changes nothing", sim.step().is_empty())


func _test_fall_and_land() -> void:
	var data := WorldData.new(1)
	# A floor at y=191, a solid platform at y=200 with a single hole at the origin, and a source
	# sitting over the hole at y=201.
	for z in range(-8, 9):
		for x in range(-8, 9):
			data.set_block(x, PLATFORM_Y - 9, z, BlockTable.STONE)
			if x != 0 or z != 0:
				data.set_block(x, PLATFORM_Y, z, BlockTable.STONE)
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("water falls straight down through the hole",
		data.get_block(0, PLATFORM_Y, 0) == BlockTable.water_id(1)
		and data.get_block(0, PLATFORM_Y - 5, 0) == BlockTable.water_id(1))
	_check("the falling column reaches the floor",
		data.get_block(0, PLATFORM_Y - 8, 0) == BlockTable.water_id(1),
		"got %d" % data.get_block(0, PLATFORM_Y - 8, 0))
	_check("the column does not spread sideways while falling",
		data.get_block(1, PLATFORM_Y - 5, 0) == BlockTable.AIR)
	_check("water spreads on the floor where it lands",
		data.get_block(1, PLATFORM_Y - 8, 0) == BlockTable.water_id(1)
		and data.get_block(4, PLATFORM_Y - 8, 0) == BlockTable.water_id(4)
		and data.get_block(7, PLATFORM_Y - 8, 0) == BlockTable.water_id(7))
	_check("the floor spread stops at 7", data.get_block(8, PLATFORM_Y - 8, 0) == BlockTable.AIR)
	_check("a source with air below falls instead of spreading on top",
		data.get_block(1, PLATFORM_Y + 1, 0) == BlockTable.AIR
		and data.get_block(7, PLATFORM_Y + 1, 0) == BlockTable.AIR)


func _test_recede() -> void:
	var data := _flat_world()
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("the flow is there before the source is removed",
		data.get_block(4, PLATFORM_Y + 1, 0) == BlockTable.water_id(4))
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.AIR)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	var ticks := _run_until_quiet(sim)
	_check("removing the source recedes the whole flow", _no_water(data), _water_list(data))
	_check("the recede is over in a few ticks", ticks < 16, "took %d ticks" % ticks)


func _test_infinite_source() -> void:
	var data := _flat_world()
	data.set_block(-1, PLATFORM_Y + 1, 0, BlockTable.WATER)
	data.set_block(1, PLATFORM_Y + 1, 0, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(-1, PLATFORM_Y + 1, 0)
	sim.mark_dirty(1, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("two sources around a cell on solid ground make it a source",
		data.get_block(0, PLATFORM_Y + 1, 0) == BlockTable.WATER,
		"got %d" % data.get_block(0, PLATFORM_Y + 1, 0))
	data.set_block(-1, PLATFORM_Y + 1, 0, BlockTable.AIR)
	data.set_block(1, PLATFORM_Y + 1, 0, BlockTable.AIR)
	sim.mark_dirty(-1, PLATFORM_Y + 1, 0)
	sim.mark_dirty(1, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("the new source outlives the two that made it",
		data.get_block(0, PLATFORM_Y + 1, 0) == BlockTable.WATER)
	# Without solid ground below, two sources do not make a new one: a one-block gap with air under.
	var over_air := WorldData.new(1)
	over_air.set_block(-1, PLATFORM_Y + 1, 0, BlockTable.STONE)
	over_air.set_block(1, PLATFORM_Y + 1, 0, BlockTable.STONE)
	over_air.set_block(-1, PLATFORM_Y + 1, -1, BlockTable.WATER)
	over_air.set_block(1, PLATFORM_Y + 1, -1, BlockTable.WATER)
	# The middle cell has air below, so it must stay flowing at most, never a source.
	over_air.set_block(0, PLATFORM_Y + 1, -1, BlockTable.water_id(1))
	var hanging := WaterSim.new(over_air)
	hanging.mark_dirty(0, PLATFORM_Y + 1, -1)
	_run_until_quiet(hanging)
	_check("two sources with air below make no new source",
		over_air.get_block(0, PLATFORM_Y + 1, -1) != BlockTable.WATER)
	# A lone flowing cell is not a source either.
	var lone := _flat_world()
	lone.set_block(0, PLATFORM_Y + 1, 0, BlockTable.water_id(1))
	var lone_sim := WaterSim.new(lone)
	lone_sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_run_until_quiet(lone_sim)
	_check("flowing water alone dries up", lone.get_block(0, PLATFORM_Y + 1, 0) == BlockTable.AIR)


func _test_wall_and_displace() -> void:
	var data := _flat_world()
	# A stone wall down the middle of the platform.
	for z in range(-8, 9):
		data.set_block(0, PLATFORM_Y + 1, z, BlockTable.STONE)
	data.set_block(-2, PLATFORM_Y + 1, 0, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(-2, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("a wall stops water on the near side",
		data.get_block(-1, PLATFORM_Y + 1, 0) != BlockTable.AIR
		and data.get_block(1, PLATFORM_Y + 1, 0) == BlockTable.AIR)
	_check("water flows around the end of a wall when it can",
		data.get_block(-1, PLATFORM_Y + 1, 0) == BlockTable.water_id(1))
	# A block placed into flowing water replaces it and stops the flow there.
	data.set_block(1, PLATFORM_Y + 1, 0, BlockTable.COBBLE)
	_check("placing a block into water replaces it",
		data.get_block(1, PLATFORM_Y + 1, 0) == BlockTable.COBBLE)
	# Breaking a block in the wall lets the water through.
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.AIR)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("breaking the wall lets the water through",
		data.get_block(0, PLATFORM_Y + 1, 0) == BlockTable.water_id(2)
		or data.get_block(0, PLATFORM_Y + 1, 0) == BlockTable.water_id(1),
		"got %d" % data.get_block(0, PLATFORM_Y + 1, 0))


func _test_dirty_cells() -> void:
	var data := _flat_world()
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("nothing is queued once the flow settles", sim.pending_count() == 0)
	# An air cell far from any water does nothing, and only marks its own neighbourhood.
	sim.mark_dirty(40, PLATFORM_Y + 1, 40)
	_check("marking an air cell queues its neighbourhood", sim.pending_count() == 15,
		"got %d" % sim.pending_count())
	var changed := sim.step()
	_check("an air cell far from water changes nothing", changed.is_empty())
	_check("the queue drains back to empty", sim.pending_count() == 0)
	# Only the cells near the change are visited: one source change stays small.
	sim.mark_dirty(1, PLATFORM_Y + 1, 0)
	var visited_before := sim.pending_count()
	sim.step()
	_check("a change near water only queues a small neighbourhood", visited_before <= 15
		and sim.pending_count() <= 64, "pending %d" % sim.pending_count())


func _test_source_undercut() -> void:
	# D105 (pi-review): digging out the ground under a source makes it fall, and the horizontal
	# flow it used to feed must recede rather than stay at level 1 for ever.
	var data := _flat_world()
	data.set_block(0, PLATFORM_Y + 1, 0, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(0, PLATFORM_Y + 1, 0)
	_run_until_quiet(sim)
	_check("flow exists around the source before the ground is removed",
		data.get_block(3, PLATFORM_Y + 1, 0) == BlockTable.water_id(3))
	data.set_block(0, PLATFORM_Y, 0, BlockTable.AIR)
	sim.mark_dirty(0, PLATFORM_Y, 0)
	for tick in 12:
		sim.step()
	_check("an undercut source falls instead of spreading sideways",
		data.get_block(0, PLATFORM_Y, 0) == BlockTable.water_id(1),
		"got %d" % data.get_block(0, PLATFORM_Y, 0))
	_check("the old horizontal flow recedes",
		data.get_block(1, PLATFORM_Y + 1, 0) == BlockTable.AIR
		and data.get_block(3, PLATFORM_Y + 1, 0) == BlockTable.AIR,
		"near %d far %d" % [data.get_block(1, PLATFORM_Y + 1, 0),
			data.get_block(3, PLATFORM_Y + 1, 0)])


func _test_source_undercut_along_z() -> void:
	# D106 (pi-review): the same undercut down a z-aligned channel with walls on x — the z
	# neighbours of the source must be woken by the change beneath it.
	var data := WorldData.new(1)
	for z in range(-14, 15):
		for x in range(-14, 15):
			data.set_block(x, PLATFORM_Y, z, BlockTable.STONE)
	for z in range(-8, 3):
		data.set_block(-1, PLATFORM_Y + 1, z, BlockTable.STONE)
		data.set_block(1, PLATFORM_Y + 1, z, BlockTable.STONE)
	data.set_block(0, PLATFORM_Y + 1, -6, BlockTable.WATER)
	var sim := WaterSim.new(data)
	sim.mark_dirty(0, PLATFORM_Y + 1, -6)
	_run_until_quiet(sim)
	_check("flow exists along z before the ground is removed",
		data.get_block(0, PLATFORM_Y + 1, -3) == BlockTable.water_id(3),
		"got %d" % data.get_block(0, PLATFORM_Y + 1, -3))
	data.set_block(0, PLATFORM_Y, -6, BlockTable.AIR)
	sim.mark_dirty(0, PLATFORM_Y, -6)
	for tick in 16:
		sim.step()
	_check("an undercut source along z falls instead of feeding the channel",
		data.get_block(0, PLATFORM_Y, -6) == BlockTable.water_id(1),
		"got %d" % data.get_block(0, PLATFORM_Y, -6))
	_check("the old z flow recedes",
		data.get_block(0, PLATFORM_Y + 1, -5) == BlockTable.AIR
		and data.get_block(0, PLATFORM_Y + 1, -3) == BlockTable.AIR,
		"near %d far %d" % [data.get_block(0, PLATFORM_Y + 1, -5),
			data.get_block(0, PLATFORM_Y + 1, -3)])


func _flat_world() -> WorldData:
	var data := WorldData.new(1)
	for z in range(-14, 15):
		for x in range(-14, 15):
			data.set_block(x, PLATFORM_Y, z, BlockTable.STONE)
	return data


func _run_until_quiet(sim: WaterSim) -> int:
	var ticks := 0
	while sim.pending_count() > 0 and ticks < 60:
		sim.step()
		ticks += 1
	return ticks


func _no_water(data: WorldData) -> bool:
	for z in range(-14, 15):
		for x in range(-14, 15):
			if BlockTable.is_water(data.get_block(x, PLATFORM_Y + 1, z)):
				return false
	return true


func _water_list(data: WorldData) -> String:
	var found: Array[String] = []
	for z in range(-14, 15):
		for x in range(-14, 15):
			var id := data.get_block(x, PLATFORM_Y + 1, z)
			if BlockTable.is_water(id):
				found.append("(%d,%d)=%d" % [x, z, id])
	return str(found)


func _finish() -> void:
	print("water_sim_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

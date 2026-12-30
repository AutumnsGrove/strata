extends SceneTree

## S1: the day/night driver aims the sun and moon from DayCycle and dims the sky and ambient at
## night. Time is advanced by the test, never by waiting.
##
## Run: godot --headless --path . --script res://tests/day_night_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var rig := _make_rig(300.0)
	root.add_child(rig)
	await process_frame

	var sun := rig.get_node("Sun") as DirectionalLight3D
	var moon := rig.get_node("Moon") as DirectionalLight3D
	var world := rig.get_node("World") as WorldEnvironment
	var driver := rig.get_node("DayNight") as DayNight

	_check("the driver starts at its start time", is_equal_approx(driver.time, 300.0))
	_check("noon sun is at peak energy", is_equal_approx(sun.light_energy, 1.4),
		"got %f" % sun.light_energy)
	_check("noon moon is off", is_zero_approx(moon.light_energy))
	_check("the sun shines along the cycle direction",
		sun.basis.z.is_equal_approx(DayCycle.sun_direction(300.0)))
	_check("the moon shines opposite the sun",
		moon.basis.z.is_equal_approx(-DayCycle.sun_direction(300.0)))
	_check("noon ambient is full", is_equal_approx(world.environment.ambient_light_energy, 1.0))
	_check("noon sky brightness is full",
		is_equal_approx(world.environment.background_energy_multiplier, 1.0))

	# Half a cycle later: midnight.
	driver.advance(510.0)
	_check("midnight lands at 810 seconds", is_equal_approx(driver.time, 810.0))
	_check("midnight sun is off", is_zero_approx(sun.light_energy))
	_check("midnight moon is at peak energy", is_equal_approx(moon.light_energy, 0.2),
		"got %f" % moon.light_energy)
	_check("midnight ambient is dim", is_equal_approx(world.environment.ambient_light_energy, 0.1))
	_check("midnight sky is dim", is_equal_approx(world.environment.background_energy_multiplier, 0.05))

	# Advancing by exactly one cycle returns to the same state.
	var time_before := driver.time
	var sun_before := sun.light_energy
	driver.advance(DayCycle.CYCLE_SECONDS)
	_check("a full cycle is a no-op on the phase", is_equal_approx(driver.time, time_before))
	_check("a full cycle is a no-op on the light", is_equal_approx(sun.light_energy, sun_before))

	# Many small steps sum to one big step.
	var stepped := _make_rig(0.0)
	root.add_child(stepped)
	await process_frame
	var stepped_driver := stepped.get_node("DayNight") as DayNight
	for step in 60:
		stepped_driver.advance(2.5)
	_check("sixty small advances equal one big one", is_equal_approx(stepped_driver.time, 150.0),
		"got %f" % stepped_driver.time)

	# Suspended lighting (D107): the dark dimension keeps the clock ticking without moving lights.
	driver.override_lighting = true
	var time_frozen := driver.time
	var sun_frozen := sun.light_energy
	var ambient_frozen := world.environment.ambient_light_energy
	driver.advance(DayCycle.CYCLE_SECONDS / 4.0)
	_check("suspended lighting keeps the clock ticking",
		not is_equal_approx(driver.time, time_frozen), "time %f" % driver.time)
	_check("suspended lighting leaves the sun alone",
		is_equal_approx(sun.light_energy, sun_frozen))
	_check("suspended lighting leaves the ambient alone",
		is_equal_approx(world.environment.ambient_light_energy, ambient_frozen))
	driver.override_lighting = false
	driver.apply()
	_check("resuming lighting applies the current time again",
		not is_equal_approx(sun.light_energy, sun_frozen),
		"energy %f" % sun.light_energy)

	# Sad route: a driver with nothing wired in still advances without crashing.
	var bare := DayNight.new()
	bare.start_time = 0.0
	bare.auto_advance = false
	root.add_child(bare)
	await process_frame
	bare.advance(123.0)
	_check("a driver with no lights still advances", is_equal_approx(bare.time, 123.0),
		"got %f" % bare.time)

	rig.queue_free()
	stepped.queue_free()
	bare.queue_free()
	await process_frame
	_finish()


func _make_rig(start_time: float) -> Node3D:
	var rig := Node3D.new()
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	rig.add_child(sun)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	rig.add_child(moon)
	var world := WorldEnvironment.new()
	world.name = "World"
	world.environment = Environment.new()
	rig.add_child(world)
	var driver := DayNight.new()
	driver.name = "DayNight"
	driver.sun = sun
	driver.moon = moon
	driver.world_environment = world
	driver.start_time = start_time
	driver.sun_peak_energy = 1.4
	driver.moon_peak_energy = 0.2
	driver.day_ambient_energy = 1.0
	driver.night_ambient_energy = 0.1
	driver.day_sky_energy = 1.0
	driver.night_sky_energy = 0.05
	# The driver only moves when something calls advance(); tests do that themselves.
	driver.auto_advance = false
	rig.add_child(driver)
	return rig


func _finish() -> void:
	print("day_night_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

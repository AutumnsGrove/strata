extends SceneTree

## S1: the day/night clock is pure arithmetic. Ten minutes of day, seven of night, continuous sun
## angle, bright at noon, dark at midnight, and wrapping without a seam.
##
## Run: godot --headless --path . --script res://tests/day_cycle_test.gd

const EPSILON := 0.0001

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("day is ten minutes", is_equal_approx(DayCycle.DAY_SECONDS, 600.0))
	_check("night is seven minutes", is_equal_approx(DayCycle.NIGHT_SECONDS, 420.0))
	_check("full cycle is seventeen minutes", is_equal_approx(DayCycle.CYCLE_SECONDS, 1020.0))

	_check("wrap keeps time inside the cycle", is_equal_approx(DayCycle.fold(-1.0), 1019.0),
		"got %f" % DayCycle.fold(-1.0))
	_check("wrap folds a full cycle to zero", is_zero_approx(DayCycle.fold(DayCycle.CYCLE_SECONDS)))
	_check("wrap moves seconds past the cycle", is_equal_approx(DayCycle.fold(1025.0), 5.0))

	_check("start of the cycle is day", not DayCycle.is_night(0.0))
	_check("the last instant of day is still day", not DayCycle.is_night(599.9))
	_check("the day boundary is night", DayCycle.is_night(600.0))
	_check("the last instant of night is still night", DayCycle.is_night(1019.9))
	_check("the cycle wraps back to day", not DayCycle.is_night(1020.0))

	_check("sunrise starts on the horizon", is_zero_approx(DayCycle.sun_angle(0.0)))
	_check("noon is overhead", is_equal_approx(DayCycle.sun_angle(300.0), PI * 0.5))
	_check("sunset touches the horizon", is_equal_approx(DayCycle.sun_angle(600.0), PI))
	_check("midnight is underfoot", is_equal_approx(DayCycle.sun_angle(810.0), PI * 1.5))
	_check("the sun angle wraps back to sunrise",
		DayCycle.sun_direction(DayCycle.CYCLE_SECONDS).is_equal_approx(DayCycle.sun_direction(0.0)))

	_check("the sun climbs during the day", DayCycle.sun_direction(300.0).y > 0.8,
		"y=%f" % DayCycle.sun_direction(300.0).y)
	_check("the sun is below the ground at midnight", DayCycle.sun_direction(810.0).y < -0.8,
		"y=%f" % DayCycle.sun_direction(810.0).y)
	_check("the sun direction is unit length", is_equal_approx(
		DayCycle.sun_direction(123.0).length(), 1.0))

	_check("noon daylight is full", is_equal_approx(DayCycle.daylight(300.0), 1.0))
	_check("midnight daylight is gone", is_zero_approx(DayCycle.daylight(810.0)))
	_check("sunrise has no direct daylight yet", is_zero_approx(DayCycle.daylight(0.0)))
	_check("daylight rises through the morning",
		DayCycle.daylight(20.0) < DayCycle.daylight(120.0))
	_check("daylight falls through the afternoon",
		DayCycle.daylight(580.0) < DayCycle.daylight(480.0))

	_check("midnight moonlight is full", is_equal_approx(DayCycle.moonlight(810.0), 1.0))
	_check("noon moonlight is gone", is_zero_approx(DayCycle.moonlight(300.0)))
	_check("moonlight rises as the sun sets",
		DayCycle.moonlight(660.0) > DayCycle.moonlight(610.0))

	# Sad route: times outside the cycle still land in the same phase.
	_check("negative time behaves like the wrapped phase",
		is_equal_approx(DayCycle.sun_angle(-60.0), DayCycle.sun_angle(960.0)))
	_check("many cycles later still matches the phase",
		is_equal_approx(DayCycle.daylight(1020.0 * 7.0 + 300.0), DayCycle.daylight(300.0)))

	_finish()


func _finish() -> void:
	print("day_cycle_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

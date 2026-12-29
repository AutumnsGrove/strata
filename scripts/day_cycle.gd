class_name DayCycle
extends RefCounted

## The day/night clock: pure arithmetic over seconds (D31, D19).
##
## Ten minutes of day, seven of night. Time zero is sunrise; the sun crosses the sky once per
## full cycle, going under the ground through the night. Nothing here reads the wall clock or the
## global RNG: callers advance the time they hold.

const DAY_SECONDS := 600.0
const NIGHT_SECONDS := 420.0
const CYCLE_SECONDS := DAY_SECONDS + NIGHT_SECONDS

## A slight southern tilt so the sun never passes exactly through the zenith and lights the
## south faces of blocks.
const SUN_TILT := 0.4

## How far above the horizon the sun climbs before direct daylight reaches full (D15).
const FULL_DAY_ELEVATION := 0.25


## Fold any time into 0..CYCLE_SECONDS.
static func fold(time: float) -> float:
	return fposmod(time, CYCLE_SECONDS)


static func is_night(time: float) -> bool:
	return fold(time) >= DAY_SECONDS


## The sun's angle in radians: 0 at sunrise, PI/2 at noon, PI at sunset, 3PI/2 at midnight.
static func sun_angle(time: float) -> float:
	var folded := fold(time)
	if folded < DAY_SECONDS:
		return PI * folded / DAY_SECONDS
	return PI + PI * (folded - DAY_SECONDS) / NIGHT_SECONDS


## Unit vector from the world toward the sun.
static func sun_direction(time: float) -> Vector3:
	var angle := sun_angle(time)
	return Vector3(cos(angle), sin(angle), SUN_TILT).normalized()


## Normalised direct sunlight, 0 at and below the horizon and 1 once the sun is up.
static func daylight(time: float) -> float:
	return smoothstep(0.0, FULL_DAY_ELEVATION, sun_direction(time).y)


## Normalised moonlight: the moon sits opposite the sun.
static func moonlight(time: float) -> float:
	return smoothstep(0.0, FULL_DAY_ELEVATION, -sun_direction(time).y)

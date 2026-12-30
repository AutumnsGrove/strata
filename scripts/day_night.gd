class_name DayNight
extends Node

## Drives the scene's sun, moon, sky brightness and ambient from the DayCycle clock (D19, D31).
## The scene tunes the energies through exports; the script owns the rule. Time only moves when
## `advance` is called (or `_process` passes its delta), so a test never waits on a wall clock.

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_environment: WorldEnvironment
## Seconds into the cycle to start on: 150 is mid-morning, with the sun already up.
@export var start_time: float = 150.0
@export var sun_peak_energy: float = 1.4
@export var moon_peak_energy: float = 0.2
@export var day_ambient_energy: float = 1.0
@export var night_ambient_energy: float = 0.1
@export var day_sky_energy: float = 1.0
@export var night_sky_energy: float = 0.05
## Whether `_process` advances time on its own; tests turn this off and call `advance`.
@export var auto_advance: bool = true
## When true the clock keeps ticking but the lights and sky are left alone — the dark dimension
## has no natural light and drives its own atmosphere (D107).
@export var override_lighting: bool = false

var time: float = 0.0


func _ready() -> void:
	time = DayCycle.fold(start_time)
	set_process(auto_advance)
	apply()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time = DayCycle.fold(time + delta)
	apply()


func apply() -> void:
	if override_lighting:
		return
	var direction := DayCycle.sun_direction(time)
	if sun != null:
		# A DirectionalLight3D shines along its local -Z; looking_at points -Z at the target.
		sun.basis = Basis.looking_at(-direction, Vector3.UP)
		sun.light_energy = sun_peak_energy * DayCycle.daylight(time)
	if moon != null:
		moon.basis = Basis.looking_at(direction, Vector3.UP)
		moon.light_energy = moon_peak_energy * DayCycle.moonlight(time)
	if world_environment != null and world_environment.environment != null:
		var day := DayCycle.daylight(time)
		var environment := world_environment.environment
		environment.ambient_light_energy = lerpf(night_ambient_energy, day_ambient_energy, day)
		environment.background_energy_multiplier = lerpf(night_sky_energy, day_sky_energy, day)

extends SceneTree

## D123: the repeatable performance benchmark. Drives the real main scene windowed with vsync off
## through four phases — fill the view ring, stand, walk, fly — and reports frame time
## percentiles, per-phase script cost, the worst frame's breakdown and render counters.
##
## Run: make bench DISTANCE=8    (writes screenshots/bench-8.json, gitignored)
## The path is fixed and positions follow elapsed time, so runs are comparable. It uses its own
## throwaway worlds folder and settings file, and quits by itself.

const OUT_DIR := "res://screenshots"
const BENCH_WORLDS := "user://bench_worlds"
const BENCH_SETTINGS := "user://bench_settings.tmp"
const WINDOW_SIZE := Vector2i(1280, 720)
const SEED := "2"
const WALK_SPEED := 5.0
const FLY_SPEED := 30.0
const FLY_HEIGHT := 110.0
const EYE_CLEARANCE := 1.0

var _main: Node3D
var _world: World
var _player: Player
var _options := {"distance": 8.0, "fill": 180.0, "stand": 5.0, "walk": 10.0, "fly": 10.0,
	"collide": 4.0}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2 and _options.has(parts[0]):
			_options[parts[0]] = parts[1].to_float()
	var distance := int(_options["distance"])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_wipe(BENCH_WORLDS)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_main = load("res://scenes/main.tscn").instantiate() as Node3D
	_main.set("settings_path", BENCH_SETTINGS)
	_main.set("world_store_path", BENCH_WORLDS)
	root.add_child(_main)
	root.size = WINDOW_SIZE
	DisplayServer.window_move_to_foreground()
	await process_frame
	var list := _main.get_node("WorldList") as WorldList
	list.name_field.text = "Bench"
	list.seed_field.text = SEED
	list.create_button.pressed.emit()
	await process_frame
	await process_frame
	_world = _main.get_node("World") as World
	_player = _main.get_node("Player") as Player
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var spawn: Vector3 = _main.call("spawn_position")
	_world.view_distance = distance
	_world.collision_distance = int(_options["collide"])
	_world.center = Vector2i(999999, 999999)
	Perf.enabled = true

	var report := {"distance": distance, "window": str(DisplayServer.window_get_size()),
		"budget_ms": _world.load_budget_ms,
		"collision_distance": _world.collision_distance, "phases": {}}
	report["phases"]["fill"] = await _phase("fill", float(_options["fill"]),
		func(_t: float) -> Vector3: return spawn, true)
	report["phases"]["stand"] = await _phase("stand", float(_options["stand"]),
		func(_t: float) -> Vector3: return spawn)
	var walk := float(_options["walk"])
	report["phases"]["walk"] = await _phase("walk", walk,
		func(t: float) -> Vector3: return _on_ground(spawn + Vector3(WALK_SPEED * t, 0.0, 0.0)))
	var from := Vector3(spawn.x + WALK_SPEED * walk, FLY_HEIGHT, spawn.z)
	report["phases"]["fly"] = await _phase("fly", float(_options["fly"]),
		func(t: float) -> Vector3: return from + Vector3(FLY_SPEED * t, 0.0, 0.0))

	var path := "%s/bench-%d.json" % [OUT_DIR, distance]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("bench: wrote " + path)
	_main.queue_free()
	await process_frame
	_wipe(BENCH_WORLDS)
	quit(0)


## Run one phase for `seconds`, placing the player with `at(elapsed)`. With `until_filled` the
## phase also ends once nothing is left to stream.
func _phase(label: String, seconds: float, at: Callable, until_filled := false) -> Dictionary:
	var frames := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var totals := {}
	var worst := {}
	var worst_ms := 0.0
	var pending_peak := 0
	var unfocused := 0
	_player.position = at.call(0.0)
	_player.yaw = -PI / 2.0
	_player.look(Vector2.ZERO)
	await process_frame
	Perf.take()
	var started := Time.get_ticks_usec()
	var last := started
	var elapsed := 0.0
	while elapsed < seconds:
		_player.position = at.call(elapsed)
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		elapsed = (now - started) / 1000000.0
		frames.append(ms)
		if not DisplayServer.window_is_focused():
			unfocused += 1
		var rid := root.get_viewport_rid()
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		var spans := Perf.take()
		for phase: StringName in spans:
			var total: Dictionary = totals.get_or_add(phase, {"usec": 0, "count": 0})
			total["usec"] += spans[phase]["usec"]
			total["count"] += spans[phase]["count"]
		if ms > worst_ms:
			worst_ms = ms
			worst = {}
			for phase: StringName in spans:
				worst[phase] = spans[phase]["usec"] / 1000.0
		pending_peak = maxi(pending_peak, _world.pending.size())
		if until_filled and _world.pending.is_empty() and _world._building_view == null \
				and _world.center == World.chunk_of(_player.position):
			break
	var phases := {}
	for phase: StringName in totals:
		var usec: float = totals[phase]["usec"]
		var count: int = totals[phase]["count"]
		phases[phase] = {"total_ms": usec / 1000.0, "count": count,
			"each_ms": usec / 1000.0 / count, "per_frame_ms": usec / 1000.0 / frames.size()}
	var result := {
		"seconds": elapsed,
		"frame_ms": Perf.summary(frames),
		"fps": frames.size() / elapsed,
		"unfocused_frames": unfocused,
		"render_cpu_ms": Perf.summary(cpu),
		"render_gpu_ms": Perf.summary(gpu),
		"phases": phases,
		"worst_frame_phases_ms": worst,
		"views": _world.views.size(),
		"data_chunks": _world.data.chunks.size(),
		"pending_peak": pending_peak,
		"pending_left": _world.pending.size(),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	}
	_print(label, result)
	return result


func _print(label: String, result: Dictionary) -> void:
	var frame: Dictionary = result["frame_ms"]
	print("bench: %-5s %6.1fs  fps %6.1f  frame p50 %.1f p95 %.1f p99 %.1f max %.1f ms"
		% [label, result["seconds"], result["fps"], frame["p50"], frame["p95"], frame["p99"],
			frame["max"]])
	print("       views %d data %d pending %d  draws %d prims %d  cpu %.1f gpu %.1f ms  mem %.0f/%.0f MB"
		% [result["views"], result["data_chunks"], result["pending_left"], result["draw_calls"],
			result["primitives"], result["render_cpu_ms"]["p50"], result["render_gpu_ms"]["p50"],
			result["static_mb"], result["video_mb"]])
	if result["unfocused_frames"] > 0:
		print("       UNFOCUSED for %d of %d frames: do not trust this phase"
			% [result["unfocused_frames"], frame["count"]])
	var phases: Dictionary = result["phases"]
	for phase: StringName in phases:
		print("       %-8s total %9.1f ms  n %6d  each %8.3f ms"
			% [phase, phases[phase]["total_ms"], phases[phase]["count"], phases[phase]["each_ms"]])
	print("       worst frame: %s" % str(result["worst_frame_phases_ms"]))


func _on_ground(position: Vector3) -> Vector3:
	var height: int = _world.data.gen.height_at(floori(position.x), floori(position.z))
	return Vector3(position.x, maxi(height, WorldGen.SEA_LEVEL) + EYE_CLEARANCE, position.z)


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for folder in dir.get_directories():
		_wipe(path.path_join(folder))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

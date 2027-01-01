class_name Perf
extends RefCounted

## D123: named phase timers and frame statistics for the benchmark (`tools/bench.gd`). Off by
## default, when a span costs one branch. Static, so the pure data code can be timed without being
## handed a node. Spans may nest (`stream` holds `gen`), so phases do not add up to a frame.

static var enabled := false
static var _phases := {}


## The start of a span, or 0 while disabled.
static func begin() -> int:
	return Time.get_ticks_usec() if enabled else 0


static func end(phase: StringName, started: int) -> void:
	if not enabled or started == 0:
		return
	var record: Dictionary = _phases.get_or_add(phase, {"usec": 0, "count": 0})
	record["usec"] += Time.get_ticks_usec() - started
	record["count"] += 1


## Everything recorded since the last take, as {phase: {usec, count}}.
static func take() -> Dictionary:
	var taken := _phases
	_phases = {}
	return taken


## {count, mean, p50, p95, p99, max} with nearest-rank percentiles.
static func summary(samples: PackedFloat64Array) -> Dictionary:
	var sorted := samples.duplicate()
	sorted.sort()
	var count := sorted.size()
	if count == 0:
		return {"count": 0, "mean": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var total := 0.0
	for value in sorted:
		total += value
	return {
		"count": count,
		"mean": total / count,
		"p50": sorted[_rank(50, count)],
		"p95": sorted[_rank(95, count)],
		"p99": sorted[_rank(99, count)],
		"max": sorted[count - 1],
	}


static func _rank(percent: int, count: int) -> int:
	return clampi(ceili(percent * count / 100.0) - 1, 0, count - 1)

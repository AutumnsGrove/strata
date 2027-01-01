extends SceneTree

## D123: the phase timers and frame statistics the benchmark reports from.

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Perf.enabled = false
	Perf.take()
	Perf.end(&"gen", Perf.begin())
	_check("disabled timers record nothing", Perf.take().is_empty())

	Perf.enabled = true
	Perf.end(&"gen", Perf.begin())
	Perf.end(&"gen", Perf.begin())
	var taken := Perf.take()
	_check("a phase counts every span", int(taken.get(&"gen", {}).get("count", 0)) == 2)
	_check("a phase has a duration", int(taken.get(&"gen", {}).get("usec", -1)) >= 0)
	_check("take resets", Perf.take().is_empty())
	Perf.end(&"gen", 0)
	_check("a span begun while disabled is dropped", Perf.take().is_empty())
	Perf.enabled = false

	var samples := PackedFloat64Array()
	for value in range(100, 0, -1):
		samples.append(float(value))
	var stats := Perf.summary(samples)
	_check("count", int(stats["count"]) == 100)
	_check("mean", is_equal_approx(float(stats["mean"]), 50.5))
	_check("p50 is nearest rank", is_equal_approx(float(stats["p50"]), 50.0))
	_check("p95", is_equal_approx(float(stats["p95"]), 95.0))
	_check("p99", is_equal_approx(float(stats["p99"]), 99.0))
	_check("max", is_equal_approx(float(stats["max"]), 100.0))
	_check("the input is left unsorted", is_equal_approx(samples[0], 100.0))

	var one := Perf.summary(PackedFloat64Array([7.0]))
	_check("one sample is every percentile", is_equal_approx(float(one["p99"]), 7.0))
	var none := Perf.summary(PackedFloat64Array())
	_check("no samples reads zero", int(none["count"]) == 0 and float(none["max"]) == 0.0)

	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(label: String, ok: bool) -> void:
	if ok:
		passed += 1
		print("ok   " + label)
	else:
		failed += 1
		print("FAIL " + label)

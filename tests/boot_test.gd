extends SceneTree

## S0: the project boots. The main scene instantiates, the script binds and the root reaches _ready.
##
## Run: godot --headless --path . --script res://tests/boot_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check("the main scene loads", packed != null)
	if packed == null:
		_finish()
		return

	var main: Node = packed.instantiate()
	_check("the main scene instantiates", main != null)
	if main == null:
		_finish()
		return

	root.add_child(main)
	await process_frame

	_check("the root is a Node3D", main is Node3D, "got %s" % main.get_class())
	_check("the root script ran _ready", main.booted)
	_check("the root has its scene children", main.get_child_count() > 0,
		"got %d" % main.get_child_count())

	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("boot_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

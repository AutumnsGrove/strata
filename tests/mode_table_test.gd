extends SceneTree

## S9: the game modes as data (D116). Creative and survival, in that order, each with a display
## name, and `other` names the one you switch to.
##
## Run: godot --headless --path . --script res://tests/mode_table_test.gd

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check("creative is a mode", ModeTable.has(ModeTable.CREATIVE))
	_check("survival is a mode", ModeTable.has(ModeTable.SURVIVAL))
	_check("an unknown mode is not a mode",
		not ModeTable.has("adventure") and not ModeTable.has(""))
	_check("creative is named Creative", ModeTable.name_of(ModeTable.CREATIVE) == "Creative")
	_check("survival is named Survival", ModeTable.name_of(ModeTable.SURVIVAL) == "Survival")
	_check("an unknown mode has no name", ModeTable.name_of("adventure") == "")
	_check("the modes are listed creative then survival",
		ModeTable.ids() == [ModeTable.CREATIVE, ModeTable.SURVIVAL], str(ModeTable.ids()))
	_check("switching from creative goes to survival",
		ModeTable.other(ModeTable.CREATIVE) == ModeTable.SURVIVAL)
	_check("switching from survival goes to creative",
		ModeTable.other(ModeTable.SURVIVAL) == ModeTable.CREATIVE)
	_check("switching from an unknown mode goes nowhere", ModeTable.other("adventure") == "")
	_check("the mode ids are the ones saved in world.json",
		ModeTable.CREATIVE == "creative" and ModeTable.SURVIVAL == "survival")
	_finish()


func _finish() -> void:
	print("mode_table_test: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok   %s" % label)
	else:
		_failed += 1
		print("  FAIL %s%s" % [label, (" (" + detail + ")") if detail != "" else ""])

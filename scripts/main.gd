extends Node3D

## Strata's root. At S0 it does nothing but exist: the boot test proves the project opens,
## its main scene loads, its script binds and the node reaches _ready.

var booted := false


func _ready() -> void:
	booted = true

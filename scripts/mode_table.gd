class_name ModeTable
extends RefCounted

## S9: the game modes as data (D116). Creative is the infinite building mode the world has had
## since S1; survival adds stacks that run out, drops from breaking and no flying. A world's mode
## is the string saved in `world.json` (`mode`), and `M` switches between the two in a running
## world.

const CREATIVE := "creative"
const SURVIVAL := "survival"

const _RECORDS := {
	CREATIVE: {"index": 0, "name": "Creative"},
	SURVIVAL: {"index": 1, "name": "Survival"},
}


## Every mode id, in table order.
static func ids() -> Array[String]:
	var result: Array[String] = []
	for id in _RECORDS:
		result.append(str(id))
	result.sort_custom(func(a: String, b: String) -> bool:
		return int(_RECORDS[a]["index"]) < int(_RECORDS[b]["index"]))
	return result


static func has(id: String) -> bool:
	return _RECORDS.has(id)


static func name_of(id: String) -> String:
	if not _RECORDS.has(id):
		return ""
	return str((_RECORDS[id] as Dictionary)["name"])


## The mode a switch moves to: the other record in the table, or "" for an unknown id.
static func other(id: String) -> String:
	if id == CREATIVE:
		return SURVIVAL
	if id == SURVIVAL:
		return CREATIVE
	return ""

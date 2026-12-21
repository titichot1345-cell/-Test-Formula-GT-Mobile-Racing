extends RefCounted

# Stable entry IDs survive qualifying. Vehicle keys are internal, not real model names.
# AI trims specify estimated acceleration, braking (m/s²) and drag (1/m).
const ENTRIES := {
	"PLAYER": {"key":"gt", "driver":"YOU", "team":"FORMULA GT", "paint":Color("#de2636"), "variant":0, "solver":"sprung"},
	"AI_1": {"key":"arrow", "driver":"A. NOVA", "team":"BLUE ARROW", "paint":Color("#1867fa"), "variant":1, "solver":"kinematic", "skill":"AMATEUR", "trim":Vector3(31,31,0.011)},
	"AI_2": {"key":"comet", "driver":"M. VEGA", "team":"RED COMET", "paint":Color("#ff5428"), "variant":2, "solver":"kinematic", "skill":"PROFESSIONAL", "trim":Vector3(33,33,0.013)},
	"AI_3": {"key":"silver", "driver":"L. KAI", "team":"SILVERLINE", "paint":Color("#a6bbc8"), "variant":3, "solver":"kinematic", "skill":"EXPERT", "trim":Vector3(32,32,0.012)}
}

static func grid(saved: Variant) -> Array:
	var ids := ENTRIES.keys()
	if saved is Array and saved.size() == ids.size():
		for id in ids:
			if not saved.has(id):
				return ids
		return saved.duplicate()
	return ids

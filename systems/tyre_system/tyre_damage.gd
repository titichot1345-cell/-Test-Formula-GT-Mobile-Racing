extends RefCounted
class_name TyreDamage
static func apply_event(wheel: Dictionary, event_name: String, severity: float = 1.0) -> void:
	if not is_finite(severity) or severity <= 0.0: return
	var amount := clampf(severity, 0.0, 1.0)
	match event_name.to_upper():
		"LOCKUP", "FLAT_SPOT":
			wheel["flat_spot"] = clampf(float(wheel.get("flat_spot", 0.0)) + 0.18 * amount, 0.0, 1.0)
		"PUNCTURE":
			wheel["puncture"] = true
		"STRUCTURAL":
			wheel["structural_damage"] = true
		"GRAINING":
			wheel["graining"] = clampf(float(wheel.get("graining", 0.0)) + 0.2 * amount, 0.0, 1.0)
		"BLISTERING":
			wheel["blistering"] = clampf(float(wheel.get("blistering", 0.0)) + 0.2 * amount, 0.0, 1.0)
static func repair_by_replacement(wheel: Dictionary) -> void:
	wheel["puncture"] = false
	wheel["structural_damage"] = false
	wheel["flat_spot"] = 0.0
	wheel["thermal_damage"] = 0.0
	wheel["mechanical_damage"] = 0.0
	wheel["graining"] = 0.0
	wheel["blistering"] = 0.0

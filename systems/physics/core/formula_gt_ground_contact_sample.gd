extends RefCounted
class_name FormulaGTGroundContactSample

var is_grounded: bool = false
var point_world_m: Vector3 = Vector3.ZERO
var normal_world: Vector3 = Vector3.UP
var surface_id: String = "unknown"
var grip_multiplier: float = 1.0

func set_contact(
	contact_point_world_m: Vector3,
	contact_normal_world: Vector3,
	contact_surface_id: String = "asphalt",
	contact_grip_multiplier: float = 1.0
) -> bool:
	if contact_normal_world.length_squared() < 0.000001:
		clear()
		return false
	var normalized_normal: Vector3 = contact_normal_world.normalized()
	if normalized_normal.y < 0.10:
		clear()
		return false
	point_world_m = contact_point_world_m
	normal_world = normalized_normal
	surface_id = contact_surface_id
	grip_multiplier = clampf(contact_grip_multiplier, 0.0, 2.0)
	is_grounded = true
	return true

func clear() -> void:
	is_grounded = false
	point_world_m = Vector3.ZERO
	normal_world = Vector3.UP
	surface_id = "unknown"
	grip_multiplier = 1.0

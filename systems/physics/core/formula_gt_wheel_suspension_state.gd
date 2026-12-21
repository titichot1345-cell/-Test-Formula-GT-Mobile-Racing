extends RefCounted
class_name FormulaGTWheelSuspensionState

const VALID_WHEEL_IDS := ["FL", "FR", "RL", "RR"]

var wheel_id: String = ""
var is_front: bool = false
var is_left: bool = false
var mount_offset_body_m: Vector3 = Vector3.ZERO

var compression_m: float = 0.0
var compression_velocity_mps: float = 0.0
var target_load_n: float = 0.0
var normal_load_n: float = 0.0

var is_grounded: bool = false
var contact_point_world_m: Vector3 = Vector3.ZERO
var contact_normal_world: Vector3 = Vector3.UP
var surface_id: String = "unknown"
var surface_grip_multiplier: float = 1.0

var suspension_force_world_n: Vector3 = Vector3.ZERO
var force_application_point_world_m: Vector3 = Vector3.ZERO

func configure(
	id: String,
	front_axle: bool,
	left_side: bool,
	mount_offset: Vector3
) -> bool:
	if not VALID_WHEEL_IDS.has(id):
		push_error("Invalid Formula GT wheel identifier: " + id)
		return false
	wheel_id = id
	is_front = front_axle
	is_left = left_side
	mount_offset_body_m = mount_offset
	return true

func reset() -> void:
	compression_m = 0.0
	compression_velocity_mps = 0.0
	target_load_n = 0.0
	normal_load_n = 0.0
	is_grounded = false
	contact_point_world_m = Vector3.ZERO
	contact_normal_world = Vector3.UP
	surface_id = "unknown"
	surface_grip_multiplier = 1.0
	suspension_force_world_n = Vector3.ZERO
	force_application_point_world_m = Vector3.ZERO

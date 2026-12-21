extends RefCounted
class_name FormulaGTTyreRuntimeState

var wheel_id: String = ""
var effective_slip_ratio: float = 0.0
var effective_slip_angle_rad: float = 0.0
var raw_slip_ratio: float = 0.0
var raw_slip_angle_rad: float = 0.0
var longitudinal_force_n: float = 0.0
var lateral_force_n: float = 0.0
var friction_utilization: float = 0.0
var effective_friction_coefficient: float = 0.0
var friction_capacity_n: float = 0.0
var wheel_reaction_torque_nm: float = 0.0
var is_grounded: bool = false
var force_world_n: Vector3 = Vector3.ZERO

func reset() -> void:
	effective_slip_ratio = 0.0
	effective_slip_angle_rad = 0.0
	raw_slip_ratio = 0.0
	raw_slip_angle_rad = 0.0
	longitudinal_force_n = 0.0
	lateral_force_n = 0.0
	friction_utilization = 0.0
	effective_friction_coefficient = 0.0
	friction_capacity_n = 0.0
	wheel_reaction_torque_nm = 0.0
	is_grounded = false
	force_world_n = Vector3.ZERO

extends RefCounted
class_name FormulaGTChassisState

# Coordinate convention: +X right, +Y up, -Z forward.
# The quaternion maps body-space vectors into world space.
# Angular velocity and torque accumulators are expressed in body coordinates.
var position_world_m: Vector3 = Vector3.ZERO
var orientation_world_from_body: Quaternion = Quaternion(0.0, 0.0, 0.0, 1.0)
var linear_velocity_world_mps: Vector3 = Vector3.ZERO
var angular_velocity_body_rad_s: Vector3 = Vector3.ZERO

var accumulated_force_world_n: Vector3 = Vector3.ZERO
var accumulated_torque_body_nm: Vector3 = Vector3.ZERO

var last_linear_acceleration_world_mps2: Vector3 = Vector3.ZERO
var last_angular_acceleration_body_rad_s2: Vector3 = Vector3.ZERO

func reset() -> void:
	position_world_m = Vector3.ZERO
	orientation_world_from_body = Quaternion(0.0, 0.0, 0.0, 1.0)
	linear_velocity_world_mps = Vector3.ZERO
	angular_velocity_body_rad_s = Vector3.ZERO
	last_linear_acceleration_world_mps2 = Vector3.ZERO
	last_angular_acceleration_body_rad_s2 = Vector3.ZERO
	clear_accumulators()

func clear_accumulators() -> void:
	accumulated_force_world_n = Vector3.ZERO
	accumulated_torque_body_nm = Vector3.ZERO

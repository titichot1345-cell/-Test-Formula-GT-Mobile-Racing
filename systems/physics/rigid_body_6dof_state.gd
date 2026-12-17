extends RefCounted
class_name RigidBody6DOFState

# World coordinates follow Godot 3D: +X right, +Y up, -Z forward.
# Orientation is a world-from-body quaternion. Angular velocity is world-space.
var position_world_m: Vector3 = Vector3.ZERO
var orientation_world_from_body: Quaternion = Quaternion(0.0, 0.0, 0.0, 1.0)
var linear_velocity_world_mps: Vector3 = Vector3.ZERO
var angular_velocity_world_rad_s: Vector3 = Vector3.ZERO

var accumulated_force_world_n: Vector3 = Vector3.ZERO
var accumulated_torque_world_nm: Vector3 = Vector3.ZERO

func reset_motion() -> void:
	position_world_m = Vector3.ZERO
	orientation_world_from_body = Quaternion(0.0, 0.0, 0.0, 1.0)
	linear_velocity_world_mps = Vector3.ZERO
	angular_velocity_world_rad_s = Vector3.ZERO
	clear_accumulators()

func clear_accumulators() -> void:
	accumulated_force_world_n = Vector3.ZERO
	accumulated_torque_world_nm = Vector3.ZERO

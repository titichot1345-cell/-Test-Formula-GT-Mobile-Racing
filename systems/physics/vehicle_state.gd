extends RefCounted
class_name VehicleState

const WHEEL_IDS := ["FL", "FR", "RL", "RR"]

var speed_mps: float = 0.0
var lateral_velocity_mps: float = 0.0
var yaw_rate_rad_s: float = 0.0
var yaw_angle_rad: float = 0.0
var steering_angle_rad: float = 0.0

var longitudinal_accel_mps2: float = 0.0
var lateral_accel_mps2: float = 0.0
var yaw_accel_rad_s2: float = 0.0

var front_slip_angle_rad: float = 0.0
var rear_slip_angle_rad: float = 0.0

var wheel_loads_n: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var suspension_compression_m: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var suspension_compression_velocity_mps: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var wheel_angular_speed_rad_s: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var wheel_slip_ratio: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var wheel_slip_angle_rad: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var wheel_longitudinal_force_n: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}
var wheel_lateral_force_n: Dictionary = {"FL": 0.0, "FR": 0.0, "RL": 0.0, "RR": 0.0}

var suspension_initialized: bool = false
var wheel_spin_initialized: bool = false

func reset() -> void:
	speed_mps = 0.0
	lateral_velocity_mps = 0.0
	yaw_rate_rad_s = 0.0
	yaw_angle_rad = 0.0
	steering_angle_rad = 0.0
	longitudinal_accel_mps2 = 0.0
	lateral_accel_mps2 = 0.0
	yaw_accel_rad_s2 = 0.0
	front_slip_angle_rad = 0.0
	rear_slip_angle_rad = 0.0
	for wheel_id in WHEEL_IDS:
		wheel_loads_n[wheel_id] = 0.0
		suspension_compression_m[wheel_id] = 0.0
		suspension_compression_velocity_mps[wheel_id] = 0.0
		wheel_angular_speed_rad_s[wheel_id] = 0.0
		wheel_slip_ratio[wheel_id] = 0.0
		wheel_slip_angle_rad[wheel_id] = 0.0
		wheel_longitudinal_force_n[wheel_id] = 0.0
		wheel_lateral_force_n[wheel_id] = 0.0
	suspension_initialized = false
	wheel_spin_initialized = false

extends RefCounted
class_name FormulaGTTyreKinematics

const VALID_WHEEL_IDS := ["FL", "FR", "RL", "RR"]

var wheel_id: String = ""
# Positive longitudinal velocity and wheel surface speed mean forward travel.
var longitudinal_velocity_mps: float = 0.0
# Positive lateral velocity means motion toward the vehicle's right (+body X).
var lateral_velocity_mps: float = 0.0
var wheel_angular_speed_rad_s: float = 0.0
# Positive steering angle rotates the wheel heading toward vehicle-left.
var steering_angle_rad: float = 0.0
var effective_rolling_radius_m: float = 0.33

# Map the existing tyre manager's per-wheel grip value here at integration.
var tyre_grip_multiplier: float = 1.0
# Optional multiplier for the road material / surface model.
var surface_mu_multiplier: float = 1.0

func configure(
	id: String,
	longitudinal_speed: float = 0.0,
	lateral_speed: float = 0.0,
	wheel_angular_speed: float = 0.0,
	steer_angle: float = 0.0,
	rolling_radius: float = 0.33,
	tyre_grip: float = 1.0,
	surface_mu: float = 1.0
) -> bool:
	if not VALID_WHEEL_IDS.has(id):
		push_error("Invalid Formula GT tyre wheel identifier: " + id)
		return false
	if not _is_finite(longitudinal_speed) or not _is_finite(lateral_speed):
		return false
	if not _is_finite(wheel_angular_speed) or not _is_finite(steer_angle):
		return false
	if not _is_finite(rolling_radius) or rolling_radius <= 0.05 or rolling_radius > 1.0:
		return false
	if not _is_finite(tyre_grip) or not _is_finite(surface_mu):
		return false

	wheel_id = id
	longitudinal_velocity_mps = longitudinal_speed
	lateral_velocity_mps = lateral_speed
	wheel_angular_speed_rad_s = wheel_angular_speed
	steering_angle_rad = steer_angle
	effective_rolling_radius_m = rolling_radius
	tyre_grip_multiplier = clampf(tyre_grip, 0.0, 2.0)
	surface_mu_multiplier = clampf(surface_mu, 0.0, 2.0)
	return true

func _is_finite(value: float) -> bool:
	return value == value and absf(value) < 100000000.0

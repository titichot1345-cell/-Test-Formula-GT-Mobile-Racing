extends RefCounted
class_name TyreForceModel

static func lateral_force(
	slip_angle_rad: float,
	vertical_load_n: float,
	friction_coefficient: float,
	cornering_stiffness_n_per_rad: float
) -> float:
	var peak_force_n: float = maxf(0.0, vertical_load_n) * maxf(0.0, friction_coefficient)
	var linear_force_n: float = -cornering_stiffness_n_per_rad * slip_angle_rad
	return clampf(linear_force_n, -peak_force_n, peak_force_n)

static func longitudinal_force(
	slip_ratio: float,
	vertical_load_n: float,
	friction_coefficient: float,
	longitudinal_stiffness_n_per_slip: float
) -> float:
	var peak_force_n: float = maxf(0.0, vertical_load_n) * maxf(0.0, friction_coefficient)
	var requested_force_n: float = longitudinal_stiffness_n_per_slip * slip_ratio
	return clampf(requested_force_n, -peak_force_n, peak_force_n)

static func apply_combined_slip(
	longitudinal_force_n: float,
	lateral_force_n: float,
	vertical_load_n: float,
	friction_coefficient: float
) -> Vector2:
	var force := Vector2(longitudinal_force_n, lateral_force_n)
	var peak_force_n: float = maxf(0.0, vertical_load_n) * maxf(0.0, friction_coefficient)
	var requested_force_n: float = force.length()
	if requested_force_n > peak_force_n and requested_force_n > 0.0001:
		force *= peak_force_n / requested_force_n
	return force

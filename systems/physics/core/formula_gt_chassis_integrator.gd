extends RefCounted
class_name FormulaGTChassisIntegrator

const MIN_MASS_KG: float = 0.001
const MIN_INERTIA_KG_M2: float = 0.001
const MAX_STEP_SECONDS: float = 0.05
const MIN_ROTATION_SPEED_RAD_S: float = 1.0e-9

var gravity_world_mps2: Vector3 = Vector3(0.0, -9.81, 0.0)

func apply_force_world(state: FormulaGTChassisState, force_world_n: Vector3) -> void:
	state.accumulated_force_world_n += force_world_n

func apply_torque_body(state: FormulaGTChassisState, torque_body_nm: Vector3) -> void:
	state.accumulated_torque_body_nm += torque_body_nm

# Both arguments are expressed in body coordinates. The force is rotated into
# world space; its moment is calculated about the chassis centre of mass.
func apply_force_at_body_offset(
	state: FormulaGTChassisState,
	force_body_n: Vector3,
	offset_body_m: Vector3
) -> void:
	state.accumulated_force_world_n += state.orientation_world_from_body * force_body_n
	state.accumulated_torque_body_nm += offset_body_m.cross(force_body_n)

func step(
	state: FormulaGTChassisState,
	mass_kg: float,
	inertia_diagonal_body_kg_m2: Vector3,
	delta_seconds: float
) -> bool:
	if not is_finite(delta_seconds) or delta_seconds <= 0.0 or delta_seconds > MAX_STEP_SECONDS:
		push_error("FormulaGTChassisIntegrator requires a positive fixed step no larger than 50 ms.")
		return false
	if not is_finite(mass_kg) or mass_kg < MIN_MASS_KG:
		push_error("FormulaGTChassisIntegrator requires a positive chassis mass.")
		return false
	if (
		not inertia_diagonal_body_kg_m2.is_finite()
		or inertia_diagonal_body_kg_m2.x < MIN_INERTIA_KG_M2
		or inertia_diagonal_body_kg_m2.y < MIN_INERTIA_KG_M2
		or inertia_diagonal_body_kg_m2.z < MIN_INERTIA_KG_M2
	):
		push_error("FormulaGTChassisIntegrator requires positive principal moments of inertia.")
		return false

	if state == null:
		return false
	if not state.accumulated_force_world_n.is_finite() or not state.accumulated_torque_body_nm.is_finite() or not gravity_world_mps2.is_finite():
		return false
	if not state.position_world_m.is_finite() or not state.linear_velocity_world_mps.is_finite() or not state.angular_velocity_body_rad_s.is_finite() or not state.orientation_world_from_body.is_finite():
		return false

	var orientation_norm: float = state.orientation_world_from_body.length_squared()
	if not is_finite(orientation_norm) or orientation_norm < 1.0e-12:
		return false
	var next_orientation: Quaternion = state.orientation_world_from_body.normalized()

	var total_force_world: Vector3 = (
		state.accumulated_force_world_n + gravity_world_mps2 * mass_kg
	)
	var linear_acceleration_world: Vector3 = total_force_world / mass_kg

	# Semi-implicit Euler: update velocity before position.
	var next_velocity: Vector3 = state.linear_velocity_world_mps + linear_acceleration_world * delta_seconds
	var next_position: Vector3 = state.position_world_m + next_velocity * delta_seconds

	# Euler's rigid-body equation in the body principal-inertia frame:
	# tau = I * alpha + omega x (I * omega).
	var omega_body: Vector3 = state.angular_velocity_body_rad_s
	var inertia_omega := Vector3(
		inertia_diagonal_body_kg_m2.x * omega_body.x,
		inertia_diagonal_body_kg_m2.y * omega_body.y,
		inertia_diagonal_body_kg_m2.z * omega_body.z
	)
	var gyroscopic_moment: Vector3 = omega_body.cross(inertia_omega)
	var net_torque_body: Vector3 = state.accumulated_torque_body_nm - gyroscopic_moment
	var angular_acceleration_body := Vector3(
		net_torque_body.x / inertia_diagonal_body_kg_m2.x,
		net_torque_body.y / inertia_diagonal_body_kg_m2.y,
		net_torque_body.z / inertia_diagonal_body_kg_m2.z
	)

	var next_omega_body: Vector3 = omega_body + angular_acceleration_body * delta_seconds
	var average_omega_body: Vector3 = (omega_body + next_omega_body) * 0.5
	var average_rotation_speed: float = average_omega_body.length()
	if not is_finite(average_rotation_speed):
		return false
	if average_rotation_speed > MIN_ROTATION_SPEED_RAD_S:
		var rotation_delta := Quaternion(
			average_omega_body / average_rotation_speed,
			average_rotation_speed * delta_seconds
		)
		next_orientation = (
			next_orientation * rotation_delta
		).normalized()

	# Reject overflow without partially advancing the chassis state.
	if not linear_acceleration_world.is_finite() or not next_velocity.is_finite() or not next_position.is_finite():
		return false
	if not angular_acceleration_body.is_finite() or not next_omega_body.is_finite() or not next_orientation.is_finite():
		return false
	state.linear_velocity_world_mps = next_velocity
	state.position_world_m = next_position
	state.last_linear_acceleration_world_mps2 = linear_acceleration_world
	state.orientation_world_from_body = next_orientation
	state.angular_velocity_body_rad_s = next_omega_body
	state.last_angular_acceleration_body_rad_s2 = angular_acceleration_body
	state.clear_accumulators()
	return true

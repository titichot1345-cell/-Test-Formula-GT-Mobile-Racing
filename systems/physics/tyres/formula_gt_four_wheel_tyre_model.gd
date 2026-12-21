extends RefCounted
class_name FormulaGTFourWheelTyreModel

const WHEEL_IDS := ["FL", "FR", "RL", "RR"]
const MAX_INPUT_DELTA_SECONDS: float = 0.05
const MIN_NORMAL_LOAD_N: float = 0.1
const MIN_VECTOR_LENGTH_SQUARED: float = 0.000001
const MAX_INPUT_MAGNITUDE: float = 100000000.0

var config: FormulaGTTyreConfig

func configure(tyre_config: FormulaGTTyreConfig) -> void:
	config = tyre_config

func create_standard_runtime_states() -> Array:
	var states: Array = []
	for id in WHEEL_IDS:
		var state := FormulaGTTyreRuntimeState.new()
		state.wheel_id = id
		states.append(state)
	return states

func create_standard_kinematics() -> Array:
	var kinematics: Array = []
	for id in WHEEL_IDS:
		var wheel_kinematics := FormulaGTTyreKinematics.new()
		wheel_kinematics.configure(id)
		kinematics.append(wheel_kinematics)
	return kinematics

# Consumes four suspension outputs and four wheel-frame kinematic inputs.
# Returns road forces in world space and their chassis moment in body space.
func step(
	suspension_wheels: Array,
	wheel_kinematics: Array,
	runtime_states: Array,
	chassis: FormulaGTChassisState,
	delta_seconds: float
) -> Dictionary:
	if config == null or chassis == null:
		push_error("FormulaGTFourWheelTyreModel requires configuration and chassis state.")
		return {}
	if not _configuration_is_valid():
		push_error("FormulaGTFourWheelTyreModel configuration contains invalid values.")
		return {}
	if suspension_wheels.size() != 4 or wheel_kinematics.size() != 4 or runtime_states.size() != 4:
		push_error("FormulaGTFourWheelTyreModel requires four suspension, kinematics and runtime states.")
		return {}
	if delta_seconds != delta_seconds or delta_seconds <= 0.0 or delta_seconds > MAX_INPUT_DELTA_SECONDS:
		push_error("Tyre step must be finite, positive and no larger than 50 ms.")
		return {}

	# Validate every input before changing any persistent tyre state.
	for index in range(4):
		var wheel_input = suspension_wheels[index]
		var kinematics_input = wheel_kinematics[index]
		var state_input = runtime_states[index]
		if not (wheel_input is FormulaGTWheelSuspensionState):
			push_error("Tyre model requires FormulaGTWheelSuspensionState inputs.")
			return {}
		if not (kinematics_input is FormulaGTTyreKinematics):
			push_error("Tyre model requires FormulaGTTyreKinematics inputs.")
			return {}
		if not (state_input is FormulaGTTyreRuntimeState):
			push_error("Tyre model requires FormulaGTTyreRuntimeState inputs.")
			return {}
		if wheel_input.wheel_id != WHEEL_IDS[index]:
			push_error("Suspension wheels must be ordered FL, FR, RL, RR.")
			return {}
		if kinematics_input.wheel_id != WHEEL_IDS[index] or state_input.wheel_id != WHEEL_IDS[index]:
			push_error("Tyre kinematics and runtime states must be ordered FL, FR, RL, RR.")
			return {}
		if not _is_finite(wheel_input.normal_load_n) or wheel_input.normal_load_n < -0.001:
			push_error("Tyre model received an invalid wheel normal load.")
			return {}
		if not _is_finite(kinematics_input.longitudinal_velocity_mps):
			push_error("Tyre model received non-finite longitudinal velocity.")
			return {}
		if not _is_finite(kinematics_input.lateral_velocity_mps):
			push_error("Tyre model received non-finite lateral velocity.")
			return {}
		if not _is_finite(kinematics_input.wheel_angular_speed_rad_s):
			push_error("Tyre model received non-finite wheel angular speed.")
			return {}
		if not _is_finite(kinematics_input.steering_angle_rad):
			push_error("Tyre model received non-finite steering angle.")
			return {}
		if not _is_finite(kinematics_input.effective_rolling_radius_m):
			push_error("Tyre model received non-finite rolling radius.")
			return {}
		if kinematics_input.effective_rolling_radius_m <= 0.05 or kinematics_input.effective_rolling_radius_m > 1.0:
			push_error("Tyre model requires a positive rolling radius.")
			return {}
		if not _is_finite(kinematics_input.tyre_grip_multiplier):
			push_error("Tyre model received non-finite tyre grip.")
			return {}
		if not _is_finite(kinematics_input.surface_mu_multiplier):
			push_error("Tyre model received non-finite surface grip.")
			return {}
		if not _is_finite(wheel_input.surface_grip_multiplier):
			push_error("Tyre model received non-finite contact surface grip.")
			return {}
		if not _is_finite(state_input.effective_slip_ratio) or not _is_finite(state_input.effective_slip_angle_rad):
			push_error("Tyre model received a non-finite relaxation state.")
			return {}
		if not _is_finite_vector3(wheel_input.contact_normal_world):
			push_error("Tyre model received a non-finite contact normal.")
			return {}
		if not _is_finite_vector3(wheel_input.contact_point_world_m):
			push_error("Tyre model received a non-finite contact point.")
			return {}
		if wheel_input.is_grounded and wheel_input.contact_normal_world.length_squared() < MIN_VECTOR_LENGTH_SQUARED:
			push_error("A grounded tyre requires a valid contact normal.")
			return {}

	if not _is_finite_vector3(chassis.position_world_m):
		push_error("Tyre model received a non-finite chassis position.")
		return {}
	var source_orientation: Quaternion = chassis.orientation_world_from_body
	if not _is_finite(source_orientation.x) or not _is_finite(source_orientation.y):
		push_error("Tyre model received a non-finite chassis orientation.")
		return {}
	if not _is_finite(source_orientation.z) or not _is_finite(source_orientation.w):
		push_error("Tyre model received a non-finite chassis orientation.")
		return {}
	if source_orientation.length_squared() < MIN_VECTOR_LENGTH_SQUARED:
		push_error("Tyre model received a zero chassis orientation.")
		return {}
	var body_orientation: Quaternion = chassis.orientation_world_from_body.normalized()
	var total_force_world := Vector3.ZERO
	var total_torque_body := Vector3.ZERO
	var wheel_results: Dictionary = {}
	var grounded_count: int = 0
	var total_normal_load: float = 0.0
	var total_friction_capacity: float = 0.0
	var maximum_utilization: float = 0.0

	var reference_load: float = maxf(1.0, config.reference_normal_load_n)
	var load_exponent: float = clampf(config.load_sensitivity_exponent, 0.65, 1.0)
	var longitudinal_stiffness: float = maxf(0.0, config.longitudinal_stiffness_n_per_slip)
	var lateral_stiffness: float = maxf(0.0, config.lateral_stiffness_n_per_rad)
	var longitudinal_relaxation: float = maxf(0.01, config.longitudinal_relaxation_length_m)
	var lateral_relaxation: float = maxf(0.01, config.lateral_relaxation_length_m)
	var minimum_slip_speed: float = maxf(0.1, config.minimum_slip_speed_mps)
	var minimum_relaxation_speed: float = maxf(0.1, config.minimum_relaxation_speed_mps)
	var maximum_slip_ratio: float = maxf(0.1, config.maximum_slip_ratio)
	var maximum_slip_angle: float = clampf(config.maximum_slip_angle_rad, 0.1, 1.5)

	for index in range(4):
		var wheel = suspension_wheels[index]
		var kinematics = wheel_kinematics[index]
		var state = runtime_states[index]

		var longitudinal_speed: float = kinematics.longitudinal_velocity_mps
		var lateral_speed: float = kinematics.lateral_velocity_mps
		var rolling_speed: float = (
			kinematics.wheel_angular_speed_rad_s * kinematics.effective_rolling_radius_m
		)
		var slip_denominator: float = maxf(absf(longitudinal_speed), minimum_slip_speed)
		var raw_slip_ratio: float = clampf(
			(rolling_speed - longitudinal_speed) / slip_denominator,
			-maximum_slip_ratio,
			maximum_slip_ratio
		)
		var travel_direction: float = -1.0 if longitudinal_speed < 0.0 else 1.0
		var raw_slip_angle: float = clampf(
			atan2(lateral_speed * travel_direction, maxf(absf(longitudinal_speed), minimum_slip_speed)),
			-maximum_slip_angle,
			maximum_slip_angle
		)

		# First-order relaxation: the contact patch builds force over distance,
		# with speed floored to keep the state responsive near standstill.
		var relaxation_speed: float = maxf(absf(longitudinal_speed), minimum_relaxation_speed)
		var longitudinal_blend: float = 1.0 - exp(
			-relaxation_speed * delta_seconds / longitudinal_relaxation
		)
		var lateral_blend: float = 1.0 - exp(
			-relaxation_speed * delta_seconds / lateral_relaxation
		)
		state.raw_slip_ratio = raw_slip_ratio
		state.raw_slip_angle_rad = raw_slip_angle
		state.effective_slip_ratio = lerpf(
			state.effective_slip_ratio, raw_slip_ratio, clampf(longitudinal_blend, 0.0, 1.0)
		)
		state.effective_slip_angle_rad = lerpf(
			state.effective_slip_angle_rad, raw_slip_angle, clampf(lateral_blend, 0.0, 1.0)
		)

		var normal_load: float = maxf(0.0, wheel.normal_load_n)
		var grounded: bool = wheel.is_grounded and normal_load >= MIN_NORMAL_LOAD_N
		var longitudinal_force: float = 0.0
		var lateral_force: float = 0.0
		var friction_utilization: float = 0.0
		var effective_mu: float = 0.0
		var friction_capacity: float = 0.0
		var force_world := Vector3.ZERO

		if grounded:
			var load_ratio: float = maxf(0.05, normal_load / reference_load)
			var stiffness_scale: float = pow(load_ratio, load_exponent)
			# Load sensitivity reduces mu at higher Fz while keeping total capacity
			# sub-linear instead of making grip grow in direct proportion to load.
			var friction_load_scale: float = pow(load_ratio, load_exponent - 1.0)
			var grip_scale: float = (
				clampf(kinematics.tyre_grip_multiplier, 0.0, 2.0)
				* clampf(kinematics.surface_mu_multiplier, 0.0, 2.0)
				* clampf(wheel.surface_grip_multiplier, 0.0, 2.0)
			)
			effective_mu = maxf(0.0, config.base_friction_coefficient) * friction_load_scale * grip_scale
			friction_capacity = effective_mu * normal_load

			var requested_longitudinal_force: float = (
				longitudinal_stiffness * stiffness_scale * state.effective_slip_ratio
			)
			var requested_lateral_force: float = (
				-lateral_stiffness * stiffness_scale * tan(state.effective_slip_angle_rad)
			)
			if friction_capacity > 0.001:
				var requested_x: float = requested_longitudinal_force / friction_capacity
				var requested_y: float = requested_lateral_force / friction_capacity
				var requested_utilization: float = sqrt(
					requested_x * requested_x + requested_y * requested_y
				)
				var combined_slip_scale: float = (
					1.0 / requested_utilization if requested_utilization > 1.0 else 1.0
				)
				longitudinal_force = requested_longitudinal_force * combined_slip_scale
				lateral_force = requested_lateral_force * combined_slip_scale
				friction_utilization = minf(1.0, requested_utilization)

			# Build a steered tyre frame, then project it onto the road tangent plane.
			var steering_rotation := Quaternion(Vector3.UP, kinematics.steering_angle_rad)
			var forward_body: Vector3 = steering_rotation * Vector3(0.0, 0.0, -1.0)
			var forward_world_unprojected: Vector3 = body_orientation * forward_body
			var contact_normal: Vector3 = wheel.contact_normal_world.normalized()
			var forward_world: Vector3 = _project_unit_vector(
				forward_world_unprojected, contact_normal
			)
			if forward_world.length_squared() > MIN_VECTOR_LENGTH_SQUARED:
				# With +X right, forward (-Z) crossed with up gives +X/right.
				var right_world: Vector3 = forward_world.cross(contact_normal).normalized()
				force_world = (
					forward_world * longitudinal_force + right_world * lateral_force
				)
				force_world -= contact_normal * force_world.dot(contact_normal)

				var lever_arm_world: Vector3 = (
					wheel.contact_point_world_m - chassis.position_world_m
				)
				var moment_world: Vector3 = lever_arm_world.cross(force_world)
				total_force_world += force_world
				total_torque_body += body_orientation.inverse() * moment_world
				grounded_count += 1
				total_normal_load += normal_load
				total_friction_capacity += friction_capacity
				maximum_utilization = maxf(maximum_utilization, friction_utilization)

		state.longitudinal_force_n = longitudinal_force
		state.lateral_force_n = lateral_force
		state.friction_utilization = friction_utilization
		state.effective_friction_coefficient = effective_mu
		state.friction_capacity_n = friction_capacity
		state.wheel_reaction_torque_nm = (
			-longitudinal_force * kinematics.effective_rolling_radius_m
		)
		state.is_grounded = grounded
		state.force_world_n = force_world

		wheel_results[wheel.wheel_id] = {
			"grounded": grounded,
			"raw_slip_ratio": raw_slip_ratio,
			"effective_slip_ratio": state.effective_slip_ratio,
			"raw_slip_angle_rad": raw_slip_angle,
			"effective_slip_angle_rad": state.effective_slip_angle_rad,
			"longitudinal_force_n": longitudinal_force,
			"lateral_force_n": lateral_force,
			"wheel_reaction_torque_nm": state.wheel_reaction_torque_nm,
			"effective_friction_coefficient": effective_mu,
			"friction_capacity_n": friction_capacity,
			"friction_utilization": friction_utilization,
			"force_world_n": force_world
		}

	return {
		"total_force_world_n": total_force_world,
		"total_torque_body_nm": total_torque_body,
		"wheel_results": wheel_results,
		"grounded_wheel_count": grounded_count,
		"total_normal_load_n": total_normal_load,
		"total_friction_capacity_n": total_friction_capacity,
		"maximum_friction_utilization": maximum_utilization
	}

func _configuration_is_valid() -> bool:
	return (
		_is_finite(config.base_friction_coefficient)
		and config.base_friction_coefficient >= 0.0
		and _is_finite(config.reference_normal_load_n)
		and config.reference_normal_load_n > 0.0
		and _is_finite(config.load_sensitivity_exponent)
		and config.load_sensitivity_exponent > 0.0
		and _is_finite(config.longitudinal_stiffness_n_per_slip)
		and config.longitudinal_stiffness_n_per_slip >= 0.0
		and _is_finite(config.lateral_stiffness_n_per_rad)
		and config.lateral_stiffness_n_per_rad >= 0.0
		and _is_finite(config.longitudinal_relaxation_length_m)
		and config.longitudinal_relaxation_length_m > 0.0
		and _is_finite(config.lateral_relaxation_length_m)
		and config.lateral_relaxation_length_m > 0.0
		and _is_finite(config.minimum_slip_speed_mps)
		and config.minimum_slip_speed_mps > 0.0
		and _is_finite(config.minimum_relaxation_speed_mps)
		and config.minimum_relaxation_speed_mps > 0.0
		and _is_finite(config.maximum_slip_ratio)
		and config.maximum_slip_ratio > 0.0
		and _is_finite(config.maximum_slip_angle_rad)
		and config.maximum_slip_angle_rad > 0.0
	)

func _project_unit_vector(vector: Vector3, normal: Vector3) -> Vector3:
	var projected: Vector3 = vector - normal * vector.dot(normal)
	if projected.length_squared() <= MIN_VECTOR_LENGTH_SQUARED:
		return Vector3.ZERO
	return projected.normalized()

func _is_finite(value: float) -> bool:
	return value == value and absf(value) < MAX_INPUT_MAGNITUDE

func _is_finite_vector3(value: Vector3) -> bool:
	return (
		_is_finite(value.x)
		and _is_finite(value.y)
		and _is_finite(value.z)
	)

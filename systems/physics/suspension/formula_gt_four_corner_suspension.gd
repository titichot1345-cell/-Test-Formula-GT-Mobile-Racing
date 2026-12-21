extends RefCounted
class_name FormulaGTFourCornerSuspension

const WHEEL_IDS := ["FL", "FR", "RL", "RR"]
const MAX_INPUT_DELTA_SECONDS: float = 0.05
const MAX_INTERNAL_STEP_SECONDS: float = 1.0 / 240.0
const MIN_CORNER_MASS_KG: float = 1.0
const MIN_SPRING_RATE_N_PER_M: float = 1.0

var config: FormulaGTSuspensionConfig

func configure(suspension_config: FormulaGTSuspensionConfig) -> void:
	config = suspension_config

func create_standard_wheel_states() -> Array:
	var wheels: Array = []
	if config == null:
		push_error("FormulaGTFourCornerSuspension requires configuration before creating wheels.")
		return wheels

	var front_fraction: float = clampf(config.front_weight_fraction, 0.20, 0.80)
	var front_mount_z: float = -config.wheelbase_m * (1.0 - front_fraction)
	var rear_mount_z: float = config.wheelbase_m * front_fraction
	var half_track: float = config.track_width_m * 0.5
	var mount_y: float = config.suspension_mount_height_m

	var definitions: Array = [
		["FL", true, true, Vector3(-half_track, mount_y, front_mount_z)],
		["FR", true, false, Vector3(half_track, mount_y, front_mount_z)],
		["RL", false, true, Vector3(-half_track, mount_y, rear_mount_z)],
		["RR", false, false, Vector3(half_track, mount_y, rear_mount_z)]
	]
	for definition in definitions:
		var wheel := FormulaGTWheelSuspensionState.new()
		wheel.configure(
			String(definition[0]),
			bool(definition[1]),
			bool(definition[2]),
			definition[3]
		)
		wheels.append(wheel)
	return wheels

func create_ground_contact_samples() -> Array:
	var contacts: Array = []
	for _wheel_id in WHEEL_IDS:
		contacts.append(FormulaGTGroundContactSample.new())
	return contacts

# Positive longitudinal acceleration transfers load rearward.
# Positive body-X lateral acceleration transfers load to the left-side wheels.
func calculate_target_wheel_loads(
	longitudinal_accel_mps2: float,
	lateral_accel_mps2: float,
	total_downforce_n: float
) -> Dictionary:
	if config == null:
		return {}

	var mass: float = maxf(1.0, config.mass_kg)
	var wheelbase: float = maxf(0.5, config.wheelbase_m)
	var track: float = maxf(0.5, config.track_width_m)
	var front_fraction: float = clampf(config.front_weight_fraction, 0.20, 0.80)
	var front_aero_fraction: float = clampf(config.front_aero_load_fraction, 0.0, 1.0)
	var total_aero: float = maxf(0.0, total_downforce_n)

	var static_weight: float = mass * maxf(0.1, config.gravity_mps2)
	var total_vertical_load: float = static_weight + total_aero
	var longitudinal_transfer: float = (
		mass * longitudinal_accel_mps2 * maxf(0.01, config.cg_height_m) / wheelbase
	)

	var front_axle_load: float = clampf(
		static_weight * front_fraction
		+ total_aero * front_aero_fraction
		- longitudinal_transfer,
		0.0,
		total_vertical_load
	)
	var rear_axle_load: float = total_vertical_load - front_axle_load

	var lateral_transfer: float = (
		mass * lateral_accel_mps2 * maxf(0.01, config.cg_height_m) / track
	)
	var front_roll_share: float = clampf(config.front_roll_stiffness_fraction, 0.05, 0.95)
	var front_side_transfer: float = clampf(
		lateral_transfer * front_roll_share,
		-front_axle_load * 0.5,
		front_axle_load * 0.5
	)
	var rear_side_transfer: float = clampf(
		lateral_transfer * (1.0 - front_roll_share),
		-rear_axle_load * 0.5,
		rear_axle_load * 0.5
	)

	return {
		"FL": maxf(0.0, front_axle_load * 0.5 + front_side_transfer),
		"FR": maxf(0.0, front_axle_load * 0.5 - front_side_transfer),
		"RL": maxf(0.0, rear_axle_load * 0.5 + rear_side_transfer),
		"RR": maxf(0.0, rear_axle_load * 0.5 - rear_side_transfer),
		"total_vertical_load_n": total_vertical_load,
		"front_axle_load_n": front_axle_load,
		"rear_axle_load_n": rear_axle_load,
		"longitudinal_transfer_n": longitudinal_transfer,
		"lateral_transfer_n": lateral_transfer
	}

func step(
	chassis: FormulaGTChassisState,
	wheel_states: Array,
	ground_contacts: Array,
	longitudinal_accel_mps2: float,
	lateral_accel_mps2: float,
	total_downforce_n: float,
	delta_seconds: float
) -> Dictionary:
	if config == null or chassis == null:
		push_error("FormulaGTFourCornerSuspension is missing its configuration or chassis state.")
		return {}
	if wheel_states.size() != 4 or ground_contacts.size() != 4:
		push_error("FormulaGTFourCornerSuspension requires exactly four wheel states and four contact samples.")
		return {}
	if delta_seconds != delta_seconds or delta_seconds <= 0.0 or delta_seconds > MAX_INPUT_DELTA_SECONDS:
		push_error("Suspension step must be finite, positive and no larger than 50 ms.")
		return {}

	# Validate the complete input set before mutating any wheel state.
	for index in range(4):
		var wheel_input = wheel_states[index]
		var contact_input = ground_contacts[index]
		if not (wheel_input is FormulaGTWheelSuspensionState):
			push_error("Suspension wheel inputs must be FormulaGTWheelSuspensionState objects.")
			return {}
		if not (contact_input is FormulaGTGroundContactSample):
			push_error("Suspension contacts must be FormulaGTGroundContactSample objects.")
			return {}
		if wheel_input.wheel_id != WHEEL_IDS[index]:
			push_error("Wheel states must be ordered FL, FR, RL, RR.")
			return {}

	var target_loads: Dictionary = calculate_target_wheel_loads(
		longitudinal_accel_mps2,
		lateral_accel_mps2,
		total_downforce_n
	)
	var substep_count: int = maxi(1, ceili(delta_seconds / MAX_INTERNAL_STEP_SECONDS))
	var substep_seconds: float = delta_seconds / float(substep_count)
	var total_force_world := Vector3.ZERO
	var total_torque_body := Vector3.ZERO
	var wheel_results: Dictionary = {}
	var grounded_count: int = 0
	var total_normal_load: float = 0.0
	var orientation: Quaternion = chassis.orientation_world_from_body.normalized()

	for index in range(4):
		var wheel = wheel_states[index]
		var contact = ground_contacts[index]
		var target_load: float = float(target_loads[wheel.wheel_id])
		wheel.target_load_n = target_load

		var contact_normal_valid: bool = (
			contact.normal_world.length_squared() > 0.000001
			and contact.normal_world.normalized().y >= 0.10
		)
		var is_grounded: bool = contact.is_grounded and contact_normal_valid
		wheel.is_grounded = is_grounded
		wheel.contact_point_world_m = contact.point_world_m
		wheel.contact_normal_world = contact.normal_world.normalized() if contact_normal_valid else Vector3.UP
		wheel.surface_id = contact.surface_id if is_grounded else "airborne"
		wheel.surface_grip_multiplier = contact.grip_multiplier if is_grounded else 1.0

		var spring_rate: float = (
			maxf(MIN_SPRING_RATE_N_PER_M, config.front_spring_rate_n_per_m)
			if wheel.is_front
			else maxf(MIN_SPRING_RATE_N_PER_M, config.rear_spring_rate_n_per_m)
		)
		var damper_rate: float = (
			maxf(0.0, config.front_damper_rate_n_s_per_m)
			if wheel.is_front
			else maxf(0.0, config.rear_damper_rate_n_s_per_m)
		)
		var corner_mass_fraction: float = (
			clampf(config.front_weight_fraction, 0.20, 0.80)
			if wheel.is_front
			else 1.0 - clampf(config.front_weight_fraction, 0.20, 0.80)
		)
		var sprung_corner_mass: float = maxf(
			MIN_CORNER_MASS_KG,
			config.mass_kg * corner_mass_fraction * 0.5
		)
		var maximum_compression: float = (
			config.front_max_compression_m
			if wheel.is_front
			else config.rear_max_compression_m
		)
		var bump_start: float = (
			minf(config.front_bump_stop_start_m, maximum_compression)
			if wheel.is_front
			else minf(config.rear_bump_stop_start_m, maximum_compression)
		)
		var bump_rate: float = (
			maxf(0.0, config.front_bump_stop_rate_n_per_m)
			if wheel.is_front
			else maxf(0.0, config.rear_bump_stop_rate_n_per_m)
		)

		var external_target_load: float = target_load if is_grounded else 0.0
		for _substep in range(substep_count):
			var spring_force: float = spring_rate * wheel.compression_m
			var bump_stop_force: float = bump_rate * maxf(0.0, wheel.compression_m - bump_start)
			var damper_force: float = damper_rate * wheel.compression_velocity_mps
			var net_suspension_input: float = (
				external_target_load - spring_force - bump_stop_force - damper_force
			)
			var compression_acceleration: float = net_suspension_input / sprung_corner_mass
			wheel.compression_velocity_mps += compression_acceleration * substep_seconds
			wheel.compression_m += wheel.compression_velocity_mps * substep_seconds

			if wheel.compression_m < 0.0:
				wheel.compression_m = 0.0
				if wheel.compression_velocity_mps < 0.0:
					wheel.compression_velocity_mps = 0.0
			elif wheel.compression_m > maximum_compression:
				wheel.compression_m = maximum_compression
				if wheel.compression_velocity_mps > 0.0:
					wheel.compression_velocity_mps = 0.0

		var spring_force_n: float = spring_rate * wheel.compression_m
		var bump_stop_force_n: float = bump_rate * maxf(0.0, wheel.compression_m - bump_start)
		var damper_force_n: float = damper_rate * wheel.compression_velocity_mps
		var supported_load: float = maxf(0.0, spring_force_n + bump_stop_force_n + damper_force_n)

		wheel.normal_load_n = supported_load if is_grounded else 0.0
		wheel.suspension_force_world_n = Vector3.ZERO
		wheel.force_application_point_world_m = (
			chassis.position_world_m + orientation * wheel.mount_offset_body_m
		)

		if is_grounded and wheel.normal_load_n > 0.0:
			var contact_normal: Vector3 = contact.normal_world.normalized()
			wheel.suspension_force_world_n = contact_normal * wheel.normal_load_n
			var lever_arm_world: Vector3 = (
				wheel.force_application_point_world_m - chassis.position_world_m
			)
			var moment_world: Vector3 = lever_arm_world.cross(wheel.suspension_force_world_n)
			total_force_world += wheel.suspension_force_world_n
			total_torque_body += orientation.inverse() * moment_world
			grounded_count += 1
			total_normal_load += wheel.normal_load_n

		wheel_results[wheel.wheel_id] = {
			"grounded": wheel.is_grounded,
			"target_load_n": wheel.target_load_n,
			"normal_load_n": wheel.normal_load_n,
			"compression_m": wheel.compression_m,
			"compression_velocity_mps": wheel.compression_velocity_mps,
			"spring_force_n": spring_force_n,
			"damper_force_n": damper_force_n,
			"bump_stop_force_n": bump_stop_force_n,
			"surface_id": wheel.surface_id,
			"surface_grip_multiplier": wheel.surface_grip_multiplier,
			"suspension_force_world_n": wheel.suspension_force_world_n
		}

	return {
		"total_force_world_n": total_force_world,
		"total_torque_body_nm": total_torque_body,
		"target_wheel_loads_n": target_loads,
		"wheel_results": wheel_results,
		"grounded_wheel_count": grounded_count,
		"total_normal_load_n": total_normal_load,
		"target_total_normal_load_n": float(target_loads.get("total_vertical_load_n", 0.0))
	}

extends RefCounted
class_name SuspensionModel

const GRAVITY_MPS2: float = 9.81

func calculate_target_loads(
	config: VehicleConfig,
	longitudinal_accel_mps2: float,
	lateral_accel_mps2: float,
	downforce_n: float
) -> Dictionary:
	var mass: float = maxf(1.0, config.mass_kg)
	var wheelbase: float = maxf(0.5, config.wheelbase_m)
	var track: float = maxf(0.5, config.track_width_m)
	var front_fraction: float = clampf(config.front_weight_fraction, 0.20, 0.80)
	var total_vertical_load: float = mass * GRAVITY_MPS2 + maxf(0.0, downforce_n)

	# Positive longitudinal acceleration transfers load rearward.
	var longitudinal_transfer: float = mass * longitudinal_accel_mps2 * config.cg_height_m / wheelbase
	var front_axle_load: float = clampf(
		total_vertical_load * front_fraction - longitudinal_transfer,
		total_vertical_load * 0.10,
		total_vertical_load * 0.90
	)
	var rear_axle_load: float = total_vertical_load - front_axle_load

	# Positive lateral acceleration transfers load to the left/outer side.
	var lateral_transfer: float = mass * lateral_accel_mps2 * config.cg_height_m / track
	var front_roll_share: float = clampf(config.front_roll_stiffness_fraction, 0.05, 0.95)
	var front_left_transfer: float = lateral_transfer * front_roll_share * 0.5
	var rear_left_transfer: float = lateral_transfer * (1.0 - front_roll_share) * 0.5

	return {
		"FL": maxf(0.0, front_axle_load * 0.5 + front_left_transfer),
		"FR": maxf(0.0, front_axle_load * 0.5 - front_left_transfer),
		"RL": maxf(0.0, rear_axle_load * 0.5 + rear_left_transfer),
		"RR": maxf(0.0, rear_axle_load * 0.5 - rear_left_transfer)
	}

func initialize(state: VehicleState, config: VehicleConfig, downforce_n: float = 0.0) -> void:
	var targets := calculate_target_loads(config, 0.0, 0.0, downforce_n)
	for wheel_id in VehicleState.WHEEL_IDS:
		var front: bool = wheel_id == "FL" or wheel_id == "FR"
		var spring_rate: float = config.front_spring_rate_n_per_m if front else config.rear_spring_rate_n_per_m
		var max_travel: float = config.front_max_travel_m if front else config.rear_max_travel_m
		var target_load: float = float(targets[wheel_id])
		state.suspension_compression_m[wheel_id] = clampf(target_load / maxf(1.0, spring_rate), 0.0, max_travel)
		state.suspension_compression_velocity_mps[wheel_id] = 0.0
		state.wheel_loads_n[wheel_id] = target_load
	state.suspension_initialized = true

func step(
	state: VehicleState,
	config: VehicleConfig,
	longitudinal_accel_mps2: float,
	lateral_accel_mps2: float,
	downforce_n: float,
	delta: float
) -> Dictionary:
	if delta <= 0.0:
		return state.wheel_loads_n.duplicate()

	if not state.suspension_initialized:
		initialize(state, config, downforce_n)

	var dt: float = minf(delta, 0.05)
	var targets := calculate_target_loads(config, longitudinal_accel_mps2, lateral_accel_mps2, downforce_n)
	var loads: Dictionary = {}

	for wheel_id in VehicleState.WHEEL_IDS:
		var front: bool = wheel_id == "FL" or wheel_id == "FR"
		var spring_rate: float = config.front_spring_rate_n_per_m if front else config.rear_spring_rate_n_per_m
		var damper_rate: float = config.front_damper_n_s_per_m if front else config.rear_damper_n_s_per_m
		var max_travel: float = config.front_max_travel_m if front else config.rear_max_travel_m
		var corner_mass: float = maxf(1.0, config.mass_kg * 0.25)
		var natural_frequency: float = sqrt(maxf(1.0, spring_rate) / corner_mass)
		var target_compression: float = clampf(float(targets[wheel_id]) / maxf(1.0, spring_rate), 0.0, max_travel)
		var compression: float = float(state.suspension_compression_m[wheel_id])
		var compression_velocity: float = float(state.suspension_compression_velocity_mps[wheel_id])

		# Damped second-order response to load transfer; semi-implicit Euler integration.
		var compression_acceleration: float = (
			(target_compression - compression) * natural_frequency * natural_frequency
			- 2.0 * config.suspension_damping_ratio * natural_frequency * compression_velocity
		)
		compression_velocity += compression_acceleration * dt
		compression = clampf(compression + compression_velocity * dt, 0.0, max_travel)
		if compression <= 0.0 and compression_velocity < 0.0:
			compression_velocity = 0.0
		elif compression >= max_travel and compression_velocity > 0.0:
			compression_velocity = 0.0

		var spring_force: float = spring_rate * compression
		var damper_force: float = damper_rate * compression_velocity
		var vertical_load: float = maxf(0.0, spring_force + damper_force)

		state.suspension_compression_m[wheel_id] = compression
		state.suspension_compression_velocity_mps[wheel_id] = compression_velocity
		state.wheel_loads_n[wheel_id] = vertical_load
		loads[wheel_id] = vertical_load

	return loads

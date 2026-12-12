extends RefCounted
class_name VehicleDynamics

const GRAVITY_MPS2: float = 9.81
const MIN_SPEED_FOR_SLIP_MPS: float = 1.0

var config: VehicleConfig

func configure(vehicle_config: VehicleConfig) -> void:
	config = vehicle_config

func step(
	state: VehicleState,
	steering_input: float,
	throttle_input: float,
	brake_input: float,
	tyre_grip: float,
	delta: float
) -> Dictionary:
	if config == null or delta <= 0.0:
		return {}

	var dt: float = minf(delta, 0.05)
	var mass: float = maxf(1.0, config.mass_kg)
	var wheelbase: float = maxf(0.5, config.wheelbase_m)
	var front_fraction: float = clampf(config.front_weight_fraction, 0.20, 0.80)
	var rear_fraction: float = 1.0 - front_fraction
	var speed: float = maxf(0.0, state.speed_mps)
	var throttle: float = clampf(throttle_input, 0.0, 1.0)
	var brake: float = clampf(brake_input, 0.0, 1.0)
	var grip_scale: float = clampf(tyre_grip, 0.10, 1.20)
	var mu: float = config.peak_tyre_mu * grip_scale

	state.steering_angle_rad = clampf(steering_input, -1.0, 1.0) * config.max_steer_angle_rad

	var power_limited_drive_n: float = config.max_engine_power_w / maxf(speed, 8.0)
	var drive_force_n: float = throttle * minf(config.max_drive_force_n, power_limited_drive_n)
	var brake_force_n: float = brake * config.max_brake_force_n
	var drag_force_n: float = config.aero_drag_coefficient * speed * speed
	var rolling_force_n: float = config.rolling_resistance_n if speed > 0.1 else 0.0
	var estimated_ax: float = (drive_force_n - brake_force_n - drag_force_n - rolling_force_n) / mass

	var downforce_n: float = config.aero_downforce_coefficient * speed * speed
	var total_vertical_load_n: float = mass * GRAVITY_MPS2 + downforce_n
	var longitudinal_transfer_n: float = mass * estimated_ax * config.cg_height_m / wheelbase
	var front_load_n: float = clampf(
		total_vertical_load_n * front_fraction - longitudinal_transfer_n,
		total_vertical_load_n * 0.18,
		total_vertical_load_n * 0.82
	)
	var rear_load_n: float = total_vertical_load_n - front_load_n

	var distance_cg_to_front_m: float = wheelbase * rear_fraction
	var distance_cg_to_rear_m: float = wheelbase * front_fraction
	var slip_speed_mps: float = maxf(speed, MIN_SPEED_FOR_SLIP_MPS)
	var front_slip: float = atan2(
		state.lateral_velocity_mps + distance_cg_to_front_m * state.yaw_rate_rad_s,
		slip_speed_mps
	) - state.steering_angle_rad
	var rear_slip: float = atan2(
		state.lateral_velocity_mps - distance_cg_to_rear_m * state.yaw_rate_rad_s,
		slip_speed_mps
	)
	state.front_slip_angle_rad = front_slip
	state.rear_slip_angle_rad = rear_slip

	var front_lateral_n: float = TyreForceModel.lateral_force(
		front_slip,
		front_load_n,
		mu,
		config.front_cornering_stiffness_n_per_rad
	)
	var rear_lateral_n: float = TyreForceModel.lateral_force(
		rear_slip,
		rear_load_n,
		mu,
		config.rear_cornering_stiffness_n_per_rad
	)

	# Rear-wheel drive and a configurable front brake bias are used for this baseline.
	var front_longitudinal_n: float = -brake_force_n * clampf(config.front_brake_bias, 0.0, 1.0)
	var rear_longitudinal_n: float = drive_force_n - brake_force_n * (1.0 - clampf(config.front_brake_bias, 0.0, 1.0))
	var front_force: Vector2 = TyreForceModel.apply_combined_slip(
		front_longitudinal_n,
		front_lateral_n,
		front_load_n,
		mu
	)
	var rear_force: Vector2 = TyreForceModel.apply_combined_slip(
		rear_longitudinal_n,
		rear_lateral_n,
		rear_load_n,
		mu
	)

	var total_longitudinal_n: float = front_force.x + rear_force.x - drag_force_n - rolling_force_n
	var total_lateral_n: float = front_force.y + rear_force.y
	var longitudinal_accel: float = total_longitudinal_n / mass
	var lateral_accel: float = total_lateral_n / mass
	var yaw_inertia: float = maxf(1.0, config.yaw_inertia_kg_m2)
	var yaw_accel: float = (
		distance_cg_to_front_m * front_force.y
		- distance_cg_to_rear_m * rear_force.y
	) / yaw_inertia

	state.longitudinal_accel_mps2 = longitudinal_accel
	state.lateral_accel_mps2 = lateral_accel
	state.yaw_accel_rad_s2 = yaw_accel
	state.speed_mps = clampf(speed + longitudinal_accel * dt, 0.0, config.max_speed_mps)
	state.lateral_velocity_mps = clampf(
		(state.lateral_velocity_mps + (lateral_accel - speed * state.yaw_rate_rad_s) * dt) * exp(-0.18 * dt),
		-45.0,
		45.0
	)
	state.yaw_rate_rad_s = clampf(state.yaw_rate_rad_s + yaw_accel * dt, -5.0, 5.0)
	state.yaw_angle_rad = wrapf(state.yaw_angle_rad + state.yaw_rate_rad_s * dt, -PI, PI)

	# Estimate four corner loads from axle load and lateral load transfer.
	var lateral_transfer_n: float = mass * lateral_accel * config.cg_height_m / maxf(0.5, config.track_width_m)
	var front_transfer_n: float = lateral_transfer_n * front_fraction * 0.5
	var rear_transfer_n: float = lateral_transfer_n * rear_fraction * 0.5
	state.wheel_loads_n = {
		"FL": maxf(0.0, front_load_n * 0.5 - front_transfer_n),
		"FR": maxf(0.0, front_load_n * 0.5 + front_transfer_n),
		"RL": maxf(0.0, rear_load_n * 0.5 - rear_transfer_n),
		"RR": maxf(0.0, rear_load_n * 0.5 + rear_transfer_n)
	}

	return {
		"downforce_n": downforce_n,
		"drag_n": drag_force_n,
		"total_vertical_load_n": total_vertical_load_n,
		"front_vertical_load_n": front_load_n,
		"rear_vertical_load_n": rear_load_n,
		"front_lateral_force_n": front_force.y,
		"rear_lateral_force_n": rear_force.y,
		"longitudinal_force_n": total_longitudinal_n,
		"lateral_force_n": total_lateral_n,
		"friction_coefficient": mu
	}

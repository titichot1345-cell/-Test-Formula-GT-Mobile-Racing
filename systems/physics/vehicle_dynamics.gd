extends RefCounted
class_name VehicleDynamics

const GRAVITY_MPS2: float = 9.81
const WHEEL_IDS := ["FL", "FR", "RL", "RR"]

var config: VehicleConfig
var suspension_model := SuspensionModel.new()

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
	var track_width: float = maxf(0.5, config.track_width_m)
	var front_fraction: float = clampf(config.front_weight_fraction, 0.20, 0.80)
	var rear_fraction: float = 1.0 - front_fraction
	var distance_cg_to_front: float = wheelbase * rear_fraction
	var distance_cg_to_rear: float = wheelbase * front_fraction
	var wheel_radius: float = maxf(0.05, config.wheel_radius_m)
	var wheel_inertia: float = maxf(0.05, config.wheel_inertia_kg_m2)
	var speed: float = maxf(0.0, state.speed_mps)
	var throttle: float = clampf(throttle_input, 0.0, 1.0)
	var brake: float = clampf(brake_input, 0.0, 1.0)
	var grip_scale: float = clampf(tyre_grip, 0.10, 1.20)
	var friction_coefficient: float = maxf(0.1, config.peak_tyre_mu * grip_scale)

	state.steering_angle_rad = clampf(steering_input, -1.0, 1.0) * config.max_steer_angle_rad

	var power_limited_drive_force: float = minf(
		config.max_drive_force_n,
		config.max_engine_power_w / maxf(speed, 8.0)
	) * throttle
	var brake_force: float = maxf(0.0, config.max_brake_force_n) * brake
	var drag_force: float = config.aero_drag_coefficient * speed * speed
	var rolling_force: float = config.rolling_resistance_n if speed > 0.1 else 0.0
	var estimated_longitudinal_accel: float = (
		power_limited_drive_force - brake_force - drag_force - rolling_force
	) / mass
	var downforce: float = config.aero_downforce_coefficient * speed * speed

	if not state.wheel_spin_initialized:
		for wheel_id in WHEEL_IDS:
			state.wheel_angular_speed_rad_s[wheel_id] = speed / wheel_radius
		state.wheel_spin_initialized = true

	var wheel_loads: Dictionary = suspension_model.step(
		state,
		config,
		estimated_longitudinal_accel,
		state.lateral_accel_mps2,
		downforce,
		dt
	)

	var total_longitudinal_force: float = -drag_force - rolling_force
	var total_lateral_force: float = 0.0
	var total_yaw_moment: float = 0.0
	var front_slip_sum: float = 0.0
	var rear_slip_sum: float = 0.0
	var front_wheel_count: int = 0
	var rear_wheel_count: int = 0
	var wheel_results: Dictionary = {}
	var brake_bias: float = clampf(config.front_brake_bias, 0.0, 1.0)

	for wheel_id in WHEEL_IDS:
		var front: bool = wheel_id == "FL" or wheel_id == "FR"
		var left_side: bool = wheel_id == "FL" or wheel_id == "RL"
		var lateral_position: float = -track_width * 0.5 if left_side else track_width * 0.5
		var longitudinal_position: float = distance_cg_to_front if front else -distance_cg_to_rear
		var wheel_steer: float = state.steering_angle_rad if front else 0.0

		# Body axes: positive lateral is right; positive longitudinal is forward.
		var wheel_longitudinal_speed: float = speed - state.yaw_rate_rad_s * lateral_position
		var wheel_lateral_speed: float = state.lateral_velocity_mps + state.yaw_rate_rad_s * longitudinal_position
		var slip_angle: float = atan2(
			wheel_lateral_speed,
			maxf(1.0, absf(wheel_longitudinal_speed))
		) - wheel_steer

		var wheel_omega: float = float(state.wheel_angular_speed_rad_s[wheel_id])
		var slip_ratio: float = (
			wheel_omega * wheel_radius - wheel_longitudinal_speed
		) / maxf(3.0, absf(wheel_longitudinal_speed))
		var vertical_load: float = maxf(0.0, float(wheel_loads.get(wheel_id, 0.0)))
		var cornering_stiffness: float = (
			config.front_cornering_stiffness_n_per_rad
			if front
			else config.rear_cornering_stiffness_n_per_rad
		)
		var lateral_request: float = -cornering_stiffness * slip_angle
		var longitudinal_request: float = (
			config.longitudinal_tyre_stiffness_n_per_slip * slip_ratio
		)
		var local_force: Vector2 = TyreForceModel.apply_combined_slip(
			longitudinal_request,
			lateral_request,
			vertical_load,
			friction_coefficient
		)

		# Rotate each front tyre's local force into the chassis axes.
		var body_lateral_force: float = (
			local_force.x * sin(wheel_steer) + local_force.y * cos(wheel_steer)
		)
		var body_longitudinal_force: float = (
			local_force.x * cos(wheel_steer) - local_force.y * sin(wheel_steer)
		)
		total_lateral_force += body_lateral_force
		total_longitudinal_force += body_longitudinal_force
		total_yaw_moment += (
			longitudinal_position * body_lateral_force
			- lateral_position * body_longitudinal_force
		)

		if front:
			front_slip_sum += slip_angle
			front_wheel_count += 1
		else:
			rear_slip_sum += slip_angle
			rear_wheel_count += 1

		var drive_torque: float = (
			power_limited_drive_force * 0.5 * wheel_radius
			if not front
			else 0.0
		)
		var axle_brake_fraction: float = brake_bias if front else 1.0 - brake_bias
		var brake_force_per_wheel: float = brake_force * axle_brake_fraction * 0.5
		var rotation_sign: float = 1.0
		if absf(wheel_omega) > 0.1:
			rotation_sign = signf(wheel_omega)
		elif absf(wheel_longitudinal_speed) > 0.1:
			rotation_sign = signf(wheel_longitudinal_speed)
		var brake_torque: float = brake_force_per_wheel * wheel_radius * rotation_sign
		var wheel_angular_accel: float = (
			drive_torque - brake_torque - local_force.x * wheel_radius
		) / wheel_inertia
		var maximum_wheel_speed: float = config.max_speed_mps / wheel_radius * 1.5
		state.wheel_angular_speed_rad_s[wheel_id] = clampf(
			wheel_omega + wheel_angular_accel * dt,
			0.0,
			maximum_wheel_speed
		)

		state.wheel_slip_ratio[wheel_id] = clampf(slip_ratio, -2.0, 2.0)
		state.wheel_slip_angle_rad[wheel_id] = slip_angle
		state.wheel_longitudinal_force_n[wheel_id] = body_longitudinal_force
		state.wheel_lateral_force_n[wheel_id] = body_lateral_force
		wheel_results[wheel_id] = {
			"vertical_load_n": vertical_load,
			"slip_ratio": slip_ratio,
			"slip_angle_rad": slip_angle,
			"longitudinal_force_n": body_longitudinal_force,
			"lateral_force_n": body_lateral_force,
			"wheel_speed_rad_s": state.wheel_angular_speed_rad_s[wheel_id]
		}

	var longitudinal_accel: float = total_longitudinal_force / mass
	var lateral_accel: float = total_lateral_force / mass
	var yaw_accel: float = total_yaw_moment / maxf(1.0, config.yaw_inertia_kg_m2)

	state.longitudinal_accel_mps2 = longitudinal_accel
	state.lateral_accel_mps2 = lateral_accel
	state.yaw_accel_rad_s2 = yaw_accel
	state.speed_mps = clampf(speed + longitudinal_accel * dt, 0.0, config.max_speed_mps)
	state.lateral_velocity_mps = clampf(
		(state.lateral_velocity_mps + (lateral_accel - speed * state.yaw_rate_rad_s) * dt) * exp(-0.20 * dt),
		-45.0,
		45.0
	)
	state.yaw_rate_rad_s = clampf(state.yaw_rate_rad_s + yaw_accel * dt, -5.0, 5.0)
	state.yaw_angle_rad = wrapf(state.yaw_angle_rad + state.yaw_rate_rad_s * dt, -PI, PI)
	state.front_slip_angle_rad = front_slip_sum / maxf(1.0, float(front_wheel_count))
	state.rear_slip_angle_rad = rear_slip_sum / maxf(1.0, float(rear_wheel_count))

	var total_vertical_load: float = 0.0
	for wheel_id in WHEEL_IDS:
		total_vertical_load += float(state.wheel_loads_n[wheel_id])

	return {
		"downforce_n": downforce,
		"drag_n": drag_force,
		"total_vertical_load_n": total_vertical_load,
		"longitudinal_force_n": total_longitudinal_force,
		"lateral_force_n": total_lateral_force,
		"yaw_moment_nm": total_yaw_moment,
		"friction_coefficient": friction_coefficient,
		"wheel_results": wheel_results
	}

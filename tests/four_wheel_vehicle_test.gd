extends SceneTree

func _initialize() -> void:
	var config := VehicleConfig.new()
	var state := VehicleState.new()
	var suspension := SuspensionModel.new()

	var static_loads: Dictionary = suspension.calculate_target_loads(config, 0.0, 0.0, 0.0)
	var static_total: float = 0.0
	for wheel_id in VehicleState.WHEEL_IDS:
		static_total += float(static_loads[wheel_id])
	assert(absf(static_total - config.mass_kg * 9.81) < 1.0, "Static wheel loads should equal vehicle weight")

	var braking_loads: Dictionary = suspension.calculate_target_loads(config, -8.0, 0.0, 0.0)
	var braking_front: float = float(braking_loads["FL"]) + float(braking_loads["FR"])
	var braking_rear: float = float(braking_loads["RL"]) + float(braking_loads["RR"])
	assert(braking_front > braking_rear, "Braking should transfer vertical load to the front axle")

	var cornering_loads: Dictionary = suspension.calculate_target_loads(config, 0.0, 8.0, 0.0)
	assert(float(cornering_loads["FL"]) > float(cornering_loads["FR"]), "Positive lateral acceleration should load the outside left wheels")
	assert(float(cornering_loads["RL"]) > float(cornering_loads["RR"]), "Rear lateral load transfer should be visible")

	suspension.initialize(state, config)
	for _frame in range(120):
		suspension.step(state, config, -5.0, 4.0, 3500.0, 1.0 / 60.0)
	for wheel_id in VehicleState.WHEEL_IDS:
		var front: bool = wheel_id == "FL" or wheel_id == "FR"
		var travel_limit: float = config.front_max_travel_m if front else config.rear_max_travel_m
		var travel: float = float(state.suspension_compression_m[wheel_id])
		assert(travel >= 0.0 and travel <= travel_limit, "Suspension travel must remain inside configured limits")

	var dynamics := VehicleDynamics.new()
	dynamics.configure(config)
	var drive_state := VehicleState.new()
	for _frame in range(180):
		dynamics.step(drive_state, 0.0, 1.0, 0.0, 1.0, 1.0 / 60.0)
	var accelerated_speed: float = drive_state.speed_mps
	assert(accelerated_speed > 1.0, "Four-wheel tyre forces should accelerate the vehicle")
	assert(absf(float(drive_state.wheel_slip_ratio["RR"])) > 0.001, "Rear wheel slip ratio should respond to drive torque")

	for _frame in range(120):
		dynamics.step(drive_state, 0.0, 0.0, 1.0, 1.0, 1.0 / 60.0)
	assert(drive_state.speed_mps < accelerated_speed, "Braking should reduce vehicle speed")

	var corner_state := VehicleState.new()
	corner_state.speed_mps = 25.0
	corner_state.wheel_spin_initialized = false
	var corner_result: Dictionary = dynamics.step(corner_state, 0.35, 0.4, 0.0, 1.0, 1.0 / 60.0)
	assert(absf(corner_state.front_slip_angle_rad) > 0.001, "Front wheel steering should create slip angle")
	assert(absf(float(corner_state.wheel_lateral_force_n["FL"])) > 0.0, "Individual front wheel should generate lateral force")
	assert(corner_state.wheel_loads_n.size() == 4, "Four independent vertical loads should be available")

	var wheel_results: Dictionary = corner_result.get("wheel_results", {})
	for wheel_id in VehicleState.WHEEL_IDS:
		var wheel: Dictionary = wheel_results[wheel_id]
		var combined_force: float = Vector2(
			float(wheel["longitudinal_force_n"]),
			float(wheel["lateral_force_n"])
		).length()
		var friction_cap: float = float(wheel["vertical_load_n"]) * float(corner_result["friction_coefficient"])
		assert(combined_force <= friction_cap + 1.0, "Each wheel force must remain inside its friction limit")

	print("Four-wheel vehicle/suspension test completed")
	quit()

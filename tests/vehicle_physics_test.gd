extends SceneTree

func _initialize() -> void:
	var config := VehicleConfig.new()
	var state := VehicleState.new()
	var dynamics := VehicleDynamics.new()
	dynamics.configure(config)

	for _frame in range(180):
		dynamics.step(state, 0.0, 1.0, 0.0, 1.0, 1.0 / 60.0)
	var accelerated_speed: float = state.speed_mps
	assert(accelerated_speed > 1.0, "Throttle should accelerate the vehicle")

	for _frame in range(120):
		dynamics.step(state, 0.0, 0.0, 1.0, 1.0, 1.0 / 60.0)
	assert(state.speed_mps < accelerated_speed, "Brake input should reduce vehicle speed")

	var corner_result: Dictionary = dynamics.step(state, 0.45, 0.6, 0.0, 1.0, 1.0 / 60.0)
	assert(absf(state.front_slip_angle_rad) > 0.001, "Steering should produce a front slip angle")
	assert(state.wheel_loads_n.has("FL") and state.wheel_loads_n.has("RR"), "Four wheel loads should be exposed")
	assert(float(corner_result.get("total_vertical_load_n", 0.0)) > config.mass_kg * 9.0)

	var combined_force: Vector2 = TyreForceModel.apply_combined_slip(8000.0, 8000.0, 5000.0, 1.7)
	assert(combined_force.length() <= 8500.1, "Combined tyre force must remain inside the friction circle")

	print("Vehicle physics foundation test passed")
	quit()

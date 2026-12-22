extends SceneTree

func _initialize() -> void:
	var controller := FormulaGTAIPhysicsController.new()
	var tyres := TyreManager.new()
	var weather := WeatherManager.new()
	controller.reset_at(0.0, 0.0)

	var controls := controller.calculate_controls(25.0)
	assert(float(controls.throttle) >= 0.0 and float(controls.throttle) <= 1.0)
	assert(float(controls.brake) >= 0.0 and float(controls.brake) <= 1.0)
	assert(absf(float(controls.steer)) <= FormulaGTAIPhysicsController.MAX_STEER_RAD)
	assert(is_finite(float(controls.steer)))
	assert(bool(controller.last_speed_profile.get("valid", false)))
	assert(float(controls.target_speed_mps) > 20.0)
	assert(float(controls.target_speed_mps) < 25.0)
	# At the oval's start point the racing line bends toward local +X (right).
	assert(float(controls.steer) > 0.0)

	controller.vehicle.state.linear_velocity_world_mps = (
		controller.vehicle.state.orientation_world_from_body * Vector3.FORWARD * 10.0
	)
	var stop_controls := controller.calculate_controls(0.0)
	assert(is_zero_approx(float(stop_controls.throttle)))
	assert(float(stop_controls.brake) > 0.8)
	controller.vehicle.state.linear_velocity_world_mps = Vector3.ZERO

	var initial_position: Vector3 = controller.vehicle.state.position_world_m
	var dt := 1.0 / 240.0
	for i in range(240):
		assert(controller.step(dt, 25.0, tyres, weather))
	assert(controller.vehicle.state.position_world_m.is_finite())
	assert(controller.vehicle.state.linear_velocity_world_mps.is_finite())
	assert(controller.vehicle.state.orientation_world_from_body.is_finite())
	assert(controller.vehicle.horizontal_speed() > 1.0)
	assert(controller.vehicle.state.position_world_m.distance_to(initial_position) > 0.5)
	assert(controller.progress >= 0.0 and controller.progress < 1.0)

	var invalid := controller.step(0.0, 25.0, tyres, weather)
	assert(not invalid)
	print("AI physics controller regression passed")
	quit()

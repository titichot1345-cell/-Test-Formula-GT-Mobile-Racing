extends SceneTree

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var suspension_config := FormulaGTSuspensionConfig.new()
	var suspension := FormulaGTFourCornerSuspension.new()
	suspension.configure(suspension_config)
	var wheels: Array = suspension.create_standard_wheel_states()
	assert(wheels.size() == 4, "Four suspension wheel states must be created.")

	for index in range(4):
		var wheel = wheels[index]
		wheel.is_grounded = true
		wheel.normal_load_n = 2500.0
		wheel.contact_normal_world = Vector3.UP
		wheel.contact_point_world_m = Vector3(
			wheel.mount_offset_body_m.x,
			0.0,
			wheel.mount_offset_body_m.z
		)
		wheel.surface_grip_multiplier = 1.0

	var tyre_config := FormulaGTTyreConfig.new()
	tyre_config.reference_normal_load_n = 2500.0
	var model := FormulaGTFourWheelTyreModel.new()
	model.configure(tyre_config)
	var kinematics: Array = model.create_standard_kinematics()
	var states: Array = model.create_standard_runtime_states()
	var chassis := FormulaGTChassisState.new()

	for index in range(4):
		var kin = kinematics[index]
		kin.longitudinal_velocity_mps = 20.0
		kin.lateral_velocity_mps = 0.0
		kin.wheel_angular_speed_rad_s = 20.0 / kin.effective_rolling_radius_m

	# Free rolling: matching road and tyre surface speeds produce near-zero force.
	var result: Dictionary = model.step(wheels, kinematics, states, chassis, 1.0 / 240.0)
	assert(not result.is_empty(), "Free-rolling step must return a result.")
	var free_roll: Dictionary = result["wheel_results"]["FL"]
	assert(absf(float(free_roll["longitudinal_force_n"])) < 0.5, "Free rolling must not create drive force.")

	# Positive slip is traction; negative slip is braking.
	var front_left = kinematics[0]
	front_left.wheel_angular_speed_rad_s = 21.0 / front_left.effective_rolling_radius_m
	for _iteration in range(4):
		result = model.step(wheels, kinematics, states, chassis, 0.05)
	var traction: Dictionary = result["wheel_results"]["FL"]
	assert(float(traction["longitudinal_force_n"]) > 0.0, "Positive slip must create forward traction.")

	front_left.wheel_angular_speed_rad_s = 18.0 / front_left.effective_rolling_radius_m
	for _iteration in range(4):
		result = model.step(wheels, kinematics, states, chassis, 0.05)
	var braking: Dictionary = result["wheel_results"]["FL"]
	assert(float(braking["longitudinal_force_n"]) < 0.0, "Negative slip must create braking force.")

	# Positive lateral velocity is opposed by a negative lateral tyre force.
	front_left.wheel_angular_speed_rad_s = 20.0 / front_left.effective_rolling_radius_m
	front_left.lateral_velocity_mps = 3.0
	for _iteration in range(4):
		result = model.step(wheels, kinematics, states, chassis, 0.05)
	var cornering: Dictionary = result["wheel_results"]["FL"]
	assert(float(cornering["effective_slip_angle_rad"]) > 0.0, "Rightward slip angle must be positive.")
	assert(float(cornering["lateral_force_n"]) < 0.0, "Tyre lateral force must oppose rightward slip.")

	# Combined braking / cornering must stay inside the friction ellipse.
	front_left.wheel_angular_speed_rad_s = 10.0 / front_left.effective_rolling_radius_m
	front_left.lateral_velocity_mps = 10.0
	for _iteration in range(8):
		result = model.step(wheels, kinematics, states, chassis, 0.05)
	var combined: Dictionary = result["wheel_results"]["FL"]
	assert(float(combined["friction_utilization"]) <= 1.0001, "Combined slip must respect the friction limit.")
	assert(float(combined["friction_capacity_n"]) > 0.0, "Grounded tyre must have positive friction capacity.")

	# Higher vertical load lowers mu under the configured load-sensitivity exponent.
	front_left.wheel_angular_speed_rad_s = 20.0 / front_left.effective_rolling_radius_m
	front_left.lateral_velocity_mps = 0.0
	wheels[0].normal_load_n = 1250.0
	result = model.step(wheels, kinematics, states, chassis, 0.05)
	var low_load_mu: float = float(result["wheel_results"]["FL"]["effective_friction_coefficient"])
	wheels[0].normal_load_n = 5000.0
	result = model.step(wheels, kinematics, states, chassis, 0.05)
	var high_load_mu: float = float(result["wheel_results"]["FL"]["effective_friction_coefficient"])
	assert(low_load_mu > high_load_mu, "Friction coefficient must reduce as normal load rises.")

	# A short transient step must not jump immediately to the commanded slip.
	states[0].reset()
	front_left.wheel_angular_speed_rad_s = 22.0 / front_left.effective_rolling_radius_m
	result = model.step(wheels, kinematics, states, chassis, 1.0 / 240.0)
	var relaxed: Dictionary = result["wheel_results"]["FL"]
	assert(
		float(relaxed["effective_slip_ratio"]) > 0.0
		and float(relaxed["effective_slip_ratio"]) < float(relaxed["raw_slip_ratio"]),
		"Relaxation length must smooth the tyre response."
	)

	# An airborne wheel must not transmit tyre force.
	wheels[0].is_grounded = false
	result = model.step(wheels, kinematics, states, chassis, 1.0 / 240.0)
	var airborne: Dictionary = result["wheel_results"]["FL"]
	assert(not bool(airborne["grounded"]), "Airborne wheel must be marked ungrounded.")
	var airborne_force: Vector3 = airborne["force_world_n"]
	assert(airborne_force.length() < 0.001, "Airborne wheel must produce zero road force.")

	# Tyre forces on a banked contact must remain tangent to the road plane.
	wheels[0].is_grounded = true
	wheels[0].normal_load_n = 2500.0
	wheels[0].contact_normal_world = Vector3(0.0, 0.95, 0.31).normalized()
	front_left.lateral_velocity_mps = 2.0
	result = model.step(wheels, kinematics, states, chassis, 0.05)
	var banked: Dictionary = result["wheel_results"]["FL"]
	var banked_force: Vector3 = banked["force_world_n"]
	assert(absf(banked_force.dot(wheels[0].contact_normal_world)) < 0.1, "Tyre force must be tangent to banked road.")

	print("PHYSICS TYRE FORCE SMOKE TESTS PASSED")
	quit()

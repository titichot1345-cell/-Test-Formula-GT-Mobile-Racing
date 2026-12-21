extends SceneTree

const ConfigScript = preload("res://systems/physics/config/formula_gt_suspension_config.gd")
const SuspensionSolverScript = preload("res://systems/physics/suspension/formula_gt_four_corner_suspension.gd")
const ChassisStateScript = preload("res://systems/physics/core/formula_gt_chassis_state.gd")

func _initialize() -> void:
	_test_static_load_distribution()
	_test_longitudinal_load_transfer()
	_test_lateral_load_transfer()
	_test_aerodynamic_load()
	_test_dynamic_four_corner_support()
	_test_bump_stop_progression()
	_test_contact_loss_and_surface_data()
	print("Formula GT four-corner suspension smoke tests completed.")
	quit()

func _create_solver():
	var config = ConfigScript.new()
	var solver = SuspensionSolverScript.new()
	solver.configure(config)
	return solver

func _test_static_load_distribution() -> void:
	var solver = _create_solver()
	var config = solver.config
	var loads: Dictionary = solver.calculate_target_wheel_loads(0.0, 0.0, 0.0)
	var total: float = float(loads["FL"]) + float(loads["FR"]) + float(loads["RL"]) + float(loads["RR"])
	var expected_weight: float = config.mass_kg * config.gravity_mps2

	assert(absf(total - expected_weight) < 0.01, "Static wheel loads must sum to vehicle weight.")
	assert(absf(float(loads["FL"]) - float(loads["FR"])) < 0.001, "Static front left/right loads must be symmetric.")
	assert(absf(float(loads["RL"]) - float(loads["RR"])) < 0.001, "Static rear left/right loads must be symmetric.")
	assert(absf((float(loads["FL"]) + float(loads["FR"])) / total - config.front_weight_fraction) < 0.00001,
		"Static axle distribution must match the configured front weight fraction.")

func _test_longitudinal_load_transfer() -> void:
	var solver = _create_solver()
	var config = solver.config
	var static_loads: Dictionary = solver.calculate_target_wheel_loads(0.0, 0.0, 0.0)
	var braking_loads: Dictionary = solver.calculate_target_wheel_loads(-8.0, 0.0, 0.0)
	var accelerating_loads: Dictionary = solver.calculate_target_wheel_loads(5.0, 0.0, 0.0)

	var static_front: float = float(static_loads["FL"]) + float(static_loads["FR"])
	var braking_front: float = float(braking_loads["FL"]) + float(braking_loads["FR"])
	var accelerating_front: float = float(accelerating_loads["FL"]) + float(accelerating_loads["FR"])

	assert(braking_front > static_front, "Braking must transfer load toward the front axle.")
	assert(accelerating_front < static_front, "Acceleration must transfer load toward the rear axle.")
	assert(absf(float(braking_loads["total_vertical_load_n"]) - config.mass_kg * config.gravity_mps2) < 0.01)

func _test_lateral_load_transfer() -> void:
	var solver = _create_solver()
	var config = solver.config
	var right_acceleration: Dictionary = solver.calculate_target_wheel_loads(0.0, 8.0, 0.0)
	var left_acceleration: Dictionary = solver.calculate_target_wheel_loads(0.0, -8.0, 0.0)

	var right_turn_left_side: float = float(right_acceleration["FL"]) + float(right_acceleration["RL"])
	var right_turn_right_side: float = float(right_acceleration["FR"]) + float(right_acceleration["RR"])
	var left_turn_left_side: float = float(left_acceleration["FL"]) + float(left_acceleration["RL"])
	var left_turn_right_side: float = float(left_acceleration["FR"]) + float(left_acceleration["RR"])

	assert(right_turn_left_side > right_turn_right_side,
		"Positive body-X acceleration must load the left-side wheels.")
	assert(left_turn_right_side > left_turn_left_side,
		"Negative body-X acceleration must load the right-side wheels.")
	assert(absf(
		float(right_acceleration["total_vertical_load_n"]) -
		(float(right_acceleration["FL"]) + float(right_acceleration["FR"]) + float(right_acceleration["RL"]) + float(right_acceleration["RR"]))
	) < 0.01, "Lateral transfer must preserve total vertical load.")
	assert(config.front_roll_stiffness_fraction > 0.0)

func _test_aerodynamic_load() -> void:
	var solver = _create_solver()
	var config = solver.config
	var loads: Dictionary = solver.calculate_target_wheel_loads(0.0, 0.0, 4000.0)
	var total: float = float(loads["FL"]) + float(loads["FR"]) + float(loads["RL"]) + float(loads["RR"])
	assert(absf(total - (config.mass_kg * config.gravity_mps2 + 4000.0)) < 0.01,
		"Downforce must add vertical load without changing the total mass.")
	assert(absf(float(loads["front_axle_load_n"]) - (config.mass_kg * config.gravity_mps2 * config.front_weight_fraction + 4000.0 * config.front_aero_load_fraction)) < 0.01,
		"Configured aero balance must determine the axle split.")

func _create_flat_contacts(solver) -> Array:
	var contacts: Array = solver.create_ground_contact_samples()
	var wheels: Array = solver.create_standard_wheel_states()
	for index in range(4):
		var wheel = wheels[index]
		contacts[index].set_contact(
			Vector3(wheel.mount_offset_body_m.x, 0.0, wheel.mount_offset_body_m.z),
			Vector3.UP,
			"asphalt",
			1.0
		)
	return contacts

func _test_dynamic_four_corner_support() -> void:
	var solver = _create_solver()
	var chassis = ChassisStateScript.new()
	var wheels: Array = solver.create_standard_wheel_states()
	var contacts: Array = _create_flat_contacts(solver)
	var result: Dictionary = {}

	for _step in range(480):
		result = solver.step(chassis, wheels, contacts, 0.0, 0.0, 0.0, 1.0 / 240.0)

	assert(int(result["grounded_wheel_count"]) == 4, "All four tyre contact samples should be recognised.")
	assert(absf(float(result["total_normal_load_n"]) - float(result["target_total_normal_load_n"])) < 1.0,
		"Suspension spring forces should converge to the static vehicle weight.")
	var total_force: Vector3 = result["total_force_world_n"]
	assert(absf(total_force.y - solver.config.mass_kg * solver.config.gravity_mps2) < 1.0,
		"Four supported corners should produce an upward force equal to static vehicle weight.")
	var wheel_results: Dictionary = result["wheel_results"]
	assert(wheel_results.has("FL") and wheel_results.has("RR"))
	for wheel in wheels:
		assert(wheel.compression_m >= 0.0, "Suspension compression cannot be negative.")
		var maximum: float = solver.config.front_max_compression_m if wheel.is_front else solver.config.rear_max_compression_m
		assert(wheel.compression_m <= maximum, "Suspension compression must respect travel limits.")

	var static_torque: Vector3 = result["total_torque_body_nm"]
	assert(absf(static_torque.x) < 1.0, "Static wheel support should balance pitch moment around the configured centre of mass.")
	assert(absf(static_torque.z) < 1.0, "Symmetric static wheel support should balance roll moment.")

func _test_bump_stop_progression() -> void:
	var solver = _create_solver()
	var chassis = ChassisStateScript.new()
	var wheels: Array = solver.create_standard_wheel_states()
	var contacts: Array = _create_flat_contacts(solver)
	var result: Dictionary = {}

	for _step in range(480):
		result = solver.step(chassis, wheels, contacts, 0.0, 0.0, 35000.0, 1.0 / 240.0)

	var wheel_results: Dictionary = result["wheel_results"]
	var front_left: Dictionary = wheel_results["FL"]
	assert(float(front_left["bump_stop_force_n"]) > 0.0,
		"High aerodynamic load should engage the progressive front bump stop.")
	assert(float(front_left["compression_m"]) <= solver.config.front_max_compression_m,
		"Bump-stop response must remain within configured suspension travel.")

func _test_contact_loss_and_surface_data() -> void:
	var solver = _create_solver()
	var chassis = ChassisStateScript.new()
	var wheels: Array = solver.create_standard_wheel_states()
	var contacts: Array = _create_flat_contacts(solver)
	contacts[0].clear()
	contacts[1].set_contact(Vector3(0.8, 0.0, -1.9), Vector3(0.0, 0.98, 0.20), "banked_asphalt", 0.92)

	for _step in range(120):
		solver.step(chassis, wheels, contacts, 0.0, 0.0, 0.0, 1.0 / 240.0)
	var result: Dictionary = solver.step(chassis, wheels, contacts, 0.0, 0.0, 0.0, 1.0 / 240.0)
	var wheel_results: Dictionary = result["wheel_results"]

	assert(not bool(wheel_results["FL"]["grounded"]), "A lost contact sample must be marked airborne.")
	assert(float(wheel_results["FL"]["normal_load_n"]) == 0.0, "An airborne wheel must not generate tyre normal load.")
	assert(bool(wheel_results["FR"]["grounded"]), "A valid banked surface contact must remain grounded.")
	assert(String(wheel_results["FR"]["surface_id"]) == "banked_asphalt")
	assert(absf(float(wheel_results["FR"]["surface_grip_multiplier"]) - 0.92) < 0.0001)
	var banked_force: Vector3 = wheel_results["FR"]["suspension_force_world_n"]
	assert(banked_force.y > 0.0, "A valid banked ground normal must orient the suspension support force.")

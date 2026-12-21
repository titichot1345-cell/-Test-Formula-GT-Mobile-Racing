extends SceneTree

const PhysicsClockScript = preload("res://systems/physics/runtime/physics_clock.gd")
const ChassisStateScript = preload("res://systems/physics/core/formula_gt_chassis_state.gd")
const ChassisIntegratorScript = preload("res://systems/physics/core/formula_gt_chassis_integrator.gd")

func _initialize() -> void:
	_test_fixed_step_frame_rate_independence()
	_test_clock_backlog_and_frame_clamp()
	_test_chassis_translation()
	_test_chassis_rotation()
	_test_rejected_step_preserves_state()
	print("Formula GT physics-kernel smoke tests completed.")
	quit()

func _test_fixed_step_frame_rate_independence() -> void:
	var sixty_hz_clock = PhysicsClockScript.new(240.0)
	var sixty_hz_steps: Array[float] = []
	var sixty_callback := func(step_seconds: float) -> void:
		sixty_hz_steps.append(step_seconds)
	for _frame in range(60):
		sixty_hz_clock.advance(1.0 / 60.0, sixty_callback)

	var one_twenty_hz_clock = PhysicsClockScript.new(240.0)
	var one_twenty_hz_steps: Array[float] = []
	var one_twenty_callback := func(step_seconds: float) -> void:
		one_twenty_hz_steps.append(step_seconds)
	for _frame in range(120):
		one_twenty_hz_clock.advance(1.0 / 120.0, one_twenty_callback)

	assert(sixty_hz_steps.size() == 240, "60 Hz rendering should produce 240 physics ticks per simulated second.")
	assert(one_twenty_hz_steps.size() == 240, "120 Hz rendering should produce 240 physics ticks per simulated second.")
	assert(absf(sixty_hz_clock.simulation_time_seconds - 1.0) < 1.0e-8)
	assert(absf(one_twenty_hz_clock.simulation_time_seconds - 1.0) < 1.0e-8)
	assert(absf(sixty_hz_clock.accumulator_seconds) < 1.0e-8)
	assert(absf(one_twenty_hz_clock.accumulator_seconds) < 1.0e-8)

	for step_seconds in sixty_hz_steps:
		assert(absf(step_seconds - 1.0 / 240.0) < 1.0e-12, "Every callback must receive the configured fixed step.")

func _test_clock_backlog_and_frame_clamp() -> void:
	var clock = PhysicsClockScript.new(240.0, 4, 0.25)
	var recorded_steps: Array[float] = []
	var callback := func(step_seconds: float) -> void:
		recorded_steps.append(step_seconds)

	var first_count: int = clock.advance(0.1, callback)
	assert(first_count == 4, "The per-frame work budget must be respected.")
	assert(clock.is_backlogged, "Unprocessed time must be retained and reported as a backlog.")

	for _frame in range(10):
		clock.advance(0.0, callback)

	assert(recorded_steps.size() == 24, "Draining the backlog must process every accepted fixed step.")
	assert(not clock.is_backlogged, "The backlog flag must clear after the accumulator is drained.")
	assert(absf(clock.simulation_time_seconds - 0.1) < 1.0e-8)

	var clamped_clock = PhysicsClockScript.new(240.0, 64, 0.05)
	var clamped_steps: Array[float] = []
	var clamped_callback := func(step_seconds: float) -> void:
		clamped_steps.append(step_seconds)
	clamped_clock.advance(0.1, clamped_callback)
	assert(clamped_steps.size() == 12, "A 50 ms accepted frame delta should produce 12 ticks at 240 Hz.")
	assert(absf(clamped_clock.discarded_wall_time_seconds - 0.05) < 1.0e-8,
		"Wall time beyond the configured frame-delta cap must be reported, not hidden.")

func _test_chassis_translation() -> void:
	var state = ChassisStateScript.new()
	var integrator = ChassisIntegratorScript.new()
	var inertia := Vector3(1200.0, 1600.0, 700.0)
	var fixed_step: float = 1.0 / 240.0

	for _step in range(240):
		assert(integrator.step(state, 800.0, inertia, fixed_step))

	assert(absf(state.linear_velocity_world_mps.y + 9.81) < 1.0e-4,
		"One second of gravity integration should produce the expected vertical velocity.")
	assert(state.position_world_m.y < 0.0, "Gravity should move the chassis downward.")

	state.reset()
	integrator.gravity_world_mps2 = Vector3.ZERO
	integrator.apply_force_world(state, Vector3(8000.0, 0.0, 0.0))
	assert(integrator.step(state, 800.0, inertia, fixed_step))
	assert(absf(state.last_linear_acceleration_world_mps2.x - 10.0) < 1.0e-8,
		"Linear acceleration must equal force divided by mass.")
	assert(state.linear_velocity_world_mps.x > 0.0)

func _test_chassis_rotation() -> void:
	var state = ChassisStateScript.new()
	var integrator = ChassisIntegratorScript.new()
	integrator.gravity_world_mps2 = Vector3.ZERO
	var inertia := Vector3(1200.0, 1600.0, 700.0)
	var fixed_step: float = 1.0 / 240.0

	integrator.apply_force_at_body_offset(
		state,
		Vector3(0.0, 0.0, -1000.0),
		Vector3(1.0, 0.0, 0.0)
	)
	assert(integrator.step(state, 800.0, inertia, fixed_step))
	assert(state.angular_velocity_body_rad_s.y > 0.0,
		"An offset body-space force must create the correct body-space moment.")
	assert(absf(state.orientation_world_from_body.length() - 1.0) < 1.0e-6,
		"Quaternion orientation must remain normalized.")

	var spherical_state = ChassisStateScript.new()
	spherical_state.angular_velocity_body_rad_s = Vector3(0.1, 0.2, 0.3)
	var spherical_inertia := Vector3.ONE * 100.0
	var initial_omega: Vector3 = spherical_state.angular_velocity_body_rad_s
	for _step in range(240):
		assert(integrator.step(spherical_state, 800.0, spherical_inertia, fixed_step))
	assert(spherical_state.angular_velocity_body_rad_s.distance_to(initial_omega) < 1.0e-8,
		"Torque-free rotation with spherical inertia should preserve angular velocity.")
	assert(absf(spherical_state.orientation_world_from_body.length() - 1.0) < 1.0e-6)

func _test_rejected_step_preserves_state() -> void:
	var state = ChassisStateScript.new()
	var integrator = ChassisIntegratorScript.new()
	var inertia := Vector3.ONE * 100.0
	state.linear_velocity_world_mps = Vector3(1.0, 2.0, 3.0)
	state.orientation_world_from_body = Quaternion(0.0, 0.0, 0.0, 0.0)
	assert(not integrator.step(state, 800.0, inertia, 0.01))
	assert(state.position_world_m == Vector3.ZERO)
	assert(state.linear_velocity_world_mps == Vector3(1.0, 2.0, 3.0))
	state.orientation_world_from_body = Quaternion.IDENTITY
	state.angular_velocity_body_rad_s = Vector3(1.0e20, 2.0e20, 3.0e20)
	assert(not integrator.step(state, 800.0, inertia, 0.01))
	assert(state.position_world_m == Vector3.ZERO)
	assert(state.linear_velocity_world_mps == Vector3(1.0, 2.0, 3.0))

extends SceneTree

func _initialize() -> void:
	var solver := RigidBody6DOFSolver.new()
	var state := RigidBody6DOFState.new()
	var mass: float = 800.0
	var inertia := Vector3(1250.0, 1450.0, 550.0)

	# Gravity must accelerate the chassis downward in Godot's +Y-up coordinates.
	solver.step(state, mass, inertia, 1.0 / 60.0)
	assert(state.linear_velocity_world_mps.y < 0.0, "Gravity should accelerate the body downward")
	assert(state.position_world_m.y < 0.0, "Gravity should move the body downward")

	# A world-space force must produce F/m acceleration.
	state.reset_motion()
	solver.gravity_world_mps2 = Vector3.ZERO
	solver.add_force(state, Vector3(8000.0, 0.0, 0.0))
	var force_result: Dictionary = solver.step(state, mass, inertia, 1.0 / 60.0)
	assert(absf(float(force_result["acceleration_world_mps2"].x) - 10.0) < 0.001,
		"Linear acceleration must equal total force divided by mass")

	# A force applied above the centre of mass must create a pitch/roll moment.
	state.reset_motion()
	solver.add_force_at_world_position(state, Vector3(1000.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	var torque_result: Dictionary = solver.step(state, mass, inertia, 1.0 / 60.0)
	assert(state.angular_velocity_world_rad_s.length() > 0.0,
		"An offset force must produce angular motion")
	assert(state.orientation_world_from_body != Quaternion(0.0, 0.0, 0.0, 1.0),
		"Angular velocity must update chassis orientation")
	assert(Vector3(torque_result["angular_acceleration_world_rad_s2"]).length() > 0.0,
		"Angular acceleration must be reported")

	# A torque about each principal axis exercises roll, yaw and pitch channels.
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var rotational_state := RigidBody6DOFState.new()
		solver.add_torque(rotational_state, axis * 100.0)
		solver.step(rotational_state, mass, inertia, 1.0 / 60.0)
		assert(rotational_state.angular_velocity_world_rad_s.dot(axis) > 0.0,
			"Each rotational degree of freedom must respond to torque")

	print("Rigid-body 6-DoF foundation tests completed")
	quit()

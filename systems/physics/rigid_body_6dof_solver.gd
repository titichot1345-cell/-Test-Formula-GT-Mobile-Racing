extends RefCounted
class_name RigidBody6DOFSolver

# Six chassis degrees of freedom:
# translation X/Y/Z and rotation about X/Y/Z.
# Vehicle convention: +X right, +Y up, -Z forward.
# Inertia is diagonal in the body frame and expressed in kg*m^2.
const DEFAULT_GRAVITY: Vector3 = Vector3(0.0, -9.81, 0.0)

var gravity_world_mps2: Vector3 = DEFAULT_GRAVITY

func add_force(state: RigidBody6DOFState, force_world_n: Vector3) -> void:
	state.accumulated_force_world_n += force_world_n

func add_torque(state: RigidBody6DOFState, torque_world_nm: Vector3) -> void:
	state.accumulated_torque_world_nm += torque_world_nm

func add_force_at_world_position(
	state: RigidBody6DOFState,
	force_world_n: Vector3,
	application_position_world_m: Vector3
) -> void:
	state.accumulated_force_world_n += force_world_n
	var lever_arm_world: Vector3 = application_position_world_m - state.position_world_m
	state.accumulated_torque_world_nm += lever_arm_world.cross(force_world_n)

func step(
	state: RigidBody6DOFState,
	mass_kg: float,
	inertia_diagonal_body_kg_m2: Vector3,
	delta: float
) -> Dictionary:
	if delta <= 0.0:
		return {}
	var mass: float = maxf(0.001, mass_kg)
	var inertia := Vector3(
		maxf(0.001, inertia_diagonal_body_kg_m2.x),
		maxf(0.001, inertia_diagonal_body_kg_m2.y),
		maxf(0.001, inertia_diagonal_body_kg_m2.z)
	)
	# The game calls this from a fixed physics tick. The cap protects accidental
	# large frame steps; callers should use fixed substeps for slow-motion recovery.
	var dt: float = minf(delta, 1.0 / 30.0)

	var total_force_world: Vector3 = state.accumulated_force_world_n + gravity_world_mps2 * mass
	var acceleration_world: Vector3 = total_force_world / mass
	state.linear_velocity_world_mps += acceleration_world * dt
	state.position_world_m += state.linear_velocity_world_mps * dt

	# Euler's rigid-body equation in the body principal-inertia frame:
	# tau = I*alpha + omega x (I*omega).
	var body_from_world: Quaternion = state.orientation_world_from_body.inverse()
	var omega_body: Vector3 = body_from_world * state.angular_velocity_world_rad_s
	var torque_body: Vector3 = body_from_world * state.accumulated_torque_world_nm
	var angular_momentum_body := Vector3(
		inertia.x * omega_body.x,
		inertia.y * omega_body.y,
		inertia.z * omega_body.z
	)
	var gyroscopic_term: Vector3 = omega_body.cross(angular_momentum_body)
	var angular_acceleration_body := Vector3(
		(torque_body.x - gyroscopic_term.x) / inertia.x,
		(torque_body.y - gyroscopic_term.y) / inertia.y,
		(torque_body.z - gyroscopic_term.z) / inertia.z
	)
	var angular_acceleration_world: Vector3 = state.orientation_world_from_body * angular_acceleration_body
	state.angular_velocity_world_rad_s += angular_acceleration_world * dt

	var angular_speed: float = state.angular_velocity_world_rad_s.length()
	if angular_speed > 0.000001:
		var rotation_step := Quaternion(
			state.angular_velocity_world_rad_s / angular_speed,
			angular_speed * dt
		)
		# World-space angular velocity pre-multiplies the world-from-body pose.
		state.orientation_world_from_body = (rotation_step * state.orientation_world_from_body).normalized()

	var result := {
		"acceleration_world_mps2": acceleration_world,
		"angular_acceleration_world_rad_s2": angular_acceleration_world,
		"speed_world_mps": state.linear_velocity_world_mps.length(),
		"angular_speed_world_rad_s": state.angular_velocity_world_rad_s.length()
	}
	state.clear_accumulators()
	return result

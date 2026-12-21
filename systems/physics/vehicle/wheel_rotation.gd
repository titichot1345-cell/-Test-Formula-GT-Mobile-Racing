extends RefCounted

# Estimated spec wheel. Positive angular speed rolls toward body -Z.
const RADIUS_M := 0.36
const INERTIA_KG_M2 := 1.4
var omega := 0.0
var alpha := 0.0
var angle := 0.0
var drive_nm := 0.0
var brake_nm := 0.0
var reaction_nm := 0.0
var slip_ratio := 0.0
var force := Vector2.ZERO
var loaded := false

func reset() -> void:
	omega = 0.0
	alpha = 0.0
	angle = 0.0
	drive_nm = 0.0
	brake_nm = 0.0
	reaction_nm = 0.0
	slip_ratio = 0.0
	force = Vector2.ZERO
	loaded = false

# One tangential impulse per patch. X is forward, Y right. A quarter-car
# effective mass approximates the simultaneous chassis response.
func step(dt: float, speed: float, lateral_n: float, capacity_n: float,
		drive_n: float, brake_n: float, patch_mass: float, contact: bool) -> void:
	var old := omega
	loaded = contact
	drive_nm = drive_n * RADIUS_M
	var free := old + drive_nm * dt / INERTIA_KG_M2
	var brake_step := brake_n * RADIUS_M * dt / INERTIA_KG_M2
	var inverse_mass := 1.0 / patch_mass
	var rim_response := RADIUS_M * RADIUS_M / INERTIA_KG_M2
	# Solve for the rolling impulse assuming the wheel ends locked first.
	var impulse := -speed * patch_mass
	var unbraked := free - impulse * RADIUS_M / INERTIA_KG_M2
	if absf(unbraked) > brake_step:
		var rolling := free - signf(unbraked) * brake_step
		impulse = (rolling * RADIUS_M - speed) / (inverse_mass + rim_response)
	force = Vector2(impulse / dt, lateral_n).limit_length(capacity_n) if loaded else Vector2.ZERO
	reaction_nm = -force.x * RADIUS_M
	var before_brake := free + reaction_nm * dt / INERTIA_KG_M2
	omega = move_toward(before_brake, 0.0, brake_step)
	brake_nm = (omega - before_brake) * INERTIA_KG_M2 / dt
	alpha = (omega - old) / dt
	angle = fposmod(angle + (old + omega) * 0.5 * dt, TAU)
	var predicted_speed := speed + force.x * dt * inverse_mass
	slip_ratio = (omega * RADIUS_M - predicted_speed) / maxf(absf(predicted_speed), 1.0) if loaded else 0.0

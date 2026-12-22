extends RefCounted
class_name FormulaGTAIPhysicsController

const Vehicle = preload("res://systems/physics/vehicle/formula_gt_vehicle.gd")
const SpeedProfile = preload("res://ai/ai_speed_profile.gd")
const WHEEL_IDS := ["FL", "FR", "RL", "RR"]
const WHEELBASE_M := 2.84
const MAX_STEER_RAD := 0.42
const MIN_LOOKAHEAD_M := 7.0
const MAX_LOOKAHEAD_M := 24.0
const PROFILE_REFRESH_INTERVAL_SECONDS := 0.05

var vehicle: FormulaGTVehicle
var speed_profile := SpeedProfile.new()
var last_speed_profile: Dictionary = {}
var profile_refresh_timer := 0.0
var progress := 0.0
var lane_offset := 0.0
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var last_controls: Dictionary = {}

func reset_at(track_progress: float, requested_lane_offset: float = 0.0) -> void:
	progress = fposmod(track_progress, 1.0)
	lane_offset = clampf(requested_lane_offset, -3.5, 3.5)
	last_speed_profile = {}
	profile_refresh_timer = 0.0
	vehicle = Vehicle.new()
	var start_position := FormulaGTTrack.line_point(progress, lane_offset, 0.494)
	var tangent := FormulaGTTrack.tangent_at(progress, lane_offset)
	var yaw := atan2(-tangent.x, -tangent.z)
	vehicle.reset_at(start_position, yaw)
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	last_controls = {"throttle": 0.0, "brake": 0.0, "steer": 0.0}

func calculate_controls(target_speed_mps: float, grip_scale: float = 1.0) -> Dictionary:
	if vehicle == null or not is_finite(target_speed_mps):
		return _zero_controls()
	var chassis := vehicle.state
	if not chassis.position_world_m.is_finite() or not chassis.orientation_world_from_body.is_finite():
		return _zero_controls()

	progress = FormulaGTTrack.progress_at(chassis.position_world_m)
	var speed_mps := maxf(0.0, vehicle.forward_speed())
	var lookahead_m := clampf(MIN_LOOKAHEAD_M + speed_mps * 0.45, MIN_LOOKAHEAD_M, MAX_LOOKAHEAD_M)
	var metres_per_progress := FormulaGTTrack.distance_scale(progress, lane_offset)
	var target_progress := progress + lookahead_m / maxf(1.0, metres_per_progress)
	var target_point := FormulaGTTrack.line_point(target_progress, lane_offset, 0.494)
	var local_target := chassis.orientation_world_from_body.inverse() * (target_point - chassis.position_world_m)
	var distance_squared := maxf(1.0, local_target.length_squared())

	# Pure-pursuit curvature. Positive local X is to the vehicle's right;
	# positive steer rotates the front-wheel heading toward that side.
	var curvature := 2.0 * local_target.x / distance_squared
	steer = clampf(atan(WHEELBASE_M * curvature), -MAX_STEER_RAD, MAX_STEER_RAD)
	if profile_refresh_timer <= 0.0 or last_speed_profile.is_empty():
		last_speed_profile = speed_profile.evaluate(progress, lane_offset, target_speed_mps, grip_scale)
		if bool(last_speed_profile.get("valid", false)):
			profile_refresh_timer = PROFILE_REFRESH_INTERVAL_SECONDS
	if not bool(last_speed_profile.get("valid", false)):
		return _zero_controls()
	var profiled_target_speed := minf(float(last_speed_profile.target_speed_mps), target_speed_mps)
	var speed_error := profiled_target_speed - speed_mps
	throttle = clampf(speed_error / 8.0, 0.0, 1.0)
	brake = clampf(-speed_error / 10.0, 0.0, 1.0)
	last_controls = {
		"throttle": throttle,
		"brake": brake,
		"steer": steer,
		"target_speed_mps": profiled_target_speed
	}
	return last_controls.duplicate()

func step(
	delta_seconds: float,
	target_speed_mps: float,
	tyres: TyreManager,
	weather: WeatherManager,
	drs: bool = false,
	ers: float = 0.0,
	speed_limit_mps: float = 94.0,
	gear: int = 1
) -> bool:
	if vehicle == null or tyres == null or weather == null:
		return false
	if not is_finite(delta_seconds) or delta_seconds <= 0.0 or delta_seconds > 0.05:
		return false
	if not is_finite(target_speed_mps) or target_speed_mps < 0.0:
		return false
	if not is_finite(ers) or not is_finite(speed_limit_mps) or speed_limit_mps < 0.0:
		return false

	profile_refresh_timer = maxf(0.0, profile_refresh_timer - delta_seconds)
	var grip_total := 0.0
	for id in WHEEL_IDS:
		var wheel_state: Dictionary = tyres.wheels.get(id, {})
		grip_total += float(wheel_state.get("grip", 1.0))
	var grip_scale := clampf(grip_total / float(WHEEL_IDS.size()), 0.15, 1.2)
	var controls := calculate_controls(target_speed_mps, grip_scale)
	var current_speed := vehicle.horizontal_speed()
	tyres.update(
		delta_seconds,
		current_speed,
		float(controls.steer),
		float(controls.throttle),
		float(controls.brake),
		not FormulaGTTrack.is_road(vehicle.state.position_world_m),
		weather,
		vehicle.wheel_loads,
		vehicle.wheel_slip
	)
	var wheel_grips: Dictionary = {}
	for id in WHEEL_IDS:
		wheel_grips[id] = float(tyres.wheels[id].get("grip", 1.0))

	var succeeded := vehicle.step(
		delta_seconds,
		float(controls.throttle),
		float(controls.brake),
		float(controls.steer),
		wheel_grips,
		drs,
		ers,
		speed_limit_mps,
		gear
	)
	if not succeeded:
		return false

	progress = FormulaGTTrack.progress_at(vehicle.state.position_world_m)
	return true

func _zero_controls() -> Dictionary:
	throttle = 0.0
	brake = 0.0
	steer = 0.0
	last_controls = {"throttle": 0.0, "brake": 0.0, "steer": 0.0}
	return last_controls.duplicate()

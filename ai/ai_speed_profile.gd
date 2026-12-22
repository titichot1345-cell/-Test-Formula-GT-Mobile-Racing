extends RefCounted
class_name FormulaGTAISpeedProfile

# Explicit gameplay tuning values, not claimed as measured Formula car data.
const DEFAULT_LATERAL_ACCEL_MPS2 := 12.0
const DEFAULT_BRAKING_DECEL_MPS2 := 18.0
const DEFAULT_HORIZON_M := 90.0
const DEFAULT_SAMPLE_SPACING_M := 3.0
const CURVATURE_EPSILON := 0.00001

var lateral_accel_limit_mps2 := DEFAULT_LATERAL_ACCEL_MPS2
var braking_decel_mps2 := DEFAULT_BRAKING_DECEL_MPS2
var horizon_m := DEFAULT_HORIZON_M
var sample_spacing_m := DEFAULT_SAMPLE_SPACING_M

func evaluate(
	start_progress: float,
	lane_offset: float,
	max_speed_mps: float,
	grip_scale: float = 1.0
) -> Dictionary:
	if not is_finite(start_progress) or not is_finite(lane_offset):
		return _invalid_profile()
	if not is_finite(max_speed_mps) or max_speed_mps <= 0.0:
		return _invalid_profile()
	if not is_finite(grip_scale) or grip_scale <= 0.0:
		return _invalid_profile()
	if not _configuration_is_valid():
		return _invalid_profile()

	var effective_lateral_accel := lateral_accel_limit_mps2 * clampf(grip_scale, 0.15, 1.2)
	var sample_count := maxi(2, ceili(horizon_m / sample_spacing_m))
	var sample_progress := fposmod(start_progress, 1.0)
	var distance_ahead := 0.0
	var minimum_corner_speed := max_speed_mps
	var maximum_curvature := 0.0
	var allowed_speed := max_speed_mps

	for index in range(sample_count + 1):
		var metres_per_progress := maxf(
			1.0,
			FormulaGTTrack.distance_scale(sample_progress, lane_offset)
		)
		if not is_finite(metres_per_progress) or metres_per_progress <= 0.0:
			return _invalid_profile()
		var half_delta_progress := (sample_spacing_m * 0.5) / metres_per_progress
		var tangent_before := FormulaGTTrack.tangent_at(
			sample_progress - half_delta_progress,
			lane_offset
		)
		var tangent_after := FormulaGTTrack.tangent_at(
			sample_progress + half_delta_progress,
			lane_offset
		)
		if (
			not tangent_before.is_finite()
			or not tangent_after.is_finite()
			or tangent_before.length_squared() < 0.000001
			or tangent_after.length_squared() < 0.000001
		):
			return _invalid_profile()
		var curvature := tangent_before.angle_to(tangent_after) / sample_spacing_m
		if not is_finite(curvature):
			return _invalid_profile()

		var corner_speed := minf(
			max_speed_mps,
			sqrt(effective_lateral_accel / maxf(curvature, CURVATURE_EPSILON))
		)
		minimum_corner_speed = minf(minimum_corner_speed, corner_speed)
		maximum_curvature = maxf(maximum_curvature, curvature)

		# Back-propagate the braking envelope without allocating per-sample objects.
		var braking_envelope := sqrt(
			corner_speed * corner_speed
			+ 2.0 * braking_decel_mps2 * distance_ahead
		)
		allowed_speed = minf(allowed_speed, braking_envelope)

		distance_ahead += sample_spacing_m
		sample_progress = fposmod(
			sample_progress + sample_spacing_m / metres_per_progress,
			1.0
		)

	return {
		"valid": true,
		"target_speed_mps": clampf(allowed_speed, 0.0, max_speed_mps),
		"minimum_corner_speed_mps": minimum_corner_speed,
		"maximum_curvature_per_m": maximum_curvature,
		"sample_count": sample_count + 1,
		"horizon_m": horizon_m,
		"grip_scale": clampf(grip_scale, 0.15, 1.2)
	}

func _configuration_is_valid() -> bool:
	return (
		is_finite(lateral_accel_limit_mps2)
		and lateral_accel_limit_mps2 > 0.1
		and is_finite(braking_decel_mps2)
		and braking_decel_mps2 > 0.1
		and is_finite(horizon_m)
		and horizon_m >= sample_spacing_m
		and is_finite(sample_spacing_m)
		and sample_spacing_m >= 0.5
	)

func _invalid_profile() -> Dictionary:
	return {
		"valid": false,
		"target_speed_mps": 0.0,
		"minimum_corner_speed_mps": 0.0,
		"maximum_curvature_per_m": 0.0,
		"sample_count": 0,
		"horizon_m": 0.0,
		"grip_scale": 0.0
	}

extends RefCounted
class_name FormulaGTPowertrain

# Estimated gameplay parameters shared by the live vehicle and dashboard.
# The linear RPM proxy uses forward speed until clutch and differential coupling is modeled.
const GEAR_RATIOS: Array[float] = [3.2, 2.55, 2.08, 1.72, 1.45, 1.24, 1.08, 0.96]
const IDLE_RPM := 1100.0
const RPM_PER_MPS := 185.0
const UPSHIFT_RPM := 7600.0
const DOWNSHIFT_RPM := 3200.0
const CUT_RPM := 12500.0
const CUT_RANGE_RPM := 1500.0


static func rpm(speed_mps: float, gear: int) -> float:
	var ratio := GEAR_RATIOS[clampi(gear, 1, GEAR_RATIOS.size()) - 1]
	return IDLE_RPM + maxf(0.0, speed_mps) * ratio * RPM_PER_MPS


static func auto_gear(speed_mps: float, gear: int) -> int:
	# One shift per fixed step. Separate thresholds avoid hunting after a shift.
	var current := clampi(gear, 1, GEAR_RATIOS.size())
	var engine_rpm := rpm(speed_mps, current)
	if engine_rpm >= UPSHIFT_RPM and current < GEAR_RATIOS.size():
		return current + 1
	if engine_rpm <= DOWNSHIFT_RPM and current > 1:
		return current - 1
	return current


static func drive_multiplier(speed_mps: float, gear: int) -> float:
	return clampf((CUT_RPM - rpm(speed_mps, gear)) / CUT_RANGE_RPM, 0.0, 1.0)

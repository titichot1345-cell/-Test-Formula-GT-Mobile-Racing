extends RefCounted
class_name PitStopManager

var pit_lane_time_seconds := 22.0
var tyre_change_time_seconds := 2.5
var last_total_loss_seconds := 0.0
var remaining_seconds := 0.0
var pending_compound := ""

func is_servicing() -> bool:
	return remaining_seconds > 0.0

func begin_service(tyres: TyreManager, compound: String) -> bool:
	if is_servicing() or not tyres.compounds.has(compound): return false
	pending_compound = compound
	remaining_seconds = maxf(0.1, pit_lane_time_seconds + tyre_change_time_seconds)
	last_total_loss_seconds = remaining_seconds
	return true

func advance(delta: float, tyres: TyreManager) -> bool:
	if not is_servicing() or not is_finite(delta) or delta <= 0.0: return false
	remaining_seconds = maxf(0.0, remaining_seconds - delta)
	if remaining_seconds > 0.0: return false
	tyres.set_compound(pending_compound)
	tyres.reset_wear_for_pit()
	pending_compound = ""
	return true

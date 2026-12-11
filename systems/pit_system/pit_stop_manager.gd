extends RefCounted
class_name PitStopManager
var pit_lane_time_seconds=22.0
var tyre_change_time_seconds=2.5
var last_total_loss_seconds=0.0
func service(tyres: TyreManager,compound: String)->float:
 if not tyres.compounds.has(compound): return 0.0
 tyres.set_compound(compound); tyres.reset_wear_for_pit()
 last_total_loss_seconds=pit_lane_time_seconds+tyre_change_time_seconds
 return last_total_loss_seconds

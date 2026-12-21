extends RefCounted
class_name AITyreManager
var skill := 0.7
var preferred_compound := "C3"
var pit_threshold_wear := 72.0
func configure_difficulty(level: String) -> void:
	match level.to_upper():
		"EASY", "BEGINNER":
			skill = 0.42
			pit_threshold_wear = 58.0
		"HARD", "PROFESSIONAL":
			skill = 0.88
			pit_threshold_wear = 82.0
		"EXPERT", "ELITE":
			skill = 0.97
			pit_threshold_wear = 88.0
		_:
			skill = 0.68
			pit_threshold_wear = 72.0
func recommend_compound(weather: WeatherManager) -> String:
	if weather.get_wetness() > 0.72: return "FULL WET"
	if weather.get_wetness() > 0.22: return "INTERMEDIATE"
	return preferred_compound
func should_pit(tyres: TyreManager, weather: WeatherManager, laps_remaining: int) -> bool:
	if laps_remaining <= 0: return false
	var wet:=weather.get_wetness()
	var compound:=String(tyres.selected_compound)
	# Different thresholds when switching in/out avoid rain-boundary pit oscillation.
	var mismatch: bool = (wet>0.5 and compound.begins_with("C")) or (wet>0.8 and compound=="INTERMEDIATE") or (wet<0.12 and not compound.begins_with("C")) or (wet<0.45 and compound=="FULL WET")
	return tyres.get_average_wear() >= pit_threshold_wear or mismatch
func driving_saving_factor(tyres: TyreManager) -> float:
	return lerpf(1.0, 0.86, clampf((tyres.get_average_wear()-45.0)/55.0,0.0,1.0)) * (0.75+skill*0.25)

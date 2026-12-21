extends RefCounted
class_name TyreStrategy
static func recommend(tyres: TyreManager, weather: WeatherManager, laps_remaining: int) -> Dictionary:
	var wet := weather.get_wetness()
	var compound := "C3"
	if wet > 0.72: compound = "FULL WET"
	elif wet > 0.22: compound = "INTERMEDIATE"
	elif laps_remaining <= 5: compound = "C4"
	elif tyres.get_average_wear() > 70.0: compound = "C2"
	return {"compound":compound,"pit_now":laps_remaining > 0 and (tyres.get_average_wear()>78.0 or (wet>0.55 and tyres.selected_compound.begins_with("C"))),"reason":"Wet track" if wet>0.22 else "Tyre wear and remaining race distance"}

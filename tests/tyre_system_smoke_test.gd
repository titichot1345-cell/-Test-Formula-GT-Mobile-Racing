extends SceneTree
func _initialize() -> void:
	call_deferred("_run_tests")
func _run_tests() -> void:
	var tyres := TyreManager.new()
	var weather := WeatherManager.new()
	assert(tyres.compounds.size() == 7, "Expected seven compounds")
	assert(tyres.wheels.size() == 4, "Expected four wheel states")
	assert(tyres.set_compound("C5"), "C5 must load")
	assert(tyres.update(0.1,35.0,0.2,0.8,0.0,false,weather)>0.0, "Dry grip must be positive")
	weather.set_rain(1.0)
	for i in range(20): weather.update_weather(1.0)
	assert(weather.water_depth_mm>0.0, "Rain must accumulate water")
	tyres.set_compound("FULL WET")
	assert(tyres.update(0.1,35.0,0.2,0.5,0.0,false,weather)>0.0, "Wet grip must be positive")
	print("TYRE SYSTEM SMOKE TESTS PASSED")
	quit()

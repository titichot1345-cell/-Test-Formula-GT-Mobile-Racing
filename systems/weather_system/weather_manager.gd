extends RefCounted
class_name WeatherManager
var air_temperature_c := 25.0
var track_temperature_c := 32.0
var humidity := 0.45
var rainfall_intensity := 0.0
var wind_speed_mps := 2.0
var water_depth_mm := 0.0
var drying_rate := 0.035
var condition := "DRY"
func update_weather(delta: float) -> void:
 if not is_finite(delta) or delta <= 0.0: return
 water_depth_mm = clampf(water_depth_mm + rainfall_intensity * 0.22 * delta - drying_rate * (1.0-rainfall_intensity) * delta,0.0,8.0)
 if rainfall_intensity < 0.03 and water_depth_mm < 0.12: condition="DRY"
 elif rainfall_intensity < 0.03: condition="DRYING"
 elif rainfall_intensity < 0.25: condition="LIGHT RAIN"
 elif rainfall_intensity < 0.60: condition="MEDIUM RAIN"
 else: condition="HEAVY RAIN"
func set_rain(value: float) -> void:
 if is_finite(value): rainfall_intensity=clampf(value,0.0,1.0)
func get_wetness() -> float: return clampf(water_depth_mm/4.0,0.0,1.0)

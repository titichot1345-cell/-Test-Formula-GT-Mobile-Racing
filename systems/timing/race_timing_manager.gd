extends RefCounted
class_name RaceTimingManager

signal sector_completed(sector_index: int, sector_time: float, personal_best: bool, session_best: bool)
signal lap_completed(lap_number: int, lap_time: float, personal_best: bool, session_best: bool)

const START_ANGLE := -PI / 2.0
var lap_number := 1
var lap_time := 0.0
var last_lap := 0.0
var best_lap := 0.0
var session_best_lap := 0.0
var sector_times := [0.0, 0.0, 0.0]
var sector_personal_best := [0.0, 0.0, 0.0]
var sector_session_best := [0.0, 0.0, 0.0]
var sector_index := 0
var _last_progress := 0.0
var _sector_elapsed := 0.0
var _initialized := false

func update(delta: float, track_angle: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_finite(track_angle): return
	lap_time += delta
	_sector_elapsed += delta
	var progress := fposmod(track_angle - START_ANGLE, TAU) / TAU
	if not _initialized:
		_last_progress = progress
		_initialized = true
		return
	if progress + 0.5 < _last_progress:
		if sector_index == 2:
			_finish_sector(2)
			_finish_lap()
		sector_index = 0
		sector_times = [0.0, 0.0, 0.0]
		_sector_elapsed = 0.0
	elif progress >= _last_progress and _last_progress < 1.0 / 3.0 and sector_index == 0 and progress >= 1.0 / 3.0:
		_finish_sector(0)
		sector_index = 1
	elif progress >= _last_progress and _last_progress < 2.0 / 3.0 and sector_index == 1 and progress >= 2.0 / 3.0:
		_finish_sector(1)
		sector_index = 2
	_last_progress = progress

func _finish_sector(index: int) -> void:
	var value := _sector_elapsed
	sector_times[index] = value
	var personal := sector_personal_best[index] <= 0.0 or value < sector_personal_best[index]
	var session := sector_session_best[index] <= 0.0 or value < sector_session_best[index]
	if personal: sector_personal_best[index] = value
	if session: sector_session_best[index] = value
	sector_completed.emit(index, value, personal, session)
	_sector_elapsed = 0.0

func _finish_lap() -> void:
	last_lap = lap_time
	var personal := best_lap <= 0.0 or last_lap < best_lap
	var session := session_best_lap <= 0.0 or last_lap < session_best_lap
	if personal: best_lap = last_lap
	if session: session_best_lap = last_lap
	lap_completed.emit(lap_number, last_lap, personal, session)
	lap_number += 1
	lap_time = 0.0

func add_pit_time(seconds: float) -> void:
	if not is_finite(seconds): return
	lap_time += maxf(0.0, seconds)
	_sector_elapsed += maxf(0.0, seconds)

func format_time(value: float) -> String:
	if value <= 0.0: return "--:--.---"
	return "%02d:%06.3f" % [int(value / 60.0), fmod(value, 60.0)]

func get_sector_delta(index: int) -> float:
	if index < 0 or index >= 3 or sector_personal_best[index] <= 0.0 or sector_times[index] <= 0.0: return 0.0
	return sector_times[index] - sector_personal_best[index]

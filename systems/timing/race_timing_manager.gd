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
var _lap_progress := 0.0
var lap_valid := true
var last_valid_lap := true

func initialize_at_start() -> void:
	_initialized = true
	_last_progress = 0.0
	_lap_progress = 0.0

func update(delta: float, track_angle: float, on_track: bool = true) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_finite(track_angle): return
	lap_time += delta
	_sector_elapsed += delta
	var progress := fposmod(track_angle - START_ANGLE, TAU) / TAU
	if not _initialized:
		_last_progress = progress
		_lap_progress = fposmod(progress + 0.5, 1.0) - 0.5
		_initialized = true
		return
	var movement := fposmod(progress - _last_progress + 0.5, 1.0) - 0.5
	var crossed_line := movement > 0.0 and progress < _last_progress
	# Reject teleport-sized movement and laps that leave the track.
	if not on_track or absf(movement) > 0.1:
		lap_valid = false
	_lap_progress += movement
	if crossed_line and _lap_progress >= 0.9:
		last_valid_lap = lap_valid and sector_index == 2
		if last_valid_lap:
			_finish_sector(2)
			_finish_lap()
		else:
			lap_time = 0.0
		sector_index = 0
		sector_times = [0.0, 0.0, 0.0]
		_sector_elapsed = 0.0
		_lap_progress = progress
		lap_valid = on_track
	elif lap_valid and movement > 0.0:
		if sector_index == 0 and _lap_progress >= 1.0 / 3.0:
			_finish_sector(0)
			sector_index = 1
		elif sector_index == 1 and _lap_progress >= 2.0 / 3.0:
			_finish_sector(1)
			sector_index = 2
	_last_progress = progress

func get_race_progress() -> float:
	return float(lap_number - 1) + clampf(_lap_progress, -0.1, 0.999999) if lap_valid else float(lap_number - 1)

func _finish_sector(index: int) -> void:
	var value := _sector_elapsed
	sector_times[index] = value
	var personal: bool = sector_personal_best[index] <= 0.0 or value < sector_personal_best[index]
	var session: bool = sector_session_best[index] <= 0.0 or value < sector_session_best[index]
	if personal: sector_personal_best[index] = value
	if session: sector_session_best[index] = value
	sector_completed.emit(index, value, personal, session)
	_sector_elapsed = 0.0

func _finish_lap() -> void:
	last_lap = lap_time
	var personal: bool = best_lap <= 0.0 or last_lap < best_lap
	var session: bool = session_best_lap <= 0.0 or last_lap < session_best_lap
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
	if not is_finite(value) or value <= 0.0: return "--:--.---"
	return "%02d:%06.3f" % [int(value / 60.0), fmod(value, 60.0)]

func get_sector_delta(index: int) -> float:
	if index < 0 or index >= 3 or sector_personal_best[index] <= 0.0 or sector_times[index] <= 0.0: return 0.0
	return sector_times[index] - sector_personal_best[index]

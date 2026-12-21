extends RefCounted
class_name RaceTimingManager

signal sector_completed(sector_index: int, sector_time: float, personal_best: bool, session_best: bool)
signal lap_completed(lap_number: int, lap_time: float, personal_best: bool, session_best: bool)

const START_ANGLE := -PI / 2.0
const TRACE_SEGMENTS := 100
const EPSILON := 1.0e-9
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
var _sector_start_time := 0.0
var _initialized := false
var _lap_progress := 0.0
var lap_valid := true
var last_valid_lap := true
var _current_trace := PackedFloat64Array([0.0])
var _best_trace := PackedFloat64Array()

func initialize_at_start() -> void:
	initialize_at_progress(0.0)

func initialize_at_progress(progress: float) -> void:
	_initialized=true
	_last_progress=fposmod(progress,1.0)
	_lap_progress=fposmod(progress+0.5,1.0)-0.5

func update(delta: float, track_angle: float, on_track: bool = true) -> void:
	if not is_finite(delta) or delta <= 0.0 or not is_finite(track_angle): return
	var progress := fposmod(track_angle - START_ANGLE, TAU) / TAU
	if not _initialized:
		_last_progress = progress
		_lap_progress = fposmod(progress + 0.5, 1.0) - 0.5
		_initialized = true
		lap_valid = on_track and absf(_lap_progress) < EPSILON
		lap_time += delta
		return

	var previous := _lap_progress
	var previous_time := lap_time
	var movement := fposmod(progress - _last_progress + 0.5, 1.0) - 0.5
	var crossed_line := movement > 0.0 and progress < _last_progress and _lap_progress + movement >= 1.0 - EPSILON
	if not on_track or absf(movement) > 0.1:
		lap_valid = false
	_lap_progress += movement
	lap_time += delta

	if lap_valid and movement > 0.0:
		_record_trace(previous, _lap_progress, previous_time, lap_time)
		# Sector boundaries and lap end use interpolation, not whole-tick rounding.
		while sector_index < 3:
			var boundary := float(sector_index + 1) / 3.0
			if _lap_progress < boundary - EPSILON: break
			var split := lerpf(previous_time, lap_time, clampf((boundary - previous) / movement, 0.0, 1.0))
			_finish_sector(sector_index, split)
			sector_index += 1

	if crossed_line:
		var finish_time := lerpf(previous_time, lap_time, clampf((1.0 - previous) / movement, 0.0, 1.0))
		var residual := maxf(0.0, lap_time - finish_time)
		last_valid_lap = lap_valid and sector_index == 3 and _current_trace.size() == TRACE_SEGMENTS + 1
		if last_valid_lap:
			lap_time = finish_time
			_finish_lap()
		sector_index = 0
		sector_times = [0.0, 0.0, 0.0]
		_sector_start_time = 0.0
		_lap_progress = progress
		lap_time = residual
		lap_valid = on_track and absf(movement) <= 0.1
		_current_trace = PackedFloat64Array([0.0])
		if lap_valid and progress > 0.0:
			_record_trace(0.0, progress, 0.0, residual)
	_last_progress = progress

func _record_trace(from_progress: float, to_progress: float, from_time: float, to_time: float) -> void:
	if to_progress <= from_progress: return
	while _current_trace.size() <= TRACE_SEGMENTS:
		var point := float(_current_trace.size()) / TRACE_SEGMENTS
		if point > to_progress + EPSILON: break
		var ratio := clampf((point - from_progress) / (to_progress - from_progress), 0.0, 1.0)
		_current_trace.append(lerpf(from_time, to_time, ratio))

func has_reference_delta() -> bool:
	return lap_valid and _best_trace.size() == TRACE_SEGMENTS + 1 and _lap_progress >= 0.0

func get_reference_delta() -> float:
	if not has_reference_delta(): return 0.0
	var sample := clampf(_lap_progress, 0.0, 1.0) * TRACE_SEGMENTS
	var index := mini(floori(sample), TRACE_SEGMENTS - 1)
	var reference := lerpf(_best_trace[index], _best_trace[index + 1], sample - float(index))
	return lap_time - reference

func get_race_progress() -> float:
	return float(lap_number - 1) + clampf(_lap_progress, -0.1, 0.999999) if lap_valid else float(lap_number - 1)

func _finish_sector(index: int, split_time: float) -> void:
	var value := maxf(0.0, split_time - _sector_start_time)
	sector_times[index] = value
	var personal: bool = sector_personal_best[index] <= 0.0 or value < sector_personal_best[index]
	var session: bool = sector_session_best[index] <= 0.0 or value < sector_session_best[index]
	# Best sector records are provisional until the lap is validated.
	sector_completed.emit(index, value, personal, session)
	_sector_start_time = split_time

func _finish_lap() -> void:
	last_lap = lap_time
	var personal: bool = best_lap <= 0.0 or last_lap < best_lap
	var session: bool = session_best_lap <= 0.0 or last_lap < session_best_lap
	if personal:
		best_lap = last_lap
		_best_trace = _current_trace.duplicate()
	if session: session_best_lap = last_lap
	for index in range(3):
		var value: float = sector_times[index]
		if sector_personal_best[index] <= 0.0 or value < sector_personal_best[index]:
			sector_personal_best[index] = value
		if sector_session_best[index] <= 0.0 or value < sector_session_best[index]:
			sector_session_best[index] = value
	lap_completed.emit(lap_number, last_lap, personal, session)
	lap_number += 1

func add_pit_time(seconds: float) -> void:
	if not is_finite(seconds): return
	lap_time += maxf(0.0, seconds)

func format_time(value: float) -> String:
	if not is_finite(value) or value <= 0.0: return "--:--.---"
	var milliseconds := roundi(value * 1000.0)
	return "%02d:%02d.%03d" % [milliseconds / 60000, (milliseconds / 1000) % 60, milliseconds % 1000]

func get_sector_delta(index: int) -> float:
	if index < 0 or index >= 3 or sector_personal_best[index] <= 0.0 or sector_times[index] <= 0.0: return 0.0
	return sector_times[index] - sector_personal_best[index]

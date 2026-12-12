extends RefCounted
class_name VSCSectorManager

signal vsc_started()
signal vsc_ended()
signal sector_crossed(driver_id: String, sector_id: String, elapsed: float, minimum_time: float, delta: float)
signal delta_warning(driver_id: String, sector_id: String, delta: float)

# Simulation-only sectorisation. Replace progress boundaries and minimum times
# with the official event-specific FIA ECU sector data when available.
const DEFAULT_SECTOR_COUNT := 12
const REFERENCE_SPEED_MPS := 32.0
const STANDARD_SPEED_CAP_MPS := 32.0
const SECTOR_PREFIX := "SPA-MSEC-"
const VERIFICATION_STATUS := "SIMULATED_APPROXIMATION"

var active := false
var circuit_length_m := 7004.0
var sectors: Array[Dictionary] = []
var driver_states: Dictionary = {}
var event_log: Array[Dictionary] = []
var violation_threshold_seconds := 0.05

func configure_track(length_m: float, sector_count: int = DEFAULT_SECTOR_COUNT) -> void:
	circuit_length_m = maxf(1.0, length_m)
	sectors.clear()
	var count := maxi(1, sector_count)
	var sector_length := circuit_length_m / float(count)
	for i in range(count):
		var start_progress := float(i) / float(count)
		var end_progress := float(i + 1) / float(count)
		sectors.append({
			"id": "%s%02d" % [SECTOR_PREFIX, i + 1],
			"index": i,
			"progress_start": start_progress,
			"progress_end": end_progress,
			"length_m": sector_length,
			"minimum_time_seconds": sector_length / REFERENCE_SPEED_MPS,
			"verification_status": VERIFICATION_STATUS
		})

func start_vsc() -> void:
	if active:
		return
	active = true
	driver_states.clear()
	_log_event("VSC_START", "", "", 0.0, "VSC activated; simulated sector timing started.")
	vsc_started.emit()

func end_vsc() -> void:
	if not active:
		return
	active = false
	_log_event("VSC_END", "", "", 0.0, "VSC ended; green flag conditions restored.")
	vsc_ended.emit()

func update_driver(driver_id: String, progress: float, delta: float, speed_mps: float) -> Dictionary:
	if not active or sectors.is_empty():
		return {}
	var normalized := fposmod(progress, 1.0)
	var sector_index := _sector_index_for_progress(normalized)
	if not driver_states.has(driver_id):
		driver_states[driver_id] = {
			"sector_index": sector_index,
			"previous_progress": normalized,
			"sector_elapsed": 0.0,
			"current_delta": 0.0,
			"last_delta": 0.0,
			"violation_count": 0,
			"speed_mps": speed_mps
		}
		return get_driver_status(driver_id)
	var state: Dictionary = driver_states[driver_id]
	state["sector_elapsed"] = float(state["sector_elapsed"]) + maxf(0.0, delta)
	state["speed_mps"] = speed_mps
	var previous := float(state["previous_progress"])
	var previous_sector := int(state["sector_index"])
	if sector_index != previous_sector:
		var sector: Dictionary = sectors[previous_sector]
		var minimum_time := float(sector.minimum_time_seconds)
		var elapsed := float(state.sector_elapsed)
		var timing_delta := elapsed - minimum_time
		state["last_delta"] = timing_delta
		sector_crossed.emit(driver_id, String(sector.id), elapsed, minimum_time, timing_delta)
		_log_event("SECTOR_CROSSING", driver_id, String(sector.id), timing_delta,
			"Elapsed %.3fs / minimum %.3fs" % [elapsed, minimum_time])
		if timing_delta < -violation_threshold_seconds:
			state["violation_count"] = int(state.violation_count) + 1
			delta_warning.emit(driver_id, String(sector.id), timing_delta)
			_log_event("DELTA_WARNING", driver_id, String(sector.id), timing_delta,
				"Driver crossed the simulated minimum-time threshold too early.")
		state["sector_index"] = sector_index
		state["sector_elapsed"] = 0.0
		state["current_delta"] = 0.0
	else:
		var sector_now: Dictionary = sectors[sector_index]
		var fraction := _sector_fraction(normalized, sector_index)
		var expected_elapsed := float(sector_now.minimum_time_seconds) * fraction
		state["current_delta"] = float(state.sector_elapsed) - expected_elapsed
	state["previous_progress"] = normalized
	driver_states[driver_id] = state
	return get_driver_status(driver_id)

func get_speed_cap_mps(driver_id: String) -> float:
	if not active or not driver_states.has(driver_id):
		return STANDARD_SPEED_CAP_MPS
	var state: Dictionary = driver_states[driver_id]
	var index := int(state.sector_index)
	var sector: Dictionary = sectors[index]
	var fraction := _sector_fraction(float(state.previous_progress), index)
	var remaining_distance := float(sector.length_m) * (1.0 - fraction)
	var remaining_time := float(sector.minimum_time_seconds) - float(state.sector_elapsed)
	if remaining_time <= 0.02:
		return STANDARD_SPEED_CAP_MPS
	var timing_cap := remaining_distance / remaining_time
	return clampf(minf(STANDARD_SPEED_CAP_MPS, timing_cap), 5.0, STANDARD_SPEED_CAP_MPS)

func get_driver_status(driver_id: String) -> Dictionary:
	if not driver_states.has(driver_id):
		return {}
	var state: Dictionary = driver_states[driver_id]
	var sector: Dictionary = sectors[int(state.sector_index)]
	return {
		"sector_id": String(sector.id),
		"sector_elapsed": float(state.sector_elapsed),
		"minimum_time": float(sector.minimum_time_seconds),
		"current_delta": float(state.current_delta),
		"last_delta": float(state.last_delta),
		"violation_count": int(state.violation_count),
		"speed_cap_mps": get_speed_cap_mps(driver_id),
		"verification_status": VERIFICATION_STATUS
	}

func get_event_log() -> Array[Dictionary]:
	return event_log.duplicate(true)

func _sector_index_for_progress(progress: float) -> int:
	return mini(sectors.size() - 1, int(floor(progress * float(sectors.size()))))

func _sector_fraction(progress: float, index: int) -> float:
	var start := float(sectors[index].progress_start)
	var finish := float(sectors[index].progress_end)
	return clampf((progress - start) / maxf(0.000001, finish - start), 0.0, 1.0)

func _log_event(event_type: String, driver_id: String, sector_id: String, delta: float, detail: String) -> void:
	event_log.append({
		"event_type": event_type,
		"driver_id": driver_id,
		"sector_id": sector_id,
		"delta_seconds": delta,
		"detail": detail,
		"timestamp_unix_ms": Time.get_ticks_msec(),
		"verification_status": VERIFICATION_STATUS
	})

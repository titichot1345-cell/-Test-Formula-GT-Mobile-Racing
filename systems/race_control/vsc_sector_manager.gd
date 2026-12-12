extends RefCounted
class_name VSCSectorManager

signal vsc_started()
signal vsc_ended()
signal sector_crossed(driver_id: String, sector_id: String, elapsed: float, minimum_time: float, delta: float)
signal delta_warning(driver_id: String, sector_id: String, delta: float)
signal violation_detected(driver_id: String, sector_id: String, delta: float, violation_count: int)

# Public FIA sources identify 22 light panels, but the event PDF does not publish
# numerical panel coordinates or the FIA ECU minimum-time table.
# Until those source values are digitised/imported, runtime sectors remain a clearly
# labelled equal-distance simulation fallback and must not be described as FIA timing.
const DEFAULT_SECTOR_COUNT := 22
const REFERENCE_SPEED_MPS := 32.0
const STANDARD_SPEED_CAP_MPS := 32.0
const SIMULATION_STATUS := "SIMULATED_EQUAL_DISTANCE_FALLBACK"
const OFFICIAL_STATUS := "OFFICIAL_PROFILE_LOADED"

var active := false
var circuit_length_m := 7004.0
var sectors: Array[Dictionary] = []
var driver_states: Dictionary = {}
var event_log: Array[Dictionary] = []
var violation_threshold_seconds := 0.05
var profile_status := SIMULATION_STATUS
var profile_source := "Built-in equal-distance fallback; not FIA ECU data."
var official_panel_count := 22

func configure_track(length_m: float, sector_count: int = DEFAULT_SECTOR_COUNT) -> void:
	circuit_length_m = maxf(1.0, length_m)
	sectors.clear()
	var count := maxi(1, sector_count)
	var sector_length := circuit_length_m / float(count)
	for i in range(count):
		var start_progress := float(i) / float(count)
		var end_progress := float(i + 1) / float(count)
		sectors.append({
			"id": "SPA-SIM-%02d" % (i + 1),
			"index": i,
			"progress_start": start_progress,
			"progress_end": end_progress,
			"length_m": sector_length,
			"minimum_time_seconds": sector_length / REFERENCE_SPEED_MPS,
			"verification_status": SIMULATION_STATUS
		})
	profile_status = SIMULATION_STATUS
	profile_source = "Equal-distance sectors at %.1f m/s reference speed; not official FIA boundaries or ECU values." % REFERENCE_SPEED_MPS
	driver_states.clear()

# Loads only a fully populated, source-backed profile. Missing coordinates or
# minimum times are rejected instead of silently being replaced by fabricated values.
func load_official_profile(profile: Dictionary) -> bool:
	var raw_sectors: Variant = profile.get("marshalling_sectors", [])
	if String(profile.get("verification_status", "")) != "VERIFIED_FIA_ECU_PROFILE":
		return false
	if not (raw_sectors is Array) or raw_sectors.is_empty():
		return false
	var loaded: Array[Dictionary] = []
	var previous_end := 0.0
	for item_variant in raw_sectors:
		if not item_variant is Dictionary:
			return false
		var item: Dictionary = item_variant
		if String(item.get("coordinate_status", "")) != "VERIFIED_FIA_MAP_DIGITISATION":
			return false
		if String(item.get("minimum_time_status", "")) != "VERIFIED_FIA_ECU":
			return false
		if not item.has("progress_start") or not item.has("progress_end") or not item.has("minimum_time_seconds"):
			return false
		var start := float(item.progress_start)
		var finish := float(item.progress_end)
		var minimum_time := float(item.minimum_time_seconds)
		if start < 0.0 or finish > 1.0 or finish <= start or minimum_time <= 0.0:
			return false
		if not loaded.is_empty() and absf(start - previous_end) > 0.0001:
			return false
		previous_end = finish
		loaded.append({
			"id": String(item.get("sector_id", "FIA-MSEC-%02d" % (loaded.size() + 1))),
			"index": loaded.size(),
			"progress_start": start,
			"progress_end": finish,
			"length_m": circuit_length_m * (finish - start),
			"minimum_time_seconds": minimum_time,
			"verification_status": OFFICIAL_STATUS
		})
	if loaded.is_empty() or absf(float(loaded[0].progress_start)) > 0.0001 or absf(previous_end - 1.0) > 0.0001:
		return false
	sectors = loaded
	profile_status = OFFICIAL_STATUS
	profile_source = String(profile.get("source_title", "Imported official profile"))
	driver_states.clear()
	return true

func start_vsc() -> void:
	if active:
		return
	active = true
	driver_states.clear()
	_log_event("VSC_START", "", "", 0.0, "VSC activated; profile=%s" % profile_status)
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
	state["sector_elapsed"] = float(state.sector_elapsed) + maxf(0.0, delta)
	state["speed_mps"] = speed_mps
	var previous_sector := int(state.sector_index)
	if sector_index != previous_sector:
		var sector: Dictionary = sectors[previous_sector]
		var minimum_time := float(sector.minimum_time_seconds)
		var elapsed := float(state.sector_elapsed)
		var timing_delta := elapsed - minimum_time
		state["last_delta"] = timing_delta
		sector_crossed.emit(driver_id, String(sector.id), elapsed, minimum_time, timing_delta)
		_log_event("SECTOR_CROSSING", driver_id, String(sector.id), timing_delta,
			"Elapsed %.3fs / configured minimum %.3fs" % [elapsed, minimum_time])
		if timing_delta < -violation_threshold_seconds:
			state["violation_count"] = int(state.violation_count) + 1
			delta_warning.emit(driver_id, String(sector.id), timing_delta)
			violation_detected.emit(driver_id, String(sector.id), timing_delta, int(state.violation_count))
			_log_event("VSC_VIOLATION", driver_id, String(sector.id), timing_delta,
				"Early sector crossing against the active %s profile." % profile_status)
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
		"verification_status": profile_status
	}

func get_profile_status() -> Dictionary:
	return {
		"status": profile_status,
		"source": profile_source,
		"sector_count": sectors.size(),
		"official_panel_count": official_panel_count,
		"official_coordinates_loaded": profile_status == OFFICIAL_STATUS,
		"official_minimum_times_loaded": profile_status == OFFICIAL_STATUS
	}

func get_event_log() -> Array[Dictionary]:
	return event_log.duplicate(true)

func _sector_index_for_progress(progress: float) -> int:
	for i in range(sectors.size()):
		var start := float(sectors[i].progress_start)
		var finish := float(sectors[i].progress_end)
		if progress >= start and progress < finish:
			return i
	return maxi(0, sectors.size() - 1)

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
		"verification_status": profile_status
	})

extends RefCounted
class_name RaceControlManager

signal status_changed(new_status: String, message: String)

var flag_status := "GREEN"
var message := "GREEN FLAG"
var track_limits_warnings := 0
var penalties: Array[String] = []
var pit_closed := false
var vsc_warning_count := 0
var vsc_incidents: Array[Dictionary] = []

func set_flag(value: String, detail: String = "") -> void:
	var allowed := ["GREEN", "YELLOW", "DOUBLE YELLOW", "RED", "SAFETY CAR", "VIRTUAL SAFETY CAR", "CHEQUERED"]
	if not allowed.has(value):
		return
	flag_status = value
	message = detail if detail != "" else value + " FLAG"
	status_changed.emit(flag_status, message)

func add_track_limits_warning() -> void:
	track_limits_warnings += 1
	message = "TRACK LIMITS WARNING %d" % track_limits_warnings
	status_changed.emit(flag_status, message)

func add_vsc_warning(driver_id: String, sector_id: String, delta_seconds: float, violation_count: int) -> void:
	vsc_warning_count += 1
	var incident := {
		"driver_id": driver_id,
		"sector_id": sector_id,
		"delta_seconds": delta_seconds,
		"violation_count": violation_count,
		"decision": "WARNING",
		"status": "SIMULATION_STEWARD_REVIEW"
	}
	vsc_incidents.append(incident)
	message = "VSC WARNING: %s — %s early by %.3fs" % [driver_id, sector_id, absf(delta_seconds)]
	status_changed.emit(flag_status, message)

func add_penalty(text: String) -> void:
	penalties.append(text)
	message = "PENALTY: " + text
	status_changed.emit(flag_status, message)

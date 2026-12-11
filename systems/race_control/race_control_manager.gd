extends RefCounted
class_name RaceControlManager

signal status_changed(new_status: String, message: String)
var flag_status := "GREEN"
var message := "GREEN FLAG"
var track_limits_warnings := 0
var penalties: Array[String] = []
var pit_closed := false

func set_flag(value: String, detail: String = "") -> void:
	var allowed := ["GREEN", "YELLOW", "DOUBLE YELLOW", "RED", "SAFETY CAR", "VIRTUAL SAFETY CAR", "CHEQUERED"]
	if not allowed.has(value): return
	flag_status = value
	message = detail if detail != "" else value + " FLAG"
	status_changed.emit(flag_status, message)

func add_track_limits_warning() -> void:
	track_limits_warnings += 1
	message = "TRACK LIMITS WARNING %d" % track_limits_warnings
	status_changed.emit(flag_status, message)

func add_penalty(text: String) -> void:
	penalties.append(text)
	message = "PENALTY: " + text
	status_changed.emit(flag_status, message)

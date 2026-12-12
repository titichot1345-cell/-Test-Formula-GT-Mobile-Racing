extends RefCounted
class_name FlagSystem

signal flag_activated(event: Dictionary)
signal flag_deactivated(event: Dictionary)

const FLAG_TYPES := [
	"GREEN", "YELLOW", "DOUBLE_YELLOW", "RED", "BLUE",
	"YELLOW_RED_STRIPED", "WHITE", "BLACK", "BLACK_ORANGE",
	"BLACK_WHITE", "CHEQUERED"
]

var active_sector_flags: Dictionary = {}
var active_driver_flags: Dictionary = {}
var event_log: Array[Dictionary] = []
var session_id := "SIM_SESSION"
var event_sequence := 0

func configure_session(value: String) -> void:
	session_id = value if not value.is_empty() else "SIM_SESSION"

func activate_flag(flag_type: String, source: String, sector_id: String = "", driver_id: String = "", message: String = "") -> Dictionary:
	if not FLAG_TYPES.has(flag_type):
		push_warning("Unknown flag type: " + flag_type)
		return {}
	if sector_id.is_empty() and driver_id.is_empty() and flag_type not in ["GREEN", "RED", "CHEQUERED"]:
		push_warning("A scoped flag requires a sector or driver target.")
		return {}
	event_sequence += 1
	var event := {
		"event_id": event_sequence,
		"session_id": session_id,
		"flag": flag_type,
		"source": source,
		"scope": "DRIVER" if not driver_id.is_empty() else ("SECTOR" if not sector_id.is_empty() else "SESSION"),
		"sector_id": sector_id,
		"driver_id": driver_id,
		"message": message if not message.is_empty() else flag_type,
		"activated_unix_ms": Time.get_ticks_msec(),
		"deactivated_unix_ms": null,
		"verification_status": "SIMULATED"
	}
	if not driver_id.is_empty():
		active_driver_flags[driver_id] = event
	elif not sector_id.is_empty():
		active_sector_flags[sector_id] = event
	else:
		active_sector_flags["SESSION"] = event
	event_log.append(event)
	flag_activated.emit(event.duplicate(true))
	return event.duplicate(true)

func deactivate_flag(scope_id: String, source: String = "RACE_CONTROL") -> Dictionary:
	var event: Dictionary = {}
	if active_driver_flags.has(scope_id):
		event = active_driver_flags[scope_id]
		active_driver_flags.erase(scope_id)
	elif active_sector_flags.has(scope_id):
		event = active_sector_flags[scope_id]
		active_sector_flags.erase(scope_id)
	else:
		return {}
	event["deactivated_unix_ms"] = Time.get_ticks_msec()
	event["deactivation_source"] = source
	event_log.append(event.duplicate(true))
	flag_deactivated.emit(event.duplicate(true))
	return event.duplicate(true)

func get_flags_for_driver(driver_id: String, sector_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if active_sector_flags.has("SESSION"):
		result.append(active_sector_flags["SESSION"].duplicate(true))
	if active_sector_flags.has(sector_id):
		result.append(active_sector_flags[sector_id].duplicate(true))
	if active_driver_flags.has(driver_id):
		result.append(active_driver_flags[driver_id].duplicate(true))
	return result

func clear_all(source: String = "RACE_CONTROL") -> void:
	var ids: Array[String] = []
	for key in active_sector_flags:
		ids.append(String(key))
	for key in active_driver_flags:
		if not ids.has(String(key)):
			ids.append(String(key))
	for id in ids:
		deactivate_flag(id, source)

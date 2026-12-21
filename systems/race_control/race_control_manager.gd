extends RefCounted
class_name RaceControlManager

signal status_changed(new_status: String, message: String)
var flag_status := "GREEN"
var message := "GREEN FLAG"
var track_limits_warnings := 0
var penalties: Array[String] = []
var pit_closed := false
var time_penalty_seconds := 0.0
var neutralization_remaining := 0.0

func set_flag(value: String, detail: String = "") -> void:
	var allowed := ["GREEN", "YELLOW", "DOUBLE YELLOW", "RED", "SAFETY CAR", "VIRTUAL SAFETY CAR", "CHEQUERED"]
	if not allowed.has(value): return
	flag_status = value
	message = detail if detail != "" else value + " FLAG"
	status_changed.emit(flag_status, message)

func add_track_limits_warning() -> void:
	track_limits_warnings += 1
	message = "TRACK LIMITS WARNING %d" % track_limits_warnings
	if track_limits_warnings % 3 == 0:
		time_penalty_seconds+=5.0
		add_penalty("TRACK LIMITS +5s")
	else: status_changed.emit(flag_status, message)

func add_penalty(text: String) -> void:
	penalties.append(text)
	message = "PENALTY: " + text
	status_changed.emit(flag_status, message)

# Original prototype rules, not FIA regulations.
func report_contact(impulse: float, race: RaceManager) -> void:
	if not is_finite(impulse) or impulse<6000.0 or race.state!="RACING": return
	neutralization_remaining=6.0
	race.set_state("VIRTUAL SAFETY CAR")

func advance(delta: float, race: RaceManager) -> void:
	if race.state!="VIRTUAL SAFETY CAR" or neutralization_remaining<=0.0 or not is_finite(delta) or delta<=0.0: return
	neutralization_remaining=maxf(0.0,neutralization_remaining-delta)
	if neutralization_remaining<=0.0: race.set_state("RACING")

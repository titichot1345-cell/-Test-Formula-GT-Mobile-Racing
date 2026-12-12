extends RefCounted
class_name PitStopManager
signal phase_changed(phase: String)
signal service_completed(compound: String, duration: float)
const IDLE := "IDLE"
const APPROACH := "APPROACH"
const PIT_LANE := "PIT_LANE"
const BOX := "BOX"
const SERVICE := "SERVICE"
const EXIT := "EXIT"
var phase := IDLE
var requested_compound := "C3"
var pit_speed_limit_mps := 22.22
var service_duration_seconds := 2.5
var service_remaining := 0.0
var phase_elapsed := 0.0
var total_elapsed := 0.0
var last_total_loss_seconds := 0.0
func request_pit(compound: String) -> bool:
	if phase != IDLE: return false
	requested_compound = compound
	phase_elapsed = 0.0
	total_elapsed = 0.0
	last_total_loss_seconds = 0.0
	_set_phase(APPROACH)
	return true
func enter_pit_lane() -> void:
	if phase == APPROACH:
		total_elapsed = 0.0
		_set_phase(PIT_LANE)
func arrive_at_box() -> void:
	if phase == PIT_LANE: _set_phase(BOX)
func begin_service() -> void:
	if phase == BOX:
		service_remaining = service_duration_seconds
		_set_phase(SERVICE)
func update_service(delta: float, tyres: TyreManager) -> bool:
	if phase != SERVICE: return false
	service_remaining = maxf(0.0, service_remaining - maxf(0.0, delta))
	if service_remaining > 0.0: return false
	if tyres.compounds.has(requested_compound):
		tyres.set_compound(requested_compound)
		tyres.reset_wear_for_pit()
	_set_phase(EXIT)
	service_completed.emit(requested_compound, service_duration_seconds)
	return true
func finish_pit_stop() -> void:
	if phase != EXIT: return
	last_total_loss_seconds = total_elapsed
	_set_phase(IDLE)
func advance_elapsed(delta: float) -> void:
	if is_in_pit(): total_elapsed += maxf(0.0, delta)
func is_in_pit() -> bool:
	return phase in [PIT_LANE, BOX, SERVICE, EXIT]
func _set_phase(value: String) -> void:
	if phase == value: return
	phase = value
	phase_elapsed = 0.0
	phase_changed.emit(phase)

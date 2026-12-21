extends RefCounted
class_name FormulaGTPhysicsClock

# Candidate mobile baseline. Profile and tune on the target Android device.
const DEFAULT_TICK_RATE_HZ: float = 240.0
const DEFAULT_MAX_STEPS_PER_ADVANCE: int = 32
const DEFAULT_MAX_FRAME_DELTA_SECONDS: float = 0.25
const STEP_EPSILON_SECONDS: float = 1.0e-10

var tick_rate_hz: float = DEFAULT_TICK_RATE_HZ
var fixed_step_seconds: float = 1.0 / DEFAULT_TICK_RATE_HZ
var max_steps_per_advance: int = DEFAULT_MAX_STEPS_PER_ADVANCE
var max_frame_delta_seconds: float = DEFAULT_MAX_FRAME_DELTA_SECONDS

var accumulator_seconds: float = 0.0
var simulation_time_seconds: float = 0.0
var total_steps: int = 0
var discarded_wall_time_seconds: float = 0.0
var last_advance_steps: int = 0
var is_backlogged: bool = false

func _init(
	rate_hz: float = DEFAULT_TICK_RATE_HZ,
	step_budget: int = DEFAULT_MAX_STEPS_PER_ADVANCE,
	max_frame_delta: float = DEFAULT_MAX_FRAME_DELTA_SECONDS
) -> void:
	configure(rate_hz, step_budget, max_frame_delta)

func configure(
	rate_hz: float,
	step_budget: int = DEFAULT_MAX_STEPS_PER_ADVANCE,
	max_frame_delta: float = DEFAULT_MAX_FRAME_DELTA_SECONDS
) -> void:
	tick_rate_hz = maxf(20.0, rate_hz) if is_finite(rate_hz) else DEFAULT_TICK_RATE_HZ
	fixed_step_seconds = 1.0 / tick_rate_hz
	max_steps_per_advance = maxi(1, step_budget)
	max_frame_delta_seconds = maxf(fixed_step_seconds, max_frame_delta) if is_finite(max_frame_delta) else DEFAULT_MAX_FRAME_DELTA_SECONDS
	reset(true)

# Advances the simulation in fixed-size steps. A zero frame delta is allowed so
# callers can drain a retained backlog without adding more wall-clock time.
# The callback receives exactly one fixed-step duration per invocation.
func advance(frame_delta_seconds: float, step_callback: Callable) -> int:
	last_advance_steps = 0

	if not step_callback.is_valid():
		push_error("FormulaGTPhysicsClock.advance requires a valid step callback.")
		return 0
	if frame_delta_seconds != frame_delta_seconds:
		push_error("FormulaGTPhysicsClock rejected a NaN frame delta.")
		return 0
	if frame_delta_seconds < 0.0 or frame_delta_seconds > 3600.0:
		push_error("FormulaGTPhysicsClock rejected an invalid frame delta.")
		return 0

	var accepted_delta: float = minf(frame_delta_seconds, max_frame_delta_seconds)
	discarded_wall_time_seconds += maxf(0.0, frame_delta_seconds - accepted_delta)
	accumulator_seconds += accepted_delta
	var backlog_limit: float = max_frame_delta_seconds + fixed_step_seconds * max_steps_per_advance
	if accumulator_seconds > backlog_limit:
		discarded_wall_time_seconds += accumulator_seconds - backlog_limit
		accumulator_seconds = backlog_limit

	while (
		accumulator_seconds + STEP_EPSILON_SECONDS >= fixed_step_seconds
		and last_advance_steps < max_steps_per_advance
	):
		var result: Variant = step_callback.call(fixed_step_seconds)
		if result is bool and not result:
			break
		accumulator_seconds -= fixed_step_seconds
		if accumulator_seconds < 0.0:
			accumulator_seconds = 0.0
		simulation_time_seconds += fixed_step_seconds
		total_steps += 1
		last_advance_steps += 1

	is_backlogged = accumulator_seconds + STEP_EPSILON_SECONDS >= fixed_step_seconds
	return last_advance_steps

func get_interpolation_alpha() -> float:
	if fixed_step_seconds <= 0.0:
		return 0.0
	return clampf(accumulator_seconds / fixed_step_seconds, 0.0, 1.0)

func reset(reset_counters: bool = false) -> void:
	accumulator_seconds = 0.0
	last_advance_steps = 0
	is_backlogged = false
	if reset_counters:
		simulation_time_seconds = 0.0
		total_steps = 0
		discarded_wall_time_seconds = 0.0

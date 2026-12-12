extends RefCounted
class_name RaceManager

signal race_state_changed(state: String)
signal standings_changed(standings: Array)
signal driver_finished(driver_id: String, position: int)

const STATES := ["GRID","FORMATION LAP","RACE START","RACING","SAFETY CAR","VIRTUAL SAFETY CAR","RED FLAG","FINISHED"]
var total_laps := 5
var state := "GRID"
var elapsed := 0.0
var track_length_m := 7004.0
var entries: Dictionary = {}
var standings: Array[String] = []
var finish_order: Array[String] = []

func configure(laps: int) -> void:
	total_laps = maxi(1, laps)

func set_track_length(length_m: float) -> void:
	track_length_m = maxf(1.0, length_m)

func register_driver(id: String, driver_name: String, team: String, grid_position: int, is_player: bool = false) -> void:
	if entries.has(id):
		return
	entries[id] = {
		"id": id,
		"name": driver_name,
		"team": team,
		"grid": maxi(1, grid_position),
		"position": maxi(1, grid_position),
		"is_player": is_player,
		"progress": 0.0,
		"lap": 0,
		"speed": 0.0,
		"last_lap": 0.0,
		"best_lap": 0.0,
		"lap_started_at": 0.0,
		"pit": false,
		"retired": false,
		"finished": false,
		"finish_time": -1.0,
		"time_penalty_seconds": 0.0,
		"penalty_records": [],
		"compound": "C3",
		"tyre_age": 0.0
	}
	standings.append(id)
	standings.sort_custom(func(a: String, b: String) -> bool: return int(entries[a].grid) < int(entries[b].grid))

func start_race() -> void:
	if state == "GRID":
		_set_state("RACING")

func set_state(value: String) -> void:
	if STATES.has(value):
		_set_state(value)

func _set_state(value: String) -> void:
	state = value
	race_state_changed.emit(state)

func update_driver(id: String, progress: float, speed_mps: float, compound: String, tyre_age: float, in_pit: bool = false) -> void:
	if not entries.has(id):
		return
	var e: Dictionary = entries[id]
	if e.finished or e.retired:
		return
	var new_lap := int(floor(maxf(0.0, progress)))
	if new_lap > int(e.lap):
		var completed := elapsed - float(e.lap_started_at)
		e.last_lap = completed
		if float(e.best_lap) <= 0.0 or completed < float(e.best_lap):
			e.best_lap = completed
		e.lap_started_at = elapsed
		e.lap = new_lap
		if new_lap >= total_laps:
			e.finished = true
			e.finish_time = elapsed
			finish_order.append(id)
			driver_finished.emit(id, finish_order.size())
	e.progress = maxf(0.0, progress)
	e.speed = maxf(0.0, speed_mps)
	e.compound = compound
	e.tyre_age = maxf(0.0, tyre_age)
	e.pit = in_pit
	entries[id] = e
	_recalculate_positions()

func apply_time_penalty(id: String, seconds: float, reason: String) -> bool:
	if not entries.has(id) or seconds <= 0.0:
		return false
	var e: Dictionary = entries[id]
	e.time_penalty_seconds = float(e.get("time_penalty_seconds", 0.0)) + seconds
	var records: Array = e.get("penalty_records", [])
	records.append({
		"type": "TIME_PENALTY",
		"seconds": seconds,
		"reason": reason,
		"status": "APPLIED_TO_CLASSIFICATION"
	})
	e.penalty_records = records
	entries[id] = e
	_recalculate_positions()
	return true

func advance_time(delta: float) -> void:
	if state in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"]:
		elapsed += delta
	if not entries.is_empty() and finish_order.size() + _retired_count() >= entries.size():
		_set_state("FINISHED")

func _retired_count() -> int:
	var count := 0
	for id in entries:
		if bool(entries[id].retired):
			count += 1
	return count

func retire_driver(id: String) -> void:
	if not entries.has(id):
		return
	var e: Dictionary = entries[id]
	e.retired = true
	entries[id] = e
	_recalculate_positions()

func _classification_time(entry: Dictionary) -> float:
	return maxf(0.0, float(entry.get("finish_time", elapsed))) + float(entry.get("time_penalty_seconds", 0.0))

func _recalculate_positions() -> void:
	standings.sort_custom(func(a: String, b: String) -> bool:
		var x: Dictionary = entries[a]
		var y: Dictionary = entries[b]
		if bool(x.finished) and bool(y.finished):
			return _classification_time(x) < _classification_time(y)
		if bool(x.finished) != bool(y.finished):
			return bool(x.finished)
		if bool(x.retired) != bool(y.retired):
			return not bool(x.retired)
		if int(x.lap) != int(y.lap):
			return int(x.lap) > int(y.lap)
		return float(x.progress) > float(y.progress)
	)
	for i in range(standings.size()):
		var e: Dictionary = entries[standings[i]]
		e.position = i + 1
		entries[standings[i]] = e
	standings_changed.emit(standings.duplicate())

func get_gap_seconds(id: String) -> float:
	if not entries.has(id) or standings.is_empty() or id == standings[0]:
		return 0.0
	var leader: Dictionary = entries[standings[0]]
	var e: Dictionary = entries[id]
	var distance := maxf(0.0, float(leader.progress) - float(e.progress)) * track_length_m
	return distance / maxf(5.0, float(leader.speed))

func get_interval_seconds(id: String) -> float:
	var index := standings.find(id)
	if index <= 0:
		return 0.0
	var ahead: Dictionary = entries[standings[index - 1]]
	var e: Dictionary = entries[id]
	var distance := maxf(0.0, float(ahead.progress) - float(e.progress)) * track_length_m
	return distance / maxf(5.0, float(ahead.speed))

func get_standings() -> Array:
	var result: Array = []
	for id in standings:
		var e: Dictionary = entries[id].duplicate(true)
		e.gap = get_gap_seconds(id)
		e.interval = get_interval_seconds(id)
		e.penalty_seconds = float(e.get("time_penalty_seconds", 0.0))
		result.append(e)
	return result

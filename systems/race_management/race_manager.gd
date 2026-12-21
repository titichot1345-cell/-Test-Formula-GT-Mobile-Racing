extends RefCounted
class_name RaceManager
signal race_state_changed(state: String)
signal standings_changed(standings: Array)
signal driver_finished(driver_id: String, position: int)
const STATES := ["GRID","FORMATION LAP","RACE START","RACING","SAFETY CAR","VIRTUAL SAFETY CAR","RED FLAG","FINISHED"]
var total_laps := 5
var state := "GRID"
var elapsed := 0.0
var start_countdown := 0.0
var entries: Dictionary = {}
var standings: Array[String] = []
var finish_order: Array[String] = []
var lap_length_m := FormulaGTTrack.lap_length()

func configure(laps: int) -> void:
	total_laps = maxi(1,laps)
	# Capture the selected route once. A later menu preview must not change session timing.
	lap_length_m = FormulaGTTrack.lap_length()

func _split_seconds(ahead: Dictionary, entry: Dictionary) -> float:
	if bool(entry.finished) and bool(ahead.finished):
		var classified := float(entry.finished_at) + float(entry.penalty_seconds)
		return maxf(0.0, classified - float(ahead.finished_at) - float(ahead.penalty_seconds))
	# Progress includes completed laps. Keep the existing low-speed estimate floor.
	var laps := maxf(0.0, float(ahead.progress) - float(entry.progress))
	return laps * lap_length_m / maxf(5.0, float(ahead.speed))


func register_driver(id: String, driver_name: String, team: String, grid_position: int, is_player: bool = false) -> void:
	if entries.has(id): return
	entries[id]={"id":id,"name":driver_name,"team":team,"grid":maxi(1,grid_position),"position":maxi(1,grid_position),"is_player":is_player,"progress":0.0,"lap":0,"speed":0.0,"last_lap":0.0,"best_lap":0.0,"lap_started_at":0.0,"pit":false,"retired":false,"finished":false,"finished_at":-1.0,"penalty_seconds":0.0,"compound":"C3","tyre_age":0.0}
	standings.append(id)
	standings.sort_custom(func(a: String,b: String)->bool:return int(entries[a].grid)<int(entries[b].grid))
func start_race() -> void:
	if state in ["GRID","RACE START"]: _set_state("RACING")

func begin_start_sequence(seconds: float=3.0) -> void:
	if state!="GRID" or not is_finite(seconds) or seconds<=0.0: return
	start_countdown=seconds
	_set_state("RACE START")
func set_state(value: String) -> void:
	if STATES.has(value): _set_state(value)
func _set_state(value: String) -> void:
	if state == value: return
	state=value
	race_state_changed.emit(state)
func update_driver(id: String, progress: float, speed_mps: float, compound: String, tyre_age: float, in_pit: bool=false) -> void:
	if not entries.has(id): return
	var e: Dictionary=entries[id]
	if e.finished or e.retired or state not in ["RACING","SAFETY CAR","VIRTUAL SAFETY CAR"]: return
	if not is_finite(progress) or not is_finite(speed_mps) or not is_finite(tyre_age): return
	var new_lap:=int(floor(maxf(0.0,progress)))
	if new_lap>int(e.lap):
		var completed:=elapsed-float(e.lap_started_at)
		e.last_lap=completed
		if float(e.best_lap)<=0.0 or completed<float(e.best_lap): e.best_lap=completed
		e.lap_started_at=elapsed
		e.lap=new_lap
		if new_lap>=total_laps:
			e.finished=true
			e.finished_at=elapsed
			finish_order.append(id)
	e.progress=progress
	e.speed=maxf(0.0,speed_mps)
	e.compound=compound
	e.tyre_age=maxf(0.0,tyre_age)
	e.pit=in_pit
	entries[id]=e
	_recalculate_positions()
	if e.finished: driver_finished.emit(id,finish_order.find(id)+1)
func advance_time(delta: float) -> void:
	if not is_finite(delta) or delta < 0.0: return
	if state=="RACE START":
		start_countdown=maxf(0.0,start_countdown-delta)
		if start_countdown<=0.000001:
			start_countdown=0.0
			start_race()
		return
	if state in ["RACING","SAFETY CAR","VIRTUAL SAFETY CAR"]: elapsed+=delta
	if state != "FINISHED" and not entries.is_empty() and finish_order.size() + _retired_count() >= entries.size(): _set_state("FINISHED")
func _retired_count() -> int:
	var count:=0
	for id in entries:
		if bool(entries[id].retired): count+=1
	return count
func set_time_penalty(id: String, seconds: float) -> void:
	if not entries.has(id) or not is_finite(seconds) or seconds<0.0: return
	entries[id].penalty_seconds=seconds
	_recalculate_positions()

func retire_driver(id: String) -> void:
	if not entries.has(id): return
	var e: Dictionary=entries[id]
	if e.finished or e.retired: return
	e.retired=true
	entries[id]=e
	_recalculate_positions()
func _recalculate_positions() -> void:
	standings.sort_custom(func(a: String,b: String)->bool:
		var x: Dictionary=entries[a]
		var y: Dictionary=entries[b]
		if bool(x.finished)!=bool(y.finished): return bool(x.finished)
		if bool(x.finished) and bool(y.finished):
			var tx:=float(x.finished_at)+float(x.penalty_seconds)
			var ty:=float(y.finished_at)+float(y.penalty_seconds)
			if absf(tx-ty)>0.000001: return tx<ty
			return finish_order.find(a)<finish_order.find(b)
		if bool(x.retired)!=bool(y.retired): return not bool(x.retired)
		if int(x.lap)!=int(y.lap): return int(x.lap)>int(y.lap)
		if is_equal_approx(float(x.progress), float(y.progress)): return int(x.grid) < int(y.grid)
		return float(x.progress)>float(y.progress))
	for i in range(standings.size()):
		var e: Dictionary=entries[standings[i]]
		e.position=i+1
		entries[standings[i]]=e
	standings_changed.emit(standings.duplicate())
func get_gap_seconds(id: String) -> float:
	if not entries.has(id) or standings.is_empty() or id==standings[0]: return 0.0
	return _split_seconds(entries[standings[0]],entries[id])

func get_interval_seconds(id: String) -> float:
	var index := standings.find(id)
	if index <= 0: return 0.0
	return _split_seconds(entries[standings[index-1]],entries[id])

func get_standings() -> Array:
	var result: Array=[]
	for id in standings:
		var e: Dictionary=entries[id].duplicate(true)
		e["gap"]=get_gap_seconds(id)
		e["interval"]=get_interval_seconds(id)
		result.append(e)
	return result

extends Node3D
class_name AIOpponent
const Fleet = preload("res://vehicles/fleet.gd")
const Pose = preload("res://vehicles/fleet_pose.gd")
var pose: Pose
var trim := Vector3(32,32,0.012)
var steer_rad := 0.0
const TRACK_RADIUS:=42.0
const LEVELS: Dictionary={
	"BEGINNER":{"speed":25.0,"smooth":0.65},
	"AMATEUR":{"speed":31.0,"smooth":0.78},
	"PROFESSIONAL":{"speed":37.0,"smooth":0.88},
	"EXPERT":{"speed":41.0,"smooth":0.94},
	"ELITE":{"speed":44.0,"smooth":0.98}}
var driver_id: String="AI_1"
var driver_name: String="AI DRIVER"
var team_name: String="GT RACING"
var skill: String="AMATEUR"
var target_speed:=30.0
var lane_offset := 0.0
var target_lane := 0.0
var lane_change_cooldown := 0.0
var speed:=0.0
var progress:=0.0
var throttle:=0.0
var brake:=0.0
var tyre_manager: TyreManager
var weather_manager: WeatherManager
var pit_manager := PitStopManager.new()
var strategy := AITyreManager.new()
var timing := RaceTimingManager.new()
var pit_phase := "TRACK"
var pit_stop_progress := 0.0
func setup(id: String,name: String,team: String,level: String,start_progress: float,tyres: TyreManager,weather: WeatherManager,lane: float=0.0)->void:
	driver_id=id
	driver_name=name
	team_name=team
	skill=level if LEVELS.has(level) else "AMATEUR"
	target_speed=float(LEVELS[skill].speed)
	progress=start_progress
	timing.initialize_at_progress(start_progress)
	lane_offset=clampf(lane,-3.5,3.5)
	target_lane=lane_offset
	tyre_manager=tyres
	weather_manager=weather
	var entry: Dictionary = Fleet.ENTRIES.get(id, Fleet.ENTRIES.AI_3)
	trim = entry.get("trim", trim)
	pose = Pose.new(self, entry)
	strategy.configure_difficulty(level)
	pit_manager.pit_lane_time_seconds=0.0
	_update_position()
func present_wheels(seconds: float) -> void:
	pose.present(speed*seconds, steer_rad, false)

func update_ai(delta: float,race_state: String,player_progress: float,total_laps: int=5, traffic: Array=[],solo: bool=false)->void:
	if race_state not in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"] or not is_finite(delta) or delta<=0.0: return
	if pit_manager.is_servicing():
		speed=0.0
		if pit_manager.advance(delta,tyre_manager): pit_phase="EXIT"
		timing.update(delta,-PI/2.0+TAU*fposmod(progress,1.0))
		return
	var remaining := total_laps - maxi(0, floori(progress))
	var lap_fraction:=fposmod(progress,1.0)
	if not solo and pit_phase=="TRACK" and lap_fraction>=FormulaGTTrack.pit_entry_start() and lap_fraction<FormulaGTTrack.pit_entry_end() and strategy.should_pit(tyre_manager,weather_manager,remaining):
		pit_phase="ENTRY"
		pit_stop_progress=floorf(progress)+1.0
	if pit_phase=="EXIT" and lap_fraction>FormulaGTTrack.pit_exit_end() and lap_fraction<0.5:
		pit_phase="TRACK"
		target_lane=3.5
	var angle: float=-PI/2.0+fposmod(progress,1.0)*TAU
	var corner_factor:=0.76+0.24*absf(cos(angle*2.0))
	if FormulaGTTrack.is_spa():
		var ahead:=FormulaGTTrack.tangent_at(progress+15.0/FormulaGTTrack.lap_length())
		corner_factor=clampf(1.0-FormulaGTTrack.tangent_at(progress).angle_to(ahead),0.32,1.0)
	var desired:=target_speed*corner_factor*strategy.driving_saving_factor(tyre_manager)
	if race_state!="RACING": desired=minf(desired,22.22)
	if pit_phase!="TRACK":
		var radius:=FormulaGTTrack.pit_radius_at(lap_fraction)
		if radius>0.0: lane_offset=move_toward(lane_offset,radius-TRACK_RADIUS,12.0*delta)
		desired=minf(desired,12.0)
		if pit_phase=="ENTRY":
			var distance:=maxf(0.0,(pit_stop_progress-progress)*FormulaGTTrack.lap_length())
			desired=minf(desired,maxf(1.0,sqrt(12.0*distance)))
	else:
		# Rejoin smoothly after the pit exit ramp.
		lane_offset=move_toward(lane_offset,clampf(target_lane,-3.5,3.5),2.0*delta)
	if not traffic.is_empty():
		desired = _avoid_traffic(delta,desired,traffic,race_state=="RACING" and pit_phase=="TRACK")
	elif not solo:
		var gap:=fposmod(player_progress-progress,1.0)
		if gap>0.5: gap=1.0-gap
		if gap<0.035 and gap>0.002: desired*=0.88
	throttle=clampf((desired-speed)/7.0,0.0,1.0)
	brake=clampf((speed-desired)/9.0,0.0,1.0)
	var grip:=tyre_manager.update(delta,speed,-0.2,throttle,brake,false,weather_manager)
	speed=clampf(speed+(throttle*trim.x-brake*trim.y-trim.z*speed*speed)*grip*delta,0.0,target_speed*1.08)
	var old_yaw := rotation.y
	progress+=speed*delta/FormulaGTTrack.distance_scale(progress,lane_offset)
	if pit_phase=="ENTRY" and progress>=pit_stop_progress:
		progress=pit_stop_progress
		lane_offset=FormulaGTTrack.pit_service_offset()
		speed=0.0
		if pit_manager.begin_service(tyre_manager,strategy.recommend_compound(weather_manager)):
			pit_phase="SERVICE"
		else:
			pit_phase="EXIT"
	_update_position()
	# Bicycle approximation from actual heading change, cosmetic only.
	var yaw_delta := angle_difference(old_yaw, rotation.y)
	steer_rad = clampf(atan(-2.84*yaw_delta/(speed*delta)), -0.42, 0.42) if speed>0.5 else 0.0
	timing.update(delta,-PI/2.0+TAU*fposmod(progress,1.0))
# Simplified lane planner on the oval. No teleporting or passing through a reserved adjacent lane.
func _avoid_traffic(delta: float, desired: float, traffic: Array, allow_change: bool) -> float:
	lane_change_cooldown=maxf(0.0,lane_change_cooldown-delta)
	var nearest:=_lane_clearance(lane_offset,traffic)
	if allow_change and lane_change_cooldown<=0.0 and nearest<24.0:
		var best_clearance:=_lane_clearance(target_lane,traffic)
		var best_lane:=target_lane
		for candidate in [-3.5,0.0,3.5]:
			var lane:=float(candidate)
			if absf(lane-lane_offset)>4.0: continue
			var clearance:=_lane_clearance(lane,traffic)
			if clearance>best_clearance+7.0:
				best_clearance=clearance
				best_lane=lane
		if best_lane!=target_lane:
			target_lane=best_lane
			lane_change_cooldown=1.0
	if allow_change and _lane_clearance(target_lane,traffic)>8.0:
		lane_offset=move_toward(lane_offset,target_lane,2.0*delta)
	# Brake for a car ahead until the actual lateral separation is safe.
	var result:=desired
	for other in traffic:
		if String(other.id)==driver_id: continue
		if absf(float(other.lane)-lane_offset)>2.1: continue
		var gap:=fposmod(float(other.progress)-progress+0.5,1.0)-0.5
		var meters:=gap*FormulaGTTrack.lap_length()
		if meters>=0.0 and meters<20.0:
			result=minf(result,maxf(0.0,float(other.speed)+(meters-7.0)*0.8))
	return result

func _lane_clearance(lane: float, traffic: Array)->float:
	var clearance:=40.0
	for other in traffic:
		if String(other.id)==driver_id or absf(float(other.lane)-lane)>2.4: continue
		var gap:=fposmod(float(other.progress)-progress+0.5,1.0)-0.5
		var meters:=gap*FormulaGTTrack.lap_length()
		if meters>=-8.0 and meters<clearance: clearance=maxf(0.0,meters)
	return clearance

func _update_position()->void:
	position=FormulaGTTrack.line_point(progress,lane_offset,0.494)
	var tangent:=FormulaGTTrack.tangent_at(progress,lane_offset)
	rotation.y=atan2(-tangent.x,-tangent.z)

extends Node3D
class_name AIOpponent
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
var speed:=0.0
var progress:=0.0
var throttle:=0.0
var brake:=0.0
var tyre_manager: TyreManager
var weather_manager: WeatherManager
var pit_manager := PitStopManager.new()
var strategy := AITyreManager.new()
func setup(id: String,name: String,team: String,level: String,start_progress: float,tyres: TyreManager,weather: WeatherManager,lane: float=0.0)->void:
	driver_id=id
	driver_name=name
	team_name=team
	skill=level if LEVELS.has(level) else "AMATEUR"
	target_speed=float(LEVELS[skill].speed)
	progress=start_progress
	lane_offset=clampf(lane,-3.5,3.5)
	tyre_manager=tyres
	weather_manager=weather
	_build_visual()
	strategy.configure_difficulty(level)
	_update_position()
func _build_visual()->void:
	var body:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=Vector3(1.7,0.35,4.1)
	body.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(0.08,0.32,0.88)
	body.material_override=mat
	add_child(body)
func update_ai(delta: float,race_state: String,player_progress: float,total_laps: int=5)->void:
	if race_state not in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"]: return
	if pit_manager.is_servicing():
		speed=0.0
		pit_manager.advance(delta, tyre_manager)
		return
	var remaining := total_laps - maxi(0, floori(progress))
	if fposmod(progress,1.0)<0.03 and speed<1.5 and strategy.should_pit(tyre_manager,weather_manager,remaining):
		pit_manager.begin_service(tyre_manager,strategy.recommend_compound(weather_manager))
		return
	var angle: float=-PI/2.0+fposmod(progress,1.0)*TAU
	var corner_factor:=0.76+0.24*absf(cos(angle*2.0))
	var desired:=target_speed*corner_factor*strategy.driving_saving_factor(tyre_manager)
	if race_state!="RACING": desired=minf(desired,22.22)
	var lap_fraction:=fposmod(progress,1.0)
	if lap_fraction>0.87 and strategy.should_pit(tyre_manager,weather_manager,remaining):
		desired=minf(desired, 8.0 if lap_fraction<0.97 else 1.0)
	var gap:=fposmod(player_progress-progress,1.0)
	if gap>0.5: gap=1.0-gap
	if gap<0.035 and gap>0.002: desired*=0.88
	throttle=clampf((desired-speed)/7.0,0.0,1.0)
	brake=clampf((speed-desired)/9.0,0.0,1.0)
	var grip:=tyre_manager.update(delta,speed,-0.2,throttle,brake,false,weather_manager)
	speed=clampf(speed+(throttle*32.0-brake*32.0-0.012*speed*speed)*grip*delta,0.0,target_speed*1.08)
	progress+=speed*delta/(TAU*(TRACK_RADIUS+lane_offset))
	_update_position()
func _update_position()->void:
	var angle: float=-PI/2.0+fposmod(progress,1.0)*TAU
	position=Vector3(cos(angle)*(TRACK_RADIUS+lane_offset),0.48,sin(angle)*(TRACK_RADIUS+lane_offset))
	rotation.y=PI-angle

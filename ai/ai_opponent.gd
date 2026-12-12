extends Node3D
class_name AIOpponent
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
var speed:=0.0
var progress:=0.0
var race_progress:=0.0
var throttle:=0.0
var brake:=0.0
var tyre_manager: TyreManager
var weather_manager: WeatherManager
var circuit: SpaCircuitBuilder
func setup(id: String,name: String,team: String,level: String,start_progress: float,tyres: TyreManager,weather: WeatherManager,spa: SpaCircuitBuilder = null)->void:
	driver_id=id
	driver_name=name
	team_name=team
	skill=level if LEVELS.has(level) else "AMATEUR"
	target_speed=float(LEVELS[skill].speed)
	progress=fposmod(start_progress, 1.0)
	race_progress=0.0
	tyre_manager=tyres
	weather_manager=weather
	circuit=spa
	_build_visual()
	if circuit != null:
		var initial: Dictionary = circuit.sample_track(progress)
		position = initial.position + Vector3.UP * 0.48
func _build_visual()->void:
	var body:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=Vector3(1.7,0.35,4.1)
	body.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(0.08,0.32,0.88)
	body.material_override=mat
	add_child(body)
func update_ai(delta: float, race_state: String, player_progress: float, vsc: VSCSectorManager = null) -> void:
	if race_state not in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"]:
		return
	var angle: float = -PI / 2.0 + progress * TAU
	var corner_factor: float = 0.76 + 0.24 * absf(cos(angle * 2.0))
	var desired: float = target_speed * corner_factor
	if race_state == "SAFETY CAR":
		desired = minf(desired, 23.0)
	elif race_state == "VIRTUAL SAFETY CAR":
		desired = minf(desired, vsc.get_speed_cap_mps(driver_id) if vsc != null else 32.0)
	var gap: float = fposmod(player_progress - progress, 1.0)
	if gap > 0.5:
		gap = 1.0 - gap
	if gap < 0.035 and gap > 0.002:
		desired *= 0.88
	var target_throttle: float = clampf((desired - speed) / 7.0, 0.0, 1.0)
	var target_brake: float = clampf((speed - desired) / 9.0, 0.0, 1.0)
	var response: float = 4.0 + float(LEVELS[skill]["smooth"]) * 6.0
	throttle = move_toward(throttle, target_throttle, response * delta)
	brake = move_toward(brake, target_brake, response * delta)
	var grip: float = tyre_manager.update(delta, speed, 0.0, throttle, brake, false, weather_manager)
	speed = clampf(speed + (throttle * 8.5 - brake * 12.0 - 0.012 * speed * speed) * grip * delta, 0.0, target_speed * 1.08)
	if race_state == "SAFETY CAR":
		speed = minf(speed, 23.0)
	elif race_state == "VIRTUAL SAFETY CAR":
		speed = minf(speed, vsc.get_speed_cap_mps(driver_id) if vsc != null else 32.0)
	var distance_fraction: float = speed * delta / maxf(1.0, circuit.get_track_length_world() if circuit != null else 260.0)
	progress = fposmod(progress + distance_fraction, 1.0)
	race_progress += distance_fraction
	if race_state == "VIRTUAL SAFETY CAR" and vsc != null:
		vsc.update_driver(driver_id, progress, delta, speed)
	if circuit != null:
		var sample: Dictionary = circuit.sample_track(progress)
		var tangent: Vector3 = sample.tangent
		position = sample.position + Vector3.UP * 0.48
		rotation.y = atan2(-tangent.x, -tangent.z)

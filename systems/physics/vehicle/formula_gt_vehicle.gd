extends RefCounted
class_name FormulaGTVehicle

const Powertrain = preload("res://systems/physics/vehicle/formula_gt_powertrain.gd")

# Sprung 6-DoF model with four independent compliant ground contacts.
# Coefficients are original gameplay estimates. Unsprung mass remains unresolved.
const MASS := 800.0
const INERTIA := Vector3(650.0, 1100.0, 450.0)
const SPRING_N_M := 35000.0
const DAMPER_N_S_M := 4000.0
const REST_DEPTH := 0.55
const MAX_NORMAL := 18000.0
const MAX_STEER := 0.42
const WHEEL_IDS := ["FL","FR","RL","RR"]
const WHEEL_OFFSETS := [Vector3(-0.86,-REST_DEPTH,-1.42),Vector3(0.86,-REST_DEPTH,-1.42),Vector3(-0.86,-REST_DEPTH,1.42),Vector3(0.86,-REST_DEPTH,1.42)]
var state := FormulaGTChassisState.new()
var integrator := FormulaGTChassisIntegrator.new()
const Wheel = preload("res://systems/physics/vehicle/wheel_rotation.gd")
var wheels: Array[Wheel] = [Wheel.new(), Wheel.new(), Wheel.new(), Wheel.new()]
var wheel_loads: Dictionary = {}
var wheel_slip: Dictionary = {}
var contact_count := 0
var drive_force_n := 0.0
var brake_force_n := 0.0
var engine_temp_c := 90.0
var brake_temps: Dictionary = {"FL":80.0,"FR":80.0,"RL":80.0,"RR":80.0}

func reset_at(position: Vector3, yaw: float) -> void:
	state.reset()
	state.position_world_m = position
	state.orientation_world_from_body = Quaternion(Vector3.UP,yaw)
	wheel_loads.clear()
	for wheel in wheels: wheel.reset()
	wheel_slip.clear()
	contact_count = 0
	drive_force_n = 0.0
	brake_force_n = 0.0
	engine_temp_c=90.0
	for id in WHEEL_IDS: brake_temps[id]=80.0

func forward_speed() -> float:
	return state.linear_velocity_world_mps.dot(state.orientation_world_from_body*Vector3.FORWARD)

func horizontal_speed() -> float:
	return Vector2(state.linear_velocity_world_mps.x,state.linear_velocity_world_mps.z).length()

func stop_horizontal() -> void:
	state.linear_velocity_world_mps.x=0.0
	state.linear_velocity_world_mps.z=0.0
	state.angular_velocity_body_rad_s.y=0.0
	for wheel in wheels: wheel.omega = 0.0

func step(delta: float, throttle: float, brake: float, steer: float, wheel_grips: Dictionary, drs: bool=false, ers: float=0.0, speed_limit: float=94.0, gear: int=1) -> bool:
	if not is_finite(delta) or delta<=0.0 or delta>0.05: return false
	if not is_finite(throttle) or not is_finite(brake) or not is_finite(steer) or not is_finite(ers) or not is_finite(speed_limit): return false
	throttle=clampf(throttle,0,1)
	brake=clampf(brake,0,1)
	steer=clampf(steer,-MAX_STEER,MAX_STEER)
	var q:=state.orientation_world_from_body
	if not q.is_finite() or q.length_squared()<0.000001 or not state.position_world_m.is_finite() or not state.linear_velocity_world_mps.is_finite(): return false
	if not state.angular_velocity_body_rad_s.is_finite() or not is_finite(engine_temp_c): return false
	for wheel in wheels:
		if not is_finite(wheel.omega) or not is_finite(wheel.angle): return false
	for id in WHEEL_IDS:
		if not is_finite(float(wheel_grips.get(id,1.0))) or not is_finite(float(brake_temps[id])): return false
	var v:=state.linear_velocity_world_mps
	var horizontal:=horizontal_speed()
	var forward:=q*Vector3.FORWARD
	var forward_v:=maxf(0.0,v.dot(forward))
	var engine_cut := Powertrain.drive_multiplier(forward_v, gear)
	var limit_cut:=clampf((speed_limit-horizontal)/2.0,0.0,1.0)
	# Bound delivered power under rear wheelspin using mean driven rim speed.
	var rim_mps := Wheel.RADIUS_M * (wheels[2].omega + wheels[3].omega) * 0.5
	drive_force_n=throttle*minf(14500.0,310000.0/maxf(5.0,maxf(rim_mps,forward_v)))*engine_cut*limit_cut*(1.0+0.18*clampf(ers,0.0,1.0))
	brake_force_n=brake*18000.0+clampf((horizontal-speed_limit)*0.4,0,1)*12000.0
	# Fixed ground plane and contact patch velocities, including chassis angular velocity.
	state.clear_accumulators()
	contact_count=0
	var omega_world:=q*state.angular_velocity_body_rad_s
	for i in range(4):
		var offset: Vector3=WHEEL_OFFSETS[i]
		var arm:=q*offset
		var point:=state.position_world_m+arm
		var patch_velocity:=v+omega_world.cross(arm)
		var compression:=maxf(0.0,FormulaGTTrack.ground_height(point)-point.y)
		var normal:=0.0
		var lateral_slip:=0.0
		if compression>0.0:
			normal=clampf(compression*SPRING_N_M-patch_velocity.y*DAMPER_N_S_M,0.0,MAX_NORMAL)
		var wheel := wheels[i]
		var wheel_heading := q*(Basis(Vector3.UP,-steer if i<2 else 0.0)*Vector3.FORWARD)
		wheel_heading.y = 0.0
		wheel_heading = wheel_heading.normalized()
		var right := wheel_heading.cross(Vector3.UP)
		var longitudinal := patch_velocity.dot(wheel_heading)
		var lateral := patch_velocity.dot(right)
		var temperature := float(brake_temps[WHEEL_IDS[i]])
		var fade := lerpf(1.0,0.65,clampf((temperature-650.0)/300.0,0,1))
		var braking := brake_force_n*fade*(0.30 if i<2 else 0.20)
		var traction := drive_force_n*0.5 if i>=2 else 0.0
		var grip := clampf(float(wheel_grips.get(WHEEL_IDS[i],1.0)),0.0,1.2)
		var limit := 1.65*normal*grip*FormulaGTTrack.surface_grip(point) if normal>0.0 else 0.0
		var old_omega := wheel.omega
		# Rolling resistance acts as an opposing hub torque, separate from brake heating.
		var resistance := normal*0.015*clampf(absf(longitudinal),0,1)
		wheel.step(delta,longitudinal,-lateral*4200.0,limit,traction,braking+resistance,MASS/4.0,normal>0)
		var heat_w := minf(absf(wheel.brake_nm),braking*Wheel.RADIUS_M)*absf(old_omega+wheel.omega)*0.5
		brake_temps[WHEEL_IDS[i]]=clampf(temperature+(heat_w/1800.0-(temperature-25.0)*(0.03+horizontal*0.002))*delta,25.0,1050.0)
		if normal>0:
			contact_count+=1
			lateral_slip=atan2(lateral,maxf(1.0,absf(longitudinal)))
			var tyre_force := wheel_heading*wheel.force.x + right*wheel.force.y
			integrator.apply_force_at_body_offset(state,q.inverse()*(Vector3.UP*normal+tyre_force),offset)
		wheel_loads[WHEEL_IDS[i]]=normal
		wheel_slip[WHEEL_IDS[i]]=lateral_slip
	# Aero in world coordinates; downforce follows vehicle body up direction.
	engine_temp_c=clampf(engine_temp_c+(throttle*3.0-(engine_temp_c-75.0)*(0.018+horizontal*0.001))*delta,75.0,145.0)
	var drag: Vector3=-v*horizontal*(1.05 if drs else 1.65)
	integrator.apply_force_world(state,drag-(q*Vector3.UP)*minf(14000.0,3.5*horizontal*horizontal))
	integrator.apply_torque_body(state,-state.angular_velocity_body_rad_s*Vector3(100.0,70.0,100.0))
	# Body-floor bump contacts limit chassis penetration if suspension bottoms out.
	for corner in [Vector3(-0.65,-0.22,-1.8),Vector3(0.65,-0.22,-1.8),Vector3(-0.65,-0.22,1.8),Vector3(0.65,-0.22,1.8)]:
		var arm: Vector3=q*corner
		var point: Vector3=state.position_world_m+arm
		var depth:=FormulaGTTrack.ground_height(point)-point.y
		if depth>0.0:
			var up_speed: float=(v+omega_world.cross(arm)).y
			var bump:=clampf(depth*90000.0-up_speed*5000.0,0.0,30000.0)
			integrator.apply_force_at_body_offset(state,q.inverse()*(Vector3.UP*bump),corner)
	return integrator.step(state,MASS,INERTIA,delta)

# Contact against a kinematically driven AI car. Apply an impulse only when closing.
# Two longitudinal samples approximate a capsule instead of one large centre circle.
func collide_with(other_position: Vector3, other_forward: Vector3, other_speed: float) -> float:
	var q:=state.orientation_world_from_body
	var forward:=q*Vector3.FORWARD
	var best_depth:=0.0
	var best_normal:=Vector3.ZERO
	var best_arm:=Vector3.ZERO
	for player_offset in [-1.1,1.1]:
		var arm:=forward*float(player_offset)
		for ai_offset in [-1.1,1.1]:
			var difference: Vector3=state.position_world_m+arm-(other_position+other_forward*float(ai_offset))
			difference.y=0.0
			var depth:=1.85-difference.length()
			if depth>best_depth:
				best_depth=depth
				best_normal=difference.normalized() if difference.length_squared()>0.000001 else -other_forward
				best_arm=arm
	if best_depth<=0.0: return 0.0
	state.position_world_m+=best_normal*minf(best_depth*0.7,0.30)
	var omega:=q*state.angular_velocity_body_rad_s
	var closing: float=(state.linear_velocity_world_mps+omega.cross(best_arm)-other_forward*other_speed).dot(best_normal)
	if closing>=0.0: return 0.0
	var angular_axis:=q.inverse()*(best_arm.cross(best_normal))
	var inverse_inertia:=Vector3(1.0/INERTIA.x,1.0/INERTIA.y,1.0/INERTIA.z)
	var effective_inverse_mass:=1.0/MASS+angular_axis.dot(angular_axis*inverse_inertia)
	var impulse:=minf(18000.0,-1.1*closing/effective_inverse_mass)
	state.linear_velocity_world_mps+=best_normal*(impulse/MASS)
	state.angular_velocity_body_rad_s+=angular_axis*impulse*inverse_inertia
	return impulse

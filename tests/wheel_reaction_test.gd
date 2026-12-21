extends SceneTree

const Wheel = preload("res://systems/physics/vehicle/wheel_rotation.gd")
const DT := 1.0/240.0

func _initialize() -> void:
	var w := Wheel.new()
	for rate in [120,240,500]:
		var dt := 1.0/float(rate)
		for initial in [-60.0,0.0,60.0]:
			for road in [-15.0,0.0,15.0]:
				for brake in [0.0,8000.0,80000.0]:
					w.reset()
					w.omega = initial
					var before: float = 100.0*road*road + 0.5*Wheel.INERTIA_KG_M2*initial*initial
					w.step(dt,road,0,3500,0,brake,200,true)
					var after_speed: float = road+w.force.x*dt/200
					var after := 100.0*after_speed*after_speed + 0.5*Wheel.INERTIA_KG_M2*w.omega*w.omega
					assert(after <= before+0.001)
					assert(absf(w.alpha*Wheel.INERTIA_KG_M2-w.drive_nm-w.reaction_nm-w.brake_nm)<0.00001)
					assert(w.brake_nm*w.omega<=0.00001)
	w.reset()
	w.step(DT,0,0,3500,100,0,200,true)
	assert(absf(w.slip_ratio)<0.00001)
	w.reset()
	w.step(DT,0,3000,1000,6000,0,200,true)
	assert(w.omega>0 and w.slip_ratio>0 and w.reaction_nm<0)
	assert(w.force.length()<=1000.001 and w.force.y>0)
	w.step(DT,20,0,1000,0,15000,200,true)
	assert(is_zero_approx(w.omega) and w.force.x<0 and is_equal_approx(w.slip_ratio,-1.0))
	w.step(DT,20,200,1000,2000,0,200,false)
	assert(not w.loaded and w.force==Vector2.ZERO and w.reaction_nm==0 and w.omega>0)
	var car := FormulaGTVehicle.new()
	car.reset_at(Vector3(0,0.494,-42),0)
	assert(not car.step(DT,1,0,0,{"RR":NAN}))
	assert(car.wheels[2].omega==0)
	car.wheels[3].omega = NAN
	assert(not car.step(DT,1,0,0,{}))
	car.reset_at(Vector3(0,0.494,-42),0)
	assert(car.step(DT,1,0,0,{"RL":0.1,"RR":1.0}))
	assert(car.wheels[2].omega>car.wheels[3].omega)
	assert(car.wheels[0].drive_nm==0 and car.wheels[2].drive_nm>0)
	for tick in range(480):
		assert(car.step(DT,0.5,0,0,{},false,0,94,3))
	var entry := car.forward_speed()
	var origin := car.state.position_world_m
	assert(entry>5.0)
	for tick in range(1200):
		assert(car.step(DT,0,1,0,{}))
		if car.horizontal_speed()<0.2: break
	assert(car.horizontal_speed()<0.2)
	print("Braking from %.3f m/s, displacement %.3f m" % [entry,origin.distance_to(car.state.position_world_m)])
	car.reset_at(Vector3.ZERO,0)
	for corner in car.wheels:
		assert(not corner.loaded and corner.omega==0 and corner.angle==0)
	print("Wheel reaction regression passed")
	quit()

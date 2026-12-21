extends SceneTree
func _initialize() -> void:
	var car:=FormulaGTVehicle.new()
	var timing:=RaceTimingManager.new()
	timing.initialize_at_start()
	car.reset_at(Vector3(0,0.494,-42),-PI/2)
	var dt:=1.0/240.0
	for i in range(240*40):
		var pos:=car.state.position_world_m
		var radial:=Vector3(pos.x,0,pos.z).normalized()
		var tangent:=Vector3(-radial.z,0,radial.x)
		var target: Vector3=(tangent-radial*(Vector2(pos.x,pos.z).length()-42.0)*0.18).normalized()
		var forward:=car.state.orientation_world_from_body*Vector3.FORWARD
		forward.y=0
		forward=forward.normalized()
		var heading_error:=atan2(forward.cross(target).y,forward.dot(target))
		var steer:=clampf(-0.075-heading_error*0.65,-0.35,0.35)
		var speed:=car.horizontal_speed()
		assert(car.step(dt,clampf((14.0-speed)*0.22,0,1),clampf((speed-14.0)*0.25,0,1),steer,{},false,0,94,2))
		pos=car.state.position_world_m
		timing.update(dt,atan2(pos.z,pos.x),FormulaGTTrack.is_road(pos))
		if timing.lap_number==2: break
	print("Driven test lap: ",timing.lap_number," position ",car.state.position_world_m," best ",timing.best_lap)
	assert(timing.lap_number==2 and timing.best_lap>0.0,"A physical car must drive a clean timed lap")
	var ai:=AIOpponent.new()
	var tyres:=TyreManager.new()
	var weather:=WeatherManager.new()
	ai.setup("A","AI","TEAM","EXPERT",0.885,tyres,weather)
	for id in TyreManager.IDS: tyres.wheels[id].wear=95.0
	var visited:=false
	for i in range(240*25):
		ai.update_ai(dt,"RACING",0.5,5)
		if ai.pit_manager.is_servicing():
			visited=true
			assert(FormulaGTTrack.is_pit_bay(ai.position))
		if visited and ai.pit_phase=="TRACK": break
	assert(visited and ai.pit_phase=="TRACK","AI must visit physical bay and exit")
	assert(tyres.get_average_wear()<10.0)
	ai.free()
	print("Vehicle lap and AI pit regression passed")
	quit()

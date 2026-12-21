extends SceneTree
func _initialize() -> void:
	var dt:=1.0/240.0
	for layout in [1,2]:
		FormulaGTTrack.set_layout(layout)
		var car:=FormulaGTVehicle.new()
		var timing:=RaceTimingManager.new()
		timing.initialize_at_start()
		car.reset_at(FormulaGTTrack.line_point(0,0,0.494),-PI/2)
		for i in range(240*65):
			var pos:=car.state.position_world_m
			var p:=FormulaGTTrack.progress_at(pos)
			var radial:=Vector3(pos.x,0,pos.z).normalized()
			var error:=Vector2(pos.x,pos.z).length()-FormulaGTTrack.center_radius(p)
			var lookahead:=p+0.012
			var target:Vector3=(FormulaGTTrack.tangent_at(lookahead)-radial*error*0.20).normalized()
			var forward:=car.state.orientation_world_from_body*Vector3.FORWARD
			forward.y=0
			forward=forward.normalized()
			var heading_error:=atan2(forward.cross(target).y,forward.dot(target))
			var steer:=clampf(-heading_error*0.95,-0.42,0.42)
			var speed:=car.horizontal_speed()
			assert(car.step(dt,clampf((10.0-speed)*0.25,0,1),clampf((speed-10.0)*0.3,0,1),steer,{},false,0,94,2))
			pos=car.state.position_world_m
			timing.update(dt,atan2(pos.z,pos.x),FormulaGTTrack.is_road(pos))
			if timing.lap_number==2: break
		print(FormulaGTTrack.LAYOUT_NAMES[layout]," lap: ",timing.best_lap)
		assert(timing.lap_number==2,"Alternative geometry must be drivable")
	FormulaGTTrack.set_layout(0)
	print("Alternative track lap tests passed")
	quit()

extends SceneTree

func _initialize() -> void:
	var ai:=AIOpponent.new()
	var tyres:=TyreManager.new()
	var weather:=WeatherManager.new()
	ai.setup("A","AI","TEAM","EXPERT",0.3,tyres,weather)
	ai.speed=25.0
	var traffic: Array=[{"id":"SLOW","progress":0.33,"lane":0.0,"speed":8.0}]
	var desired:=ai._avoid_traffic(0.1,40.0,traffic,true)
	assert(ai.target_lane!=0.0)
	assert(absf(ai.lane_offset)<=0.2+0.00001)
	assert(desired<25.0)
	ai.lane_offset=0.0
	ai.target_lane=0.0
	ai.lane_change_cooldown=0.0
	traffic.append({"id":"LEFT","progress":0.3,"lane":-3.5,"speed":25.0})
	traffic.append({"id":"RIGHT","progress":0.3,"lane":3.5,"speed":25.0})
	ai._avoid_traffic(0.1,40.0,traffic,true)
	assert(ai.target_lane==0.0)
	tyres.set_compound("FULL WET")
	assert(ai.strategy.should_pit(tyres,weather,3))
	assert(not ai.strategy.should_pit(tyres,weather,0))
	ai.free()
	print("AI traffic regression passed")
	quit()

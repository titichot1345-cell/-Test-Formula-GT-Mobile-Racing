extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	for index in range(3):
		FormulaGTTrack.set_layout(index)
		for i in range(100):
			var p:=float(i)/100.0
			assert(FormulaGTTrack.is_road(FormulaGTTrack.line_point(p)))
			assert(FormulaGTTrack.tangent_at(p).is_normalized())
			assert(FormulaGTTrack.distance_scale(p)>100.0)
		assert(FormulaGTTrack.is_pit_bay(Vector3(0,0,-51)))
		assert(FormulaGTTrack.is_pit_speed_zone(Vector3(0,0,-51)))
		assert(not FormulaGTTrack.is_pit_speed_zone(FormulaGTTrack.line_point(0.89)))
	root.set_meta("gt_track",1)
	root.set_meta("gt_session","QUALIFY")
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	assert(FormulaGTTrack.layout_index==1)
	assert(game.session_mode=="QUALIFY" and game.race_manager.total_laps==1)
	game.race_manager.entries["PLAYER"].best_lap=25.0
	game.race_manager.entries["AI_1"].best_lap=27.0
	game.race_manager.entries["AI_2"].best_lap=22.0
	game.race_manager.entries["AI_3"].best_lap=26.0
	game._save_qualifying_grid()
	assert(root.get_meta("gt_grid")==["AI_2","PLAYER","AI_3","AI_1"])
	game.free()
	root.set_meta("gt_session","RACE")
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.race_manager.entries["PLAYER"].grid==2)
	assert(game.race_manager.entries["AI_2"].grid==1)
	assert(game.car.position.x<0.0)
	game.race_manager.start_race()
	game.vehicle.reset_at(Vector3(0,0.494,-60),-PI/2)
	game._present_vehicle()
	game._recover_vehicle()
	assert(FormulaGTTrack.is_road(game.car.position))
	assert(not game.timing_manager.lap_valid)
	assert(game.race_control.time_penalty_seconds==5.0)
	game.free()
	root.remove_meta("gt_grid")
	root.remove_meta("gt_track")
	root.remove_meta("gt_session")
	FormulaGTTrack.set_layout(0)
	print("Session and track regression passed")
	quit()

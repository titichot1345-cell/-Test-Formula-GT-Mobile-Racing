extends SceneTree

func _initialize() -> void:
	for layout in range(4):
		FormulaGTTrack.set_layout(layout)
		assert(FormulaGTTrack.layout_index == layout)
		var length_m := FormulaGTTrack.lap_length()
		var race := RaceManager.new()
		race.configure(3)
		FormulaGTTrack.set_layout(0) # Session length survives a preview change.
		var ids := preload("res://vehicles/fleet.gd").ENTRIES.keys()
		for i in range(ids.size()):
			race.register_driver(ids[i], ids[i], "GT", i+1)
		race.start_race()
		race.advance_time(30)
		for i in range(ids.size()):
			race.update_driver(ids[i], 1.005-0.01*i, 40.0-5.0*i, "C3", 0)
		var rows := race.get_standings()
		print("Layout %d 1%% lap gap %.6f s expected %.6f s" % [layout,rows[1].gap,length_m*0.01/40.0])
		for i in range(1,ids.size()):
			assert(is_equal_approx(rows[i].gap, length_m*0.01*i/40.0))
			assert(is_equal_approx(rows[i].interval, length_m*0.01/(45.0-5.0*i)))
		race.update_driver(ids[0],1.005,0,"C3",0)
		assert(is_equal_approx(race.get_gap_seconds(ids[1]),length_m*0.01/5.0))
	FormulaGTTrack.set_layout(0)
	print("Fleet timing regression passed")
	quit()

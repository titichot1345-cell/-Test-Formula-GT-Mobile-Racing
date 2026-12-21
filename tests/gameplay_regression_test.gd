extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var timing := RaceTimingManager.new()
	timing.initialize_at_start()
	# Reversing over the starting line and returning never completes a lap.
	timing.update(0.1, -PI / 2.0 - TAU * 0.02)
	timing.update(0.1, -PI / 2.0 + TAU * 0.01)
	assert(timing.lap_number == 1)
	assert(timing.get_race_progress() < 0.1)
	for i in range(2, 102):
		timing.update(0.1, -PI / 2.0 + TAU * float(i) / 100.0)
	assert(timing.lap_number == 2)
	assert(timing.best_lap > 0.0)
	for i in range(2, 102):
		timing.update(0.1, -PI / 2.0 + TAU * float(i) / 100.0, i != 45)
	assert(timing.lap_number == 2, "Off-track lap must not count")
	for i in range(2, 102):
		timing.update(0.1, -PI / 2.0 + TAU * float(i) / 100.0)
	assert(timing.lap_number == 3, "Next clean lap must count")

	var tyres := TyreManager.new()
	var pit := PitStopManager.new()
	assert(tyres.compounds.size() == 7)
	tyres.wheels["FL"].wear = 70.0
	assert(pit.begin_service(tyres, "C5"))
	assert(not pit.begin_service(tyres, "C2"))
	assert(not pit.advance(2.0, tyres))
	assert(tyres.selected_compound == "C3")
	assert(pit.advance(30.0, tyres))
	assert(tyres.selected_compound == "C5")
	assert(tyres.get_average_wear() == 0.0)
	var weather := WeatherManager.new()
	var ai := AIOpponent.new()
	ai.setup("A", "AI", "TEST", "EXPERT", 0.0, tyres, weather)
	root.add_child(ai)
	assert((-ai.transform.basis.z).dot(Vector3.RIGHT) > 0.99)
	for i in range(600):
		ai.update_ai(1.0 / 60.0, "RACING", 0.5)
	assert(ai.speed > 10.0 and ai.progress > 0.01)
	ai.free()

	var controls := TouchControl.new()
	controls.active_touches[1] = {"action":"throttle","pressure":0.5}
	controls._recalculate_hold_controls()
	controls._move_touch(1, Vector2.ZERO, 0.8)
	assert(is_equal_approx(float(controls._last_state.throttle), 0.8))
	controls._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(controls.throttle == 0.0 and controls.active_touches.is_empty())
	controls.free()

	root.set_meta("gt_track",0)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	assert(game.ai_cars.size() == 3)
	game.set_physics_process(false)
	game.throttle_input = 1.0
	assert(game.race_manager.state == "RACE START")
	game._physics_process(1.0)
	assert(game.speed == 0.0 and game.race_manager.elapsed == 0.0)
	game._physics_process(2.0)
	assert(game.race_manager.state == "RACING")
	for i in range(20):
		game._physics_process(1.0 / 60.0)
	assert(game.speed > 0.0)
	assert(game.physics_clock.total_steps == 80, "240 Hz clock must drive the gameplay")
	game.speed = 0.0
	game.vehicle.reset_at(Vector3(0,0.494,-FormulaGTTrack.PIT_RADIUS),-PI/2)
	game._present_vehicle()
	game._do_pit_stop()
	assert(game.pit_manager.is_servicing())
	game._physics_process(1.0 / 60.0)
	assert(game.speed < 0.001)
	assert(game.race_manager.entries["PLAYER"].pit)
	game.free()
	print("Gameplay regression tests passed")
	quit()

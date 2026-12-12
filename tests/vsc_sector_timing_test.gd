extends SceneTree

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var vsc := VSCSectorManager.new()
	vsc.configure_track(2200.0, 22)
	assert(vsc.sectors.size() == 22, "Fallback must use 22 test sectors")
	assert(String(vsc.profile_status) == VSCSectorManager.SIMULATION_STATUS, "Fallback must be marked simulated")
	assert(is_equal_approx(float(vsc.sectors[0].minimum_time_seconds), 100.0 / 32.0), "Fallback minimum time must be explicitly derived from the simulation reference speed")

	var violation_events: Array[Dictionary] = []
	vsc.violation_detected.connect(func(driver_id: String, sector_id: String, delta: float, count: int) -> void:
		violation_events.append({"driver": driver_id, "sector": sector_id, "delta": delta, "count": count})
	)
	vsc.start_vsc()
	assert(vsc.active, "VSC must activate")
	vsc.update_driver("PLAYER", 0.0, 0.01, 20.0)
	vsc.update_driver("PLAYER", (1.0 / 22.0) + 0.0001, 1.0, 20.0)
	var player_status := vsc.get_driver_status("PLAYER")
	assert(String(player_status.sector_id) == "SPA-SIM-02", "Crossing must advance to second simulation sector")
	assert(int(player_status.violation_count) == 1, "Early crossing must be counted")
	assert(violation_events.size() == 1, "Early crossing must emit one violation event")
	var has_violation_event := false
	for event in vsc.get_event_log():
		if String(event.get("event_type", "")) == "VSC_VIOLATION":
			has_violation_event = true
	assert(has_violation_event, "Violation must be recorded in the event log")
	assert(not vsc.load_official_profile({"verification_status":"REFERENCE_ONLY_NOT_YET_DIGITISED","marshalling_sectors":[]} ), "Incomplete public reference data must not activate official profile mode")

	var race := RaceManager.new()
	race.register_driver("PLAYER", "YOU", "FORMULA GT", 1, true)
	assert(race.apply_time_penalty("PLAYER", 5.0, "Test VSC infringement"), "Race Manager must accept a time penalty")
	assert(is_equal_approx(float(race.entries.PLAYER.time_penalty_seconds), 5.0), "Time penalty must be stored on the driver entry")

	vsc.end_vsc()
	assert(not vsc.active, "VSC must end")
	print("VSC SECTOR / WARNING / PENALTY SOURCE TESTS PASSED")
	quit()

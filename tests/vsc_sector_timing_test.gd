extends SceneTree

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var vsc := VSCSectorManager.new()
	vsc.configure_track(1200.0, 3)
	assert(vsc.sectors.size() == 3, "VSC must build configured sectors")
	assert(is_equal_approx(float(vsc.sectors[0].minimum_time_seconds), 12.5), "Minimum time must derive from sector length / reference speed")
	vsc.start_vsc()
	assert(vsc.active, "VSC must activate")
	var first := vsc.update_driver("PLAYER", 0.05, 0.1, 20.0)
	assert(String(first.sector_id) == "SPA-MSEC-01", "Player must be assigned to first sector")
	assert(float(first.speed_cap_mps) <= VSCSectorManager.STANDARD_SPEED_CAP_MPS, "VSC speed cap must not exceed standard cap")
	vsc.update_driver("PLAYER", 0.34, 20.0, 20.0)
	var second := vsc.get_driver_status("PLAYER")
	assert(String(second.sector_id) == "SPA-MSEC-02", "Crossing boundary must advance sector")
	assert(vsc.get_event_log().size() >= 2, "Sector crossing must be logged")
	vsc.end_vsc()
	assert(not vsc.active, "VSC must end")
	print("VSC SECTOR TIMING TESTS PASSED")
	quit()

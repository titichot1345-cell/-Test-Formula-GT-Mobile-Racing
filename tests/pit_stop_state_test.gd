extends SceneTree

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var tyres := TyreManager.new()
	var pit := PitStopManager.new()
	assert(pit.phase == PitStopManager.IDLE, "Pit manager must start idle")
	assert(pit.request_pit("C5"), "Pit request should be accepted while idle")
	assert(pit.phase == PitStopManager.APPROACH, "Request must enter approach state")
	assert(not pit.request_pit("C2"), "A second request must be rejected")
	pit.enter_pit_lane()
	assert(pit.phase == PitStopManager.PIT_LANE, "Entry line must start pit-lane phase")
	pit.advance_elapsed(1.0)
	pit.arrive_at_box()
	pit.begin_service()
	assert(pit.phase == PitStopManager.SERVICE, "Box arrival must start service")
	assert(not pit.update_service(1.0, tyres), "Service must not finish early")
	assert(pit.update_service(1.5, tyres), "Service must finish after configured duration")
	assert(String(tyres.selected_compound) == "C5", "Tyre compound must change at service completion")
	assert(pit.phase == PitStopManager.EXIT, "Completed service must enter exit phase")
	pit.advance_elapsed(2.0)
	pit.finish_pit_stop()
	assert(pit.phase == PitStopManager.IDLE, "Pit stop must return to idle after exit")
	assert(pit.last_total_loss_seconds >= 4.5, "Pit duration must include lane, service and exit time")
	print("PIT STOP STATE TESTS PASSED")
	quit()

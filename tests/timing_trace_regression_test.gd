extends SceneTree

func _initialize() -> void:
	var timing := RaceTimingManager.new()
	timing.initialize_at_start()
	assert(not timing.has_reference_delta())
	for i in range(1, 101):
		timing.update(0.1, -PI / 2.0 + TAU * float(i) / 100.0)
	assert(timing.lap_number == 2)
	assert(is_equal_approx(timing.best_lap, 10.0))
	assert(timing.has_reference_delta())
	assert(absf(timing.get_reference_delta()) < 0.00001)
	var saved_sectors := timing.sector_personal_best.duplicate()
	for i in range(1, 51):
		timing.update(0.08, -PI / 2.0 + TAU * float(i) / 100.0)
	assert(absf(timing.get_reference_delta() + 1.0) < 0.00001)
	for i in range(51, 101):
		timing.update(0.08, -PI / 2.0 + TAU * float(i) / 100.0, i != 80)
	assert(timing.lap_number == 2)
	assert(timing.sector_personal_best == saved_sectors)
	assert(is_equal_approx(timing.best_lap, 10.0))
	for i in range(1, 101):
		timing.update(0.08, -PI / 2.0 + TAU * float(i) / 100.0)
	assert(timing.lap_number == 3)
	assert(is_equal_approx(timing.best_lap, 8.0))
	assert(timing.format_time(59.9999) == "01:00.000")
	print("Timing reference trace regression passed")
	quit()

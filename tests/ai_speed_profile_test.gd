extends SceneTree

func _initialize() -> void:
	var profile := FormulaGTAISpeedProfile.new()

	FormulaGTTrack.set_layout(0)
	var oval := profile.evaluate(0.0, 0.0, 60.0)
	assert(bool(oval.valid))
	assert(float(oval.target_speed_mps) > 20.0)
	assert(float(oval.target_speed_mps) < 24.0)
	assert(float(oval.target_speed_mps) <= 60.0)
	assert(int(oval.sample_count) > 10)

	var wet_oval := profile.evaluate(0.0, 0.0, 60.0, 0.5)
	assert(bool(wet_oval.valid))
	assert(float(wet_oval.target_speed_mps) < float(oval.target_speed_mps))

	FormulaGTTrack.set_layout(2)
	var technical := profile.evaluate(0.0, 0.0, 60.0)
	assert(bool(technical.valid))
	assert(float(technical.target_speed_mps) > 0.0)
	assert(float(technical.target_speed_mps) <= 60.0)
	assert(float(technical.maximum_curvature_per_m) > 0.0)

	FormulaGTTrack.set_layout(1)
	var double_bend := profile.evaluate(0.0, 0.0, 60.0)
	assert(bool(double_bend.valid))
	assert(float(double_bend.target_speed_mps) > 0.0)
	assert(float(double_bend.target_speed_mps) <= 60.0)

	FormulaGTTrack.set_layout(3)
	if FormulaGTTrack.is_spa():
		var spa_profile := profile.evaluate(0.0, 0.0, 60.0)
		assert(bool(spa_profile.valid))
		assert(float(spa_profile.target_speed_mps) > 0.0)
		assert(float(spa_profile.target_speed_mps) <= 60.0)

	var stop_profile := profile.evaluate(0.0, 0.0, 0.0)
	assert(bool(stop_profile.valid))
	assert(is_zero_approx(float(stop_profile.target_speed_mps)))

	var invalid_grip := profile.evaluate(0.0, 0.0, 60.0, 0.0)
	assert(not bool(invalid_grip.valid))
	var invalid_speed := profile.evaluate(0.0, 0.0, -1.0)
	assert(not bool(invalid_speed.valid))
	print("AI speed profile regression passed")
	quit()

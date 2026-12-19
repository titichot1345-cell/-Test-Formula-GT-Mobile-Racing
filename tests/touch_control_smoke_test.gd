extends SceneTree

const TouchControlScript = preload("res://systems/input/touch_control.gd")

func _initialize() -> void:
	var controls = TouchControlScript.new()
	assert(controls.steering_mode == "wheel")
	for mode in ["wheel", "buttons", "tilt", "gyro", "controller"]:
		assert(TouchControlScript.MODES.has(mode))

	controls.set_control_mode("buttons")
	assert(controls.steering_mode == "buttons")
	controls.set_steering_assist(0.8)
	assert(is_equal_approx(controls.steering_assist, 0.8))

	controls._on_setting_changed(1.35, "steering_sensitivity")
	assert(is_equal_approx(controls.steering_sensitivity, 1.35))
	controls._on_setting_changed(0.6, "anti_spin_level")
	assert(is_equal_approx(controls.anti_spin_level, 0.6))
	controls._on_setting_changed(0.7, "throttle_pressure")
	assert(is_equal_approx(controls.throttle_pressure, 0.7))

	assert(is_equal_approx(controls._normalize_pressure(0.0), 1.0))
	assert(is_equal_approx(controls._normalize_pressure(0.4), 0.4))

	controls.active_touches[1] = {"action": "throttle", "pressure": 0.45}
	controls.active_touches[2] = {"action": "brake", "pressure": 0.70}
	controls._recalculate_hold_controls()
	assert(is_equal_approx(controls.throttle, 0.315))
	assert(is_equal_approx(controls.brake, 0.70))

	controls.active_touches.clear()
	controls.active_touches[3] = {"action": "left", "pressure": 1.0}
	controls.active_touches[4] = {"action": "right", "pressure": 1.0}
	controls._recalculate_hold_controls()
	assert(is_equal_approx(controls.steering, 0.0))

	controls.active_touches.clear()
	controls.active_touches[5] = {"action": "right", "pressure": 1.0}
	controls._recalculate_hold_controls()
	assert(is_equal_approx(controls.steering, 1.0))

	controls.set_layout_position("throttle", Vector2(0.9, 0.8))
	assert(controls.layout["throttle"].is_equal_approx(Vector2(0.9, 0.8)))

	var state: Dictionary = controls.get_control_state()
	assert(state.has("throttle") and state.has("brake") and state.has("steering"))
	assert(state.has("drs") and state.has("ers") and state.has("pit_limiter"))
	assert(state.has("sensitivity") and state.has("anti_spin") and state.has("haptics"))
	controls.free()
	print("TouchControl logic smoke test passed")
	quit()

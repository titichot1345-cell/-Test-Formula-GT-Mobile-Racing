extends SceneTree

const TouchControlScript = preload("res://systems/input/touch_control.gd")

func _initialize() -> void:
	var controls = TouchControlScript.new()
	assert(controls.steering_mode == "wheel")
	assert(is_equal_approx(controls.steering_assist, 0.5))
	controls.set_control_mode("buttons")
	assert(controls.steering_mode == "buttons")
	controls.set_control_mode("tilt")
	assert(controls.steering_mode == "tilt")
	controls.set_steering_assist(0.8)
	assert(is_equal_approx(controls.steering_assist, 0.8))
	controls.set_layout_position("throttle", Vector2(0.9, 0.8))
	assert(controls.layout["throttle"].is_equal_approx(Vector2(0.9, 0.8)))
	var state: Dictionary = controls.get_control_state()
	assert(state.has("throttle") and state.has("brake") and state.has("steering"))
	assert(state.has("drs") and state.has("ers") and state.has("pit_limiter"))
	print("TouchControl logic smoke test passed")
	quit()

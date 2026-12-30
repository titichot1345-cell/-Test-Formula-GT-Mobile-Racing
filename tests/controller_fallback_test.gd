extends SceneTree

class TestControls extends "res://systems/input/touch_control.gd":
	var pad_id := -1

	func _connected_pad() -> int:
		return pad_id

	func _pad_axis(axis: JoyAxis) -> float:
		if axis == JOY_AXIS_LEFT_X:
			return -0.7
		if axis == JOY_AXIS_TRIGGER_RIGHT:
			return 0.5
		return 0.0

	func _viewport_size() -> Vector2:
		return Vector2(1280, 720)

	func _save_settings() -> void:
		pass

	func shoulder(device_id: int) -> void:
		var event := InputEventJoypadButton.new()
		event.device = device_id
		event.button_index = JOY_BUTTON_RIGHT_SHOULDER
		event.pressed = true
		_input(event)

	func press(id: int, target: String) -> void:
		var event := InputEventScreenTouch.new()
		event.index = id
		event.position = _screen_position(target)
		event.pressed = true
		_input(event)

	func drag(id: int, position: Vector2) -> void:
		var event := InputEventScreenDrag.new()
		event.index = id
		event.position = position
		_input(event)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var controls := TestControls.new()
	root.add_child(controls)
	controls.set_control_mode("gyro")
	controls.press(1, "brake")
	assert(controls.brake > 0.0)
	controls.press(2, "mode")
	assert(controls.steering_mode == "controller")
	assert(controls.active_touches.is_empty() and is_zero_approx(controls.brake))
	controls.drag(1, controls._screen_position("brake"))
	assert(is_zero_approx(controls.brake), "A pre-switch drag cannot reactivate a pedal")

	controls.press(3, "brake")
	controls._process(0.016)
	assert(controls.brake > 0.0, "Missing pad must not disable a fresh brake press")
	controls.press(4, "steering")
	controls.drag(4, controls._screen_position("steering") + Vector2(40, 0))
	controls._process(0.016)
	assert(controls.steering > 0.0 and controls.brake > 0.0)
	controls.pad_id = 0
	controls._process(0.016)
	assert(controls.steering < 0.0 and is_zero_approx(controls.brake))
	assert(is_equal_approx(controls.throttle, 0.5) and controls.active_touches.is_empty())
	controls.shoulder(1)
	assert(not controls.manual_gear_enabled, "An unselected pad must not shift the car")
	controls.shoulder(0)
	assert(controls.manual_gear_enabled, "The driving pad can still shift")
	controls.manual_gear_enabled = false
	controls._toggle_settings()
	controls.pad_id = 2
	Input.joy_connection_changed.emit(0, false)
	Input.joy_connection_changed.emit(2, true)
	controls._process(0.016)
	assert(is_zero_approx(controls.throttle) and is_zero_approx(controls.steering))
	controls._toggle_settings()
	# A button can arrive before the first unblocked frame polls the axes.
	controls.shoulder(0)
	assert(not controls.manual_gear_enabled, "The old pad cannot shift after closing settings")
	controls.shoulder(2)
	assert(controls.manual_gear_enabled, "The replacement pad can shift immediately")
	controls.manual_gear_enabled = false
	controls.press(7, "brake")
	assert(is_zero_approx(controls.brake))
	controls.pad_id = -1
	controls._process(0.016)
	assert(controls.steering_mode == "controller")
	assert(is_zero_approx(controls.throttle) and is_zero_approx(controls.steering))
	assert(is_zero_approx(controls.brake) and controls.active_touches.is_empty())
	controls.shoulder(2)
	assert(not controls.manual_gear_enabled, "A disconnected pad must not shift from a queued press")
	controls.press(9, "edit")
	controls.press(10, "brake")
	assert(controls.layout_edit_mode and controls.active_touches.has(10))
	controls.pad_id = 3
	Input.joy_connection_changed.emit(3, true)
	assert(controls.active_touches.has(10), "Connecting a pad must not interrupt a layout drag")
	controls.shoulder(3)
	assert(not controls.manual_gear_enabled and is_zero_approx(controls.throttle))
	controls.pad_id = -1
	Input.joy_connection_changed.emit(3, false)
	controls.press(11, "edit")
	assert(not controls.layout_edit_mode)
	controls.press(8, "brake")
	assert(controls.brake > 0.0)
	controls.press(5, "mode")
	assert(controls.steering_mode == "wheel")
	assert(is_zero_approx(controls.steering) and is_zero_approx(controls.brake))
	controls.press(6, "throttle")
	assert(controls.throttle > 0.0)
	controls.free()
	print("Controller fallback and brake release on mode change passed")
	quit()

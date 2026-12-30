extends SceneTree

class TestWheel extends "res://systems/input/touch_control.gd":
	func _viewport_size() -> Vector2:
		return Vector2(1280, 720)

	func touch(index: int, position: Vector2, pressed: bool, canceled := false) -> void:
		var event := InputEventScreenTouch.new()
		event.index = index
		event.position = position
		event.pressed = pressed
		event.canceled = canceled
		_input(event)

	func drag(index: int, position: Vector2, pressure := 0.0) -> void:
		var event := InputEventScreenDrag.new()
		event.index = index
		event.position = position
		event.pressure = pressure
		_input(event)

func _initialize() -> void:
	var controls := TestWheel.new()
	var centre := controls._screen_position("steering")
	var pedal := controls._screen_position("throttle")
	controls.touch(1, centre, true)
	controls.drag(1, centre + Vector2(45, 0))
	var angle := controls.steering
	assert(angle > 0.0)
	controls.touch(2, pedal, true)
	assert(is_equal_approx(controls.throttle, 1.0))
	controls.drag(2, pedal, 0.6)
	controls.touch(3, centre, true)
	controls.drag(3, centre - Vector2(45, 0))
	assert(is_equal_approx(controls.steering, angle), "A stray finger stole the wheel")
	controls.touch(1, centre, false)
	assert(is_zero_approx(controls.steering), "Lifting the first finger must centre the wheel")
	assert(is_equal_approx(controls.throttle, 0.6))
	controls.drag(3, centre + Vector2(30, 0))
	assert(is_zero_approx(controls.steering))
	controls.touch(3, centre, false)
	controls.touch(3, centre, true)
	controls.drag(3, centre - Vector2(30, 0))
	assert(controls.steering < 0.0)
	controls.touch(2, pedal, true, true)
	assert(is_zero_approx(controls.throttle) and controls.steering < 0.0)
	controls.touch(2, pedal, true)
	controls._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(is_zero_approx(controls.steering) and is_zero_approx(controls.throttle))
	controls._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	controls.touch(4, centre, true)
	controls.drag(4, centre + Vector2(30, 0))
	assert(controls.steering > 0.0)
	controls.free()
	print("Screen touch, wheel ownership and independent pedal regression passed")
	quit()

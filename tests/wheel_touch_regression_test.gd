extends SceneTree

class TestWheel extends "res://systems/input/touch_control.gd":
	func _viewport_size() -> Vector2:
		return Vector2(1280, 720)

func _initialize() -> void:
	var controls := TestWheel.new()
	var centre := controls._screen_position("steering")
	var pedal := controls._screen_position("throttle")
	controls._begin_touch(1, centre)
	controls._move_touch(1, centre + Vector2(45, 0))
	var angle := controls.steering
	assert(angle > 0.0)
	controls._begin_touch(2, pedal, 0.6)
	controls._begin_touch(3, centre)
	controls._move_touch(3, centre - Vector2(45, 0))
	assert(is_equal_approx(controls.steering, angle), "A stray finger stole the wheel")
	controls._end_touch(1)
	assert(is_zero_approx(controls.steering), "Releasing the driver must centre the wheel")
	assert(is_equal_approx(controls.throttle, 0.6))
	controls._move_touch(3, centre + Vector2(30, 0))
	assert(is_zero_approx(controls.steering))
	controls._end_touch(3)
	controls._begin_touch(3, centre)
	controls._move_touch(3, centre - Vector2(30, 0))
	assert(controls.steering < 0.0)
	controls._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(is_zero_approx(controls.steering) and is_zero_approx(controls.throttle))
	controls._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	controls._begin_touch(4, centre)
	controls._move_touch(4, centre + Vector2(30, 0))
	assert(controls.steering > 0.0)
	controls.free()
	print("Wheel ownership and independent pedal regression passed")
	quit()

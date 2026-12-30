extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)

func _run() -> void:
	root.set_meta("gt_track", 1)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var controls: TouchControl = game.touch_control
	controls.steering_mode = "buttons"
	controls.layout = TouchControl.DEFAULT_LAYOUT.duplicate(true)
	await process_frame

	var pedal := controls._screen_position("throttle")
	var settings := controls._screen_position("settings")
	touch(1, pedal, true)
	assert(game.throttle_input > 0.0, "The scene should receive the pedal press")
	touch(2, settings, true)
	touch(2, settings, false)
	assert(controls.settings_visible and is_zero_approx(game.throttle_input))
	touch(1, pedal, false)
	controls.steering_mode = "controller"
	# Simulate the active device for these synchronous viewport events.
	controls._pad_id = 4
	var shift := InputEventJoypadButton.new()
	shift.device = 4
	shift.button_index = JOY_BUTTON_RIGHT_SHOULDER
	shift.pressed = true
	var initial_gear: int = game.gear
	root.push_input(shift, true)
	assert(game.gear == initial_gear, "Settings must suppress gear shifts")
	assert(not game.manual_gear_enabled)
	touch(3, pedal, true)
	touch(3, pedal, false)
	assert(not controls.settings_visible and is_zero_approx(game.throttle_input))

	var edit := controls._screen_position("edit")
	touch(4, edit, true)
	touch(4, edit, false)
	assert(controls.layout_edit_mode)
	root.push_input(shift, true)
	assert(game.gear == initial_gear, "Moving control targets must suppress gear shifts")
	touch(5, edit, true)
	touch(5, edit, false)
	assert(not controls.layout_edit_mode)
	root.push_input(shift, true)
	assert(game.gear == initial_gear + 1 and game.manual_gear_enabled)
	game.free()
	print("Driving controls cleared and controller shifts blocked in both overlays")
	quit()

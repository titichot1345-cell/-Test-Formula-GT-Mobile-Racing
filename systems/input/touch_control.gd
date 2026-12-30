extends Control
class_name TouchControl

signal control_changed(state: Dictionary)

const DEFAULT_LAYOUT := {
	"steering": Vector2(0.17, 0.78),
	"left": Vector2(0.09, 0.78),
	"right": Vector2(0.25, 0.78),
	"brake": Vector2(0.69, 0.79),
	"throttle": Vector2(0.86, 0.79),
	"gear_down": Vector2(0.68, 0.49),
	"gear_up": Vector2(0.82, 0.49),
	"auto_gear": Vector2(0.94, 0.49),
	"drs": Vector2(0.94, 0.31),
	"ers": Vector2(0.81, 0.31),
	"pit_limiter": Vector2(0.68, 0.31),
	"mode": Vector2(0.36, 0.62),
	"assist": Vector2(0.49, 0.62),
	"settings": Vector2(0.95, 0.20),
	"haptics": Vector2(0.82, 0.20),
	"edit": Vector2(0.50, 0.18)
}
const ACTION_RADIUS := 43.0
const PEDAL_RADIUS := 55.0
const MODES := ["wheel", "buttons", "tilt", "gyro", "controller"]
const ASSIST_LEVELS := [0.0, 0.25, 0.5, 0.75, 1.0]

var layout: Dictionary = DEFAULT_LAYOUT.duplicate(true)
var active_touches: Dictionary = {}
var steering_mode := "wheel"
var steering_assist := 0.5
var steering_sensitivity := 1.0
var throttle_pressure := 1.0
var brake_pressure := 1.0
var anti_spin_level := 0.25
var pedal_slide_sensitivity := 1.0
var gyro_steering := 0.0
var controller_steering := 0.0
var _pad_id := -1
var throttle := 0.0
var brake := 0.0
var steering := 0.0
var drs_enabled := false
var ers_enabled := false
var pit_limiter_enabled := false
var manual_gear_enabled := false
var haptics_enabled := true
var layout_edit_mode := false
var settings_visible := false
var settings_panel: PanelContainer
var _last_state: Dictionary = {}
var _focused := true
var overlay_blocked := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_layout()
	_load_settings()
	_build_settings_panel()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_publish_state()

func _process(delta: float) -> void:
	if not _focused or settings_visible or layout_edit_mode or overlay_blocked: return
	if steering_mode == "tilt":
		var accel: Vector3 = Input.get_accelerometer()
		steering = clampf(accel.x / 6.0, -1.0, 1.0)
		_publish_state()
	elif steering_mode == "gyro":
		var gyro: Vector3 = Input.get_gyroscope()
		var rate: float = gyro.z
		if absf(rate) > 0.035:
			gyro_steering = clampf(gyro_steering + rate * 0.7 * delta, -1.0, 1.0)
		else:
			gyro_steering = move_toward(gyro_steering, 0.0, 0.12 * delta)
		steering = gyro_steering
		_publish_state()
	elif steering_mode == "controller":
		_poll_controller()
	queue_redraw()

func _trigger_value(raw_value: float) -> float:
	return clampf(raw_value, 0.0, 1.0)

func _uses_touch_wheel() -> bool:
	return steering_mode == "wheel" or (steering_mode == "controller" and _pad_id == -1)

func _connected_pad() -> int:
	var devices := Input.get_connected_joypads()
	return -1 if devices.is_empty() else devices[0]

func _pad_axis(axis: JoyAxis) -> float:
	return Input.get_joy_axis(_pad_id, axis)

func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	# A menu can block axis polling until after the next shoulder event.
	if steering_mode == "controller":
		_sync_controller_device()

func _sync_controller_device() -> void:
	var current := _connected_pad()
	if current != _pad_id:
		# Changing input sources must never replay an old pedal or wheel hold.
		_pad_id = current
		# Edit contacts move widgets only. Keep an in-progress drag intact.
		if not layout_edit_mode:
			_clear_driving_input()

func _poll_controller() -> void:
	_sync_controller_device()
	if _pad_id == -1:
		# Keep the saved controller preference but let touch events drive.
		return
	var axis := _pad_axis(JOY_AXIS_LEFT_X)
	var deadzone := 0.12
	if absf(axis) <= deadzone:
		controller_steering = 0.0
	else:
		controller_steering = signf(axis) * ((absf(axis) - deadzone) / (1.0 - deadzone))
	steering = clampf(controller_steering, -1.0, 1.0)
	var trigger_gas := _trigger_value(_pad_axis(JOY_AXIS_TRIGGER_RIGHT))
	var trigger_brake := _trigger_value(_pad_axis(JOY_AXIS_TRIGGER_LEFT))
	throttle = pow(trigger_gas, pedal_slide_sensitivity) * throttle_pressure
	brake = pow(trigger_brake, pedal_slide_sensitivity) * brake_pressure
	_publish_state()

func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.anchor_left = 0.20
	settings_panel.anchor_right = 0.80
	settings_panel.anchor_top = 0.08
	settings_panel.anchor_bottom = 0.92
	settings_panel.visible = false
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_panel.z_index = 100
	add_child(settings_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	settings_panel.add_child(column)
	var heading := Label.new()
	heading.text = "DRIVING CONTROLS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)
	_add_setting_slider(column, "Steering sensitivity", "steering_sensitivity", 0.5, 1.8, 0.05)
	_add_setting_slider(column, "Accelerator pressure", "throttle_pressure", 0.3, 1.0, 0.05)
	_add_setting_slider(column, "Brake pressure", "brake_pressure", 0.3, 1.0, 0.05)
	_add_setting_slider(column, "Steer helper", "steering_assist", 0.0, 1.0, 0.05)
	_add_setting_slider(column, "Anti-spin", "anti_spin_level", 0.0, 1.0, 0.05)
	_add_setting_slider(column, "Pedal response", "pedal_slide_sensitivity", 0.5, 2.0, 0.05)
	var note := Label.new()
	note.text = "Settings are saved on this device."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.custom_minimum_size = Vector2(0.0, 44.0)
	close_button.pressed.connect(_toggle_settings)
	column.add_child(close_button)

func _add_setting_slider(parent: VBoxContainer, caption: String, setting: String, minimum: float, maximum: float, step: float) -> void:
	var label := Label.new()
	label.text = caption
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.custom_minimum_size = Vector2(220.0, 30.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = _get_setting_value(setting)
	slider.value_changed.connect(_on_setting_changed.bind(setting))
	parent.add_child(slider)

func _get_setting_value(setting: String) -> float:
	match setting:
		"steering_sensitivity":
			return steering_sensitivity
		"throttle_pressure":
			return throttle_pressure
		"brake_pressure":
			return brake_pressure
		"steering_assist":
			return steering_assist
		"anti_spin_level":
			return anti_spin_level
		"pedal_slide_sensitivity":
			return pedal_slide_sensitivity
	return 0.0

func _on_setting_changed(value: float, setting: String) -> void:
	match setting:
		"steering_sensitivity":
			steering_sensitivity = value
		"throttle_pressure":
			throttle_pressure = value
		"brake_pressure":
			brake_pressure = value
		"steering_assist":
			steering_assist = value
		"anti_spin_level":
			anti_spin_level = value
		"pedal_slide_sensitivity":
			pedal_slide_sensitivity = value
	_recalculate_hold_controls()
	_save_settings()
	_publish_state()

func _toggle_settings() -> void:
	settings_visible = not settings_visible
	_clear_driving_input()
	settings_panel.visible = settings_visible
	queue_redraw()

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.load("user://touch_controls.cfg")
	config.set_value("settings", "steering_sensitivity", steering_sensitivity)
	config.set_value("settings", "throttle_pressure", throttle_pressure)
	config.set_value("settings", "brake_pressure", brake_pressure)
	config.set_value("settings", "steering_assist", steering_assist)
	config.set_value("settings", "anti_spin_level", anti_spin_level)
	config.set_value("settings", "pedal_slide_sensitivity", pedal_slide_sensitivity)
	config.set_value("settings", "haptics_enabled", haptics_enabled)
	config.set_value("settings", "steering_mode", steering_mode)
	config.save("user://touch_controls.cfg")

func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load("user://touch_controls.cfg") != OK:
		return
	steering_sensitivity = clampf(float(config.get_value("settings", "steering_sensitivity", 1.0)), 0.5, 1.8)
	throttle_pressure = clampf(float(config.get_value("settings", "throttle_pressure", 1.0)), 0.3, 1.0)
	brake_pressure = clampf(float(config.get_value("settings", "brake_pressure", 1.0)), 0.3, 1.0)
	steering_assist = clampf(float(config.get_value("settings", "steering_assist", 0.5)), 0.0, 1.0)
	anti_spin_level = clampf(float(config.get_value("settings", "anti_spin_level", 0.25)), 0.0, 1.0)
	pedal_slide_sensitivity = clampf(float(config.get_value("settings", "pedal_slide_sensitivity", 1.0)), 0.5, 2.0)
	haptics_enabled = bool(config.get_value("settings", "haptics_enabled", true))
	var saved_mode: String = String(config.get_value("settings", "steering_mode", "wheel"))
	if MODES.has(saved_mode):
		steering_mode = saved_mode

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_clear_driving_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true

func _clear_driving_input() -> void:
	active_touches.clear()
	throttle = 0.0
	brake = 0.0
	steering = 0.0
	gyro_steering = 0.0
	controller_steering = 0.0
	_publish_state()

func _input(event: InputEvent) -> void:
	if not _focused or overlay_blocked: return
	if event.device == InputEvent.DEVICE_ID_EMULATION: return
	if event is InputEventScreenTouch and (event.canceled or not event.pressed):
		_end_touch(event.index)
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_end_touch(-1)
	if settings_visible:
		var event_position := Vector2.ZERO
		if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion:
			event_position = event.position
		if settings_panel.get_global_rect().has_point(event_position):
			return
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
			_toggle_settings()
		return
	if event is InputEventScreenTouch:
		# Only screen drags carry pressure. Use the default pedal value at contact.
		_begin_touch(event.index, event.position)
	elif event is InputEventScreenDrag:
		_move_touch(event.index, event.position, event.pressure)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_touch(-1, event.position)
		else:
			_end_touch(-1)
	elif event is InputEventMouseMotion and active_touches.has(-1):
		_move_touch(-1, event.position)
	elif event is InputEventJoypadButton and event.pressed and steering_mode == "controller" and not layout_edit_mode:
		# The same device owns steering, pedals and shifting.
		if _pad_id < 0 or event.device != _pad_id:
			return
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			manual_gear_enabled = true
			control_changed.emit({"action": "gear_up"})
			_publish_state()
		elif event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			manual_gear_enabled = true
			control_changed.emit({"action": "gear_down"})
			_publish_state()

func _viewport_size() -> Vector2:
	return get_viewport_rect().size

func _screen_position(action: String) -> Vector2:
	var size := _viewport_size()
	var point: Vector2 = layout[action]
	return Vector2(point.x * size.x, point.y * size.y)

func _hit_test(position: Vector2) -> String:
	var best_action := ""
	var best_distance := INF
	for action_variant in layout.keys():
		var action := String(action_variant)
		if action == "edit":
			continue
		if action == "steering" and not _uses_touch_wheel():
			continue
		if steering_mode != "buttons" and (action == "left" or action == "right"):
			continue
		var distance := position.distance_to(_screen_position(action))
		var radius := PEDAL_RADIUS if action == "throttle" or action == "brake" else ACTION_RADIUS
		if distance <= radius * 1.35 and distance < best_distance:
			best_action = action
			best_distance = distance
	return best_action

func _begin_touch(index: int, position: Vector2, raw_pressure: float = 1.0) -> void:
	if active_touches.has(index):
		return
	if position.distance_to(_screen_position("edit")) <= ACTION_RADIUS * 1.35:
		layout_edit_mode = not layout_edit_mode
		_clear_driving_input()
		active_touches[index] = {"action": "edit_toggle", "position": position}
		_publish_state()
		queue_redraw()
		return
	if layout_edit_mode:
		var target := _hit_test(position)
		if target != "":
			active_touches[index] = {"action": "edit_move", "target": target, "position": position}
		return
	var action := _hit_test(position)
	if action == "":
		return
	# Only the first finger may move the wheel until it lifts. Pedals remain independent.
	if action == "steering":
		for touch in active_touches.values():
			if touch.get("action") == "steering":
				return
	active_touches[index] = {
		"action": action,
		"position": position,
		"pressure": _normalize_pressure(raw_pressure)
	}
	match action:
		"drs":
			drs_enabled = not drs_enabled
		"ers":
			ers_enabled = not ers_enabled
		"pit_limiter":
			pit_limiter_enabled = not pit_limiter_enabled
		"settings":
			_toggle_settings()
		"haptics":
			haptics_enabled = not haptics_enabled
			_save_settings()
		"auto_gear":
			manual_gear_enabled = not manual_gear_enabled
		"mode":
			var next_index := (MODES.find(steering_mode) + 1) % MODES.size()
			set_control_mode(MODES[next_index])
		"assist":
			var assist_index := int(round(steering_assist * 4.0))
			set_steering_assist(ASSIST_LEVELS[(assist_index + 1) % ASSIST_LEVELS.size()])
		"gear_up", "gear_down":
			manual_gear_enabled = true
			control_changed.emit({"action": action})
	_recalculate_hold_controls()
	_publish_state()
	queue_redraw()

func _move_touch(index: int, position: Vector2, raw_pressure: float = 1.0) -> void:
	if not active_touches.has(index):
		return
	var touch: Dictionary = active_touches[index]
	var action := String(touch.get("action", ""))
	if action == "throttle" or action == "brake":
		touch["pressure"] = _normalize_pressure(raw_pressure)
		active_touches[index] = touch
		_recalculate_hold_controls()
		_publish_state()
	if action == "edit_move":
		var target := String(touch.get("target", ""))
		if target != "":
			var size := _viewport_size()
			layout[target] = Vector2(
				clampf(position.x / maxf(size.x, 1.0), 0.03, 0.97),
				clampf(position.y / maxf(size.y, 1.0), 0.05, 0.95)
			)
			queue_redraw()
		return
	if action == "steering" and _uses_touch_wheel():
		var centre := _screen_position("steering")
		steering = clampf((position.x - centre.x) / (ACTION_RADIUS * 1.5), -1.0, 1.0)
		_publish_state()
	elif action == "left" or action == "right":
		_publish_state()

func _end_touch(index: int) -> void:
	if not active_touches.has(index):
		return
	var touch: Dictionary = active_touches[index]
	if String(touch.get("action", "")) == "edit_move":
		_save_layout()
	active_touches.erase(index)
	_recalculate_hold_controls()
	_publish_state()
	queue_redraw()

func _normalize_pressure(raw_pressure: float) -> float:
	if raw_pressure <= 0.001:
		return 1.0
	return clampf(raw_pressure, 0.0, 1.0)

func _recalculate_hold_controls() -> void:
	if settings_visible or layout_edit_mode or not _focused:
		return
	if steering_mode == "controller" and _pad_id != -1:
		return
	throttle = 0.0
	brake = 0.0
	var left_down := false
	var right_down := false
	var wheel_down := false
	for touch_variant in active_touches.values():
		var action := String(touch_variant.get("action", ""))
		var touch_pressure := float(touch_variant.get("pressure", 1.0))
		var pedal_value := pow(touch_pressure, pedal_slide_sensitivity)
		if action == "throttle":
			throttle = maxf(throttle, pedal_value * throttle_pressure)
		elif action == "brake":
			brake = maxf(brake, pedal_value * brake_pressure)
		elif action == "left":
			left_down = true
		elif action == "right":
			right_down = true
		elif action == "steering":
			wheel_down = true
	if steering_mode == "buttons":
		steering = (1.0 if right_down else 0.0) - (1.0 if left_down else 0.0)
	elif _uses_touch_wheel() and not wheel_down:
		steering = 0.0

func set_control_mode(mode_name: String) -> void:
	if not MODES.has(mode_name):
		return
	steering_mode = mode_name
	_pad_id = _connected_pad() if mode_name == "controller" else -1
	_clear_driving_input()
	_save_settings()
	queue_redraw()

func set_steering_assist(value: float) -> void:
	steering_assist = clampf(value, 0.0, 1.0)
	_save_settings()
	_publish_state()
	queue_redraw()

func set_layout_position(action: String, normalized_position: Vector2) -> void:
	if not layout.has(action):
		return
	layout[action] = Vector2(
		clampf(normalized_position.x, 0.03, 0.97),
		clampf(normalized_position.y, 0.05, 0.95)
	)
	_save_layout()
	queue_redraw()

func get_control_state() -> Dictionary:
	return {
		"steering": steering,
		"throttle": throttle,
		"brake": brake,
		"drs": drs_enabled,
		"ers": ers_enabled,
		"pit_limiter": pit_limiter_enabled,
		"manual_gear": manual_gear_enabled,
		"mode": steering_mode,
		"assist": steering_assist,
		"sensitivity": steering_sensitivity,
		"throttle_pressure": throttle_pressure,
		"brake_pressure": brake_pressure,
		"anti_spin": anti_spin_level,
		"pedal_slide_sensitivity": pedal_slide_sensitivity,
		"haptics": haptics_enabled
	}

func _publish_state() -> void:
	var state := get_control_state()
	if state != _last_state:
		_last_state = state.duplicate(true)
		control_changed.emit(state)

func _save_layout() -> void:
	var config := ConfigFile.new()
	config.load("user://touch_controls.cfg")
	for action_variant in layout.keys():
		var action := String(action_variant)
		var point: Vector2 = layout[action]
		config.set_value("layout", action, [point.x, point.y])
	config.save("user://touch_controls.cfg")

func _load_layout() -> void:
	var config := ConfigFile.new()
	if config.load("user://touch_controls.cfg") != OK:
		return
	for action_variant in DEFAULT_LAYOUT.keys():
		var action := String(action_variant)
		var stored = config.get_value("layout", action, null)
		if stored is Array and stored.size() == 2:
			layout[action] = Vector2(clampf(float(stored[0]), 0.03, 0.97), clampf(float(stored[1]), 0.05, 0.95))

func _draw_control(action: String, label: String, active: bool, radius: float = ACTION_RADIUS) -> void:
	var centre := _screen_position(action)
	var fill := Color(0.025, 0.045, 0.075, 0.58)
	if active:
		fill = Color(0.05, 0.52, 0.78, 0.78)
	if layout_edit_mode:
		fill = Color(0.72, 0.36, 0.06, 0.72)
	draw_circle(centre, radius, fill)
	draw_arc(centre, radius, 0.0, TAU, 48, Color(0.8, 0.9, 1.0, 0.9), 2.0)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, centre + Vector2(-radius + 5.0, 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0 - 10.0, 15, Color.WHITE)

func _draw() -> void:
	if _uses_touch_wheel():
		var label := "TOUCH" if steering_mode == "controller" else "STEER"
		_draw_control("steering", label, absf(steering) > 0.05, 62.0)
		var centre := _screen_position("steering")
		draw_line(centre, centre + Vector2(steering * 48.0, -12.0), Color(1.0, 0.82, 0.18), 5.0)
	elif steering_mode == "buttons":
		_draw_control("left", "LEFT", steering < -0.05, 48.0)
		_draw_control("right", "RIGHT", steering > 0.05, 48.0)
	elif steering_mode == "tilt":
		_draw_control("steering", "TILT", absf(steering) > 0.05, 62.0)
	elif steering_mode == "gyro":
		_draw_control("steering", "GYRO", absf(steering) > 0.05, 62.0)
	else:
		_draw_control("steering", "PAD", absf(steering) > 0.05, 62.0)
	_draw_control("brake", "BRAKE", brake > 0.0, PEDAL_RADIUS)
	_draw_control("throttle", "THROTTLE", throttle > 0.0, PEDAL_RADIUS)
	_draw_control("gear_down", "G-", false)
	_draw_control("gear_up", "G+", false)
	_draw_control("auto_gear", "MAN" if manual_gear_enabled else "AUTO", manual_gear_enabled)
	_draw_control("drs", "DRS", drs_enabled)
	_draw_control("ers", "ERS", ers_enabled)
	_draw_control("pit_limiter", "PIT", pit_limiter_enabled)
	_draw_control("mode", steering_mode.to_upper(), false)
	_draw_control("assist", "ASSIST %d%%" % roundi(steering_assist * 100.0), false)
	_draw_control("settings", "SET", settings_visible, 36.0)
	_draw_control("haptics", "HAPTIC", haptics_enabled, 36.0)
	_draw_control("edit", "EDIT", layout_edit_mode, 36.0)

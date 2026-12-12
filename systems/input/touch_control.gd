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
	"settings": Vector2(0.95, 0.20),
	"haptics": Vector2(0.82, 0.20),
	"settings": Vector2(0.95, 0.20),
	"haptics": Vector2(0.82, 0.20),
	"assist": Vector2(0.49, 0.62),
	"edit": Vector2(0.95, 0.10)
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
var haptics_enabled := true
var settings_panel: PanelContainer
var settings_visible := false
var throttle := 0.0
var brake := 0.0
var steering := 0.0
var drs_enabled := false
var ers_enabled := false
var pit_limiter_enabled := false
var manual_gear_enabled := false
var layout_edit_mode := false
var _last_state: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_layout()
	_load_settings()
	_build_settings_panel()
	_publish_state()

func _process(delta: float) -> void:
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
	if raw_value < -0.25:
		return clampf((raw_value + 1.0) * 0.5, 0.0, 1.0)
	return clampf(raw_value, 0.0, 1.0)

func _poll_controller() -> void:
	var devices: Array = Input.get_connected_joypads()
	if devices.is_empty():
		controller_steering = 0.0
		steering = 0.0
		throttle = 0.0
		brake = 0.0
		_publish_state()
		return
	var device_id: int = int(devices[0])
	var axis: float = Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X)
	var deadzone: float = 0.12
	if absf(axis) <= deadzone:
		controller_steering = 0.0
	else:
		controller_steering = signf(axis) * ((absf(axis) - deadzone) / (1.0 - deadzone))
	steering = clampf(controller_steering, -1.0, 1.0)
	var controller_throttle: float = _trigger_value(Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_RIGHT))
	var controller_brake: float = _trigger_value(Input.get_joy_axis(device_id, JOY_AXIS_TRIGGER_LEFT))
	throttle = pow(controller_throttle, pedal_slide_sensitivity) * throttle_pressure
	brake = pow(controller_brake, pedal_slide_sensitivity) * brake_pressure
	_publish_state()

func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.anchor_left = 0.25
	settings_panel.anchor_right = 0.75
	settings_panel.anchor_top = 0.12
	settings_panel.anchor_bottom = 0.88
	settings_panel.visible = false
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_panel.z_index = 100
	add_child(settings_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	settings_panel.add_child(column)
	var heading := Label.new()
	heading.text = "DRIVING CONTROLS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	column.add_child(heading)
	_add_setting_slider(column, "Steer sensitivity", "steering_sensitivity", 0.5, 1.8, 0.05)
	_add_setting_slider(column, "Accelerator pressure", "throttle_pressure", 0.3, 1.0, 0.05)
	_add_setting_slider(column, "Brake pressure", "brake_pressure", 0.3, 1.0, 0.05)
	_add_setting_slider(column, "Steer helper", "steering_assist", 0.0, 1.0, 0.05)
	_add_setting_slider(column, "Anti-spin", "anti_spin_level", 0.0, 1.0, 0.05)
	_add_setting_slider(column, "Pedal slide sensitivity", "pedal_slide_sensitivity", 0.5, 2.0, 0.05)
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
	slider.custom_minimum_size = Vector2(260.0, 34.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = _get_setting_value(setting)
	slider.value_changed.connect(_on_setting_changed.bind(setting))
	parent.add_child(slider)

func _get_setting_value(setting: String) -> float:
	match setting:
		"steering_sensitivity": return steering_sensitivity
		"throttle_pressure": return throttle_pressure
		"brake_pressure": return brake_pressure
		"steering_assist": return steering_assist
		"anti_spin_level": return anti_spin_level
		"pedal_slide_sensitivity": return pedal_slide_sensitivity
	return 0.0

func _on_setting_changed(value: float, setting: String) -> void:
	match setting:
		"steering_sensitivity": steering_sensitivity = value
		"throttle_pressure": throttle_pressure = value
		"brake_pressure": brake_pressure = value
		"steering_assist": steering_assist = value
		"anti_spin_level": anti_spin_level = value
		"pedal_slide_sensitivity": pedal_slide_sensitivity = value
	_save_settings()
	_publish_state()

func _toggle_settings() -> void:
	settings_visible = not settings_visible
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

func _input(event: InputEvent) -> void:
	if settings_visible:
		var event_position: Vector2 = Vector2.ZERO
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			event_position = event.position
		elif event is InputEventMouseButton or event is InputEventMouseMotion:
			event_position = event.position
		if settings_panel.get_global_rect().has_point(event_position):
			return
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
			_toggle_settings()
			return
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_touch(event.index, event.position, event.pressure)
		else:
			_end_touch(event.index)
	elif event is InputEventScreenDrag:
		_move_touch(event.index, event.position, event.pressure)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_touch(-1, event.position)
		else:
			_end_touch(-1)
	elif event is InputEventMouseMotion and active_touches.has(-1):
		_move_touch(-1, event.position)
	elif event is InputEventJoypadButton and event.pressed and steering_mode == "controller":
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			manual_gear_enabled = true
			control_changed.emit({"action": "gear_up"})
			_publish_state()
		elif event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			manual_gear_enabled = true
			control_changed.emit({"action": "gear_down"})
			_publish_state()

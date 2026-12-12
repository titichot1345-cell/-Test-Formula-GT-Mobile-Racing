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
	"edit": Vector2(0.95, 0.10)
}
const ACTION_RADIUS := 43.0
const PEDAL_RADIUS := 55.0
const MODES := ["wheel", "buttons", "tilt"]
const ASSIST_LEVELS := [0.0, 0.25, 0.5, 0.75, 1.0]

var layout: Dictionary = DEFAULT_LAYOUT.duplicate(true)
var active_touches: Dictionary = {}
var steering_mode := "wheel"
var steering_assist := 0.5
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
	_publish_state()

func _process(_delta: float) -> void:
	if steering_mode == "tilt":
		var accel := Input.get_accelerometer()
		steering = clampf(accel.x * 0.75, -1.0, 1.0)
		_publish_state()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_touch(event.index, event.position)
		else:
			_end_touch(event.index)
	elif event is InputEventScreenDrag:
		_move_touch(event.index, event.position)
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

func _viewport_size() -> Vector2:
	return get_viewport_rect().size

func _screen_position(action: String) -> Vector2:
	var size := _viewport_size()
	return Vector2(float(layout[action].x) * size.x, float(layout[action].y) * size.y)

func _hit_test(position: Vector2) -> String:
	var best_action := ""
	var best_distance := INF
	for action_variant in layout.keys():
		var action := String(action_variant)
		if action == "edit":
			continue
		if steering_mode != "wheel" and action == "steering":
			continue
		if steering_mode != "buttons" and (action == "left" or action == "right"):
			continue
		var distance := position.distance_to(_screen_position(action))
		var radius := PEDAL_RADIUS if action == "throttle" or action == "brake" else ACTION_RADIUS
		if distance <= radius * 1.35 and distance < best_distance:
			best_action = action
			best_distance = distance
	return best_action

func _begin_touch(index: int, position: Vector2) -> void:
	if active_touches.has(index):
		return
	if position.distance_to(_screen_position("edit")) <= ACTION_RADIUS * 1.35:
		layout_edit_mode = not layout_edit_mode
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
	active_touches[index] = {"action": action, "position": position}
	match action:
		"drs":
			drs_enabled = not drs_enabled
		"ers":
			ers_enabled = not ers_enabled
		"pit_limiter":
			pit_limiter_enabled = not pit_limiter_enabled
		"auto_gear":
			manual_gear_enabled = not manual_gear_enabled
		"mode":
			set_control_mode(MODES[(MODES.find(steering_mode) + 1) % MODES.size()])
		"assist":
			var idx := ASSIST_LEVELS.find(steering_assist)
			set_steering_assist(ASSIST_LEVELS[(idx + 1) % ASSIST_LEVELS.size()])
		"gear_up", "gear_down":
			manual_gear_enabled = true
			control_changed.emit({"action": action})
	_recalculate_hold_controls()
	_publish_state()
	queue_redraw()

func _move_touch(index: int, position: Vector2) -> void:
	if not active_touches.has(index):
		return
	var touch: Dictionary = active_touches[index]
	var action := String(touch.get("action", ""))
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
	if action == "steering" and steering_mode == "wheel":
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

func _recalculate_hold_controls() -> void:
	throttle = 0.0
	brake = 0.0
	var left_down := false
	var right_down := false
	for touch_variant in active_touches.values():
		var action := String(touch_variant.get("action", ""))
		if action == "throttle":
			throttle = 1.0
		elif action == "brake":
			brake = 1.0
		elif action == "left":
			left_down = true
		elif action == "right":
			right_down = true
	if steering_mode == "buttons":
		steering = (1.0 if right_down else 0.0) - (1.0 if left_down else 0.0)
	elif steering_mode == "wheel":
		var wheel_down := false
		for touch_variant in active_touches.values():
			if String(touch_variant.get("action", "")) == "steering":
				wheel_down = true
				break
		if not wheel_down:
			steering = 0.0

func set_control_mode(mode_name: String) -> void:
	if MODES.has(mode_name):
		steering_mode = mode_name
		if steering_mode != "tilt":
			steering = 0.0
		_publish_state()
		queue_redraw()

func set_steering_assist(value: float) -> void:
	steering_assist = clampf(value, 0.0, 1.0)
	_publish_state()
	queue_redraw()

func set_layout_position(action: String, normalized_position: Vector2) -> void:
	if layout.has(action):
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
		"assist": steering_assist
	}

func _publish_state() -> void:
	var state := get_control_state()
	if state != _last_state:
		_last_state = state.duplicate(true)
		control_changed.emit(state)

func _save_layout() -> void:
	var config := ConfigFile.new()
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
			layout[action] = Vector2(float(stored[0]), float(stored[1]))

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
	if steering_mode == "wheel":
		_draw_control("steering", "STEER", absf(steering) > 0.05, 62.0)
		var centre := _screen_position("steering")
		draw_line(centre, centre + Vector2(steering * 48.0, -12.0), Color(1.0, 0.82, 0.18), 5.0)
	elif steering_mode == "buttons":
		_draw_control("left", "LEFT", steering < -0.05, 48.0)
		_draw_control("right", "RIGHT", steering > 0.05, 48.0)
	else:
		_draw_control("steering", "TILT", absf(steering) > 0.05, 62.0)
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
	_draw_control("edit", "EDIT", layout_edit_mode, 36.0)

extends Node3D

# Mobile-friendly formula racing simulator prototype.
# Units: metres, seconds, metres/second, radians.
const TRACK_WIDTH := 13.0
const GRIP_BASE := 1.0
const HistoricalDataReader = preload("res://systems/data/formula_gt_historical_data.gd")

var car: Node3D
var camera: Camera3D
var speed_label: Label
var gear_label: Label
var rpm_label: Label
var lap_label: Label
var timer_label: Label
var status_label: Label
var tyre_label: Label
var tyre_temp_label: Label
var telemetry_label: Label
var tyre_manager: TyreManager
var weather_manager: WeatherManager
var pit_manager: PitStopManager
var timing_manager: RaceTimingManager
var race_control: RaceControlManager
var vsc_manager: VSCSectorManager
var dashboard: RaceDashboard
var race_manager: RaceManager
var vehicle_config: VehicleConfig
var vehicle_state: VehicleState
var vehicle_dynamics: VehicleDynamics
var last_dynamics_output: Dictionary = {}
var historical_data
var ai_cars: Array[AIOpponent] = []
var vsc_penalty_count_by_driver: Dictionary = {}
var spa_circuit: SpaCircuitBuilder
var lateral_offset := 0.0
var player_progress := 0.0
var last_pit_duration := 0.0
var tyre_compound := 2
var tyre_wear := 0.0
var tyre_temperature := 82.0
var pit_message_time := 0.0
var pit_lane_progress := 0.0
const PIT_ENTRY_PROGRESS := 0.955
const PIT_BOX_PROGRESS := 0.27
var circuit_names: Array = []
var circuit_index := 0
var rain_mode := 0

const TYRE_NAMES := ["C1", "C2", "C3", "C4", "C5", "INTERMEDIATE", "FULL WET"]
const TYRE_COLOURS := [Color(0.9, 0.08, 0.08), Color(0.95, 0.75, 0.08), Color(0.95, 0.95, 0.95), Color(0.12, 0.72, 0.28), Color(0.08, 0.35, 0.9)]

var speed := 0.0
var steering := 0.0
var engine_rpm := 1200.0
var gear := 1
var lap := 1
var lap_time := 0.0
var session_time := 0.0
var previous_track_angle := 0.0
var throttle_pressed := false
var brake_pressed := false
var left_pressed := false
var right_pressed := false
var off_track := false

func _ready() -> void:
	tyre_manager = TyreManager.new()
	weather_manager = WeatherManager.new()
	pit_manager = PitStopManager.new()
	timing_manager = RaceTimingManager.new()
	race_control = RaceControlManager.new()
	vsc_manager = VSCSectorManager.new()
	vsc_manager.configure_track(7004.0, 22)
	vsc_manager.violation_detected.connect(_on_vsc_violation_detected)
	race_control.status_changed.connect(_on_race_control_status_changed)
	race_manager = RaceManager.new()
	race_manager.configure(5)
	vehicle_config = VehicleConfig.new()
	vehicle_state = VehicleState.new()
	vehicle_dynamics = VehicleDynamics.new()
	vehicle_dynamics.configure(vehicle_config)
	historical_data = HistoricalDataReader.new()
	if not historical_data.load_all():
		push_warning("Historical archive unavailable: " + historical_data.load_error)
	race_manager.register_driver("PLAYER", "YOU", "FORMULA GT", 1, true)
	race_manager.register_driver("AI_1", "A. NOVA", "BLUE ARROW", 2)
	race_manager.register_driver("AI_2", "M. VEGA", "RED COMET", 3)
	race_manager.register_driver("AI_3", "L. KAI", "SILVERLINE", 4)
	dashboard = RaceDashboard.new()
	dashboard.setup(self, timing_manager)
	add_child(dashboard)
	tyre_manager.set_compound("C3")
	_load_default_circuit_profile()
	_build_environment()
	_build_track()
	race_manager.set_track_length(spa_circuit.get_track_length_world())
	_build_car()
	_build_ai_grid()
	_build_camera()
	race_manager.start_race()
	_build_hud()
	_load_circuit_names()

func _on_race_control_status_changed(new_status: String, detail: String) -> void:
	if new_status == "VIRTUAL SAFETY CAR":
		vsc_manager.start_vsc()
	elif new_status == "GREEN":
		vsc_manager.end_vsc()
	match new_status:
		"RED":
			race_manager.set_state("RED FLAG")
		"SAFETY CAR":
			race_manager.set_state("SAFETY CAR")
		"VIRTUAL SAFETY CAR":
			race_manager.set_state("VIRTUAL SAFETY CAR")
		"CHEQUERED":
			race_manager.set_state("FINISHED")
		"GREEN":
			if race_manager.state != "FINISHED":
				race_manager.set_state("RACING")
	if is_instance_valid(status_label):
		status_label.text = detail

func _on_vsc_violation_detected(driver_id: String, sector_id: String, delta_seconds: float, violation_count: int) -> void:
	race_control.add_vsc_warning(driver_id, sector_id, delta_seconds, violation_count)
	# Game-only adjudication policy: first detected infringement is a warning.
	# A later infringement receives a 5-second race-time penalty. Real FIA stewards
	# retain discretion and may choose among the penalties listed in B5.12.2.
	var previously_penalised := int(vsc_penalty_count_by_driver.get(driver_id, 0))
	if violation_count >= 2 and violation_count > previously_penalised + 1:
		var reason := "VSC early sector crossing in %s" % sector_id
		if race_manager.apply_time_penalty(driver_id, 5.0, reason):
			vsc_penalty_count_by_driver[driver_id] = violation_count - 1
			race_control.add_penalty("%s — 5s VSC time penalty (%s)" % [driver_id, sector_id])

func _load_default_circuit_profile() -> void:
	var path := "res://data/circuits/circuit_tyre_profiles.json"
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.has("circuits"):
		var profiles: Dictionary = parsed["circuits"]
		if profiles.has("Belgium - Spa-Francorchamps"):
			tyre_manager.set_circuit_profile(profiles["Belgium - Spa-Francorchamps"])


func _load_circuit_names() -> void:
	circuit_names = ["Belgium - Spa-Francorchamps"]
	circuit_index = 0

func _cycle_circuit() -> void:
	if circuit_names.is_empty():
		return
	circuit_index = (circuit_index + 1) % circuit_names.size()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/circuits/circuit_tyre_profiles.json"))
	var profile: Dictionary = parsed["circuits"][circuit_names[circuit_index]]
	tyre_manager.set_circuit_profile(profile)
	weather_manager.track_temperature_c = float(profile.get("track_temperature_c", 32.0))
	status_label.text = "CIRCUIT: SPA-FRANCORCHAMPS | PROFILE: " + String(circuit_names[circuit_index])
	pit_message_time = 2.5

func _cycle_weather() -> void:
	rain_mode = (rain_mode + 1) % 4
	var levels := [0.0, 0.18, 0.48, 0.9]
	weather_manager.set_rain(levels[rain_mode])
	status_label.text = "WEATHER: " + ["DRY", "LIGHT RAIN", "MEDIUM RAIN", "HEAVY RAIN"][rain_mode]
	pit_message_time = 2.5

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.40, 0.63, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.88)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(620.0, 420.0)
	ground.mesh = plane
	ground.position.y = -0.22
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.10, 0.29, 0.13)
	grass.roughness = 1.0
	ground.material_override = grass
	add_child(ground)

func _build_track() -> void:
	spa_circuit = SpaCircuitBuilder.new()
	spa_circuit.name = "SpaFrancorchamps"
	add_child(spa_circuit)
	vsc_manager.configure_track(spa_circuit.get_track_length_world(), 22)

func _add_box(parent: Node3D, size: Vector3, color: Color, pos: Vector3) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.18
	mat.roughness = 0.42
	part.material_override = mat
	parent.add_child(part)

func _build_car() -> void:
	car = Node3D.new()
	var start_sample: Dictionary = spa_circuit.sample_track(0.0)
	car.position = start_sample.position + Vector3.UP * 0.48
	car.rotation.y = atan2(-start_sample.tangent.x, -start_sample.tangent.z)
	add_child(car)

	# Original open-wheel race car model.
	_add_box(car, Vector3(0.92, 0.30, 4.6), Color(0.78, 0.035, 0.045), Vector3(0.0, 0.0, 0.0))
	_add_box(car, Vector3(1.45, 0.22, 1.35), Color(0.82, 0.045, 0.05), Vector3(0.0, -0.015, -1.45))
	_add_box(car, Vector3(1.65, 0.16, 0.55), Color(0.10, 0.10, 0.12), Vector3(0.0, -0.02, -2.18))
	_add_box(car, Vector3(1.75, 0.14, 0.52), Color(0.10, 0.10, 0.12), Vector3(0.0, 0.0, 2.02))
	_add_box(car, Vector3(0.72, 0.38, 1.05), Color(0.12, 0.14, 0.17), Vector3(0.0, 0.30, 0.18))
	_add_box(car, Vector3(0.12, 0.16, 0.8), Color(0.95, 0.72, 0.08), Vector3(0.0, 0.20, -2.55))

	for x in [-0.86, 0.86]:
		for z in [-1.42, 1.42]:
			var tyre := MeshInstance3D.new()
			var tyre_mesh := CylinderMesh.new()
			tyre_mesh.top_radius = 0.43
			tyre_mesh.bottom_radius = 0.43
			tyre_mesh.height = 0.28
			tyre.mesh = tyre_mesh
			tyre.rotation_degrees.z = 90.0
			tyre.position = Vector3(x, -0.08, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.018, 0.018, 0.02)
			rubber.roughness = 0.95
			tyre.material_override = rubber
			car.add_child(tyre)

func _build_ai_grid() -> void:
	var definitions := [["AI_1", "A. NOVA", "BLUE ARROW", "AMATEUR"], ["AI_2", "M. VEGA", "RED COMET", "PROFESSIONAL"], ["AI_3", "L. KAI", "SILVERLINE", "EXPERT"]]
	for i in range(definitions.size()):
		var d: Array = definitions[i]
		var ai := AIOpponent.new()
		ai.setup(String(d[0]), String(d[1]), String(d[2]), String(d[3]), -float(i + 1) * 5.5 / maxf(1.0, spa_circuit.get_track_length_world()), TyreManager.new(), weather_manager, spa_circuit)
		add_child(ai)
		ai_cars.append(ai)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72.0
	camera.position = car.global_position + Vector3(0.0, 18.0, 28.0)
	camera.look_at(car.global_position + Vector3(0.0, 0.4, -12.0), Vector3.UP)
	add_child(camera)

func _make_label(parent: Control, text_value: String, pos: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)

	speed_label = _make_label(hud, "000 km/h", Vector2(24.0, 18.0), 34)
	gear_label = _make_label(hud, "GEAR 1", Vector2(24.0, 60.0), 21)
	rpm_label = _make_label(hud, "RPM 1200", Vector2(24.0, 88.0), 18)
	lap_label = _make_label(hud, "LAP 1", Vector2(24.0, 120.0), 18)
	timer_label = _make_label(hud, "00:00.000", Vector2(24.0, 148.0), 18)
	status_label = _make_label(hud, "TRACK", Vector2(24.0, 178.0), 18)
	tyre_label = _make_label(hud, "TYRE SOFT  100%", Vector2(24.0, 208.0), 18)
	tyre_temp_label = _make_label(hud, "TYRE TEMP 82 C", Vector2(24.0, 236.0), 18)
	telemetry_label = _make_label(hud, "FL -- | FR --\nRL -- | RR --", Vector2(24.0, 266.0), 15)

	_add_touch_button(hud, "◀", Vector2(24.0, -112.0), Vector2(100.0, 82.0), "left")
	_add_touch_button(hud, "▶", Vector2(136.0, -112.0), Vector2(100.0, 82.0), "right")
	_add_touch_button(hud, "BRAKE", Vector2(-254.0, -112.0), Vector2(108.0, 82.0), "brake")
	_add_touch_button(hud, "THROTTLE", Vector2(-136.0, -112.0), Vector2(120.0, 82.0), "gas")
	_add_touch_button(hud, "CHANGE TYRE", Vector2(-260.0, -205.0), Vector2(126.0, 58.0), "tyre")
	_add_touch_button(hud, "PIT STOP", Vector2(-126.0, -205.0), Vector2(126.0, 58.0), "pit")
	_add_touch_button(hud, "WEATHER", Vector2(-260.0, -270.0), Vector2(126.0, 52.0), "weather")
	_add_touch_button(hud, "CIRCUIT", Vector2(-126.0, -270.0), Vector2(126.0, 52.0), "circuit")

func _add_touch_button(parent: Control, caption: String, offset: Vector2, button_size: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.anchor_left = 0.0 if offset.x >= 0.0 else 1.0
	button.anchor_right = button.anchor_left
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.add_theme_font_size_override("font_size", 19)
	button.button_down.connect(_set_control.bind(action, true))
	button.button_up.connect(_set_control.bind(action, false))
	parent.add_child(button)

func _set_control(action: String, pressed: bool) -> void:
	match action:
		"left":
			left_pressed = pressed
		"right":
			right_pressed = pressed
		"brake":
			brake_pressed = pressed
		"gas":
			throttle_pressed = pressed
		"tyre":
			if pressed:
				_cycle_tyre()
		"pit":
			if pressed:
				_do_pit_stop()
		"weather":
			if pressed:
				_cycle_weather()
		"circuit":
			if pressed:
				_cycle_circuit()

func _cycle_tyre() -> void:
	tyre_compound = (tyre_compound + 1) % TYRE_NAMES.size()
	tyre_manager.set_compound(TYRE_NAMES[tyre_compound])
	status_label.text = "SELECTED " + TYRE_NAMES[tyre_compound]

func _do_pit_stop() -> void:
	if pit_manager.request_pit(TYRE_NAMES[tyre_compound]):
		status_label.text = "PIT REQUESTED - BOX THIS LAP"
	else:
		status_label.text = "PIT REQUEST UNAVAILABLE"
	pit_message_time = 2.5


func _update_tyre(delta: float, gas: bool, brake: bool, grip: float) -> float:
	var value := tyre_manager.update(delta, speed, steering, 1.0 if gas else 0.0, 1.0 if brake else 0.0, off_track, weather_manager)
	return grip * value

func _update_gear() -> void:
	var target_gear := clampi(int(speed / 11.0) + 1, 1, 8)
	if target_gear > gear and engine_rpm > 7600.0:
		gear = target_gear
	elif target_gear < gear and engine_rpm < 3200.0:
		gear = target_gear
	var ratio := [3.2, 2.55, 2.08, 1.72, 1.45, 1.24, 1.08, 0.96][gear - 1]
	engine_rpm = clampf(1100.0 + speed * ratio * 185.0, 1100.0, 11500.0)

func _get_vehicle_heading_offset() -> float:
	var velocity_slip_angle: float = atan2(vehicle_state.lateral_velocity_mps, maxf(speed, 3.0))
	return -clampf(velocity_slip_angle * 0.22, -0.12, 0.12)

func _format_time(value: float) -> String:
	var minutes := int(value / 60.0)
	var seconds := fmod(value, 60.0)
	return "%02d:%06.3f" % [minutes, seconds]

func _physics_process(delta: float) -> void:
	session_time += delta
	weather_manager.update_weather(delta)
	if race_manager.state not in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"]:
		speed = 0.0
		vehicle_state.speed_mps = 0.0
		vehicle_state.lateral_velocity_mps = 0.0
		steering = 0.0
		lap_time = timing_manager.lap_time
		speed_label.text = "%03d km/h" % roundi(speed * 3.6)
		gear_label.text = "GEAR %d" % gear
		rpm_label.text = "RPM %05d" % roundi(engine_rpm)
		lap_label.text = "LAP %d" % timing_manager.lap_number
		timer_label.text = timing_manager.format_time(timing_manager.lap_time)
		status_label.text = "RED FLAG - SESSION PAUSED" if race_manager.state == "RED FLAG" else "CHEQUERED FLAG - SESSION FINISHED" if race_manager.state == "FINISHED" else race_manager.state
		return

	var gas := throttle_pressed or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var brake := brake_pressed or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	var left := left_pressed or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var right := right_pressed or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var player_entry: Dictionary = race_manager.entries.get("PLAYER", {})
	var player_finished := bool(player_entry.get("finished", false))
	if player_finished:
		speed = 0.0
		gas = false
		brake = false
		left = false
		right = false

	var track_distance := spa_circuit.distance_to_track(car.global_position)
	var was_off_track := off_track
	off_track = track_distance > TRACK_WIDTH * 0.5 + 1.5
	if off_track and not was_off_track:
		race_control.add_track_limits_warning()
	var grip := GRIP_BASE
	if off_track:
		grip = 0.48

	var steer_target := 0.0
	if left:
		steer_target -= 1.0
	if right:
		steer_target += 1.0
	steering = move_toward(steering, steer_target, 1.8 * delta)

	var tyre_grip := 1.0 if player_finished else _update_tyre(delta, gas, brake, grip)
	if player_finished:
		vehicle_state.speed_mps = 0.0
		vehicle_state.lateral_velocity_mps = 0.0
		speed = 0.0
	else:
		last_dynamics_output = vehicle_dynamics.step(
			vehicle_state,
			steering,
			1.0 if gas else 0.0,
			1.0 if brake else 0.0,
			tyre_grip,
			delta
		)
		speed = vehicle_state.speed_mps

	if race_manager.state == "SAFETY CAR":
		speed = minf(speed, 23.0)
	elif race_manager.state == "VIRTUAL SAFETY CAR":
		speed = minf(speed, vsc_manager.get_speed_cap_mps("PLAYER"))
	vehicle_state.speed_mps = speed
	if not player_finished:
		if pit_manager.phase == PitStopManager.APPROACH and player_progress >= PIT_ENTRY_PROGRESS:
			pit_manager.enter_pit_lane()
			pit_lane_progress = 0.0
			speed = minf(speed, pit_manager.pit_speed_limit_mps)
		if pit_manager.phase == PitStopManager.APPROACH:
			player_progress = fposmod(player_progress + speed * delta / maxf(1.0, spa_circuit.get_track_length_world()), 1.0)
			lateral_offset = clampf(lateral_offset + vehicle_state.lateral_velocity_mps * delta, -TRACK_WIDTH * 0.58, TRACK_WIDTH * 0.58)
			var approach_sample: Dictionary = spa_circuit.sample_track(player_progress)
			var approach_tangent: Vector3 = approach_sample.tangent
			var approach_normal := Vector3(-approach_tangent.z, 0.0, approach_tangent.x)
			car.global_position = approach_sample.position + approach_normal * lateral_offset + Vector3.UP * 0.48
			car.rotation.y = atan2(-approach_tangent.x, -approach_tangent.z) + _get_vehicle_heading_offset()
		elif pit_manager.phase == PitStopManager.PIT_LANE:
			speed = minf(speed, pit_manager.pit_speed_limit_mps)
			pit_lane_progress = minf(PIT_BOX_PROGRESS, pit_lane_progress + speed * delta / maxf(1.0, spa_circuit.get_pit_lane_length_world()))
			var pit_sample: Dictionary = spa_circuit.sample_pit(pit_lane_progress)
			car.global_position = pit_sample.position + Vector3.UP * 0.48
			car.rotation.y = atan2(-pit_sample.tangent.x, -pit_sample.tangent.z)
			if pit_lane_progress >= PIT_BOX_PROGRESS:
				pit_manager.arrive_at_box()
				pit_manager.begin_service()
				speed = 0.0
		elif pit_manager.phase == PitStopManager.SERVICE:
			speed = 0.0
			pit_manager.update_service(delta, tyre_manager)
			var box_sample: Dictionary = spa_circuit.sample_pit(PIT_BOX_PROGRESS)
			car.global_position = box_sample.position + Vector3.UP * 0.48
			car.rotation.y = atan2(-box_sample.tangent.x, -box_sample.tangent.z)
		elif pit_manager.phase == PitStopManager.EXIT:
			speed = minf(maxf(speed, 12.0), pit_manager.pit_speed_limit_mps)
			pit_lane_progress = minf(1.0, pit_lane_progress + speed * delta / maxf(1.0, spa_circuit.get_pit_lane_length_world()))
			var exit_sample: Dictionary = spa_circuit.sample_pit(pit_lane_progress)
			car.global_position = exit_sample.position + Vector3.UP * 0.48
			car.rotation.y = atan2(-exit_sample.tangent.x, -exit_sample.tangent.z)
			if pit_lane_progress >= 1.0:
				pit_manager.finish_pit_stop()
				last_pit_duration = pit_manager.last_total_loss_seconds
				player_progress = 0.006
				lateral_offset = 0.0
				status_label.text = "PIT EXIT - RELEASED"
				pit_message_time = 3.0
		else:
			player_progress = fposmod(player_progress + speed * delta / maxf(1.0, spa_circuit.get_track_length_world()), 1.0)
			lateral_offset = clampf(lateral_offset + vehicle_state.lateral_velocity_mps * delta, -TRACK_WIDTH * 0.58, TRACK_WIDTH * 0.58)
			var track_sample: Dictionary = spa_circuit.sample_track(player_progress)
			var tangent: Vector3 = track_sample.tangent
			var normal := Vector3(-tangent.z, 0.0, tangent.x)
			car.global_position = track_sample.position + normal * lateral_offset + Vector3.UP * 0.48
			car.rotation.y = atan2(-tangent.x, -tangent.z) + _get_vehicle_heading_offset()

	# Keep the dynamics state synchronized with pit-lane/service speed overrides.
	vehicle_state.speed_mps = speed
	if pit_manager.is_in_pit():
		vehicle_state.lateral_velocity_mps = 0.0
		var pit_wheel_speed: float = speed / maxf(0.05, vehicle_config.wheel_radius_m)
		for wheel_id in VehicleState.WHEEL_IDS:
			vehicle_state.wheel_angular_speed_rad_s[wheel_id] = pit_wheel_speed
	_update_gear()
	var angle := -PI / 2.0 + player_progress * TAU
	race_manager.advance_time(delta)
	pit_manager.advance_elapsed(delta)
	if race_manager.state == "VIRTUAL SAFETY CAR" and not pit_manager.is_in_pit():
		vsc_manager.update_driver("PLAYER", player_progress, delta, speed)
	if not player_finished:
		if pit_manager.is_in_pit():
			timing_manager.add_pit_time(delta)
		else:
			timing_manager.update(delta, angle)
		race_manager.update_driver("PLAYER", float(timing_manager.lap_number - 1) + player_progress, speed, String(tyre_manager.selected_compound), tyre_manager.get_average_wear(), pit_manager.is_in_pit())
	for ai in ai_cars:
		var ai_entry: Dictionary = race_manager.entries.get(ai.driver_id, {})
		if bool(ai_entry.get("finished", false)) or bool(ai_entry.get("retired", false)):
			continue
		ai.update_ai(delta, race_manager.state, player_progress, vsc_manager)
		race_manager.update_driver(ai.driver_id, ai.race_progress, ai.speed, String(ai.tyre_manager.selected_compound), ai.tyre_manager.get_average_wear())
	lap = timing_manager.lap_number
	lap_time = timing_manager.lap_time
	previous_track_angle = player_progress

	var target_camera := car.global_position + car.global_transform.basis * Vector3(0.0, 6.0, 10.0)
	camera.global_position = camera.global_position.lerp(target_camera, minf(delta * 4.5, 1.0))
	camera.look_at(car.global_position + car.global_transform.basis * Vector3(0.0, 0.45, -5.5), Vector3.UP)

	speed_label.text = "%03d km/h" % roundi(speed * 3.6)
	gear_label.text = "GEAR %d" % gear
	rpm_label.text = "RPM %05d" % roundi(engine_rpm)
	lap_label.text = "LAP %d" % lap
	timer_label.text = timing_manager.format_time(lap_time)
	if race_manager.state == "RED FLAG":
		status_label.text = "RED FLAG - SESSION PAUSED"
	elif race_manager.state == "FINISHED":
		status_label.text = "CHEQUERED FLAG - SESSION FINISHED"
	elif player_finished:
		status_label.text = "PLAYER FINISHED - WAITING FOR CLASSIFICATION"
	elif pit_message_time > 0.0:
		pit_message_time = maxf(0.0, pit_message_time - delta)
	elif pit_manager.phase == PitStopManager.APPROACH:
		status_label.text = "PIT REQUESTED - APPROACHING ENTRY"
	elif pit_manager.phase == PitStopManager.PIT_LANE:
		status_label.text = "PIT LANE - SPEED LIMIT 80 KM/H"
	elif pit_manager.phase == PitStopManager.SERVICE:
		status_label.text = "PIT BOX - TYRE SERVICE"
	elif pit_manager.phase == PitStopManager.EXIT:
		status_label.text = "PIT EXIT - SPEED LIMIT 80 KM/H"
	else:
		status_label.text = "OFF TRACK - LOW GRIP" if off_track else "TRACK - FULL GRIP"
	tyre_wear = tyre_manager.get_average_wear()
	tyre_temperature = tyre_manager.get_average_temperature()
	tyre_label.text = "TYRE %s  %d%%" % [TYRE_NAMES[tyre_compound], roundi(100.0 - tyre_wear)]
	tyre_temp_label.text = "AVG %dC | WATER %.1fmm" % [roundi(tyre_temperature), weather_manager.water_depth_mm]
	if tyre_manager.last_warning != "" and pit_message_time <= 0.0:
		status_label.text = tyre_manager.last_warning
	var wheel_lines: Array[String] = []
	for wheel_id in TyreManager.IDS:
		var wheel: Dictionary = tyre_manager.wheels[wheel_id]
		var vertical_load_kn: float = float(vehicle_state.wheel_loads_n.get(wheel_id, 0.0)) / 1000.0
		var suspension_mm: float = float(vehicle_state.suspension_compression_m.get(wheel_id, 0.0)) * 1000.0
		var slip_ratio: float = float(vehicle_state.wheel_slip_ratio.get(wheel_id, 0.0))
		wheel_lines.append("%s %dC %.1fpsi %d%% | Fz %.1fkN | SUS %.0fmm | SR %.2f" % [
			wheel_id,
			roundi(float(wheel["core_temp_c"])),
			float(wheel["pressure_psi"]),
			roundi(float(wheel["wear"])),
			vertical_load_kn,
			suspension_mm,
			slip_ratio
		])
	wheel_lines.append("LAT G %.2f | SLIP F/R %.1f/%.1f deg" % [
		vehicle_state.lateral_accel_mps2 / 9.81,
		rad_to_deg(vehicle_state.front_slip_angle_rad),
		rad_to_deg(vehicle_state.rear_slip_angle_rad)
	])
	wheel_lines.append("AERO %.1f kN | LOAD %.1f kN" % [
		float(last_dynamics_output.get("downforce_n", 0.0)) / 1000.0,
		float(last_dynamics_output.get("total_vertical_load_n", 0.0)) / 1000.0
	])
	telemetry_label.text = "\n".join(wheel_lines)

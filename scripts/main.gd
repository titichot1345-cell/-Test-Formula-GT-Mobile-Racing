extends Node3D

const TouchControlScript = preload("res://systems/input/touch_control.gd")

# Mobile-friendly formula racing simulator prototype.
# Units: metres, seconds, metres/second, radians.
const TRACK_RADIUS := 42.0
const TRACK_WIDTH := 13.0
const MAX_STEER_ANGLE := 0.42

var car: Node3D
var vehicle := FormulaGTVehicle.new()
var session_mode := "RACE"
var grid_order: Array = []
var qualifying_saved := false
var start_light_panel: HBoxContainer
var start_lights: Array[ColorRect]=[]
var road_material: StandardMaterial3D
var rain_particles: CPUParticles3D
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
var dashboard: RaceDashboard
var race_manager: RaceManager
var touch_control: TouchControl
var touch_steering := 0.0
var steering_assist := 0.5
var steering_sensitivity := 1.0
var drs_enabled := false
var ers_enabled := false
var pit_limiter_enabled := false
var manual_gear_enabled := false
var ers_energy_percent := 100.0
var touch_status_label: Label
var ai_cars: Array[AIOpponent] = []
var player_progress := 0.0
var last_pit_duration := 0.0
var live_throttle := 0.0
var live_brake := 0.0
var live_drs := false
var hud_elapsed := 0.0
var contact_cooldown := 0.0
# Fixed clock drives the sprung 6-DoF vehicle and race systems.
var physics_clock := FormulaGTPhysicsClock.new(240.0)
var tyre_compound := 2
var tyre_wear := 0.0
var tyre_temperature := 82.0
var pit_message_time := 0.0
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
var previous_track_angle := -PI / 2.0
var throttle_pressed := false
var brake_pressed := false
var throttle_input := 0.0
var brake_input := 0.0
var anti_spin_level := 0.25
var haptics_enabled := true
var previous_off_track := false
var left_pressed := false
var right_pressed := false
var off_track := false

func _ready() -> void:
	FormulaGTTrack.set_layout(int(get_tree().root.get_meta("gt_track",FormulaGTTrack.SPA if ResourceLoader.exists(FormulaGTSpaRoute.MODEL_PATH) else 0)))
	if FormulaGTTrack.is_spa() and not ResourceLoader.exists(FormulaGTSpaRoute.MODEL_PATH): FormulaGTTrack.set_layout(0)
	session_mode=String(get_tree().root.get_meta("gt_session","RACE"))
	grid_order=get_tree().root.get_meta("gt_grid",["PLAYER","AI_1","AI_2","AI_3"])
	if grid_order.size()!=4 or not grid_order.has("PLAYER") or not grid_order.has("AI_1") or not grid_order.has("AI_2") or not grid_order.has("AI_3"):
		grid_order=["PLAYER","AI_1","AI_2","AI_3"]
	tyre_manager = TyreManager.new()
	weather_manager = WeatherManager.new()
	pit_manager = PitStopManager.new()
	pit_manager.pit_lane_time_seconds = 0.0
	timing_manager = RaceTimingManager.new()
	race_control = RaceControlManager.new()
	race_manager = RaceManager.new()
	race_manager.configure(1 if session_mode=="QUALIFY" else 5)
	race_manager.race_state_changed.connect(_on_race_state_changed)
	race_manager.register_driver("PLAYER", "YOU", "FORMULA GT", grid_order.find("PLAYER")+1, true)
	race_manager.register_driver("AI_1", "A. NOVA", "BLUE ARROW", grid_order.find("AI_1")+1)
	race_manager.register_driver("AI_2", "M. VEGA", "RED COMET", grid_order.find("AI_2")+1)
	race_manager.register_driver("AI_3", "L. KAI", "SILVERLINE", grid_order.find("AI_3")+1)
	dashboard = RaceDashboard.new()
	dashboard.setup(self, timing_manager)
	add_child(dashboard)
	tyre_manager.set_compound("C3")
	_load_default_circuit_profile()
	_build_environment()
	_build_track()
	_build_car()
	_build_ai_grid()
	_build_camera()
	_build_rain()
	timing_manager.initialize_at_progress(FormulaGTTrack.progress_at(car.position))
	_build_hud()
	race_manager.begin_start_sequence()
	_load_circuit_names()

func _on_race_state_changed(value: String) -> void:
	match value:
		"RACE START": race_control.set_flag("GREEN", "START COUNTDOWN")
		"RACING": race_control.set_flag("GREEN")
		"SAFETY CAR": race_control.set_flag("SAFETY CAR")
		"VIRTUAL SAFETY CAR": race_control.set_flag("VIRTUAL SAFETY CAR")
		"RED FLAG": race_control.set_flag("RED")
		"FINISHED": race_control.set_flag("CHEQUERED")
	race_control.pit_closed = value in ["RED FLAG","FINISHED","RACE START"]
	if is_instance_valid(start_light_panel): start_light_panel.visible=value=="RACE START"
	if is_instance_valid(status_label) and value == "RED FLAG": status_label.text = "RED FLAG — RACE PAUSED"
	if value=="FINISHED" and session_mode=="QUALIFY" and not qualifying_saved:
		_save_qualifying_grid()

func _save_qualifying_grid() -> void:
	var qualifying: Array = race_manager.entries.keys()
	qualifying.sort_custom(func(a,b)->bool:
		var x:float=race_manager.entries[a].best_lap
		var y:float=race_manager.entries[b].best_lap
		if x<=0.0: x=INF
		if y<=0.0: y=INF
		if x==y: return int(race_manager.entries[a].grid)<int(race_manager.entries[b].grid)
		return x<y)
	get_tree().root.set_meta("gt_grid",qualifying)
	qualifying_saved=true

func _load_default_circuit_profile() -> void:
	var path := "res://data/circuits/circuit_tyre_profiles.json"
	if not FileAccess.file_exists(path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.has("circuits"):
		var profiles: Dictionary = parsed["circuits"]
		var profile_name := "Belgium - Spa-Francorchamps" if FormulaGTTrack.is_spa() else "Bahrain"
		if profiles.has(profile_name):
			tyre_manager.set_circuit_profile(profiles[profile_name])
			weather_manager.track_temperature_c = float(profiles[profile_name].get("track_temperature_c", 32.0))


func _load_circuit_names() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/circuits/circuit_tyre_profiles.json"))
	if parsed is Dictionary and parsed.has("circuits"):
		circuit_names = parsed["circuits"].keys()
		circuit_names.sort()
		circuit_index = maxi(0, circuit_names.find("Belgium - Spa-Francorchamps" if FormulaGTTrack.is_spa() else "Bahrain"))

func _cycle_circuit() -> void:
	if circuit_names.is_empty():
		return
	circuit_index = (circuit_index + 1) % circuit_names.size()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/circuits/circuit_tyre_profiles.json"))
	if not parsed is Dictionary or not parsed.has("circuits") or not parsed["circuits"].has(circuit_names[circuit_index]): return
	var profile: Dictionary = parsed["circuits"][circuit_names[circuit_index]]
	tyre_manager.set_circuit_profile(profile)
	for ai in ai_cars: ai.tyre_manager.set_circuit_profile(profile)
	weather_manager.track_temperature_c = float(profile.get("track_temperature_c", 32.0))
	status_label.text = "CIRCUIT: " + String(circuit_names[circuit_index])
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

	if FormulaGTTrack.is_spa(): return
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(190.0, 190.0)
	ground.mesh = plane
	ground.position.y = -0.22
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.10, 0.29, 0.13)
	grass.roughness = 1.0
	ground.material_override = grass
	add_child(ground)

func _make_ring_mesh(inner_radius: float, outer_radius: float, segments: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var base := vertices.size()
		var p0:=(a0+PI/2.0)/TAU
		var p1:=(a1+PI/2.0)/TAU
		vertices.append(FormulaGTTrack.line_point(p0,inner_radius-TRACK_RADIUS))
		vertices.append(FormulaGTTrack.line_point(p0,outer_radius-TRACK_RADIUS))
		vertices.append(FormulaGTTrack.line_point(p1,inner_radius-TRACK_RADIUS))
		vertices.append(FormulaGTTrack.line_point(p1,outer_radius-TRACK_RADIUS))
		for j in range(4):
			normals.append(Vector3.UP)
		indices.append_array(PackedInt32Array([base, base + 2, base + 1, base + 1, base + 2, base + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_track() -> void:
	if FormulaGTTrack.is_spa():
		var model := load(FormulaGTSpaRoute.MODEL_PATH) as PackedScene
		if model != null:
			var instance := model.instantiate()
			instance.name="Spa2022"
			add_child(instance)
		return
	var road := MeshInstance3D.new()
	road.mesh = _make_ring_mesh(TRACK_RADIUS - TRACK_WIDTH * 0.5, TRACK_RADIUS + TRACK_WIDTH * 0.5, 192)
	road.position.y = 0.015
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.105, 0.11, 0.125)
	asphalt.roughness = 0.92
	road.material_override = asphalt
	road_material = asphalt
	add_child(road)

	var inner_grass := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = TRACK_RADIUS - TRACK_WIDTH * 0.5 - 0.12
	disc.bottom_radius = disc.top_radius
	disc.height = 0.18
	inner_grass.mesh = disc
	inner_grass.position.y = -0.13
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.13, 0.36, 0.16)
	inner_grass.material_override = green
	add_child(inner_grass)

	_add_track_edge(TRACK_RADIUS - TRACK_WIDTH * 0.5 - 0.25, Color(0.92, 0.92, 0.92))
	_add_track_edge(TRACK_RADIUS + TRACK_WIDTH * 0.5 + 0.25, Color(0.92, 0.92, 0.92))
	_add_curbs(TRACK_RADIUS - TRACK_WIDTH * 0.5 + 0.65)
	_add_curbs(TRACK_RADIUS + TRACK_WIDTH * 0.5 - 0.65)
	_add_start_line()
	_build_pit_lane()

func _build_pit_lane() -> void:
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for i in range(97):
		var p:=0.88+0.24*float(i)/96.0
		var radius:=FormulaGTTrack.pit_radius_at(p)
		if radius<0: radius=TRACK_RADIUS+2.0
		vertices.append(FormulaGTTrack.point_at(p,radius-FormulaGTTrack.PIT_HALF_WIDTH,0.025))
		vertices.append(FormulaGTTrack.point_at(p,radius+FormulaGTTrack.PIT_HALF_WIDTH,0.025))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		if i>0:
			var j:=i*2-2
			indices.append_array(PackedInt32Array([j,j+2,j+1,j+1,j+2,j+3]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var lane:=MeshInstance3D.new()
	lane.mesh=mesh
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color(0.20,0.22,0.25)
	lane.material_override=material
	add_child(lane)
	_add_box(self,Vector3(4.5,0.02,2.6),Color(0.95,0.65,0.12),Vector3(0,0.055,-FormulaGTTrack.PIT_RADIUS))

func _add_track_edge(radius: float, color: Color) -> void:
	var edge := MeshInstance3D.new()
	edge.mesh = _make_ring_mesh(radius - 0.12, radius + 0.12, 192)
	edge.position.y = 0.035
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	edge.material_override = mat
	add_child(edge)

func _add_curbs(radius: float) -> void:
	for parity in range(2):
		var box := BoxMesh.new()
		box.size = Vector3(2.4, 0.16, 0.85)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.86, 0.055, 0.045) if parity == 0 else Color(0.93, 0.93, 0.91)
		box.material = mat
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = box
		instances.instance_count = 48
		for i in range(48):
			var angle := TAU * float(i * 2 + parity) / 96.0
			var p:=(angle+PI/2.0)/TAU
			var tangent:=FormulaGTTrack.tangent_at(p,radius-TRACK_RADIUS)
			instances.set_instance_transform(i,Transform3D(Basis(Vector3.UP,atan2(-tangent.z,tangent.x)),FormulaGTTrack.line_point(p,radius-TRACK_RADIUS,0.12)))
		var curb := MultiMeshInstance3D.new()
		curb.multimesh = instances
		add_child(curb)

func _add_start_line() -> void:
	for i in range(12):
		var tile := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.05, 0.035, 0.65)
		tile.mesh = box
		tile.position = Vector3(0.0, 0.055, -TRACK_RADIUS - 5.8 + float(i) * 1.05)
		tile.rotation.y = PI / 2.0
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.95, 0.95) if i % 2 == 0 else Color(0.06, 0.06, 0.06)
		tile.material_override = mat
		add_child(tile)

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
	var start_progress:=0.0 if session_mode=="QUALIFY" else -float(grid_order.find("PLAYER"))*5.5/FormulaGTTrack.lap_length()
	car.position=FormulaGTTrack.line_point(start_progress,0.0,0.48)
	var tangent:=FormulaGTTrack.tangent_at(start_progress)
	car.rotation.y=atan2(-tangent.x,-tangent.z)
	add_child(car)
	vehicle.reset_at(car.position,car.rotation.y)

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
		var start_progress:=0.0 if session_mode=="QUALIFY" else -float(grid_order.find(String(d[0])))*5.5/FormulaGTTrack.lap_length()
		ai.setup(String(d[0]),String(d[1]),String(d[2]),String(d[3]),start_progress,TyreManager.new(),weather_manager,0.0 if session_mode=="QUALIFY" else float(i-1)*3.5)
		add_child(ai)
		ai.tyre_manager.set_circuit_profile(tyre_manager.circuit_profile)
		ai_cars.append(ai)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72.0
	camera.position = car.global_position + car.global_transform.basis * Vector3(0.0, 6.0, 10.0)
	add_child(camera)
	camera.look_at(car.global_position + car.global_transform.basis * Vector3(0.0, 0.4, -5.0), Vector3.UP)

func _build_rain() -> void:
	rain_particles=CPUParticles3D.new()
	rain_particles.amount=180
	rain_particles.lifetime=0.6
	rain_particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents=Vector3(12,1,12)
	rain_particles.direction=Vector3(0,-1,0)
	rain_particles.spread=3.0
	rain_particles.gravity=Vector3(0,-12,0)
	rain_particles.initial_velocity_min=14.0
	rain_particles.initial_velocity_max=18.0
	var drop:=BoxMesh.new()
	drop.size=Vector3(0.025,0.5,0.025)
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color(0.65,0.78,0.9)
	drop.material=material
	rain_particles.mesh=drop
	rain_particles.emitting=false
	add_child(rain_particles)

func _make_label(parent: Control, text_value: String, pos: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

	touch_status_label = _make_label(hud, "DRS OFF | ERS 100% | PIT LIMITER OFF | AUTO GEAR", Vector2(24.0, 316.0), 14)
	touch_control = TouchControlScript.new()
	touch_control.name = "TouchControl"
	touch_control.control_changed.connect(_on_touch_control_changed)
	hud.add_child(touch_control)
	_add_top_button(hud, "TYRE", Vector2(-112.0, 18.0), Vector2(96.0, 42.0), "tyre")
	_add_top_button(hud, "PIT STOP", Vector2(-218.0, 18.0), Vector2(96.0, 42.0), "pit")
	_add_top_button(hud, "WEATHER", Vector2(-324.0, 18.0), Vector2(96.0, 42.0), "weather")
	_add_top_button(hud, "TYRE PROFILE", Vector2(-430.0, 18.0), Vector2(96.0, 42.0), "circuit")
	_add_top_button(hud, "RESTART", Vector2(-536.0,18.0),Vector2(96.0,42.0),"restart")
	_add_top_button(hud,"TRACK",Vector2(-642.0,18.0),Vector2(96.0,42.0),"track")
	_add_top_button(hud,"RACE" if session_mode=="QUALIFY" else "QUALIFY",Vector2(-748.0,18.0),Vector2(96.0,42.0),"session")
	_add_top_button(hud,"RECOVER",Vector2(-854.0,18.0),Vector2(96.0,42.0),"recover")
	start_light_panel=HBoxContainer.new()
	start_light_panel.anchor_left=0.5
	start_light_panel.anchor_right=0.5
	start_light_panel.position=Vector2(-135,92)
	start_light_panel.add_theme_constant_override("separation",8)
	start_light_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(start_light_panel)
	for i in range(5):
		var light:=ColorRect.new()
		light.custom_minimum_size=Vector2(48,28)
		light.color=Color(0.17,0.05,0.05)
		light.mouse_filter=Control.MOUSE_FILTER_IGNORE
		start_light_panel.add_child(light)
		start_lights.append(light)

func _add_top_button(parent: Control, caption: String, offset: Vector2, button_size: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.position = offset
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(_set_control.bind(action, true))
	parent.add_child(button)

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

func _on_touch_control_changed(state: Dictionary) -> void:
	if state.has("action"):
		var action := String(state["action"])
		if action == "gear_up":
			manual_gear_enabled = true
			gear = mini(8, gear + 1)
		elif action == "gear_down":
			manual_gear_enabled = true
			gear = maxi(1, gear - 1)
			return
	touch_steering = float(state.get("steering", touch_steering))
	throttle_input = clampf(float(state.get("throttle", throttle_input)), 0.0, 1.0)
	brake_input = clampf(float(state.get("brake", brake_input)), 0.0, 1.0)
	throttle_pressed = throttle_input > 0.01
	brake_pressed = brake_input > 0.01
	drs_enabled = bool(state.get("drs", drs_enabled))
	ers_enabled = bool(state.get("ers", ers_enabled))
	pit_limiter_enabled = bool(state.get("pit_limiter", pit_limiter_enabled))
	manual_gear_enabled = bool(state.get("manual_gear", manual_gear_enabled))
	steering_assist = float(state.get("assist", steering_assist))
	steering_sensitivity = float(state.get("sensitivity", steering_sensitivity))
	anti_spin_level = float(state.get("anti_spin", anti_spin_level))
	haptics_enabled = bool(state.get("haptics", haptics_enabled))

func _set_control(action: String, pressed: bool) -> void:
	match action:
		"recover":
			if pressed: _recover_vehicle()
		"session":
			if pressed:
				if session_mode=="QUALIFY" and not qualifying_saved:
					status_label.text="FINISH QUALIFYING FIRST"
					pit_message_time=2.5
					return
				get_tree().root.set_meta("gt_session","RACE" if session_mode=="QUALIFY" else "QUALIFY")
				get_tree().call_deferred("reload_current_scene")
		"track":
			if pressed:
				get_tree().root.set_meta("gt_track",posmod(FormulaGTTrack.layout_index+1,(FormulaGTTrack.LAYOUT_NAMES.size() if ResourceLoader.exists(FormulaGTSpaRoute.MODEL_PATH) else FormulaGTTrack.SPA)))
				if get_tree().root.has_meta("gt_grid"): get_tree().root.remove_meta("gt_grid")
				get_tree().call_deferred("reload_current_scene")
		"restart":
			if pressed: get_tree().call_deferred("reload_current_scene")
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

func _recover_vehicle() -> void:
	if race_manager.state!="RACING" or race_manager.entries["PLAYER"].finished or race_manager.entries["PLAYER"].retired or pit_manager.is_servicing(): return
	var overturned:bool=(vehicle.state.orientation_world_from_body*Vector3.UP).y<0.5
	if speed>2.0 and not overturned:
		status_label.text="STOP BEFORE RECOVERY"
		pit_message_time=2.5
		return
	var p:=FormulaGTTrack.progress_at(car.position)
	var tangent:=FormulaGTTrack.tangent_at(p)
	var old_engine:=vehicle.engine_temp_c
	var old_brakes:=vehicle.brake_temps.duplicate()
	vehicle.reset_at(FormulaGTTrack.line_point(p,0,0.494),atan2(-tangent.x,-tangent.z))
	vehicle.engine_temp_c=old_engine
	vehicle.brake_temps=old_brakes
	_present_vehicle()
	timing_manager.lap_valid=false
	race_control.time_penalty_seconds+=5.0
	race_control.add_penalty("RECOVERY +5s")
	race_manager.set_time_penalty("PLAYER",race_control.time_penalty_seconds)
	status_label.text="RECOVERED — LAP INVALID +5s"
	pit_message_time=2.5

func _cycle_tyre() -> void:
	tyre_compound = (tyre_compound + 1) % TYRE_NAMES.size()
	pit_message_time = 2.5
	status_label.text = "NEXT PIT TYRE " + TYRE_NAMES[tyre_compound]

func _do_pit_stop() -> void:
	if session_mode=="QUALIFY" or race_manager.state != "RACING" or race_manager.entries["PLAYER"].finished or pit_manager.is_servicing(): return
	if race_control.pit_closed:
		status_label.text = "PIT CLOSED"
	elif not FormulaGTTrack.is_pit_bay(car.global_position):
		status_label.text = "STOP IN MARKED OUTER PIT BAY"
	elif speed > 1.5:
		status_label.text = "SLOW DOWN TO PIT"
	elif pit_manager.begin_service(tyre_manager, TYRE_NAMES[tyre_compound]):
		speed = 0.0
		vehicle.stop_horizontal()
		status_label.text = "PIT SERVICE STARTED"
	else:
		status_label.text = "TYRE UNAVAILABLE"
	pit_message_time = 2.5

# Impulse contact against opponent capsules; AI remains kinematically guided.
func _resolve_opponent_contact() -> void:
	for ai in ai_cars:
		if ai.pit_manager.is_servicing() or race_manager.entries[ai.driver_id].finished: continue
		var impulse:=vehicle.collide_with(ai.global_position,-ai.global_transform.basis.z,ai.speed)
		if impulse<=0.0: continue
		ai.speed=maxf(0.0,ai.speed-impulse/1600.0)
		race_control.report_contact(impulse,race_manager)
		if contact_cooldown<=0.0:
			TyreDamage.apply_event(tyre_manager.wheels["FL"],"FLAT_SPOT",clampf(impulse/10000.0,0.0,1.0))
			contact_cooldown=0.5

func _present_vehicle() -> void:
	car.global_transform=Transform3D(Basis(vehicle.state.orientation_world_from_body),vehicle.state.position_world_m)
	speed=vehicle.horizontal_speed()

func _update_gear() -> void:
	if not manual_gear_enabled:
		var target_gear := clampi(int(speed / 11.0) + 1, 1, 8)
		if target_gear > gear and engine_rpm > 7600.0:
			gear = target_gear
		elif target_gear < gear and engine_rpm < 3200.0:
			gear = target_gear
	var ratio: float = [3.2, 2.55, 2.08, 1.72, 1.45, 1.24, 1.08, 0.96][gear - 1]
	engine_rpm = clampf(1100.0 + speed * ratio * 185.0, 1100.0, 11500.0)

func _format_time(value: float) -> String:
	var minutes := int(value / 60.0)
	var seconds := fmod(value, 60.0)
	return "%02d:%06.3f" % [minutes, seconds]

func _physics_process(delta: float) -> void:
	if race_manager.state=="RACE START":
		race_manager.advance_time(delta)
		var lit:=clampi(ceili((3.0-race_manager.start_countdown)/0.6),0,5)
		for i in range(start_lights.size()): start_lights[i].color=Color(0.95,0.05,0.04) if i<lit else Color(0.17,0.05,0.05)
		status_label.text = "START IN %d" % ceili(race_manager.start_countdown) if race_manager.state=="RACE START" else "GO!"
		return
	if race_manager.state not in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"]: return
	physics_clock.advance(delta, _step_race)
	var target_camera := car.global_position + car.global_transform.basis * Vector3(0.0, 6.0, 10.0)
	camera.global_position = camera.global_position.lerp(target_camera, minf(delta * 4.5, 1.0))
	camera.look_at(car.global_position + car.global_transform.basis * Vector3(0.0, 0.45, -5.5), Vector3.UP)

func _step_race(delta: float) -> void:
	if race_manager.state not in ["RACING", "SAFETY CAR", "VIRTUAL SAFETY CAR"]: return
	var player_finished: bool = race_manager.entries["PLAYER"].finished or race_manager.entries["PLAYER"].retired
	weather_manager.update_weather(delta)
	race_control.advance(delta,race_manager)
	session_time += delta

	var gas_input: float = maxf(throttle_input, 1.0 if (Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)) else 0.0)
	var brake_input_value: float = maxf(brake_input, 1.0 if (Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) else 0.0)
	gas_input = clampf(gas_input, 0.0, 1.0)
	if player_finished or pit_manager.is_servicing() or touch_control.settings_visible or touch_control.layout_edit_mode or touch_control.overlay_blocked or not touch_control._focused:
		gas_input = 0.0
		brake_input_value = 1.0
	brake_input_value = clampf(brake_input_value, 0.0, 1.0)
	var gas := gas_input > 0.01
	var brake := brake_input_value > 0.01
	var left := left_pressed or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var right := right_pressed or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)

	off_track = not FormulaGTTrack.is_road(car.global_position)
	if off_track and not previous_off_track and not player_finished:
		race_control.add_track_limits_warning()
		race_manager.set_time_penalty("PLAYER",race_control.time_penalty_seconds)
		if haptics_enabled: Input.vibrate_handheld(70, 0.35)
	previous_off_track = off_track
	

	gas_input *= 1.0 - brake_input_value
	gas = gas_input > 0.01
	var ers_active := ers_enabled and gas and ers_energy_percent > 0.0
	var ers_fraction := clampf(ers_energy_percent / maxf(8.0 * delta, 0.000001), 0.0, 1.0) if ers_active else 0.0
	if ers_active and gas:
		ers_energy_percent = maxf(0.0, ers_energy_percent - 8.0 * delta)
	elif brake and speed > 1.0:
		ers_energy_percent = minf(100.0, ers_energy_percent + 3.5 * delta)
	var steer_input := touch_steering
	if left:
		steer_input -= 1.0
	if right:
		steer_input += 1.0
	steer_input = clampf(steer_input * steering_sensitivity, -1.0, 1.0)
	var speed_factor := clampf(speed / 12.0, 0.0, 1.0)
	var spin_cut := clampf(absf(steer_input) * gas_input * anti_spin_level * speed_factor, 0.0, 0.65)
	var drs_active := drs_enabled and absf(steer_input) < 0.12 and not left and not right and speed > 18.0 and not off_track and not brake and race_manager.state == "RACING"
	live_throttle = gas_input
	live_brake = brake_input_value
	live_drs = drs_active
	var steer_target := steer_input * MAX_STEER_ANGLE * lerpf(1.0, 0.70, steering_assist * speed_factor)
	steering = move_toward(steering, steer_target, (1.8 + steering_assist * 1.6) * delta)
	tyre_manager.update(delta,speed,steering,gas_input,brake_input_value,off_track,weather_manager,vehicle.wheel_loads,vehicle.wheel_slip)
	var wheel_grips: Dictionary={}
	for wheel_id in TyreManager.IDS:
		wheel_grips[wheel_id]=tyre_manager.wheels[wheel_id].grip
	var speed_cap:=22.22 if pit_limiter_enabled or FormulaGTTrack.is_pit_speed_zone(car.global_position) else 94.0
	if race_manager.state!="RACING": speed_cap=minf(speed_cap,22.22)
	if player_finished or pit_manager.is_servicing():
		vehicle.stop_horizontal()
		gas_input=0.0
		brake_input_value=1.0
	var stepped:=vehicle.step(delta,gas_input*(1.0-spin_cut),brake_input_value,steering,wheel_grips,drs_active,ers_fraction,speed_cap,gear)
	if not stepped:
		race_manager.retire_driver("PLAYER")
		player_finished=true
		vehicle.reset_at(car.global_position,car.rotation.y)
		status_label.text="PLAYER RETIRED — VEHICLE SIMULATION STOPPED"
	if player_finished or pit_manager.is_servicing(): vehicle.stop_horizontal()
	contact_cooldown=maxf(0.0,contact_cooldown-delta)
	if session_mode=="RACE" and not player_finished and not pit_manager.is_servicing(): _resolve_opponent_contact()
	_present_vehicle()

	_update_gear()
	player_progress = FormulaGTTrack.progress_at(car.global_position)
	var angle := player_progress*TAU-PI/2.0
	if not player_finished:
		var on_track := FormulaGTTrack.is_road(car.global_position)
		timing_manager.update(delta, angle, on_track)
		if pit_manager.advance(delta, tyre_manager):
			last_pit_duration = pit_manager.last_total_loss_seconds
			status_label.text = "PIT SERVICE COMPLETE %.1fs" % last_pit_duration
			pit_message_time = 3.0
	race_manager.advance_time(delta)
	race_manager.update_driver("PLAYER", timing_manager.get_race_progress(), speed, String(tyre_manager.selected_compound), float(tyre_manager.wheels["FL"].age_seconds), pit_manager.is_servicing() or FormulaGTTrack.is_pit_speed_zone(car.global_position))
	race_manager.entries["PLAYER"].last_lap = timing_manager.last_lap
	race_manager.entries["PLAYER"].best_lap = timing_manager.best_lap
	var traffic: Array = []
	if not player_finished and not pit_manager.is_servicing():
		traffic.append({"id":"PLAYER", "progress":player_progress, "lane":FormulaGTTrack.lane_at(car.global_position), "speed":speed})
	for ai in ai_cars:
		if not race_manager.entries[ai.driver_id].finished and not race_manager.entries[ai.driver_id].retired and not ai.pit_manager.is_servicing():
			traffic.append({"id":ai.driver_id,"progress":ai.progress,"lane":ai.lane_offset,"speed":ai.speed})
	for ai in ai_cars:
		if race_manager.entries[ai.driver_id].finished or race_manager.entries[ai.driver_id].retired:
			ai.speed = 0.0
			continue
		ai.update_ai(delta, race_manager.state, player_progress, race_manager.total_laps, traffic if session_mode=="RACE" else [],session_mode=="QUALIFY")
		race_manager.update_driver(ai.driver_id, ai.progress, ai.speed, String(ai.tyre_manager.selected_compound), float(ai.tyre_manager.wheels["FL"].age_seconds), ai.pit_phase!="TRACK")
		race_manager.entries[ai.driver_id].last_lap=ai.timing.last_lap
		race_manager.entries[ai.driver_id].best_lap=ai.timing.best_lap
	lap = mini(timing_manager.lap_number, race_manager.total_laps)
	lap_time = timing_manager.lap_time
	previous_track_angle = angle


	hud_elapsed += delta
	if player_finished: status_label.text = "PLAYER FINISHED"
	if hud_elapsed < 0.1 and race_manager.state != "FINISHED": return
	var hud_delta := hud_elapsed
	hud_elapsed = 0.0
	speed_label.text = "%03d km/h" % roundi(speed * 3.6)
	gear_label.text = "GEAR %d" % gear
	rpm_label.text = "RPM %05d" % roundi(engine_rpm)
	lap_label.text = "%s | %s | LAP %d" % [FormulaGTTrack.LAYOUT_NAMES[FormulaGTTrack.layout_index],session_mode,lap]
	timer_label.text = timing_manager.format_time(lap_time)
	if pit_message_time > 0.0:
		pit_message_time = maxf(0.0, pit_message_time - hud_delta)
	else:
		status_label.text = "OFF TRACK - LOW GRIP" if off_track else "TRACK - FULL GRIP"
	tyre_wear = tyre_manager.get_average_wear()
	tyre_temperature = tyre_manager.get_average_temperature()
	tyre_label.text = "TYRE %s  %d%%" % [tyre_manager.selected_compound, roundi(100.0 - tyre_wear)]
	tyre_temp_label.text = "AVG %dC | WATER %.1fmm" % [roundi(tyre_temperature), weather_manager.water_depth_mm]
	if is_instance_valid(rain_particles):
		rain_particles.position=car.position+Vector3(0,8,0)
		rain_particles.emitting=weather_manager.rainfall_intensity>0.05
	if is_instance_valid(road_material):
		road_material.albedo_color=Color(0.105,0.11,0.125).lerp(Color(0.045,0.05,0.065),weather_manager.get_wetness())
	if pit_manager.is_servicing():
		status_label.text = "PIT SERVICE %.1fs" % pit_manager.remaining_seconds
	elif player_finished or race_manager.state == "FINISHED":
		status_label.text = "QUALIFY COMPLETE - TAP RACE" if qualifying_saved else "FINISHED"
	elif tyre_manager.last_warning != "" and pit_message_time <= 0.0:
		status_label.text = tyre_manager.last_warning
	var wheel_lines: Array[String] = []
	for wheel_id in TyreManager.IDS:
		var wheel: Dictionary = tyre_manager.wheels[wheel_id]
		wheel_lines.append("%s %dC %2.1fpsi %d%%" % [wheel_id, roundi(float(wheel["core_temp_c"])), float(wheel["pressure_psi"]), roundi(float(wheel["wear"]))])
		wheel_lines[wheel_lines.size()-1]+="  %.0fN" % float(vehicle.wheel_loads.get(wheel_id,0.0))
	telemetry_label.text = "\n".join(wheel_lines)
	touch_status_label.text = "MODE %s | GAS %d%% | BRAKE %d%% | TC %d%% | DRS %s | ERS %.0f%%" % [touch_control.steering_mode.to_upper(), roundi(gas_input * 100.0), roundi(brake_input_value * 100.0), roundi(anti_spin_level * 100.0), ("ON" if drs_active else "OFF"), ers_energy_percent]

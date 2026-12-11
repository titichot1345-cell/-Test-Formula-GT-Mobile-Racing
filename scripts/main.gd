extends Node3D

# First playable prototype: a simple 3D circuit and touch controls.
const TRACK_RADIUS: float = 22.0
const ACCELERATION: float = 17.0
const MAX_SPEED: float = 38.0
const BRAKE_POWER: float = 27.0
const COAST_POWER: float = 4.0
const STEERING_RATE: float = 1.8

var speed: float = 0.0
var steer_input: float = 0.0
var throttle_pressed: bool = false
var brake_pressed: bool = false
var left_pressed: bool = false
var right_pressed: bool = false

var car: Node3D
var camera: Camera3D
var speed_label: Label

func _ready() -> void:
	_build_world()
	_build_track()
	_build_car()
	_build_camera()
	_build_hud()

func _build_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.48, 0.70, 0.84)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.86)
	env.ambient_light_energy = 0.8
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_energy = 1.15
	add_child(sun)

	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(150.0, 150.0)
	ground.mesh = ground_mesh
	ground.position.y = -0.16
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.12, 0.34, 0.17)
	ground.material_override = grass
	add_child(ground)

func _build_track() -> void:
	# TorusMesh is horizontal by default in Godot 4.
	var road := MeshInstance3D.new()
	var road_mesh := TorusMesh.new()
	road_mesh.inner_radius = TRACK_RADIUS - 4.0
	road_mesh.outer_radius = TRACK_RADIUS + 4.0
	road_mesh.rings = 96
	road_mesh.ring_segments = 12
	road.mesh = road_mesh
	road.position.y = 0.015
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.12, 0.13, 0.15)
	asphalt.roughness = 1.0
	road.material_override = asphalt
	add_child(road)

	var infield := MeshInstance3D.new()
	var infield_mesh := CylinderMesh.new()
	infield_mesh.top_radius = TRACK_RADIUS - 4.08
	infield_mesh.bottom_radius = TRACK_RADIUS - 4.08
	infield_mesh.height = 0.12
	infield.mesh = infield_mesh
	infield.position.y = -0.09
	var infield_material := StandardMaterial3D.new()
	infield_material.albedo_color = Color(0.15, 0.40, 0.19)
	infield.material_override = infield_material
	add_child(infield)

	# Simple red-and-white trackside markers.
	for i in range(32):
		var angle := TAU * float(i) / 32.0
		var marker := MeshInstance3D.new()
		var marker_mesh := BoxMesh.new()
		marker_mesh.size = Vector3(0.65, 0.35, 0.65)
		marker.mesh = marker_mesh
		marker.position = Vector3(cos(angle) * (TRACK_RADIUS + 4.8), 0.18, sin(angle) * (TRACK_RADIUS + 4.8))
		var marker_material := StandardMaterial3D.new()
		if i % 2 == 0:
			marker_material.albedo_color = Color(0.88, 0.08, 0.08)
		else:
			marker_material.albedo_color = Color(0.92, 0.92, 0.92)
		marker.material_override = marker_material
		add_child(marker)

func _add_box(parent: Node3D, box_size: Vector3, color: Color, local_position: Vector3) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	part.mesh = mesh
	part.position = local_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	part.material_override = material
	parent.add_child(part)

func _build_car() -> void:
	car = Node3D.new()
	car.position = Vector3(0.0, 0.52, -TRACK_RADIUS)
	car.rotation.y = -PI / 2.0
	add_child(car)

	# Stylized original formula-style car; no real team branding.
	_add_box(car, Vector3(1.75, 0.34, 3.55), Color(0.82, 0.035, 0.055), Vector3(0.0, 0.0, 0.0))
	_add_box(car, Vector3(0.95, 0.48, 1.1), Color(0.10, 0.12, 0.15), Vector3(0.0, 0.34, -0.10))
	_add_box(car, Vector3(2.15, 0.12, 0.42), Color(0.07, 0.07, 0.08), Vector3(0.0, 0.02, -1.55))
	_add_box(car, Vector3(1.95, 0.12, 0.38), Color(0.07, 0.07, 0.08), Vector3(0.0, 0.02, 1.50))
	_add_box(car, Vector3(0.12, 0.12, 1.0), Color(0.95, 0.72, 0.08), Vector3(0.0, 0.18, -1.85))

	for x in [-0.94, 0.94]:
		for z in [-1.12, 1.12]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.34
			wheel_mesh.bottom_radius = 0.34
			wheel_mesh.height = 0.24
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90.0
			wheel.position = Vector3(x, -0.07, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.018, 0.018, 0.02)
			wheel.material_override = rubber
			car.add_child(wheel)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.position = car.global_position + Vector3(0.0, 6.5, 10.5)
	camera.look_at(car.global_position + Vector3(0.0, 0.5, -4.0), Vector3.UP)
	add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	speed_label = Label.new()
	speed_label.position = Vector2(22.0, 18.0)
	speed_label.text = "0 km/h"
	speed_label.add_theme_font_size_override("font_size", 32)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(speed_label)

	_add_touch_button(layer, "LEFT", Vector2(24.0, -104.0), Vector2(112.0, 76.0), "left")
	_add_touch_button(layer, "RIGHT", Vector2(148.0, -104.0), Vector2(112.0, 76.0), "right")
	_add_touch_button(layer, "BRAKE", Vector2(-264.0, -104.0), Vector2(112.0, 76.0), "brake")
	_add_touch_button(layer, "GAS", Vector2(-140.0, -104.0), Vector2(116.0, 76.0), "gas")

func _add_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, button_size: Vector2, action: String) -> void:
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
	layer.add_child(button)

func _set_control(action: String, is_pressed: bool) -> void:
	match action:
		"left":
			left_pressed = is_pressed
		"right":
			right_pressed = is_pressed
		"brake":
			brake_pressed = is_pressed
		"gas":
			throttle_pressed = is_pressed

func _process(delta: float) -> void:
	var gas := throttle_pressed or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var brake := brake_pressed or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	var left := left_pressed or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var right := right_pressed or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)

	if gas:
		speed = minf(speed + ACCELERATION * delta, MAX_SPEED)
	else:
		speed = move_toward(speed, 0.0, COAST_POWER * delta)

	if brake:
		speed = move_toward(speed, 0.0, BRAKE_POWER * delta)

	steer_input = float(right) - float(left)
	var speed_ratio := clampf(speed / MAX_SPEED, 0.0, 1.0)
	car.rotate_y(-steer_input * STEERING_RATE * maxf(speed_ratio, 0.12) * delta)
	car.translate(Vector3(0.0, 0.0, -speed * delta))

	var camera_offset := car.global_transform.basis * Vector3(0.0, 6.5, 10.5)
	var target_camera_position := car.global_position + camera_offset
	camera.global_position = camera.global_position.lerp(target_camera_position, minf(5.0 * delta, 1.0))
	var look_target := car.global_position + car.global_transform.basis * Vector3(0.0, 0.5, -4.5)
	camera.look_at(look_target, Vector3.UP)

	speed_label.text = str(roundi(speed * 3.6)) + " km/h"

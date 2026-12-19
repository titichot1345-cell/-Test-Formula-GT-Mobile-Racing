extends RefCounted
## Original procedural open-wheel visual. Forward is -Z; dimensions are metres.
## Front steering pivots: FormulaVisual/FrontLeft and FormulaVisual/FrontRight.

static func build(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "FormulaVisual"
	parent.add_child(root)
	var red := _material(Color(0.72, 0.025, 0.045), 0.35)
	var highlight := _material(Color(0.96, 0.12, 0.11), 0.32)
	var dark := _material(Color(0.055, 0.065, 0.085), 0.6)
	var rubber := _material(Color(0.035, 0.038, 0.045), 0.94)
	var metal := _material(Color(0.26, 0.29, 0.32), 0.42)
	var visor := _material(Color(0.09, 0.23, 0.28), 0.25)

	# Tapered monocoque and nose; the reference point matches the old car origin.
	_wedge(root, Vector3(0, 0, -0.12), 0.72, 0.48, 2.8, 0.26, red)
	_wedge(root, Vector3(0, -0.07, -1.72), 0.48, 0.16, 1.38, 0.18, highlight)
	_box(root, Vector3(0, -0.20, 0), Vector3(1.55, 0.08, 3.25), dark)
	for side in [-1.0, 1.0]:
		_wedge(root, Vector3(side * 0.54, -0.01, 0.20), 0.49, 0.30, 1.45, 0.27, red)
		_box(root, Vector3(side * 0.56, 0.13, -0.40), Vector3(0.31, 0.035, 0.34), dark)
		# Suspension remains static while the wheel pivot may steer.
		for z in [-1.43, 1.29]:
			_bar(root, Vector3(side * 0.28, -0.05, z + 0.22), Vector3(side * 0.91, -0.03, z), 0.045, dark)
			_bar(root, Vector3(side * 0.27, -0.08, z - 0.25), Vector3(side * 0.91, -0.03, z), 0.045, dark)
	# Driver and protective halo.
	_box(root, Vector3(0, 0.19, 0.02), Vector3(0.48, 0.15, 0.68), dark)
	_box(root, Vector3(0, 0.30, 0.01), Vector3(0.25, 0.19, 0.27), visor)
	_bar(root, Vector3(0, 0.23, -0.48), Vector3(0, 0.40, -0.32), 0.06, dark)
	for side in [-1.0, 1.0]:
		_bar(root, Vector3(0, 0.40, -0.32), Vector3(side * 0.28, 0.40, -0.05), 0.06, dark)
		_bar(root, Vector3(side * 0.28, 0.40, -0.05), Vector3(side * 0.28, 0.32, 0.37), 0.06, dark)
	# Layered wings and endplates.
	_box(root, Vector3(0, -0.13, -2.22), Vector3(1.85, 0.07, 0.38), dark)
	_box(root, Vector3(0, -0.03, -2.09), Vector3(1.72, 0.045, 0.20), highlight)
	_box(root, Vector3(0, 0.36, 1.88), Vector3(1.72, 0.08, 0.35), dark)
	_box(root, Vector3(0, 0.23, 1.93), Vector3(1.60, 0.06, 0.24), highlight)
	for side in [-1.0, 1.0]:
		_box(root, Vector3(side * 0.88, 0.02, -2.14), Vector3(0.06, 0.24, 0.46), dark)
		_box(root, Vector3(side * 0.84, 0.28, 1.88), Vector3(0.06, 0.34, 0.44), dark)
		_box(root, Vector3(side * 0.27, 0.08, 1.83), Vector3(0.05, 0.48, 0.08), metal)
	_wheel(root, "FrontLeft", Vector3(-0.92, -0.03, -1.43), rubber, metal)
	_wheel(root, "FrontRight", Vector3(0.92, -0.03, -1.43), rubber, metal)
	_wheel(root, "RearLeft", Vector3(-0.92, -0.03, 1.29), rubber, metal)
	_wheel(root, "RearRight", Vector3(0.92, -0.03, 1.29), rubber, metal)
	return root

static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat

static func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)

# Widths are at the rear (+Z) and front (-Z), respectively.
static func _wedge(parent: Node3D, pos: Vector3, rear: float, front: float, length: float, height: float, mat: Material) -> void:
	var r := rear * 0.5
	var f := front * 0.5
	var z := length * 0.5
	var h := height * 0.5
	var p := [Vector3(-f,-h,-z), Vector3(f,-h,-z), Vector3(f,h,-z), Vector3(-f,h,-z), Vector3(-r,-h,z), Vector3(r,-h,z), Vector3(r,h,z), Vector3(-r,h,z)]
	var faces := [0,2,1, 0,3,2, 4,5,6, 4,6,7, 0,4,7, 0,7,3, 1,2,6, 1,6,5, 3,7,6, 3,6,2, 0,1,5, 0,5,4]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in range(0, faces.size(), 3):
		surface.add_vertex(p[faces[i]])
		surface.add_vertex(p[faces[i + 2]])
		surface.add_vertex(p[faces[i + 1]])
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)

static func _bar(parent: Node3D, from: Vector3, to: Vector3, thickness: float, mat: Material) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, from.distance_to(to))
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = (from + to) * 0.5
	parent.add_child(instance)
	instance.basis = Basis.looking_at(to - from, Vector3.UP)

static func _wheel(parent: Node3D, wheel_name: String, pos: Vector3, rubber: Material, metal: Material) -> void:
	var pivot := Node3D.new()
	pivot.name = wheel_name
	pivot.position = pos
	parent.add_child(pivot)
	var tyre := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.42
	mesh.bottom_radius = 0.42
	mesh.height = 0.29
	mesh.radial_segments = 16
	tyre.mesh = mesh
	tyre.rotation.z = PI * 0.5
	tyre.material_override = rubber
	pivot.add_child(tyre)
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.21
	hub_mesh.bottom_radius = 0.21
	hub_mesh.height = 0.30
	hub_mesh.radial_segments = 12
	hub.mesh = hub_mesh
	hub.rotation.z = PI * 0.5
	hub.material_override = metal
	pivot.add_child(hub)
